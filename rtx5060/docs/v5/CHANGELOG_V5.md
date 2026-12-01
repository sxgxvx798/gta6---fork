# CHANGELOG_V5 (ветка `claude/project-thread-xe12zq`, поверх V5.4 `5aa2b6f5`)

Ветка из брифа `victory-5060-v5` в облаке недоступна для пуша; работа лежит в
`claude/project-thread-xe12zq` и вливается в `main` через PR. Локально на ноутбуке её можно взять как
`git fetch origin claude/project-thread-xe12zq && git checkout -B victory-5060-v5 FETCH_HEAD`.

| Версия | Коммит | Что | Проверено |
|---|---|---|---|
| V5.5 | `4df00ac` | Компакция пула текстур **реально двигает текстуры**: `Pool::live` заполняется, осушаемые блоки не получают новых кусков, осушённый блок возвращается; 6 новых колонок телеметрии `pool_*` | `cargo check --tests` (Windows target), новый unit-тест (не запускался: нужен Windows) |
| V5.6 | `3fd13e3` | shadow refresh: 1 лок вместо N на вызов, счётчики пакетом (адаптация trustno1 #2530) | `cargo check` |
| V5.7 | `f144794` | write-watch: атомарный `KEPT`, `wrote()`/`ask_once_end()` без write-lock (часть trustno1 #2604) | `cargo check` |
| V5.8 | `7fcbe35` | Исправление мерцания WC BAR (ядро tapin `7343b3e6`); WC_BAR остаётся 0 во всех основных профилях | `cargo check` |
| профили | — | `rtx5060/profiles/v5/`: STABLE, PERFORMANCE, DLSS_3X, LOW_STUTTER, FSR3_FALLBACK, DIAGNOSTIC, EXPERIMENTAL, EXPERIMENTAL_WCBAR, AB_EXE_NAME | не запускались |

Во всех коммитах `VICTORY_TRANSLATOR = b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89`
(посчитано `build.rs` при `cargo check`; `victory-shader/`, `shader_cache.rs`, `Cargo.lock`,
`rust-toolchain.toml` не тронуты). Кеш `cache-lowend` остаётся валидным.

## Новые колонки телеметрии (в конце CSV)
`pool_drain_chosen, pool_drain_emptied, pool_drain_given_up, pool_moved, pool_moved_mb, pool_live_tracked`
— накопительные с начала сессии. Если при `VICTORY_POOL_COMPACT=1` `pool_moved` остаётся 0 — компакция всё ещё
не работает. `analyze_telemetry.ps1` читает колонки по имени, новые ему не мешают.

## Новые переключатели
- `VICTORY_WC_BAR_READONLY=1` — с WC_BAR мапить только буферы без UAV.
- `VICTORY_WC_BAR_WRITTEN_MIN_KB=<kb>` — с какого размера мапить буферы, которые пишут шейдеры.
- `VICTORY_WC_BAR_LEAVE_ALL=1` — старое поведение V4 (мерцание), только для A/B.

## V5.10 (01.12.2026, по заездам V5.9)
- `residency.rs`: на 16 ГБ давление от shared GPU теперь считается от бюджета. Вход при ≥ 85 % бюджета, выход при < 75 %.
  Раньше вход был при ≥ 4 ГиБ, выход при < 3,5 ГиБ. Подробности в `V5_9_RUNS_ANALYSIS.md`. Хеш транслятора прежний `b1d978cb…c89`.
- `_V5_COMMON.cmd`: `VICTORY_ACTIVATE_RAYS=1`, против розового и цветного налёта на дальних поверхностях
  (устаревшие screen probes).
