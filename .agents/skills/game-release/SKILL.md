---
name: game-release
description: "Только для запрошенного экспорта или проверки поставки Windows и Linux x86-64."
---

1. Сверь config/version в project.godot с CHANGELOG.md, README.md, PLAY.txt и отчётом. Проверь пресеты Windows и Linux в export_presets.cfg, исключения tools/tests/docs и licenses/Godot-*.txt. Выполни `tools/check_environment.sh --full` и `tools/run_tests.sh`.
2. При явном запросе сборки запусти `tools/build_desktop.sh`. Из вывода возьми созданный каталог .local-test/desktop.*. Проверь оба журнала и наличие исполняемого файла, IndustrialRogue.pck, инструкций и лицензий внутри каждого ZIP через `unzip -l`.
3. В каталоге сборки выполни `sha256sum -c SHA256SUMS.txt` и `for z in *.zip; do unzip -tq "$z" || exit 1; done`. Проверь распакованные версии на соответствующих ОС, запуск, сохранение и штатный выход. Укажи хеш исходников и непроверенные платформы в отчёте.

Частая ошибка — принимать старые builds за текущий выпуск или считать успешный экспорт проверкой запуска на Windows.
