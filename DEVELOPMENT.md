# Разработка IndustrialRogue

Godot Standard 4.7.2, рендерер Compatibility. Откройте `project.godot` и сверьте `config/version` с текущей веткой. Тестовые сборки распространяются через GitHub Releases.

## Codex Cloud

Подключите репозиторий и выберите ветку с этими файлами. В поле **Setup script** для запуска из корня репозитория укажите

```bash
bash tools/setup_environment.sh --lite
```

Для задач моделирования и экспорта замените --lite на --full. На первом запуске нужен доступ к официальным загрузкам GitHub и Debian либо готовый кэш. В новых контейнерах без сохранённого кэша загрузки повторятся. Выполняйте setup и задачи от одного пользователя с одинаковыми HOME и путями XDG.

| Режим | Что проверяется |
|---|---|
| --lite | Godot 4.7.2, Bash и базовые команды GNU для тестов. При отсутствии DISPLAY скрипт также пытается подготовить Xvfb и Mesa |
| --full | Дополнительно Blender с bpy и glTF (проверено на 4.3.2), zip, unzip, sha256sum и шаблоны Windows/Linux x86-64 |

`tools/check_environment.sh --full` выполняет аудит без установки. Код 1 означает нехватку обязательного компонента выбранного режима. Если сеть недоступна, используйте `IR_OFFLINE=1 bash tools/setup_environment.sh --lite`. Отсутствие графического дисплея не блокирует headless. Для съёмки нужны X11, xkbcomp, Mesa и DISPLAY либо Xvfb.

