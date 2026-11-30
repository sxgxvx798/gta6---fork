# FINAL_REPORT_V5 — промежуточный (облачная часть), 30.11.2026

> **Статус: код и профили готовы к сборке, НИЧЕГО не проверено в игре.** Облачная среда не может собрать
> Windows-exe (нет MSVC/SDK для линковки), запустить игру или прочитать `G:\`. Всё ниже про FPS, RAM, VRAM,
> фризы — **не измерялось**. Числа V3/V4 взяты из архива `rtx5060/benchmarks`.

## 1. Какие репозитории исследованы
40 репозиториев склонированы и сравнены по коду/истории: все из брифа (§4–§6) + `Leandroazc/Azc-Low-End`.
Подробно: `FORK_RESEARCH_V5.md`.

## 2. Недоступно / без полезных исходников
- GitHub API закрыт → описания PR, Issues (`portwatch-vi#376`, `fxceless#923`, PR `#1031`) и страницы
  релизов не прочитаны; код тегов/веток прочитан.
- `Zeitad/VIctory-NVIDIA-MemoryStack` — зеркало тега trustno1 v2026.11.27.7, своих коммитов нет.
- `dnlmksd-gif/VIctory-NVIDIA-8GB` — один интеграционный коммит лаунчера.
- `kalinizer/victory-polaris` — AMD Polaris, не применимо.

## 3. Что уже было в V4/V5.4
trustno1 #2509, #2116, #2834, #2971, `71add4c`, `cfa18bf`, `c9c5354` (по содержимому), tapin `5244fd49`
(XMEM_USED, QUEUE_FRESH_FIRST, RESIDENCY_PRIORITY), выбор блоков из tapin `3dba942c`, midrange `1154064d`.

## 4. Новые перенесённые патчи
V5.5 компакция пула (дочинка tapin `3dba942c`), V5.6 trustno1 #2530 (адаптация), V5.7 часть trustno1 #2604,
V5.8 ядро tapin `7343b3e6`. См. `CHANGELOG_V5.md`, `PATCH_COMPATIBILITY_MATRIX.md`.

## 5. Отклонено и почему
- tapin r24 `1dbb8f85` — меняет `victory-shader` → хеш транслятора → новый кеш.
- LowStutter резерв 12 % VRAM под FG — у V4 уже 0 предупреждений Streamline, а 830 МБ уйдут у текстур.
- `VICTORY_PORT_CONSTANTS=1` — trustno1 сам выключил (чтение по шине, 3 fps).
- VIEW_REMAP — дорогой, по брифу не в основной профиль.
- midrange `cbb78916` — 11 конфликтов в write-watch; без игрового теста перенос опасен (мерцание) → эксперимент.
- trustno1 #2814/#2854/#2607, LowStutter DynamicBits/HeapRanges, KARMA slot wait — кода, который они меняют,
  в нашей базе нет.

## 6–9. CPU submit, copy-out, RAM/VRAM/Shared, реальный FPS, фризы
**Не измерено.** Ожидания (не обещания):
- V5.6/V5.7 уменьшают число захватов локов и атомарных записей в refresh/write-watch; доля этого в 63.5 мс
  `cpu_submit_ms` V4 неизвестна — нужен профиль. Не жду больших цифр от них одних.
- V5.5 должна снизить `tex_wait_no_room` (19 747 в V4) и фрагментацию (545 МБ свободно внутри блоков) при
  `VICTORY_POOL_COMPACT=1`. Это главная надежда на стриминг при езде.
- Переименование exe — по LinkoArts до 8–10 мс на present на RTX 4060; на нашем драйвере не проверено.
- GPU в V4 был занят 38 % — узкое место CPU. Реальный рост FPS потребует либо глубокой работы над submit-путём,
  либо свежей базы (§16).

## 10. Графические дефекты
- Мерцание всего экрана V4: в V5 устранены обе причины на уровне профилей (`WC_BAR=0`,
  `NEUTRAL_ALPHA=128`) и одна в коде (WC BAR фикс для будущего). **Не проверено в игре.**
