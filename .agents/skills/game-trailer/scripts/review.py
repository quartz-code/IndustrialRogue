#!/usr/bin/env python3
"""Check an edit plan or decode a trailer and create review sheets. Python 3.10+."""
import argparse
import csv
import json
import re
import subprocess
import sys
import tempfile
from fractions import Fraction
from pathlib import Path


def require(test, message):
    if not test:
        raise ValueError(message)


def plan(path, expected):
    end = 0
    shots = []
    with path.open(encoding="utf-8-sig", newline="") as src:
        reader = csv.DictReader(src, strict=True)
        require(reader.fieldnames == "start end shot action camera sound".split(),
                "Ожидается заголовок start,end,shot,action,camera,sound")
        for row in reader:
            line = reader.line_num
            require(None not in row and all(v and v.strip() for v in row.values()),
                    f"Строка {line}. Нужны ровно шесть заполненных полей")
            start, stop = int(row["start"]), int(row["end"])
            require(start == end and stop > start,
                    f"Строка {line}. Ожидалось начало {end} и конец после него")
            shots.append((start, stop, row["shot"]))
            end = stop
    require(shots, "Монтажный лист пуст")
    require(expected is None or end == expected, f"Последняя граница {end}, ожидалось {expected}")
    return shots


def call(args):
    result = subprocess.run(args, capture_output=True, encoding="utf-8", errors="replace")
    if result.returncode:
        raise ValueError(f"{args[0]} завершился с ошибкой\n{result.stderr[-1400:]}")
    return result


def probe(path, *args):
    return json.loads(call(["ffprobe", "-v", "error", *args, "-of", "json", path]).stdout)


def packets(path):
    data = probe(path, "-select_streams", "v:0", "-show_packets", "-show_data_hash", "sha256",
                 "-show_entries", "packet=pts_time,dts_time,duration_time,data_hash")
    return data["packets"]


def match(points):
    # A flat chain of 100+ additions exceeds FFmpeg's expression depth.
    if len(points) <= 8:
        return "+".join(f"eq(n,{n})" for n in points)
    i = len(points)//2
    return f"if(lt(n,{points[i]}),{match(points[:i])},{match(points[i:])})"


def sheet_filter(shots):
    if shots:
        compact = any(b-a < 3 for a, b, _ in shots)
        points = []
        for a, b, _ in shots:
            mid = (a+b-1)//2
            points.extend([mid] if compact else [a, mid, b-1])
        select = f"select='{match(points)}'"
        grid = "4x6" if compact else "3x8"
    else:
        select = "select='isnan(prev_selected_t)+gte(t-prev_selected_t,0.999)'"
        grid = "4x6"
    return ",".join([
        "blackdetect=d=0.25:pix_th=0.05", "freezedetect=n=-55dB:d=0.5",
        select,
        "scale=320:180:force_original_aspect_ratio=decrease", "setsar=1",
        "pad=320:198:(ow-iw)/2:(180-ih)/2",
        r"drawtext=text='%{pts\:hms}':fontsize=14:x=6:y=181:fontcolor=white",
        f"tile={grid}:padding=2:margin=2",
    ])


def decode(movie, out, shots, audio):
    args = ["ffmpeg", "-nostdin", "-n", "-hide_banner", "-nostats", "-xerror",
            "-filter_threads", "1", "-threads", "2", "-i", movie,
            "-map", "0:v:0", "-vf", sheet_filter(shots), "-fps_mode", "passthrough",
            "-q:v", "3", "-threads", "1", out / "sheet-%03d.jpg"]
    if audio:
        args += ["-map", "0:a:0", "-af",
                 "silencedetect=n=-55dB:d=0.5,ebur128=peak=true:framelog=verbose", "-f", "null", "-"]
    log = call(args).stderr
    (out / "ffmpeg.log").write_text(log, encoding="utf-8")
    frames = probe(movie, "-threads", "2", "-select_streams", "v:0", "-show_frames",
                   "-show_entries", "frame=best_effort_timestamp")["frames"]
    require(frames and any(out.glob("sheet-*.jpg")), "Нет декодированных кадров или контактных листов")
    return [int(i["best_effort_timestamp"]) for i in frames], log


def check_subs(movie, srt, duration):
    stream = call(["ffmpeg", "-nostdin", "-v", "error", "-i", movie,
                   "-map", "0:s:0", "-f", "srt", "-"]).stdout
    def clean(text):
        return text.replace("\r\n", "\n").strip()

    require(clean(stream) == clean(srt.read_text(encoding="utf-8-sig")),
            "Первая дорожка субтитров отличается от переданного SRT")

    def millis(v):
        h, m, s, ms = map(int, re.split("[:,]", v))
        return 3600000*h + 60000*m + 1000*s + ms
    cues = re.findall(r"(?m)^([\d:,]+) --> ([\d:,]+)", stream)
    require(cues, "Нет субтитров")
    for a, b in cues:
        require(0 <= millis(a) < millis(b) <= duration*1000 + 1,
                f"Субтитр за границами видео {a} — {b}")
    return len(cues)