Скрипты принимают GODOT, BLENDER и XVFB с абсолютным путём. Для Linux x86-64 недостающий Godot берётся из [релиза 4.7.2](https://github.com/godotengine/godot/releases/tag/4.7.2-stable). SHA-512 обоих архивов закреплены по SHA512-SUMS.txt. Кэш по умолчанию — ~/.cache/industrialrogue (учитывает XDG_CACHE_HOME, переопределяется IR_CACHE). Шаблоны занимают около 344 МиБ плюс архив в кэше. Распаковываются только desktop-файлы в новый каталог XDG_DATA_HOME/godot/export_templates/4.7.2.stable (по умолчанию под ~/.local/share). Неполный существующий каталог исправляйте через менеджер шаблонов Godot.

В Debian с правами root скрипт использует APT для недостающих пакетов. Без root на Debian 13 Xvfb извлекается локально из проверенного APT пакета. Если нет системных библиотек, curl, unzip или Blender, добавьте недостающее в образ. Для произвольных команд выполните `source tools/environment.sh`, затем используйте `"$GODOT"` и `"$BLENDER"`. Штатные скрипты делают это сами.

## Скиллы проекта

В [каталоге](.agents/skills/README.md) выберите задачу или укажите скилл прямо в запросе Codex. Например, «$vehicle-engineering Проверь, почему после смены шасси стенд и разгон на трассе расходятся» или «$game-testing Воспроизведи потерю награды у гостя после повторного входа».

Для разбора журналов используйте [таблицу сценариев и проверку логов](.agents/skills/game-testing/SKILL.md). Для съёмки мастерской, боя или отдельной дуэли смотрите [режимы захвата](.agents/skills/visual-qa/SKILL.md). Перед оценкой ускорения сверьте [условия замеров](.agents/skills/performance-optimization/SKILL.md).

## Проверки

```bash
tools/check_environment.sh
tools/run_tests.sh --only startup
tools/run_tests.sh --skip-import --only engineering
tools/capture_screenshots.sh --resolution 1280x720 --shots 01 --out .local-test/preview
tools/run_tests.sh
```

Сетевая мастерская запускается через launch.tscn. После импорта выполните `tools/run_multiplayer_tests.sh` (Godot и Python 3, localhost, отдельные профили). Аргумент 2 или 4 ограничивает число участников сценария. Для визуальной проверки запустите `tools/capture_screenshots.sh --multiplayer` с Xvfb и Mesa. Кадры хоста и клиента появятся в .local-test/shots-v040. См. [устройство сессии](MULTIPLAYER.md).

Пропускайте импорт только после успешного импорта без изменения ресурсов. Список тестов есть в suite в tools/run_tests.sh. restart запускает два процесса. Полный прогон проверяет журналы в .local-test/tests.*. Сценарии сами изолируют данные игрока. Для редактора выполните `tools/run_tests.sh --only customization` и `tools/capture_screenshots.sh --customization`. 22 кадра записываются в .local-test/shots-v034. Для гаража используйте `tools/capture_screenshots.sh --fleet`. Проверяйте PNG и capture.log. Mesa llvmpipe годится для визуальной проверки, FPS измеряйте на целевом ПК.

## Совместная вылазка

- `tools/run_coop_tests.sh` запускает независимые процессы ENet 1+1 и 1+3 после импорта. Для точечного прогона добавьте 2 или 4. Исходники сценария находятся в tests/coop.gd. Вручную запускать его на обычном профиле не следует. Каждый процесс получает отдельный XDG, а tests/coop_reload.gd проверяет сохранение в новом процессе.
- `tools/run_coop_tests.sh 4 --delay` направляет трафик трёх гостей через локальные сокеты с добавкой к RTT 50, 100, 150 мс и вероятностью потери 1, 2, 3% соответственно. Системные параметры сети не меняются.
- `tools/capture_screenshots.sh --coop` пишет PNG в .local-test/shots-v041. Для выборки одной группы задайте IR_CAPTURE_SIZE=2 или 4. Не запускайте несколько программных съёмок одновременно. Смотрите DRAW и ENet frame gap в журналах .local-test/enet.*/. При оценке снимков учитывайте, что тест задаёт фазы и временно останавливает шаг хоста для контрольного кадра.
- Полный набор перед выпуском — одиночный, сетевой цех и бой. Указания по публикации в AGENTS.md и .agents/skills/game-release/SKILL.md. В каталоге из `tools/build_desktop.sh` распакуйте Linux ZIP. Из корня выполните `source tools/environment.sh` и `python3 tools/test_linux_export.py путь/IndustrialRogue.x86_64`. Проверка использует Xvfb, libX11, libXtst, stdbuf, порт UDP 24560 и два изолированных профиля. Автоматический ввод работает через оконные события. Для экономии ресурсов отключена постоянная отрисовка, задан тройной темп времени. Внешний GDScript в бинарник не передаётся.

## Трейлеры

Для нового ролика и правок готового монтажа используй [game-trailer](.agents/skills/game-trailer/SKILL.md). Пример запроса в Codex — «$game-trailer Сделай трейлер босса. Покажи, как игрок распознаёт атаки и уходит от них. Сохрани интригу до смены фазы».

В скилле есть [разбор Бурмалды и Кузины](.agents/skills/game-trailer/references/examples.md), [монтажный лист Кузины](.agents/skills/game-trailer/assets/kuzina.csv) и [команды проверки](.agents/skills/game-trailer/references/review.md). Для проверки MP4 нужны Python 3.10+, FFmpeg и ffprobe. Из корня проекта можно собрать листы кадров и получить отчёт по готовому ролику.

```bash
python3 .agents/skills/game-trailer/scripts/review.py docs/kuzina/IndustrialRogue-Kuzina.mp4 \
  --plan .agents/skills/game-trailer/assets/kuzina.csv --fps 24 --frames 1152 \
  --srt docs/kuzina/IndustrialRogue-Kuzina.ru.srt
```

## Модели

Для пробного прогона без записи в assets после импорта выполните из корня

```bash
(
  set -eu
  source tools/environment.sh
  mkdir -p .local-test
  touch .local-test/.gdignore
  d=$(mktemp -d "$PWD/.local-test/models.XXXXXX")
  export XDG_DATA_HOME="$d/data" XDG_CONFIG_HOME="$d/config" XDG_CACHE_HOME="$d/cache"
  "$BLENDER" -b --factory-startup --python-exit-code 1 --python tools/blender/vehicle.py -- "$d"
  "$GODOT" --headless --path . --script res://tools/blender/cook.gd -- "$d"
)
```

Сверьте AABB, треугольники и 12 файлов .res. Для проверки содержимого есть [сравнение сеток в Godot](.agents/skills/blender-modeling/SKILL.md#проверь-сетки-до-переноса). Draco не используется. Для намеренной замены всех моделей предусмотрен tools/generate_assets.sh.

### Оборудование мастерской v0.4.0.1

Запускайте из корня после импорта. Генератор переиспользует операции vehicle.py, не пересобирая автомобили.

```bash
(
  set -eu
  source tools/environment.sh
  d=$(mktemp -d "$PWD/.local-test/shop.XXXXXX")
  export XDG_DATA_HOME="$d/data" XDG_CONFIG_HOME="$d/config" XDG_CACHE_HOME="$d/cache"
  "$BLENDER" -b --factory-startup --python-exit-code 1 --python tools/blender/shop.py -- "$d"
  "$GODOT" --headless --path . --script res://tools/blender/cook.gd -- "$d" trolley compressor
)
```

Сверьте AABB и число треугольников, затем перенесите проверенные .res в assets/models. Статические части ангара собраны в models/complex.gd. Съёмка и замеры используют разные каталоги. Для сетевого замера полный журнал хоста лежит в 4-play-0/test.log по пути из первой строки вывода.

```bash
tools/capture_screenshots.sh --multiplayer --out .local-test/workshop
IR_BENCH=1 IR_CAPTURE_SIZE=4 tools/capture_screenshots.sh --multiplayer --out .local-test/measure
IR_BENCH=1 tools/capture_screenshots.sh --resolution 1280x720 --shots 01,02 --out .local-test/solo
```

IR_BENCH включает блокирующие замеры отрисовки. Для обычного RTT используйте tools/run_multiplayer_tests.sh без съёмки. Не включайте рабочие каталоги в Git. Запускайте tools/build_desktop.sh из чистой версии с официальными шаблонами. После экспорта проверьте ZIP, SHA256SUMS.txt и запуск распакованной игры.

## Звук и зависимости

Для пробы генератора нужны Python 3 и NumPy (проверено с 3.12.14 и 2.3.5). Встроенный Python Blender независим от системного. Запуск оригинала tools/generators/audio.py перезапишет assets/audio. Безопасная проба после запуска тестов

```bash
d=$(mktemp -d "$PWD/.local-test/sound.XXXXXX")
mkdir -p "$d/tools/generators"
cp tools/generators/audio.py "$d/tools/generators/"
python3 "$d/tools/generators/audio.py"
```

Pillow, ImageMagick, FFmpeg и SoX полезны для анализа медиа, Trimesh для внешней проверки сеток, GDToolkit для дополнительного анализа GDScript. Эти пакеты не нужны для штатного прогона. GUT не используется. Файлы игры уже содержат готовые модели и звук.

Godot распространяется по MIT, уведомления и сторонние лицензии находятся в licenses/. Blender (GPL), Mesa и X.Org (свободные лицензии компонентов) используются как внешние инструменты. Не включайте их бинарники в дистрибутив игры. Сценарий экспорта tools/build_desktop.sh создаёт архивы в .local-test/.


## Арсенал v0.4.2

- `tools/run_tests.sh --only arsenal` проверяет профиль v3 → v4, физический монтаж, ошибки записи и боевые расчёты. Сценарий входит в общий набор. Текущую версию протокола для сетевых тестов определяет `Session.VERSION` в [net/session.gd](net/session.gd).
- `tools/build_arsenal.sh` запускает Blender и cook.gd. Проверьте выведенные границы, число треугольников и перенесите семь ресурсов .res из созданного каталога в assets/models. Команда `python3 tools/generators/arsenal.py` обновляет десять отдельных WAV.
- По умолчанию генератор использует готовую сетку АП-30 из `assets/models/hammer.res`. Для повторного импорта её внешнего вида на основе ТМ-84 из `KesFoxG/Models-FK` (ревизия `f0e9aea`) выполните `TM84_GLB="../Models-FK/TM84/TM84.glb" tools/build_arsenal.sh`. Исходник требуется только для этого шага. Проверьте положение ствола и опоры СУО на кадрах `10_hammer` и `12_installed`.
- `tools/capture_screenshots.sh --arsenal` сохраняет кадры в .local-test/shots-v042. Для одного локального прохода задайте IR_SOLO_ONLY=1. После проверки перенесите PNG в docs/v0.4.2.
- После сборки распакуйте оба ZIP. Запустите `tools/test_arsenal_pack.sh путь/IndustrialRogue.pck` для каждого. Godot Standard загрузит упакованные ресурсы и выполнит внешний сценарий. Затем проверьте два процесса настоящего Linux-экспорта через tools/test_linux_export.py.
- В профиле v4 controls связывает серийные номера оружия и СУО, automatic хранит выбранные режимы. Связь проверяется при чтении и при перестановке. До успешной проверки старого профиля и создания резервной копии исходный файл не заменяется.

Для управления используйте `tools/run_tests.sh --only driving` и `tools/capture_screenshots.sh --driving`. Заголовок IndustrialRogue задаётся в launch.gd. Сохраните config/name для совместимости пути профиля.

### Enemy Combat

`tools/run_tests.sh --only enemy_combat` проверяет фазы, урон, столкновения и кодек. Вторая вылазка `tools/run_coop_tests.sh` проверяет настоящий обмен фазами. `tools/capture_screenshots.sh --enemy` пишет PNG и последовательность JPEG в .local-test/enemy. При наличии FFmpeg также создаётся ролик без звука. Используйте отдельный каталог для нового захвата.
