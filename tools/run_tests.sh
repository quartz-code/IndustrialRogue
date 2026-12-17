#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT:-godot}
if ! command -v "$godot" >/dev/null || [[ $("$godot" --version) != 4.* ]]; then
    echo "Укажите путь GODOT=/путь/к/godot версии 4" >&2; exit 1
fi
mkdir -p .local-test
touch .local-test/.gdignore
work=$(mktemp -d "$PWD/.local-test/tests.XXXXXX")
export XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
echo "Журналы $work"
launch() {
    local logfile="$work/$1.log"
    shift
    echo "== $*"
    timeout 120 "$godot" --headless --path . "$@" 2>&1 | tee "$logfile"
    if grep -Ei 'ERROR|Invalid (access|assignment)|Resource not found|shader compilation failed' "$logfile"; then
        echo "Ошибка движка в $logfile" >&2
        exit 1
    fi
}
if [[ ${1:-} != --skip-import ]]; then launch import --import; fi
launch start --script res://tests/startup.gd
for test in smoke field overhaul settings assembly lift engineering fleet fleet_runs; do
    launch "$test" --script "res://tests/$test.gd"
done
launch write --script res://tests/restart.gd -- write
launch read --script res://tests/restart.gd -- read
echo "Все проверки завершены. Журналы $work"
