# БМ-09 · Карта зависимостей боя

## Одиночный полигон · work/burmalda

```mermaid
flowchart TD
  Menu["Главное меню · Полигон 09"] --> Arena["director/arena.gd · камера, звук и HUD"]
  Arena --> Score["director/score.gd · три темы и пауза"]
  Arena --> Lights["director/alarms.gd · аварийное освещение"]
  Arena --> Field["director/field.gd · поле на базе Run"]
  Field --> Press["director/press.gd · контроль стоянки"]
  Field --> Regent["director/regent.gd · дуэль или предшественник"]
  Regent --> Turrets["models/regent.gd · прицелы, маска и отдача"]
  Field --> Guard["director/yard_thistle.gd · Чертополох"]
  Guard -->|победа| History["director/encounter.gd · ранг, фаза и вызов"]
  Regent -->|победа перед БМ-09| History
  History -->|вызов без награды| Guard
  History -->|вызов без награды| Regent
  Field --> Boss["director/burmalda.gd · атаки и попадания"]
  History -->|переходы| Boss
  Guns["arsenal.gd · выстрел игрока"] -->|точка попадания| Field
  Boss --> Parts["director/modules.gd · крепления и прочность"]
  Regent --> Parts
  Parts -->|повреждение| Field
  Field -->|остаток прочности| HUD["ui/director_title.gd · индикатор модуля"]
  Parts -->|отрыв| Effects
  Effects --> Debris["director/debris.gd · полёт и отскок"]
  Arena --> Audio["director/foley.gd · позиционные эффекты SFX"]
  Effects --> Audio
  Field -->|звуки приёмов| Audio
  Field -->|попадания по реле| History
  Boss -->|запрос видимости| Cover["models/director_yard.gd · укрытия"]
  Guard --> Cover
  Regent --> Cover
  Boss --> Beam["models/quartz.gd · прицел и лучи"]
  Boss --> Rig["models/burmalda_rig.gd · машина"]
  Beam -->|координаты стволов| Rig
  Boss -->|фаза, удар и перегрев| Effects["director/machine_fx.gd · частицы, звук, тряска"]
  Regent --> Effects
  Boss --> Danger["director_danger.gdshader · разметка"]
  Rig --> Drive["models/bm09_overdrive.gd · хвост и ускорители"]
  Rig --> Pilot["models/burmalda_pilot.gd · котёнок"]
  Rig --> Hardware["models/bm09.glb · Е-40 и выпуск"]
  Arena -->|F1–F5| Boss
  Arena -->|F1–F4| Regent
  Boss --> Cat["director/bm_special.gd · пять приёмов"]
  Cat -->|приказ через поле| Press
  Regent --> Siege["director/regent_special.gd · коридор, огонь, мины, щит"]
  Siege --> Fire["regent_fire.gdshader · огонь"]
  Cat --> Pattern["director/pattern.gd · разметка и попадания"]
  Siege --> Pattern
  Pattern -->|урон| Field
  Boss --> Fuse["director/fuse.gd · цель при 10%"]
  Regent --> Fuse
  Fuse -->|точное попадание| Field
  Field -->|победа над основным Регентом| Fall["director/crown_fall.gd · падение короны"]
  Fall -->|дуэль или следующий босс| Arena
  Fall --> Effects
  Effects --> Heat["director_wreck.gdshader · остывание брони"]
  Escape --> Effects
  Field -->|победа над БМ-09| Escape["director/escape.gd · эвакуация"]
  Escape -->|перенос той же кабины| Rig
  Escape --> Arena
```

`tests/director_run.gd` проходит этот путь через меню с ПТ-7. `tests/director.gd` отдельно проверяет успешный призыв и эвакуацию. `tests/regent.gd` проверяет попадания и траектории, `tests/reserve.gd` — оба маршрута с Регентом и выезд подкрепления. `tests/finishers.gd` проверяет смену фаз и добивания обеих машин, включая эвакуацию во время прыжка. Кооператив базовой игры использует протокол 429. Полигон доступен отдельно от сетевой вылазки.

Ниже приведены исходные схемы веток с общим предком `02ab2e3`. Пунктир обозначает предложения для совместной вылазки.

## Основа · work/v0.4.2.8 · 5001e14

```mermaid
flowchart TD
  Solo["main.gd · launch / combat"] --> Art["art.gd · arena"]
  Net["net/sortie.gd · выезд и simulate"] --> Art
  Art --> Yard["models/scrapyard.gd · build"]
  Solo --> Tick["run.gd · tick"]
  Net --> Host["net/battle.gd · step на хосте"]
  Tick --> Waves["run.gd · waves → spawn → _spawn_point"]
  Host --> Waves
  Waves --> Points["Yard.portal_for"]
  Tick --> AI["models/bots.gd · advance"]
  Host --> AI
  AI --> Nav["Yard.steer / fit_bot"]
  Tick --> Guns["arsenal.gd · step"]
  Host -->|attack| Guns
  Guns -->|hit| Loss["run.gd · strike → урон и трофеи"]
  Net --> Sync["net/replicas.gd · sync"]
  Sync -->|inventory| Add["change · состав, надёжная доставка"]
  Sync -->|positions| Move["update · движение и состояние"]
```