- Серые треугольники листвы при `NEUTRAL_ALPHA=128` (V3) могут вернуться — для A/B: `set VICTORY_NEUTRAL_ALPHA=0`
  перед `PLAY_DIAGNOSTIC.cmd` (WC_BAR уже 0, т.е. теперь это чистый тест).

## 11. Совместимость кеша
Да: хеш `b1d978cb…c89` в каждом коммите (проверено `build.rs`). После сборки на ноутбуке всё равно проверить
exe командой из HANDOFF §7.

## 12. Подтверждено реальным геймплеем
Ничего из V5.5–V5.8.

## 13. Подтверждено только меню / unit-тестами
Ничего: в облаке только `cargo check --workspace --tests` для `x86_64-pc-windows-msvc` (без ошибок).
`cargo test -p victory-gpu --lib` нужно запустить на ноутбуке (582 теста было в V5.4 + 1 новый).

## 16. Стратегия A против B
- **A (сейчас):** наша база `63b902fe` + выборочные порты. Плюс: кеш цел, стабильность V2–V4 сохранена.
  Минус: каждый CPU-патч сообщества приходится переписывать — база на ~2 250 коммитов позади.
- **B:** trustno1 `e1251c31` (v2026.11.30.03) + наши проверенные фиксы под 16 ГБ/8 ГБ (резидентность,
  shared-GPU гистерезис, XMEM_USED=title, 737 855 слотов, `--no-menu-override`). Новый транслятор → **новый
  кеш в отдельной папке** (trustno1 `5baad7e3` удаляет чужой кеш на старте, если папка не задана явно!).
  Признак, что B стоит того: ScarlettPort после ребейза на v2026.11.29.05 — 3 → 16 fps в мире (RTX 3060).
- Рекомендация: собрать и прогнать V5 (A) одним 20-мин диагностическим заездом; параллельно начать B в
  отдельной ветке/папке/кеше. Решение — за пользователем.

## Как собрать и проверить на ноутбуке
```powershell
cd G:\gta\VICTORY_5060_DEV\victory-src
git fetch origin claude/project-thread-xe12zq
git checkout -B victory-5060-v5 FETCH_HEAD
$env:CARGO_TARGET_DIR = "G:\gta\VICTORY_5060_DEV\target"
cargo test -p victory-gpu --lib
$env:RUSTFLAGS = "-C target-cpu=znver4"; $env:CARGO_PROFILE_RELEASE_LTO = "thin"; $env:CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1"
cargo build --release --bin victory
[System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes("G:\gta\VICTORY_5060_DEV\target\release\victory.exe")).Contains("b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89")
```
Пакет: новая папка `G:\gta\VICTORY_5060_BUILD_V5\` = `victory.exe` + `rtx5060\profiles\v5\*.cmd` +
`rtx5060\tools\` (в `tools\`) + `nvidia-sdk`/`amd-sdk` из V4 (копией, V4 не трогать).

## Тест-план (ручной маршрут, одинаковый для всех)
1. `PLAY_DIAGNOSTIC.cmd` (компакция вкл., FG 2X), 20 мин: сейв → пешком 2 мин → езда по одному маршруту 15 мин
   → резкие повороты камеры. Смотреть мерцание, листву, `pool_moved`, `tex_wait_no_room`, `cpu_submit_ms`.
2. Если мерцания нет — тот же маршрут `PLAY_STABLE.cmd` (без компакции) для сравнения.
3. `AB_EXE_NAME.cmd A` ×2 и `AB_EXE_NAME.cmd B` ×2, сравнивать вторые запуски.
4. Только после 1–3: `PLAY_EXPERIMENTAL.cmd`, затем `PLAY_EXPERIMENTAL_WCBAR.cmd` (при мерцании — сразу выйти).
5. Лучший профиль — 60 мин на стабильность.
Не сравнивать интерьер с открытым миром и displayed FPS с rendered.
