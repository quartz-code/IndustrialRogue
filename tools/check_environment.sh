#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
source tools/environment.sh
mode=${1:---lite}
case $mode in --lite|--full) ;; *) echo "Использование: $0 [--lite|--full]"; exit 2;; esac
missing=0
fail() { echo "Требуется: $*" >&2; missing=1; }
probe() {
    local tool=$1 info
    shift
    if info=$("$tool" "$@" 2>&1); then
        printf '%-20s %s\n' "$tool" "${info%%$'\n'*}"
    else
        echo "$tool — недоступно или ошибка запуска"
    fi
}
echo '== Разработка и тесты'
probe "$GODOT" --version
godot_version_ok "$GODOT" || fail 'Godot Standard 4.7.2 stable (задайте GODOT)'
for tool in timeout grep tee mktemp; do command -v "$tool" >/dev/null || fail "$tool"; done
probe git --version
echo '== Модели и экспорт (обязательны для --full)'
if info=$("$BLENDER" -b --factory-startup --python-exit-code 1 --python-expr     'import bpy,bmesh,sys; print("bpy",bpy.app.version_string,"Python",sys.version.split()[0]); assert bpy.app.version >= (4,3,0); bpy.ops.export_scene.gltf.get_rna_type()' 2>&1); then
    echo "$info" | grep '^bpy ' || true
else
    echo "Blender с bpy и glTF недоступен"
    if [[ $mode == --full ]]; then fail 'Blender 4.3.2 с glTF'; fi
fi
if templates_ok; then echo "Desktop templates: $templates"; else
    echo "Нет комплекта Windows/Linux x86-64 в $templates"
    if [[ $mode == --full ]]; then fail 'Export Templates 4.7.2'; fi
fi
for tool in zip unzip sha256sum; do
    if ! command -v "$tool"; then echo "Нет $tool"; if [[ $mode == --full ]]; then fail "$tool"; fi; fi
done
echo '== Дополнительно'
probe python3 --version
if command -v python3 >/dev/null; then
    python3 - <<'PY'
from importlib import import_module
for name in ("numpy", "PIL", "trimesh", "cv2", "gdtoolkit"):
    try:
        module = import_module(name)
        print(name, getattr(module, "__version__", "OK"))
    except Exception as error:
        print(name, error)
PY
fi
probe gdlint --version
if [[ -f addons/gut/plugin.cfg ]]; then grep '^version' addons/gut/plugin.cfg || true; else echo 'GUT отсутствует, используются tests/*.gd'; fi
probe git-lfs version
probe ffmpeg -version
probe sox --version
if command -v magick >/dev/null; then probe magick -version; else probe convert -version; fi
xvfb=${XVFB:-Xvfb}
if "$xvfb" -help >/dev/null 2>&1; then echo "Xvfb $(command -v "$xvfb")"; else echo "Xvfb недоступен"; fi
echo "DISPLAY=${DISPLAY:-нет}"
if command -v dpkg-query >/dev/null; then
    dpkg-query -W libgl1-mesa-dri libglx-mesa0 libx11-6 libxkbcommon0 2>/dev/null || true
    dpkg-query -W xvfb 2>/dev/null || true
fi
if [[ -n ${DISPLAY:-} ]] && command -v glxinfo >/dev/null; then glxinfo -B | grep -E 'renderer string|OpenGL version' || true; fi
if command -v vulkaninfo >/dev/null; then vulkaninfo --summary 2>/dev/null | grep deviceName || true; fi
if ((missing==0)); then echo "Готово $mode"; fi
exit "$missing"
