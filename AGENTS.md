# SiftDIK

Карточная дуэль для ПК по миру Being a DIK. Godot 4.8, GDScript, `table.tscn` → `ui/menus/table.gd`. Общайся с автором по-русски, объясняй просто. Документация тоже на русском. Интерфейс на русском и английском: русский текст в коде служит ключом, на экран он выводится через `Lang.t`, перевод лежит в `i18n/en.po`.

**Сейчас** идёт этап 9. Добавляем карты по материалам автора и полируем игру. Этапы 1–8 завершены. Механики и читаемость поля сверяем с Legends of Runeterra. Сохраняй согласованные отличия, спорные правила уточняй у автора. Чемпионов и повышения уровня нет. Заклинания изображают реалистичные действия. Иллюстрации — только рендеры автора.

## Маршрут по задаче

Сначала найди раздел (`rg '^#{2,3} ' docs/RULES.md`) и функции (`rg '^func ' ui/board/field.gd`). Читай только нужное, сверяй с кодом и тестами. В таблице указаны документы из `docs/` и примеры тестов `tests/test_<имя>.gd`.

| Задача | Документ | Где менять | Тесты |
|---|---|---|---|
| Матч, пас, очередь, прогноз | RULES.md | `core/match/match_state.gd` | match, spells, forecast, full_match |
| Бой, блоки, порядок ударов | RULES.md | `core/combat/combat.gd`, `match_state.gd` | combat, lanes, play_order |
| Решения бота | RULES.md | `core/match/opponent.gd`, запуск и ожидание в `ui/board/field.gd` | full_match, mulligan |
| Новая карта, ID, формы | ADDING_CARDS.md, IMPLEMENTED_CARDS.md | `cards/catalog.gd`, `art/` | catalog, fighters, menu |
| Способности и аналоги LoR | KEYWORDS.md, LOR_KEYWORDS.md | `core/match/abilities.gd`, `ui/cards/skills.gd` | по карте, effects_panel |
| Колоды, фракции, лимиты | CARDS.md, RULES.md | `cards/decks.gd`, `cards/factions.gd` | decks, factions, catalog |
| Поле, ввод, цели | UI_DESIGN.md | `ui/board/` | drag, spell_input, mulligan |
| Карта, подсказки, ПКМ | UI_DESIGN.md | `ui/cards/`, `ui/menus/card_fan.gd`, `effects_panel.gd` | card_layout, card_fan, live_view |
| Экраны, настройки, плеер | MENUS.md | `ui/menus/`, `ui/board/music_player.gd`, `audio/playlist.gd` | menu, pause, music_player, playlist |
| Язык, перевод, цитаты | MENUS.md, ADDING_CARDS.md | `i18n/`, `ui/menus/language_screen.gd` | language |
| Загрузчик, обновления, релиз | RELEASE.md | `launcher/`, `tools/release.py`, `export_presets.cfg` | launcher, playlist |
| Анимации, звук, шейдеры | ANIMATIONS.md | `animations/`, `shaders/`, `ui/board/skill_effects.gd`, `audio/hit_sounds.gd` | card_draw, *_flight, hit_sounds |

Перед новым или переделанным эффектом прочитай «Какими должны быть эффекты» в `docs/ANIMATIONS.md`.

## Что сохранить

### Матч

- Стороны 0 и 1 — игрок и бот. Различай инициативу `priority`, владельца жетона `round_owner`, право атаковать `attack_available` и стадию `phase`.
- Старт партии — `prepare()` → `mulligan()` для обеих сторон → `begin()`. В тестах `reset(false, first_side)` даёт первый раунд без замен и перемешивания.
- Копии различай через `is_same`. Порядок `units` задаёт скамейку, `lane` — позицию в бою. Лимит 6 бойцов общий для обеих зон на сторону. Призыв в атаку проверяет только 6 мест в бою, лишних призванных после боя убирает `remove_overflow`. Обычный блок проверяет `valid_block_slot`, принудительный — `can_force`. После подтверждения блоков сохраняй промежутки до конца ударов, затем `keep_combat_order`.
- `skip_response` означает отказ от ответа. Взрывное сбрасывает предыдущий пас и сохраняет инициативу. В защите и ответе оно даёт сопернику новое окно после подтверждения (`burst_response`). В `pending` резервируй оплату, карту оставляй в руке. При переносе в `stack` удаляй карты из руки по убыванию индексов.
- Щит проверяй до Стойкости. `ally_death` обрабатывай после обмена уроном до следующего удара. После добора идут Отсчёт и гибель, затем способности начала раунда.
- Репутацию для итога проверяй после всей очереди и после серии ударов, для взрывного — сразу. Добор из пустой колоды завершает игру сразу.
- `forecast()` считает на копии только известные действия. Эффекты меняют только переданное состояние. Сохраняй партию, историю и порядок карт. При изменении боя или очереди сравни прогноз с результатом в тесте.

