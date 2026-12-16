#!/usr/bin/env bash
# Для игры обязателен только Godot Standard. Остальное используется при разработке.
set -eu
cd "$(dirname "$0")/.."
missing=0
probe() {
    local tool=$1
    shift
    if command -v "$tool" >/dev/null; then
        local info
        info=$("$tool" "$@" 2>&1 | head -n 1)
        printf '%-22s %s\n' "$tool" "$info"
    else
        printf '%-22s %s\n' "$tool" "недоступно"
    fi
}
godot=${GODOT:-godot}
if ! command -v "$godot" >/dev/null || [[ $("$godot" --version) != 4.* ]]; then
    echo "Нужен Godot 4 Standard. Задайте GODOT=/путь/к/godot" >&2
    missing=1
else
    probe "$godot" --version
fi
probe git --version
probe git-lfs version
probe "${BLENDER:-blender}" --version
probe ffmpeg -version
probe convert -version
probe python3 --version
if command -v python3 >/dev/null; then
    python3 - <<'PY'
from importlib import import_module

for module in ("numpy", "PIL", "cv2"):
    try:
        version = import_module(module).__version__
    except (ImportError, OSError):
        version = "недоступно"
    print(f"{module:<22} {version}")
PY
fi
xvfb=${XVFB:-Xvfb}
if command -v "$xvfb" >/dev/null; then
    echo "Xvfb                  $(command -v "$xvfb")"
else
    echo "Xvfb                  недоступно, задайте XVFB или DISPLAY для съёмки"
fi
if [[ -n ${DISPLAY:-} ]] && command -v glxinfo >/dev/null; then
    glxinfo -B | grep -E 'renderer string|OpenGL version' || true
fi
if command -v vulkaninfo >/dev/null; then
    vulkaninfo --summary 2>/dev/null | grep -E 'deviceName|Vulkan Instance Version' || true
else
    echo "vulkaninfo            недоступно"
fi
exit "$missing"
