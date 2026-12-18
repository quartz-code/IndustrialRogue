---
name: godot-shaders
description: "Материалы, cel shading, контуры, свет и боевые эффекты Compatibility."
---

1. Проверь rendering.gd, FINISH, OUTLINED и кэш _palette. В surface.gdshader сохраняй цвет вершин и настрой bands и softness на границе света. Сверь с sky.gdshader.
2. Раздели широкую ступень краски, узкий блик стали, матовую резину и читаемое тёмное стекло. Проверь next_pass assets/shaders/ink.gdshader на уровнях 0–2. Локализуй повреждения на экземпляре, ограничь время частиц и вспышек в fx.gd.
3. Запусти `tools/capture_screenshots.sh --quick`. В capture.log исключи ошибки компиляции. Сравни цех и бой, видимость прицела, мерцание граней и стоимость прозрачных проходов.

Частая ошибка — менять общий ShaderMaterial ради попадания по одной машине или полагаться на функции Forward+.
