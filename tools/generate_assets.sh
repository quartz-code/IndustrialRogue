#!/usr/bin/env bash
# Build the vehicle GLB intermediates locally. Only .res files ship with the game.
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/environment.sh
for app in "$GODOT" "$BLENDER"; do
    command -v "$app" >/dev/null || { echo "Для сборки моделей требуется $app" >&2; exit 1; }
done
"$GODOT" --version
"$BLENDER" --version | sed -n 1p
export XDG_DATA_HOME="$PWD/.local-test/data"
export XDG_CONFIG_HOME="$PWD/.local-test/config"
export XDG_CACHE_HOME="$PWD/.local-test/cache"
mkdir -p .local-test/vehicle assets/models "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
touch .local-test/.gdignore
build="$PWD/.local-test/vehicle"
"$BLENDER" -b --factory-startup --python-exit-code 1 --python tools/blender/vehicle.py -- "$build"
"$GODOT" --headless --path . --script res://tools/blender/cook.gd -- "$build"
cp "$build"/{cab,wheel,trail,hood,engine,mk2,battery,cell,cooler,dual,armor,strut}.res assets/models/
