---
name: godot-development
description: "Изменения сцен, состояния, сигналов и сохранений IndustrialRogue на Godot 4.7.2 Standard."
---

1. Проследи путь от main.tscn к main.gd, _ready, Mode и _physics_process. Сохрани типизацию GDScript и preload ресурсов через res://. Отделяй состояние вылазки run.gd от постоянного profile.gd.
2. Создавай узлы до обращения к ним, подписывайся на сигналы конкретного Run в launch один раз. После clear_world и queue_free проверь ссылки и отложенные вызовы. Меняя данные, проверь миграции v1/v2 → v3 и валидацию до замены состояния в profile_codec.gd.
3. Запусти `tools/run_tests.sh --only fleet_runs`, затем полный `tools/run_tests.sh`. Смена машины и повторный выезд не должны дублировать события. Сверь write/read профиля.

Частая ошибка — сохранять временный бонус в Profile или обращаться к старому world после await.
