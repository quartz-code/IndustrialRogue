#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/environment.sh
mkdir -p .local-test
touch .local-test/.gdignore
d=$(mktemp -d "$PWD/.local-test/arsenal.XXXXXX")
export XDG_DATA_HOME="$d/data" XDG_CONFIG_HOME="$d/config" XDG_CACHE_HOME="$d/cache"
"$BLENDER" -b --factory-startup --python-exit-code 1 -P tools/blender/arsenal.py -- "$d"
parts=(dock ring hornet blizzard hail mk1)
if [[ -n ${TM84_GLB:-} ]]; then
    "$BLENDER" -b --factory-startup --python-exit-code 1 -P tools/blender/tm84.py -- "$d" "$TM84_GLB"
    parts+=(hammer)
else
    # The source atlas belongs to the separate Models-FK asset library.
    cp assets/models/hammer.res "$d/"
fi
"$GODOT" --headless --path . --script res://tools/blender/cook.gd -- "$d" "${parts[@]}"
