#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/environment.sh
mkdir -p .local-test
touch .local-test/.gdignore
d=$(mktemp -d "$PWD/.local-test/arsenal.XXXXXX")
export XDG_DATA_HOME="$d/data" XDG_CONFIG_HOME="$d/config" XDG_CACHE_HOME="$d/cache"
"$BLENDER" -b --factory-startup --python-exit-code 1 -P tools/blender/arsenal.py -- "$d"
"$GODOT" --headless --path . --script res://tools/blender/cook.gd -- "$d" dock ring hornet hammer blizzard hail mk1
