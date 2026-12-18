#!/usr/bin/env bash
set -euo pipefail
pack=$(realpath "${1:?IndustrialRogue.pck}")
cd "$(dirname "$0")/.."
source tools/environment.sh
mkdir -p .local-test
d=$(mktemp -d "$PWD/.local-test/pack-check.XXXXXX")
export XDG_DATA_HOME="$d/data" XDG_CONFIG_HOME="$d/config" XDG_CACHE_HOME="$d/cache" IR_PACK_TEST=1
timeout 60 "$GODOT" --headless --main-pack "$pack" --script "$PWD/tests/pack_arsenal.gd" 2>&1 | tee "$d/log"
grep -q 'PACK ARSENAL PASS' "$d/log"
! grep -q ERROR "$d/log"
