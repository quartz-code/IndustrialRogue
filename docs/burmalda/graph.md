# БМ-09 · Карта зависимостей боя

Граф составлен по исходникам двух веток с общим предком `02ab2e3`. Стрелки показывают вызовы и потоки данных. Пунктиром обозначены предложения для следующего этапа.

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
