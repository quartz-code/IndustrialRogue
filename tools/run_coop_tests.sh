#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/environment.sh
mkdir -p .local-test
touch .local-test/.gdignore
exec python3 tools/multiplayer.py "$GODOT" --coop "$@"
