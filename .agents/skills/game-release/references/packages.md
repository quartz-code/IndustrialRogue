# Проверка сборок Windows и Linux

Выполняй из корня соответствующей ревизии в Bash. Укажи в переменной `out` абсолютный путь к каталогу с двумя ZIP и `SHA256SUMS.txt` из `tools/build_desktop.sh`. Для чужого архива сначала проверь источник, имена и пути внутри ZIP. Эти команды рассчитаны на штатные пакеты проекта.

## Целостность и состав без запуска игры

```bash
(
  set -euo pipefail
  version=$(sed -n 's|^config/version="\([0-9.]*\)"$|\1|p' project.godot)
  cd "${out:?Укажи каталог с ZIP и SHA256SUMS.txt}"
  test -n "$version"
  for os in Windows Linux; do
    name="IndustrialRogue-v$version-$os-x86_64"
    awk '{print $2}' SHA256SUMS.txt | grep -Fx "$name.zip"
    unzip -tq "$name.zip"
    unzip -l "$name.zip"
  done
  sha256sum --strict -c SHA256SUMS.txt
)
```

Сверь две строки манифеста, бинарник, отдельный PCK, `PLAY.txt`, `MULTIPLAYER.md`, `Godot-COPYRIGHT.txt` и `Godot-LICENSE.txt` под общим каталогом каждого пакета. Для аудита чужой версии учитывай её соглашение об именах. Сверка с вложенным манифестом подтверждает внутреннюю целостность. Происхождение проверяй по доверенным суммам сборки, тегу и коммиту.

## Упакованные ресурсы и совместная вылазка

Выполняй после проверки архивов и импорта проекта. Для Linux нужны Xvfb, libX11, libXtst, stdbuf и свободный порт игры. Профили двух процессов изолирует `tools/test_linux_export.py`.

```bash
(
  set -euo pipefail
  source tools/environment.sh
  version=$(sed -n 's|^config/version="\([0-9.]*\)"$|\1|p' project.godot)
  mkdir -p .local-test
  touch .local-test/.gdignore
  check=$(mktemp -d "$PWD/.local-test/unpack.XXXXXX")
  echo "$check"
  for os in Windows Linux; do
    name="IndustrialRogue-v$version-$os-x86_64"
    unzip -q "${out:?}/$name.zip" -d "$check/$os"
    dir="$check/$os/$name"
    for file in IndustrialRogue.pck PLAY.txt MULTIPLAYER.md Godot-LICENSE.txt Godot-COPYRIGHT.txt; do
      test -s "$dir/$file"
    done
    tools/test_arsenal_pack.sh "$dir/IndustrialRogue.pck"
    if [[ $os == Windows ]]; then
      test -s "$dir/IndustrialRogue.exe"
    else
      test -x "$dir/IndustrialRogue.x86_64"
      python3 tools/test_linux_export.py "$dir/IndustrialRogue.x86_64"
    fi
  done
)
```

Для обоих PCK проверь `PACK ARSENAL PASS`. Для Linux нужны `EXPORT PASS`, совпадающий итог боя, два сохранённых профиля, возврат, штатный выход и чистые журналы. Укажи отдельно результат запуска на Windows. Если команду пришлось остановить, сохрани выведенные пути и укажи последнюю успешную стадию.
