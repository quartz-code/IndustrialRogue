# Общие пути для Bash-скриптов. Не меняем профиль оболочки.
cache=${IR_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/industrialrogue}
templates=${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable
godot_version_ok() {
    local version
    version=$("$1" --version 2>/dev/null) &&
        [[ $version == 4.7.2.stable* && $version != *mono* ]]
}
if [[ -z ${GODOT:-} ]]; then
    for candidate in godot godot4 "$cache/bin/godot"; do
        if godot_version_ok "$candidate"; then GODOT=$candidate; break; fi
    done
fi
export GODOT=${GODOT:-godot} BLENDER=${BLENDER:-blender}
if [[ -z ${XVFB:-} ]] && ! command -v Xvfb >/dev/null && [[ -x $cache/x/usr/bin/Xvfb ]]; then
    export XVFB="$cache/x/usr/bin/Xvfb"
fi
templates_ok() {
    local file
    for file in linux_release.x86_64 windows_release_x86_64.exe windows_release_x86_64_console.exe; do
        [[ -s $templates/$file ]] || return 1
    done
}