Волна длится 30 с, последние 4 с новые роботы не выходят. Лимит поля — 40 врагов. Граф видимости в [Yard.steer](../../models/scrapyard.gd#L116) огибает первое препятствие. Высоту пролётов он не проверяет. На главной прямой нижние грани коллайдеров крана и моста лежат на Y = 8,7 и 4,7 м. Для БМ-09 высотой 18 м нужен открытый маршрут.

## Отдельная ветка · work/vector-boss · 1c1d26c

```mermaid
flowchart LR
  W["Run.waves"] --> B["_boss_wave"]
  B --> T["Thistle.deploy · ранг и экипаж"]
  T --> M["models/thistle.glb"]
  B --> S["boss_arrived → main.gd · watch_boss"]
  C["Arsenal.contacts"] --> I["Thistle.intersection"]
  R["Replicas.change на клиенте"] --> T
```

- [Run._boss_wave](https://github.com/quartz-code/IndustrialRogue/blob/work/vector-boss/run.gd#L257) выпускает Чертополоха каждую пятую волну. С 15-й волны через 10 с предусмотрен второй выход. Максимум два Чертополоха одновременно. Ранги I–VI, размер команды 1–4 при появлении.
- При переносе сохранить геометрию .8, добавить параметр `padding` в `steer`, `fit_bot` и `_spawn_point`. Сверить `clearance` у ботов и реплик, третье поле результата `contacts` для попаданий и аргумент `players` в `waves`.
- Обе ветки объявляют протокол 428. В [репликах Чертополоха](https://github.com/quartz-code/IndustrialRogue/blob/work/vector-boss/net/replicas.gd#L15) коды 2–25 заняты рангом и размером команды. Два бита `phase` описывают цикл атаки. Для объединённой сборки повысить версию в `net/session.gd`.

## Предложение · легендарная встреча

```mermaid
flowchart LR
  Defeat["Подтверждённое поражение босса"] -.-> History["История текущей вылазки"]
  History -.-> Call["Решение о вызове"]
  Stage["Фаза БМ-09 в одиночной игре или на хосте"] -.-> Call
  Stage -.-> Cue["Реплики, заставка, анимация и музыка"]
  Call -.-> Slots["Общий лимит боссов"]
  Slots -.-> Ally["Один ранее побеждённый помощник"]
```

1. В кооперативе оружие наносит урон через `d.run`, а волны идут через общий `field`. Передавать факт победы в общую историю один раз по `serial`. Не записывать туда снятие врага из-за лимита или уход помощника.
2. Пока БМ-09 на арене, резервировать второе место под призыв. Обобщить проверку `enemy is Thistle`, чтобы обычная волна не вытеснила Бурмалду или помощника. При пустой истории пропускать вызов.
3. Передавать фазу боя отдельно от цикла атаки. При тепловой охоте читать `d.run.systems.temperature` на хосте и сохранять фиксацию цели и пропускать водителей, выбирающих карты, как в `Battle.nearest`.
4. Проверить `scrapyard`, `thistle` после переноса, вылазки на 2 и 4 участника, полное поле, повторный выезд и потерю пакетов при смене фазы.

## Связи модулей с улучшениями

В трёх проверенных ветках готовая схема зависимостей проекта не найдена. Кроме обхода препятствий есть отдельные связи в сборке машины. Подсказки берутся из `Parts.LINKS`, эффект применяет `Upgrades.improved` после проверки `synergy`. Они действуют только при наличии соответствующего модуля и карты.

| Модуль | Карта | Прибавка к эффекту карты |
|---|---|---|
| Турбина | Привод | +25% к сокращению перезарядки Q и F за победу |
| Магнит | Находчивость | +25% к бонусу опыта за шестерёнки |
| Щит | Утилизация | +1 к ремонту за 5 роботов |

Для слабых мест БМ-09 важны [сектор оружия](../../arsenal.gd#L43) и [ограничение взгляда](../../main.gd). Верхний угол взгляда 0,52 рад уже предела наведения орудия. На ровном покрытии с высоты 1,6 м до цели на 3,5 м при дистанции 8 м нужно около 13°. Цель на 12 м потребует около 52°. Вывести реле в нижнюю часть корпуса и испытать обе камеры, все четыре орудия и СУО.
