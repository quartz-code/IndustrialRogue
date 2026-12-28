#!/usr/bin/env bash
# Снимки настоящего окна Godot, включая штатные шейдеры и интерфейс.
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/environment.sh
out=.local-test/shots-v02
scene=capture
resolution=all
shots=all
while (($#)); do
    case "$1" in
      --garage) scene=garage_capture; out=.local-test/shots-v031; shift ;;
      --engineering) scene=engineering_capture; out=.local-test/shots-v032; shift ;;
      --fleet) scene=fleet_capture; out=.local-test/shots-v033; shift ;;
      --customization) scene=customization_capture; out=.local-test/shots-v034; shift ;;
      --enemy) scene=enemy_capture; out=.local-test/enemy; shift ;;
      --driving) scene=driving_capture; out=.local-test/driving; shift ;;
      --burmalda) scene=burmalda_capture; out=.local-test/burmalda; shift ;;
      --arsenal) scene=arsenal_capture; out=.local-test/shots-v042; shift ;;
      --coop) scene=coop; out=.local-test/shots-v041; shift ;;
      --multiplayer) scene=network; out=.local-test/shots-v040; shift ;;
      --out) out=${2:?}; shift 2 ;;
      --resolution) resolution=${2:?}; shift 2 ;;
      --shots) shots=${2:?}; shift 2 ;;
      --quick) resolution=1280x720; shots=01,06,08,11,12,13; shift ;;
      --help|-h)
        echo "tools/capture_screenshots.sh [--garage|--engineering|--fleet|--burmalda|--arsenal|--customization|--multiplayer|--coop] [--out DIR] [--resolution all|1280x720|1366x768|1920x1080] [--shots 01,06,10,14] [--quick]"
        exit ;;
      *) echo "Неизвестный параметр $1" >&2; exit 2 ;;
    esac
done
[[ "$shots" == all || "$shots" =~ ^(0[1-9]|1[0-4])(,(0[1-9]|1[0-4]))*$ ]] || exit 2
case "$resolution" in all|1280x720|1366x768|1920x1080) ;; *) echo "Неверное разрешение" >&2; exit 2 ;; esac
godot=${GODOT:-godot}
command -v "$godot" >/dev/null || { echo "Не найден Godot 4" >&2; exit 1; }
mkdir -p .local-test "$out"
touch .local-test/.gdignore
out=$(realpath "$out")
work=$(mktemp -d "$PWD/.local-test/capture.XXXXXX")
export XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$PWD/.local-test/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
if [[ -z ${DISPLAY:-} ]]; then
    xvfb=${XVFB:-Xvfb}
    command -v "$xvfb" >/dev/null || { echo "Укажите путь XVFB=/путь/к/Xvfb или задайте DISPLAY" >&2; exit 1; }
    "$xvfb" -displayfd 3 -screen 0 1920x1080x24 -nolisten tcp 3>"$work/display" >"$work/xvfb.log" 2>&1 &
    pid=$!
    trap 'kill "$pid" 2>/dev/null || true' EXIT
    for _ in {1..100}; do
        if [[ -s "$work/display" ]]; then break; fi
        sleep 0.05
    done
    [[ -s "$work/display" ]] || { cat "$work/xvfb.log" >&2; exit 1; }
    export DISPLAY=":$(cat "$work/display")"
fi
if [[ $scene == network || $scene == coop ]]; then
    "${XVFB:-Xvfb}" -displayfd 3 -screen 0 1920x1080x24 -nolisten tcp 3>"$work/second" >"$work/client.log" 2>&1 &
    client_pid=$!
    trap 'kill "$client_pid" ${pid:+"$pid"} 2>/dev/null || true' EXIT
    for _ in {1..100}; do [[ -s "$work/second" ]] && break; sleep .05; done
    [[ -s "$work/second" ]] || exit 1
    export CLIENT_DISPLAY=":$(cat "$work/second")"
    args=()
    if [[ $scene == coop ]]; then args=(--coop); fi
    python3 tools/multiplayer.py "$godot" "${args[@]}" --capture "$out" | tee "$out/capture.log"
    exit
fi
# Изолированный профиль для каждого запуска. Ничего в user:// игрока не меняется.
fps=4
if [[ $scene == driving_capture ]]; then fps=60; fi
extra=()
if [[ $scene == enemy_capture ]]; then fps=60; extra=(--disable-render-loop); fi
timeout 600 "$godot" "${extra[@]}" --path . --windowed --audio-driver Dummy --fixed-fps "$fps" \
    --script "res://tests/$scene.gd" -- "$out" "$resolution" "$shots" 2>&1 | tee "$out/capture.log"
if grep -Ei 'ERROR|Invalid (access|assignment)|Resource not found|shader compilation failed' "$out/capture.log"; then exit 1; fi
grep -q '^CAPTURE OK' "$out/capture.log"
if [[ $scene == arsenal_capture && -z ${IR_SOLO_ONLY:-} ]]; then IR_ARSENAL=1 "$0" --coop --out "$out"; fi
if [[ $scene == driving_capture ]]; then IR_DRIVING=1 IR_CAPTURE_SIZE=2 IR_ARSENAL=1 "$0" --coop --out "$out"; fi
if [[ $scene == enemy_capture ]] && command -v ffmpeg >/dev/null; then
    ffmpeg -loglevel error -y -framerate 20 -i "$out/clip%03d.jpg" -c:v libx264 -pix_fmt yuv420p -crf 19 -movflags +faststart "$out/enemy.mp4"
fi
