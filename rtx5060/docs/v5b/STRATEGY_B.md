# V5B — Стратегия B: свежая база trustno1 v2026.11.30.03

Дата: 30.11.2026. Статус: **экспериментальная сборка, в игре не проверена.** Основной сборкой
остаются V2/V4/V5 (Стратегия A, PR #1). V5B их не заменяет, пока нет сравнительных заездов.

## 1. Что это
- База: `trustno1-coder/VIctory-NVIDIA` тег v2026.11.30.03, коммит `e1251c31`. Это примерно на 2 250 коммитов
  новее нашей базы `63b902fe`. В ней уже есть все CPU-PR сообщества, которые в A не переносились:
  #2530, #2604, #2814, #2854, #2607 и сотни других.
- Поверх базы перенесены только проверенные фиксы под 16 ГБ RAM / 8 ГБ VRAM: коммиты B.1–B.4 и настройки
  лаунчеров. Каждый новый код-фикс выключен по умолчанию и включается ключом. Поэтому `PLAY_B_VANILLA`
  показывает чистую базу, а `PLAY_B_STABLE` — базу с нашими фиксами.
- **Хеш транслятора V5B: `7ff85b12936e93f69f07941fe030b7a316b1232d759aaa2e34b8644d6964148f`.** У основной линии
  хеш `b1d978cb…c89`. Хеши разные, поэтому у V5B свой кеш шейдеров. Хеш посчитан в облаке через `cargo check`
  под `x86_64-pc-windows-msvc`. Наши коммиты транслятор не трогают.

## 2. Изоляция от V1–V5 (что гарантирует `_V5B_COMMON.cmd`)
| Что | V1–V5 | V5B |
|---|---|---|
| Кеш шейдеров | `%LOCALAPPDATA%\VIctory\cache-lowend` | `%LOCALAPPDATA%\VIctory\cache-v5b` (если путь содержит `cache-lowend`, лаунчер отказывается стартовать) |
| Настройки F1, логи | `%LOCALAPPDATA%\victory` | `<папка сборки>\home` (`victory-settings.txt` копируется один раз) |
| Сейвы | `%LOCALAPPDATA%\victory\data` | `<папка сборки>\data`: **копия**, сделанная при первом старте (robocopy). Оригиналы V5B не пишет |
| WC_BAR | 0 | 0 (1 только в `PLAY_B_EXPERIMENTAL_WCBAR`) |

Почему кеш должен быть назван явно: база (`5baad7e3`) при старте **удаляет шейдеры другого транслятора** в
кеше по умолчанию. Если кеш задан через `VICTORY_CACHE_DIR`, он не трогается. Все лаунчеры V5B задают кеш всегда.

**Не запускайте из этой ветки штатные `Play-VIctory.cmd`, `Play-MyRig.cmd`, `PLAY_FRAMEGEN.cmd` и `PLAY_FACES_FIX.cmd`.**
Они работают с общей `%LOCALAPPDATA%\victory`: настройки, сейвы и кеш по умолчанию. cache-lowend они не трогают,
но всё остальное общее. Используйте только `rtx5060\profiles\v5b\*.cmd`.

## 3. Матрица переноса: наши фиксы A → база B
| Наш фикс (коммит в A) | Что в базе B | Решение |
|---|---|---|
| Телеметрия CSV раз в секунду (05078ecd, f2f3c788, колонки V5.5) | Нет. Есть только покадровый `VICTORY_BENCH_CSV` | **B.4 перенесено.** Те же колонки и порядок. Чего в базе нет, пишется пустым, не 0. Добавлены `b_gone_neutral`, `b_low_ram_mode`, `b_xmem_title` |
| Давление RAM для 16 ГБ + гистерезис shared GPU (009f4ef3, a1321c66, 2644f70d) | Давление при free RAM ≤ 3 ГиБ, снятие при ≥ 5 ГиБ. На 16 ГБ со сжатием памяти free 200–600 МБ, то есть давление весь заезд | **B.2 перенесено** (`VICTORY_LOW_RAM_MODE=1`): вход при commit ≤ 3 ГиБ, free ≤ 192 МиБ или shared ≥ 85 % своего бюджета; выход при 4,5 ГиБ / 384 МиБ / < 75 %. В V4.3–V5.9 был порог shared ≥ 4 ГиБ с выходом < 3,5 ГиБ. Из-за него давление включалось на первой минуте и не снималось до конца заезда: в игре shared держится на 3,9–5,1 ГБ при бюджете 7,0 ГБ. Prefetch 32 МБ/кадр под давлением (правило V2) |
| `XMEM_USED=title` (2553ad5e, из tapin) | Нет: игре сообщается commit всего процесса (в коде помечено как shortcut) | **B.3 перенесено** |
| `--no-menu-override` + переживает рестарт (6f7f613b, e6c7763b) | Нет: сохранённое в F1 перебивает лаунчер | **B.1 перенесено** |
| 737 855 title-слотов (a1321c66) | По умолчанию 393 216 dynamic, то есть 606 783 title. `VICTORY_DYNAMIC_SLOTS` учитывается | **Ключ в лаунчере** `DYNAMIC_SLOTS=262144`. Проверять по `null_slot_clips`, `max_title_slot`, `dropped_draws` |
| `RESIDENCY_PRIORITY` (2553ad5e) | Есть своя реализация | Уже в базе, включено в STABLE |
| `QUEUE_FRESH_FIRST` (2553ad5e) | Недавно семплированные слоты обслуживаются первыми (`Due::ordered_with`) | Заменено базой, не переносили |
| Жёсткий лимит бюджета DXGI (4817e3b9) | `VICTORY_VRAM_BUDGET_MB` | Уже в базе |
| E_INVALIDARG в prelude (89d70ee3) | `pool::is_pooled`, `BlockGrowth::Deferred` | Уже в базе |
| 71add4c9, cf338eab (чёрные и мерцающие текстуры) | `heads_meet`, `try_lock` | Уже в базе |
| SPARE 768 → 128 МБ на 16 ГБ (85abe427, d7dd1d55) | `send::kept()`: 128 МБ при RAM < 24 ГиБ, плюс `scaled_default` | Уже в базе |
| Петля 1 Гц: откаты, тёплые резервы (d7dd1d55) | `keeps_under_pressure`, `trim_line` | Причину (вечное давление) снимает B.2, остальное уже в базе |
| `CARD_WINDOW_UPLOAD_MB`, `STAGE_POOL_MB` (d7dd1d55) | Таких ключей нет, размеры по `small_host_ram` | Не переносили. Staging режут `TEXTURE_CATCHUP=0` и `TEXTURE_STAGE_MB=96` (B.5) |
| memguard: мягкий порог 1 ГиБ free RAM для компиляций драйвера | Есть в базе. На 16 ГБ срабатывает всегда | **B.5**: под `LOW_RAM_MODE=1` тормозит только при free < 192 МиБ или commit < 8 ГиБ |
| Лимиты памяти под 16/8 (V5: `CARD_BUFFERS_MB=1024`, `TEXTURE_STAGE_MB=96`, комната 88) | Бенч-набор 30.11 (`CARD_ALL=1`, `SOFT_MB=3000`, catch-up) для 32 ГБ | **B.5** `V5B_LIMITS`: см. [B5_RUNS_AND_LIMITS.md](B5_RUNS_AND_LIMITS.md) |
| `HOLD_UNTIL_READY`, адаптивный `RETURNED_IDLE_MS` (a1321c66, 79d0973f, c717734a) | Другая система выселения: метки семплирования, `SLOT_EVICT_ASIDE`/`KEPT`, `GONE_NEUTRAL` | Не переносили, заменено базой |
| `NEUTRAL_ALPHA=128` (c717734a) | Заглушка 0x80 во всех каналах, это и есть 128 | Не нужно |
| Streamline: GC proxy, eWarnOutOfVRAM, освобождение VRAM DLSS-G, запас для 3X (6f7f613b, d7dd1d55) | Своя логика (`FRAMEGEN_ROOM_RESERVE`, `FRAMEGEN_REARM`) | Не переносили. Смотреть в заезде |
| midrange sift, `COMING_AT_SUBMIT` (f33692ae) | `FRONT_SIFT`/`FLUSH_SIFT` включены по умолчанию, `COMING_AT_SUBMIT` выключен | В STABLE включён `COMING_AT_SUBMIT=1`, как в V2 |
| V5.2 (c267dc88), порты 36c23d49, 06ff01a6, 897b0f92, 9780f5c4, a4414ab0 | Есть | Уже в базе |
| V5.6 (#2530), V5.7 (#2604) | Есть целиком, оригинальные PR | Уже в базе |
| V5.8 WC BAR от tapin | Своя защита: `WC_BAR=1` только с порогом `WC_NO_BACK_MIN_KB` | Не переносили. WC_BAR=0; есть отдельный эксперимент |
| V5.3–V5.9: дренаж и компакция пула | Нет | **Не переносили**: в игре не проверено, V5.5 утекал |
| Ключи только из moxya-ветки (`TEXTURE_LOOK_ONCE`, `STAGING_NO_ZERO`, `PIPELINE_WAIT_ONCE`, `BVH_BUILDER`, `HDR`, `REFLEX`, `KEY_*`) | Нет | В лаунчерах V5B не задаются |

## 4. Сборка на ноутбуке (отдельная папка, V1–V5 не трогаются)
```powershell
cd G:\gta\VICTORY_5060_DEV
git clone https://github.com/sxgxvx798/gta6---fork victory-src-v5b   # или: cd victory-src; git worktree add ..\victory-src-v5b
cd victory-src-v5b
git fetch origin victory-5060-v5b
git checkout -B victory-5060-v5b FETCH_HEAD
$env:CARGO_TARGET_DIR = "G:\gta\VICTORY_5060_DEV\target-v5b"      # отдельный target: не смешивать с A
cargo test -p victory-gpu --lib residency telemetry memguard
cargo test -p victory-hle --lib the_titles_own_use
cargo test -p victory no_menu_override
$env:RUSTFLAGS = "-C target-cpu=znver4"; $env:CARGO_PROFILE_RELEASE_LTO = "thin"; $env:CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1"
cargo build --release --bin victory
[System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes("G:\gta\VICTORY_5060_DEV\target-v5b\release\victory.exe")).Contains("7ff85b12936e93f69f07941fe030b7a316b1232d759aaa2e34b8644d6964148f")
```
Пакет: новая папка `G:\gta\VICTORY_5060_BUILD_V5B\`:
- `victory.exe` из `target-v5b\release`;
- `rtx5060\profiles\v5b\*.cmd` в корень папки;
- `rtx5060\tools\*.ps1` в `tools\`;
- `nvidia-sdk\` и `amd-sdk\`: **копией** из папки V4/V5. V4/V5 не перемещать.

Если в V5B понадобится D3D12 Agility SDK или новый Streamline, его ставят штатные `Get-*.cmd` этой ветки.
Ставить только в папку V5B.

## 5. План заездов (один маршрут, как для V5)
1. `PRELOAD_B_SHADERS.cmd`: один раз заполнить `cache-v5b`. Он прогревает шейдеры и запускает игру.
   Без прогрева первый заезд будет с фризами компиляции, и сравнивать его нельзя.
2. `PLAY_B_VANILLA.cmd`, 20 минут: чистая база. Сейв → 2 минуты пешком → 15 минут езды → резкие повороты камеры.
3. `PLAY_B_STABLE.cmd`, тот же маршрут: база с нашими фиксами.
4. Сравнить `logs\*_internal.csv` с CSV V4 и V5. Колонки: `rendered_fps`, `p99_ms`, `over_100ms`,
   `cpu_submit_ms`, `proc_private_mb`, `page_faults_s`, `dxgi_vram_used_mb`/`budget`, `dxgi_shared_used_mb`,
   `pressured`, `null_slot_clips`, `max_title_slot`, `dropped_draws`. Плюс внешний монитор:
   жёсткие ошибки страниц, commit.
5. Если мерцания нет и STABLE не хуже VANILLA: `PLAY_B_DIAGNOSTIC.cmd` (покадровый CSV), затем
   `PLAY_B_EXPERIMENTAL.cmd` (KEEP_RAM_GB=6). `PLAY_B_EXPERIMENTAL_WCBAR.cmd` запускать последним;
   при мерцании сразу выйти.

Критерии в пользу B: rendered fps в мире выше V4 (~11) на том же маршруте. Нет мерцания и чёрных текстур.
`pressured` не висит в 1 весь заезд. Hard faults и private bytes не выше V4.

Подсказки, если что-то не так:
- Мерцание при WC_BAR=0: добавить в строку запуска лаунчера `--set VICTORY_WINDOWS_BAR_MB=0`. На 16 ГБ база
  по умолчанию кладёт окна памяти игры в BAR. `set` перед лаунчером не сработает: `victory play` очищает
  переменные `VICTORY_*`, ключи доходят только через `--set`.
- Много `dropped_draws` при `DYNAMIC_SLOTS=262144`: убрать этот ключ (база берёт 393 216).
- Много `null_slot_clips`: ключ оставить.

Заезды 1 декабря и что из них следует: [B5_RUNS_AND_LIMITS.md](B5_RUNS_AND_LIMITS.md).
Разбор CPU submit, readback и windows_mapped (B.8), профиль `PLAY_B_EXPERIMENTAL_CPU.cmd` и новые колонки CSV: [B8_CPU_AND_READBACK_AUDIT.md](B8_CPU_AND_READBACK_AUDIT.md).
Разбор прогона B.7 (VRAM над бюджетом, белые текстуры, sysmem-копии), профиль `PLAY_B_EXPERIMENTAL_VRAM.cmd` и колонки B.9: [B9_VRAM_EVICTION_SYSMEM.md](B9_VRAM_EVICTION_SYSMEM.md).
Разбор прогона B.9 (окна памяти игры в BAR и в RAM, вытеснения правила карты, POOL_SMALL), профиль `PLAY_B_EXPERIMENTAL_B10.cmd` и колонки B.10: [B10_WINDOWS_SWEEP_SYSMEM.md](B10_WINDOWS_SWEEP_SYSMEM.md).
Разбор прогона B.10 (белый Джейсон: отпускание текстур между перезаписью слотов; неправильные цвета; RAM), аудит 40 форков, профиль `PLAY_B_EXPERIMENTAL_B11.cmd`: [B11_CROSS_FORK_AUDIT_AND_TEXTURE_FIX.md](B11_CROSS_FORK_AUDIT_AND_TEXTURE_FIX.md).

B.12: открытые PR апстрима (#4200-#4724) и диффы форков; рентген «невидимых» ~12 GB private (commit без страниц, 23 новые колонки CSV); `ALLOCATOR=system` (#4531), `ASYNC_LAND` (#4396), `INPLACE_SYNC_ONLY` (по #4646), `SUBMIT_SPLIT`/`OFF_LINE`, `WAIT_RESIDENT=textures`; профиль `PLAY_B_EXPERIMENTAL_B12.cmd`: [B12_OPEN_PRS_CPU_AND_RAM_DEEP_DIVE.md](B12_OPEN_PRS_CPU_AND_RAM_DEEP_DIVE.md).

B.13: вскрытие B.11 (run 064419): перелив VRAM от `ROOM_HEADROOM_MB=512`, замёрзшая пауза card rule (окно «вернулась» 10 s → `VICTORY_SWEEP_CAPPED_BACK_S`), путь `b_checked_neutral`, `WINDOW_GROW` на кадр позже; `TAKE_LEAN`/`ASK_SCRATCH`/`COPY_RUNS_WIDE` уже в базе; порты turing 8bc49a018 (`SEND_COPIED_RANGE`, `TAKE_SPLIT_FINE`, `REBAR_IDLE_MS`) и render-lab (`UPLOAD_AHEAD_UNGATED`, 32 MB); колонки `b_texpass_*`, `b_small_*`, 161 колонка; профиль `PLAY_B_EXPERIMENTAL_B13.cmd` с безопасными VRAM-дефолтами: [B13_B11_AUTOPSY_AND_CPU_COPY_SPEEDUPS.md](B13_B11_AUTOPSY_AND_CPU_COPY_SPEEDUPS.md).

B.14: разбор прогонов B.12 071406, B.13 074818 и BAR=192 081319; RAM-рентген без тормозов (`PROCESS_HEAPS` только в `V5B_B12=4`, обход `VirtualQuery` за `VICTORY_PROCMEM_WALK=1`, деление тайтл/слой по счётчикам); страж паузы card rule у бюджета (`VICTORY_SWEEP_PAUSE_GUARD_MB`); заглушки по месту выдачи (`b_sw_*`), `VICTORY_NEUTRAL_CLEAR` и `VICTORY_SWEEP_KEEP_SMALL_KB` против квадратных партиклов; порт ViceLite `TEXTURE_PASS_ASIDE` (`VICTORY_TEXTURE_PASS_ASIDE`); 179 колонок; профиль `PLAY_B_EXPERIMENTAL_B14.cmd`: [B14_PASS_ASIDE_VRAM_GUARD_AND_STANDINS.md](B14_PASS_ASIDE_VRAM_GUARD_AND_STANDINS.md).

B.15: свежие PR апстрима (#4726–#4789) и кандидаты B.12; порты за opt-in #4653 `HEAP_ASK_LINES`, #4394 `DECLARED_INDEX`, #4444 `COPY_RANGES_STACK`, #4682 `TEXBACK_BATCH`, #4774 `FLUSH_FAST_NOOP`, #4757 `COPIES_FILLS_FAST`/`WATCH_FAST_JOURNAL`, #4576 `SUBMIT_PARALLEL`; разложение copy_ms (`b_sub_*`); страницы тайтла — секции, не private (поправка деления B.14); счётчик Rust-кучи `VICTORY_HEAP_COUNT`, `VICTORY_HEAP_COMPACT_S`; чёрное от view без описания (`VICTORY_NEUTRAL_DEFAULT_VIEW`), `VICTORY_FROM_BASE_ALL`; 203 колонки; профиль `PLAY_B_EXPERIMENTAL_B15.cmd`: [B15_COPY_MS_AND_LAYER_RAM_ATTACK.md](B15_COPY_MS_AND_LAYER_RAM_ATTACK.md).
B.16: обзор 455 PR (#3000–#4199, #4790+) и 42 форков; порты за opt-in #3626 `LAND_BATCH`, #4807 `REFRESH_APART`, #4736 `RT_RECLAIM_FIX`, #3500 `BUFFER_COPY_IDLE_S`, #3397 `TEXTURE_CAP_MB`, turing `TARGETS_SETTLE`/`LEVELS_SMALL_TILES`; свои `WINDOW_GROW_READONLY` (окна без отставания на кадр) и `QUEUE_FRESH_FIRST`; зелёное — `VICTORY_CARD_STEPS=2` (midrange), A/B `V5B_CARD_STEPS=1`; 224 колонки (`b_rb_land_*`); профиль `PLAY_B_EXPERIMENTAL_B16.cmd`: [B16_GRAND_FORK_PR_SURVEY_AND_SOLUTIONS.md](B16_GRAND_FORK_PR_SURVEY_AND_SOLUTIONS.md).
B.17: аудит B.16 (`LAND_BEFORE`); opt-in порты #4808 `TEXTURE_ROWS`, #4806 `HEAPS_BOTH`, linko `SWEEP_WEAK`/`L0_SLOT_EVICT`, aspect `TAKE_BLOCKS`/`SLOTS_BESIDE`/`TEXTURE_BLIND_ONCE`, turing `COPY_MIPS_FIX` (копия между мипами одной текстуры)/`FLUSH_INLINE_KB`, enhanced `POOL_BEST_FIT`; #3832 не нужен, #3943/#4794 отложены; 243 колонки; профиль `PLAY_B_EXPERIMENTAL_B17.cmd`: [B17_OPEN_PROBLEMS_PORTS.md](B17_OPEN_PROBLEMS_PORTS.md).
B.18: визуал B.17 (белое, квадратные частицы, мигание): давление sweep'а `VICTORY_SWEEP_PRESSURE` (+`_SPARSE`: пустые блоки пула первыми; TTL мелких 60 с, без паузы, 12 с простоя), голодный проход по текстурам (`TEXSPK_PASS_MS=8` съедала сортировка ASIDE; фикс `VICTORY_TEXTURE_PASS_ASIDE_SPAN`, ASIDE вне дефолта), `VICTORY_NEUTRAL_CLEAR_MASKS` (BC1/A8; 2: R8/BC4), разбивка `b_sw_null`; аудит нулей B.17; 265 колонок; профиль `PLAY_B_EXPERIMENTAL_B18.cmd`: [B18_VISUAL_REGRESSION_FIX_AND_B17_AUDIT.md](B18_VISUAL_REGRESSION_FIX_AND_B17_AUDIT.md).
B.19: чистая картинка и контроль пула: `WINDOW_GROW`/`READONLY` вне дефолта (READONLY не срабатывал: клетки не помечались; фикс `VICTORY_WINDOW_GROW_MARK_WRITES` для A/B), `NEUTRAL_CLEAR`/`_MASKS` вне дефолта (чёрное на BC1), `b_null_texture` по причинам + `VICTORY_NEUTRAL_PLACED_DIM`, потолок пула `VICTORY_POOL_MAX_BLOCKS_MB` (committed сверх потолка, 1 пустой блок), `VICTORY_SWEEP_DRAIN` (мелкие только из разреженных блоков), `VICTORY_SWEEP_PRESSURE_FLOOR_S`, `b_texpass_prep_ms`; 279 колонок; профиль `PLAY_B_EXPERIMENTAL_B19.cmd`: [B19_CLEAN_VISUALS_AND_POOL_CONTROL.md](B19_CLEAN_VISUALS_AND_POOL_CONTROL.md).
B.20: аудит `SMALL_WHEN_FULL` (вид малой копии сдвигает уровни: `Load`/`GetDimensions` читают другой уровень; квадратики = мипы x8-16) — выключен в B20; `INPLACE_VIEW`/`INPLACE` выключены (0-12 MB пользы); V3/V5 против `e1251c31`; дедлок B.19 (мой `SWEEP_DRAIN`) — откат drain, `VICTORY_SWEEP_STARVED_MB`, `VICTORY_POOL_ROOM_USABLE`; симуляционный тест пула; 282 колонки; профиль `PLAY_B_EXPERIMENTAL_B20.cmd`: [B20_SMALL_WHEN_FULL_AND_V5_DIFF.md](B20_SMALL_WHEN_FULL_AND_V5_DIFF.md).
B.21: `room()` держал 556 MB свободного в блоках пула при карте на 305 MB ниже бюджета (линия `budget − 1,024` против `used − свободное`) — `VICTORY_ROOM_IN_BLOCKS` (текстуры в уже выделенные блоки, пока `used < budget − 256`; без новых блоков; `=2` и карточное правило); V5 против B.20 (счётчики заглушек разные: сопоставимо 2,867 против 8,412/с); квадратики = более грубый уровень до заливки (`KEEP_SHOWN`, перерост `held_only`), колонки `b_view_coarser`/`b_held_grown`; 286 колонок; профиль `PLAY_B_EXPERIMENTAL_B21.cmd`: [B21_ROOM_IN_BLOCKS.md](B21_ROOM_IN_BLOCKS.md).

## 6. Что проверено и что нет
- Проверено в облаке: `cargo check --workspace --tests` и `cargo clippy --workspace --all-targets` под
  `x86_64-pc-windows-msvc`. Предупреждения clippy есть только в строках базы, не в наших.
- Проверен хеш транслятора `7ff85b12…`.
- B.5: `cargo check --workspace --tests` под Windows-таргетом и хеш `7ff85b12…` проверены после изменений.
  Тесты memguard прогнаны отдельной копией чистых функций на Linux: 6 из 6.
- B.8: `cargo check --workspace --tests` под Windows-таргетом, EXIT 0, хеш `7ff85b12…`; тест порядка FILL_TITLE_FAST прогнан отдельной копией на Linux.
- B.9: `cargo check --workspace --tests` под Windows-таргетом, EXIT 0, хеш `7ff85b12…`.
- **Не проверено:** `cargo test` целиком (нужен Windows), сборка exe, заезды с B.5.
- Заезды B.4 STABLE (1 декабря): 8,3–8,6 rendered fps против 10,9 у V4. Разбор в B5_RUNS_AND_LIMITS.md.
