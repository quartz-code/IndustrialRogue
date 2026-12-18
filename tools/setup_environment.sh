#!/usr/bin/env bash
# Debian/Linux x86-64. Системные пакеты устанавливаются только при запуске от root.
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/environment.sh
mode=${1:---lite}
case $mode in --lite|--full) ;; *) echo "Использование: $0 [--lite|--full]"; exit 2;; esac
[[ $cache == /* ]] || { echo 'Нужен абсолютный путь IR_CACHE'; exit 2; }
mkdir -p "$cache"
work=$(mktemp -d "$cache/setup.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
base=https://github.com/godotengine/godot/releases/download/4.7.2-stable
fetch() {
    local name=Godot_v4.7.2-stable_$1 digest=$2
    archive="$cache/$name"
    if [[ -f $archive ]] && echo "$digest  $archive" | sha512sum -c -; then return; fi
    if [[ ${IR_OFFLINE:-0} == 1 ]]; then echo "Нет проверенного $name в кэше"; return 1; fi
    curl -fLSs --connect-timeout 15 --max-time 900 --retry 1 "$base/$name" -o "$work/$name" &&
        echo "$digest  $work/$name" | sha512sum -c - &&
        mv "$work/$name" "$archive"
}
# Локальная распаковка для Debian Cloud без sudo. Индекс и пакет проверяет APT.
local_xvfb() (
    source /etc/os-release
    [[ $ID == debian && ${VERSION_CODENAME:-} == trixie ]] || return 1
    cd "$work" || return 1
    mkdir -p lists/partial || return 1
    echo 'deb https://deb.debian.org/debian trixie main' > sources.list
    mkdir -p empty
    printf 'Dir::Etc::parts "%s/empty"; Dir::Etc::main "/dev/null";\n' "$PWD" > apt.conf
    export APT_CONFIG="$PWD/apt.conf"
    apt=(apt-get -o Dir::State::lists="$PWD/lists" -o Dir::Etc::sourcelist="$PWD/sources.list"
         -o Dir::Etc::sourceparts=- -o Acquire::Languages=none -o Acquire::https::Timeout=15)
    "${apt[@]}" update && "${apt[@]}" download xvfb &&
        dpkg-deb -x xvfb_*.deb x && x/usr/bin/Xvfb -help >/dev/null 2>&1 &&
        mkdir -p "$cache/x/usr/bin" &&
        install -m755 x/usr/bin/Xvfb "$cache/x/usr/bin/Xvfb"
)
packages=()
need() { if ! command -v "$1" >/dev/null; then packages+=("$2"); fi; }
if ! godot_version_ok "$GODOT" || { [[ $mode == --full ]] && ! templates_ok; }; then
    need curl curl
    need unzip unzip
fi
if [[ $mode == --full ]]; then
    need "$BLENDER" blender
    need zip zip
    need unzip unzip
fi
if [[ -z ${DISPLAY:-} ]]; then
    need "${XVFB:-Xvfb}" xvfb
    if command -v dpkg-query >/dev/null; then
        for lib in libgl1-mesa-dri libglx-mesa0 libx11-6; do
            if ! dpkg-query -W -f='${Status}' "$lib" 2>/dev/null | grep -q 'ok installed'; then packages+=("$lib"); fi
        done
    fi
fi
if ((${#packages[@]})) && [[ ${IR_OFFLINE:-0} != 1 ]]; then
    if ((EUID==0)) && command -v apt-get >/dev/null; then
        apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends --no-remove "${packages[@]}" || echo "APT недоступен, проверяю локальные инструменты"
    else
        echo "Для системной установки нужны пакеты: ${packages[*]}"
        if [[ -z ${DISPLAY:-} && -z ${XVFB:-} ]] && ! command -v Xvfb >/dev/null; then
            local_xvfb || echo "Локальный Xvfb недоступен, остаются headless-тесты"
        fi
    fi
fi
if ! godot_version_ok "$GODOT"; then
    if [[ $GODOT == godot && $(uname -sm) == 'Linux x86_64' ]]; then
        if fetch linux.x86_64.zip 9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65; then
            mkdir -p "$cache/bin"
            unzip -p "$archive" Godot_v4.7.2-stable_linux.x86_64 > "$work/godot"
            chmod +x "$work/godot"
            godot_version_ok "$work/godot"
            mv "$work/godot" "$cache/bin/godot"
            export GODOT="$cache/bin/godot"
        else echo "Godot недоступен, проверьте сеть или задайте GODOT"; fi
    fi
fi
if [[ $mode == --full ]] && ! templates_ok; then
    if [[ -e $templates ]]; then
        echo "Существующий каталог шаблонов оставлен без изменений: $templates"
    elif fetch export_templates.tpz ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079; then
        unzip -q "$archive" 'templates/linux_*x86_64' 'templates/windows_*x86_64*.exe' templates/version.txt -d "$work"
        [[ $(cat "$work/templates/version.txt") == 4.7.2.stable ]]
        mkdir -p "$(dirname "$templates")"
        mv -Tn "$work/templates" "$templates"
    else echo "Шаблоны недоступны, проверьте сеть или кэш"; fi
fi
tools/check_environment.sh "$mode"
