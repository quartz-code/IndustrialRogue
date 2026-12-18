---
name: game-testing
description: "Изолированные регрессии, миграции профиля и полный игровой цикл."
---

1. Выбери ближайший SceneTree в tests/. Используй отложенный вход, tests/action.gd, путь user:// внутри отдельного XDG и ожидание physics_frame после создания коллизий. Новую ошибку воспроизведи до правки, выставляй push_error и quit(1) при провале.
2. Запусти `tools/run_tests.sh --only fleet` для v1/v2 → v3, повреждённых записей и переноса. Для межпроцессного сохранения выполни `tools/run_tests.sh --only restart`. Новый сценарий включи в suite в tools/run_tests.sh.
3. Перед завершением запусти `tools/run_tests.sh`. Сверь журналы .local-test/tests.*, 120 кадров, повторные выезды smoke и fleet_runs, победу, поражение, паузу, однократное начисление и Profile reload verified = true.

Частая ошибка — скрыть SCRIPT ERROR нулевым кодом выхода, запустить write и read с разными каталогами либо использовать профиль игрока.
