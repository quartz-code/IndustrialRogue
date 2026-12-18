#!/usr/bin/env bash
# Requires the matching official export templates installed in Godot.
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/environment.sh
godot=${GODOT:-godot}
for bin in "$godot" zip unzip sha256sum; do
    command -v "$bin" >/dev/null || { echo "Не найден $bin" >&2; exit 1; }
done
"$godot" --version
mkdir -p .local-test
touch .local-test/.gdignore
out=$(mktemp -d "$PWD/.local-test/desktop.XXXXXX")
echo "Сборки в $out"
version=$(sed -n 's|^config/version="\([0-9.]*\)"$|\1|p' project.godot)
[[ "$version" =~ ^[0-9]+(\.[0-9]+)+$ ]] || { echo "Проверьте config/version в project.godot" >&2; exit 1; }
for platform in Windows Linux; do
    ext=exe
    [[ "$platform" != Linux ]] || ext=x86_64
    package=IndustrialRogue-v$version-$platform-x86_64
    mkdir "$out/$package"
    bin="$out/$package/IndustrialRogue.$ext"
    "$godot" --headless --path . --export-release "$platform" "$bin" >"$out/$platform.log" 2>&1 || { tail -50 "$out/$platform.log"; exit 1; }
    if grep -Ei 'ERROR|Invalid (access|assignment)|Resource not found|shader compilation failed' "$out/$platform.log"; then exit 1; fi
    test -s "$bin" && test -s "$out/$package/IndustrialRogue.pck" || exit 1
    cp licenses/Godot-*.txt "$out/$package/"
    cp PLAY.txt MULTIPLAYER.md "$out/$package/"
    (cd "$out"; zip -q -r "$package.zip" "$package"; unzip -tq "$package.zip")
done
(cd "$out"; sha256sum *.zip | tee SHA256SUMS.txt)