def review(args, shots):
    movie = args.movie.resolve(strict=True)
    streams = probe(movie, "-show_streams")["streams"]
    video = next((s for s in streams if s["codec_type"] == "video"), None)
    audio = next((s for s in streams if s["codec_type"] == "audio"), None)
    require(video, "Нет видеодорожки")
    require(audio or args.silent, "Нет аудиодорожки. Для немого черновика укажи --silent")
    if args.srt:
        require(any(s["codec_type"] == "subtitle" for s in streams), "Нет дорожки субтитров")
    fps = args.fps or Fraction(video["avg_frame_rate"])
    require(fps > 0, "Неизвестная частота кадров. Задай --fps")
    out = args.out or Path(".local-test/trailer-review")
    out.mkdir(parents=True, exist_ok=True)
    if not args.out and Path("project.godot").is_file():
        marker = out.parent / ".gdignore"
        if not marker.exists():
            marker.touch()
    out = Path(tempfile.mkdtemp(prefix="review-", dir=out))
    print(f"Материалы проверки → {out}", flush=True)
    pts, log = decode(movie, out, shots, audio)
    timebase = Fraction(video["time_base"])
    span = len(pts) / fps
    expected = args.frames or (shots[-1][1] if shots else None)
    errors, notes = [], []
    if expected and len(pts) != expected:
        errors.append(f"Ожидалось {expected} кадров, получено {len(pts)}")
    if any(b <= a for a, b in zip(pts, pts[1:])):
        errors.append("Временные метки кадров идут не по порядку")
    if any(abs((p - pts[0])*timebase - i/fps) > timebase for i, p in enumerate(pts)):
        errors.append(f"Нарушена равномерность кадров при {fps} кадрах/с")
    picture = f"{video['codec_name']} {video['width']}×{video['height']} {video['pix_fmt']}"
    lines = [picture, f"{len(pts)} кадров · {fps} кадр/с · {float(span):.3f} с"]
    if shots:
        compact = any(b-a < 3 for a, b, _ in shots)
        lines.append("Середина каждого плана, 4×6" if compact else "Начало, середина и конец каждого плана, 3×8")
        rows = [f"{a}–{b-1}   {name}" for a, b, name in shots]
        (out / "shots.txt").write_text("\n".join(rows)+"\n", encoding="utf-8")
    if audio:
        lines.append(f"{audio['codec_name']} · {audio['sample_rate']} Гц · {audio['channels']} кан.")
        if "duration" in audio:
            offset = Fraction(audio.get("start_time", "0")) - Fraction(video.get("start_time", "0"))
            if max(abs(offset), abs(offset + Fraction(audio["duration"]) - span)) > 1/fps + .001:
                errors.append("Начало или конец аудио расходится с видео больше чем на кадр")
        else:
            notes.append("Нет длительности звуковой дорожки. Проверь синхронность вручную")
        summary = log.rsplit("Summary:", 1)[-1]
        loud = re.search(r"I:\s+(-?[\d.]+|-inf) LUFS", summary)
        peak = re.search(r"Peak:\s+(-?[\d.]+|-inf) dBFS", summary)
        require(loud and peak, "Не удалось измерить громкость и истинный пик")
        lines.append(f"{loud[1]} LUFS · {peak[1]} dBTP")
        if (loud[1] == "-inf" or peak[1] == "-inf") and not args.silent:
            errors.append("Нет измеримого звука")
        if float(peak[1]) > -1:
            notes.append("Истинный пик выше −1 dBTP. Проверь запас после кодирования")
    if args.srt:
        lines.append(f"Проверено субтитров: {check_subs(movie, args.srt, span)}")
    if args.same_video:
        actual = packets(movie)
        require(actual and actual == packets(args.same_video.resolve(strict=True)),
                "Содержимое или время видеопакетов отличается от эталона")
        lines.append(f"Содержимое и время всех {len(actual)} видеопакетов совпадают")
    labels = {"black": "Чёрный кадр", "freeze": "Статика", "silence": "Тишина"}
    markers = [f"{labels[kind]} — {float(t):.3f} с"
               for kind, t in re.findall(r"(black|freeze|silence)_start:\s*(-?[0-9.]+)", log)]
    if markers:
        notes.append("Проверь затемнения, статику и паузы вручную")
    report = lines + ["Внимание — "+s for s in notes] + markers + ["Ошибка — "+s for s in errors]
    (out / "report.txt").write_text("\n".join(report)+"\n", encoding="utf-8")
    print("\n".join(report))
    return int(bool(errors))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("movie", nargs="?", type=Path, help="Готовый ролик, без него проверяется только CSV")
    parser.add_argument("--out", type=Path, help="Родительский каталог для новой папки отчёта")
    parser.add_argument("--plan", type=Path, help="Монтажный лист CSV")
    parser.add_argument("--frames", type=int, help="Ожидаемое число кадров")
    parser.add_argument("--fps", type=Fraction, help="Ожидаемая частота, например 24 или 30000/1001")
    parser.add_argument("--srt", type=Path, help="Сверить встроенные субтитры с SRT")
    parser.add_argument("--same-video", type=Path, help="Предыдущий MP4 при замене звука без перекодирования видео")
    parser.add_argument("--silent", action="store_true", help="Разрешить немой черновик")
    args = parser.parse_args()
    require(args.fps is None or args.fps > 0, "Частота должна быть положительной")
    require(args.frames is None or args.frames > 0, "Число кадров должно быть положительным")
    shots = plan(args.plan, args.frames) if args.plan else []
    if args.movie:
        return review(args, shots)
    require(shots and args.fps and not (args.srt or args.same_video or args.silent or args.out),
            "Нужен ролик или монтажный лист с --plan и --fps")
    total = shots[-1][1]
    print(f"{len(shots)} пл. · {total} кадров · {float(total/args.fps):.3f} с")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, KeyError, OSError, ZeroDivisionError, csv.Error) as exc:
        sys.exit(f"Проверка прервана. {exc}")
