#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/environment.sh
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
suite=(startup check_encounter director workshop13_score kuzma foundry press_shop hunt mill director_motion director_run regent reserve attacks modules finishers thistle enemy_combat scrapyard tyre_contact smoke field overhaul settings assembly lift engineering fleet arsenal driving customization fleet_runs restart)
skip=false
if [[ ${1:-} == --skip-import ]]; then skip=true; shift; fi
if (($#)); then
    if [[ $# != 2 || $1 != --only || -z ${2:-} || $2 == *" "* || " ${suite[*]} " != *" $2 "* ]]; then
        echo "Использование: $0 [--skip-import] [--only TEST] (${suite[*]})" >&2
        exit 2
    fi
    suite=("$2")
fi
if [[ $skip == false ]]; then launch import --import; fi
for test in "${suite[@]}"; do
    if [[ $test == restart ]]; then
        launch write --script res://tests/restart.gd -- write
        launch read --script res://tests/restart.gd -- read
    else
        launch "$test" --script "res://tests/$test.gd"
    fi
done
echo "Проверки завершены. Журналы $work"
