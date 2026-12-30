"""Проверка журналов одного запуска run_tests.sh или multiplayer.py без изменения файлов."""

import argparse
import re
from pathlib import Path

ALERT = re.compile(
    r"\b(?:error|warning|fatal|crash|timeout|orphan\w*|leak\w*)\b|failed=\s*[1-9]"
    r"|verified = false|invalid (?:access|assignment)|resource not found|shader compilation failed",
    re.IGNORECASE,
)
PROFILE = {
    "write": "Profile write verified = true",
    "read": "Profile reload verified = true",
}
BUSY = "ERROR: Couldn't create an ENet host."


def expected_logs():
    runner = Path(__file__).resolve().parents[4] / "tools/run_tests.sh"
    suite = re.search(r"^suite=\(([^)]*)\)", runner.read_text(encoding="utf-8"), re.M)
    if not suite or not suite[1].strip():
        raise ValueError(f"Не найден список suite в {runner}")
    names = set(suite[1].split())
    if "restart" in names:
        names.remove("restart")
        names.update(PROFILE)
    return names | {"import"}


def missing_peers(folder):
    # Каталоги синхронизации создаются только для запускаемых размеров группы.
    for size in (2, 4):
        if (folder / str(size)).is_dir():
            for rank in range(size):
                name = f"{size}-play-{rank}/test.log"
                if not (folder / name).is_file():
                    yield name


def check_peer(path, lines):
    group, rank = path.parent.name[0], path.parent.name[-1]
    sync = path.parents[1] / group
    # В этих трёх случаях драйвер завершает процесс после барьера.
    barrier = {"2-abrupt-4": "abrupt4", "2-play-0": "kill0", "4-play-0": "stop0"}
    marker = barrier.get(path.parent.name)
    if marker and (sync / marker).is_file():
        return True
    return f"NETWORK PASS {rank}" in lines


def scan(folder, full):
    solo = {p.stem: p for p in folder.glob("*.log")}
    peers = sorted(folder.glob("[24]-[a-z]*-[0-4]/test.log"))
    files = sorted(solo.values()) + peers
    if not files:
        raise ValueError(f"Нет журналов запуска в {folder}")
    required = expected_logs() if full else set()
    if solo.keys() & PROFILE.keys():
        required.update(PROFILE)
    issues = 0
    for name in sorted(required - solo.keys()):
        print(f"Отсутствует {name}.log")
        issues += 1
    for name in missing_peers(folder):
        print(f"Отсутствует {name}")
        issues += 1
    for path in files:
        lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
        label = path.relative_to(folder)
        if not any(line.strip() for line in lines):
            print(f"{label} пуст")
            issues += 1
        if path.stem in PROFILE and PROFILE[path.stem] not in lines:
            print(f"{label} нет подтверждения проверки профиля")
            issues += 1
        if path in peers and not check_peer(path, lines):
            print(f"{label} нет NETWORK PASS или штатной остановки")
            issues += 1
        # Единственное исключение соответствует пробе занятого порта в tools/multiplayer.py.
        busy = (path in peers and path.parent.name == "2-busy-4"
                and "OK 4 busy" in lines and "NETWORK PASS 4" in lines)
        for number, line in enumerate(lines, 1):
            if busy and line == BUSY:
                busy = False
                print(f"{label}:{number} ожидаемый отказ занятого порта")
            elif ALERT.search(line):
                print(f"{label}:{number} {line}")
                issues += 1
    print(f"Журналов {len(files)}, замечаний {issues}")
    return int(issues > 0)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, help="Каталог tests.* или enet.* из вывода запуска")
    parser.add_argument("--full", action="store_true", help="Требовать все сценарии и импорт run_tests.sh")
    args = parser.parse_args()
    try:
        raise SystemExit(scan(args.folder, args.full))
    except (OSError, ValueError) as error:
        parser.error(str(error))