### Поле

- ID руки и узлы в `field.gd` синхронизируй через `drawn`, `card_removed` и `card_swapped`. При смене раунда модель обновляется сразу, `round_intro.gd` показывает прежние значения. Действия ждут конца раздачи, следующее заклинание и бой — окончания эффектов. Ввод не ускоряет анимации.
- ПКМ и наведение на карты доступны и во время эффектов. Просмотр игру не останавливает, это делает только меню паузы, поэтому используй `create_timer(x, false)`. При смене экрана скрывай старую подсказку.
- Рука выше эффектов поля, плашка навыков выше эффектов бойца, рамок целей и луча заклинания. Щит скрывает дымку Изворотливости. Шрифты из `ui/fonts.gd`, Bold для заголовков и чисел, Regular для остального.
- Номера `Part` в `skill_effects.gd` должны совпадать с ветвями `skill_parts.gdshader`. Пульсация не должна постоянно перерисовывать всё поле. В headless не запускай музыку и звуки.

### Карты

Начни с `docs/ADDING_CARDS.md`. Повторно используй готовые эффекты. Новую механику согласуй на примере карты, запиши в `KEYWORDS.md`, обнови статус в `LOR_KEYWORDS.md` в начале работы и после проверок. Данные бери через `Catalog.lookup(id)`. Существующие ID не меняй, 2 и 3 зарезервированы. Редкость не даёт бонусов. Максимум три копии в обеих колодах.

## Запуск и проверки

Из корня в PowerShell. Во время работы запускай тематические тесты, перед завершением — весь набор. Визуальные правки проверяй ещё и в Full HD. Для проверки с окном без звука используй драйвер Dummy.

```powershell
$godot = "$HOME\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
if (-not (Test-Path -LiteralPath $godot)) { $godot = "D:\Godot_v4.8\Godot_v4.8-stable_win64_console.exe" }
# После добавления ресурсов
& $godot --headless --audio-driver Dummy --path . --import
# Один тест
& $godot --headless --audio-driver Dummy --path . --fixed-fps 60 --quit-after 1800 --script res://tests/test_match.gd
# Все тесты
.\tools\test.ps1 -Godot $godot
# Окно Full HD без звука
& $godot --path . --audio-driver Dummy --windowed --resolution 1920x1080
# Реальные интервалы кадров Full HD. Не добавляй --fixed-fps. Бюджет 60 FPS — 16,67 мс.
& $godot --path . --audio-driver Dummy --windowed --resolution 1920x1080 --disable-vsync --max-fps 0 --script res://tools/benchmark.gd
```

- В замере проверяй `p99`, `max` и число кадров дольше 16,67 мс отдельно по сценам. Для проверки синхронизации убери `--disable-vsync`. Для снимков в `.godot/` добавь в конец `-- --screens`.
- Тест — `SceneTree` в `tests/test_*.gd`. Используй `tests/fixture.gd` и временные файлы вместо `user://siftdik_*.cfg`. При успехе печатай `PASS <name>`, при ошибке выходи с кодом 1. Для длинных анимаций увеличь `Engine.time_scale` в тесте, лимит 1800 кадров.
- `Play.cmd` запускает игру со звуком, `Editor.cmd` открывает редактор. `Build.cmd` обновляет `SiftDIK.exe` только после завершения этапа и успешных проверок.
- `python tools/frames.py` перезаписывает PNG рамок. Импорт песен описан в `docs/MENUS.md`.

## Перед сдачей

- При изменении правил, интерфейса или карт обнови профильный документ. В конце этапа обнови строку «Сейчас» выше.
- UTF-8, табуляция в GDScript, четыре пробела в Python. Имена `snake_case`, константы `UPPER_SNAKE_CASE`.
- Включай в Git `.uid`, `.import` и `audio/sfx/`. Исключай `.godot/`, `SiftDIK.exe`, `release/` и песни `audio/playlist/`.
- Коммиты по Conventional Commits на английском (`feat(cards): add a new fighter`). Не отправляй без явной просьбы. В PR укажи изменения, связанные задачи и проверки. Для визуальных правок приложи скриншот или видео.
