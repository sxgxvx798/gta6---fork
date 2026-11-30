# FINAL_REPORT_V2 — Итоговый отчёт по Фазе 2 (Исправление `E_INVALIDARG`, фризов и оптимизация)

## 1. Идентификация сборки V2 и совместимость кеша

| Параметр | Оригинал `G:\gta\moxya\victory.exe` | Кастом V1 (`VICTORY_5060_BUILD`) | **Кастом V2 (`VICTORY_5060_BUILD_V2`)** |
|---|---|---|---|
| Git-ветка / коммиты | `49069dfc` | `victory-5060-lowmem` (+10 коммитов) | **`victory-5060-v2` (+14 коммитов, `f33692ae`)** |
| SHA-256 (Release) | `41B1639F8AD61504E1ABAC7E87AB3D5820546545667A4173D46194D94929265A` | `441FFBC4DA606E6E2FF6488E83139C880E1298DD4757E06F5E9A639C0E28C689` | **`D3E536D181511B769F37B57F210D673A98908AC7A2DD2CCBDB56E3FFA51550E9`** |
| SHA-256 (Diagnostics + PDB) | — | — | **`A85B677FD8F4251E287FEC844D89EBADC02DF2D63189CF1A6A62CD7EAE76F9D5`** |
| `VICTORY_TRANSLATOR` хэш | `b1d978cbe...daf7c89` | `b1d978cbe...daf7c89` | **`b1d978cbe...daf7c89` (100% совпадение на обоих бинарниках)** |
| Совместимость 46-мин кеша | Да | Да | **Да — подтверждено вживую (`pipelines=88581 shaders=19104`)** |

---

## 2. Ответы на ключевые вопросы Фазы 2

### 1. Конкретная причина `a host state prelude did not record (0x80070057 E_INVALIDARG)`
Двойная причина (подробный разбор в `CRASH_ANALYSIS.md`):
- **Регрессия коммита V1 `4817e3b9` (`resource.rs:3114`)**: при срабатывании `VICTORY_POOL_GATE=1` (`textures picked by index: the card has no room for more; they wait`) функция `pool::texture()` выставляла `WAITED=true` и возвращала `None`, но `host_texture()` не проверял `if crate::pool::waits() { return None; }` и проваливался в `CreateCommittedResource`, создавая **committed**-текстуру.
- **Латентный баг базового кода `49069dfc` (`host.rs:7710`, `texture.rs:1222`)**: `HostList::prelude()` и `texture::record_upload()` безусловно записывали `D3D12_RESOURCE_BARRIER_TYPE_ALIASING` при `pool::on() == true` даже для **committed**-текстур. В D3D12 aliasing-барьер на committed-ресурсе запрещён, из-за чего `ID3D12GraphicsCommandList::Close()` гарантированно возвращал **`0x80070057 (E_INVALIDARG)`**.

### 2. Какие коммиты вызвали регрессии и какие оптимизации изменены/откачены
- **`4817e3b9`** — не хватало `if crate::pool::waits() { return None; }` в `resource.rs:3114`. **Исправлено** (`89d70ee3`), плюс портирован `pool::is_pooled()` (`cc3b4655`) и `BlockGrowth::Deferred` (`85d3c36f`). Полезные части (`POOL_GATE`, `POOL_FULLEST`, DXGI-потолок в `room()`, фикс `by_address`, 393k dynamic slots) сохранены.
- **`009f4ef3` и `85abe427`** — вызвали **957 предупреждений `Frame rate over 100.00ms`** в Вылете #2: порог `pressured` (`3584 MiB / 5 GiB`) на 16 ГБ Windows 11 был постоянно активен, а ежесекундный `sweep()` обнулял staging-пул (`staging_limit=0`), `ahead`-буферы и `send::SPARE`, заставляя поток сабмита делать синхронные `CreateCommittedResource` + `MakeResident`. **Исправлено** (`d7dd1d55`): двухуровневый гистерезис (`1.5 / 2.5 GiB`), тёплый пол staging (`64 МБ`), `ahead` (`128` shared / `64` card), `send::SPARE` (`32 МБ`), 15 с cooldown; полный сброс — только при `critical_commit()` или OOM.
- **`6f7f613b`** — (1) `restart_args()` терял `--no-menu-override` при warm-up перезапуске → **исправлено** (`e6c7763b` + unit-тест); (2) сброс `DLSSG_RETAIN_RESOURCES_WHEN_OFF=0` приводил к пересозданию VRAM-ресурсов DLSS-G на переходах сцен → **откачено к `true` по умолчанию** (`d7dd1d55`, opt-out через `VICTORY_DLSSG_RETAIN=0`).
- **Конфигурация V1 (`PLAY_STABLE.cmd`)** — зажатый `VICTORY_TEXTURE_BUDGET_MB=3072` + `ROOM_PERCENT=78` вызывал голодание текстур уже на `1050–1320 МБ`. В V2 потолок `3072` убран, `ROOM_PERCENT=84` (`85` в Performance, `80` в DLSS 3X).

### 3. Исправлен ли конфликт F1 (`victory-settings.txt`) и `.cmd`-лаунчеров?
**Да, полностью.** `restart_args()` теперь сохраняет `--no-menu-override` в `VICTORY_MENU_ARGS`. Это проверено:
- регрессионным unit-тестом `no_menu_override_beats_saved_f1_fg3x_and_survives_restart` (`13/13` `play::tests` PASS, проверяет сохранённый FG 3X против CLI FG 2X до и после парсинга `restart_args`);
- во всех 3 живых прогонах V2 (`HAS_NO_MENU_OVERRIDE_IN_MENU_ARGS=True`, `VICTORY_FRAMEGEN_X=2`).

### 4. Новые CPU-оптимизации Фазы 2 (без ущерба для шейдерного кеша)
Портированы проверенные CPU-оптимизации из `sh4rron/VIctory-Midrange` (`1154064d`, целевой класс железа Ryzen 7 Zen 4 8C/16T + 8 ГБ RTX Laptop):
- `VICTORY_FRONT_SIFT=1` и `VICTORY_FLUSH_SIFT=1` — параллельная фильтрация чистых буферных спанов до `GetWriteWatch` (`ask_ahead`).
- `VICTORY_COMING_AT_SUBMIT=1` — ожидание фонового прохода по дескрипторам на `submit()` вместо `close()`.
- Чанковый `wide_each()` в `shadow.rs` — устранение cache-line bouncing между 16 потоками Ryzen 7 260.
- Включены уже присутствовавшие в базе CPU-ключи `VICTORY_PLACED_ORDER=1`, `VICTORY_PLACED_READS=1`, `VICTORY_FAULT_UNLOCKED=1`, `VICTORY_GUARD_HOT=50`.

### 5. Изменения RAM, VRAM и CPU-времени (честный A/B при равных настройках)

| Метрика (70 с, DLSS Perf + DLSS FG 2X + cap 30) | Оригинал `moxya` (matched) | V2 (matched, чистый код) | V2 (`PLAY_STABLE` V2) |
|---|---:|---:|---:|
| Peak Private Bytes (RAM процесса) | 7257.0 МБ | **7148.2 МБ (−108.8)** | **7045.9 МБ (−211.1)** |
| Peak System Commit | 25552.9 МБ | **24875.0 МБ (−677.9)** | **25191.9 МБ (−361.0)** |
| Peak VRAM (`nvidia-smi`) | 3038 МБ | **2851 МБ (−187)** | **2693 МБ (−345)** |
| Steady P99 / фризы >50 мс | 48.18 мс / 26 | 49.15 мс / 26 | **47.16 мс / 21 (−19.2%)** |
| `cpu_submit_ms` (vs V1 `0.41 мс`) | n/a | **0.20 мс** | **0.25 мс** |
| `pressured` на 16 ГБ RAM (vs V1 `71/71`) | n/a | **0 / 62** | **0 / 62** |
| Staging pool в RAM (vs V1 `128 → 0 МБ`) | n/a | `128 → 128 МБ` | **`128 → 64 МБ`** |

### 6. Какие тесты реально выполнены, а какие проблемы/проверки остаются открытыми
- **Выполнено и подтверждено**:
  - Юнит-тесты: `pool::tests` (`10/10`, включая D3D12 `assert!(is_pooled(&t))`), `resource::tests` (`21/21`), `residency::tests` (`4/4`), `play::tests` (`13/13`, включая рестарт с `--no-menu-override`).
  - 4 живых запуска (`v2_d3d12_debug`, `moxya_matched_dlss2x`, `v2_matched_dlss2x`, `v2_stable_full_dlss2x`): 0 крашей, 0 `E_INVALIDARG`, 0 OOM, 0 предупреждений Streamline, 100% попадание в кеш шейдеров.
- **Остаётся проверить вами в реальной 3D-игре (пролог / город / 15–60 минут)**:
  - Реальный FPS, 1% low и отсутствие фризов `>100 мс` при активной езде по открытому миру (запустите `PLAY_DIAGNOSTIC.cmd` — все метрики запишутся в `logs\diag_*.csv`).
  - Поведение на 16 ГБ RAM при длительном стриминге открытого мира (как подтверждает исследование `VIctory-Midrange` на 16 ГБ, на длинных сессиях в городе система может упираться в физический объём RAM/пейджинг Windows; при появлении логов `diag_*.csv` можно точечно донастроить пороги `STAGE_POOL_MB`, `CARD_BUFFERS_MB` и `TEXTURE_ROOM_PERCENT`).
  - Системный D3D12 Debug Layer (`d3d12SDKLayers.dll`) не установлен в вашей Windows (`0x887A002D`) — при необходимости его можно доустановить через «Дополнительные компоненты Windows → Инструменты для графики» и запустить `set USE_D3D12_DEBUG=1 && PLAY_DIAGNOSTIC.cmd`.

---

## 3. Состав готового пакета `G:\gta\VICTORY_5060_BUILD_V2\`

- `victory.exe` — релизный бинарник V2 (Zen 4 + ThinLTO, 100% совместим с `cache-lowend`)
- `victory_diag.exe` + `victory_diag.pdb` (и копии в `diagnostics\`) — диагностическая сборка с PDB-символами и поддержкой `VICTORY_D3D12_DEBUG=1` / InfoQueue / DRED
- `PLAY_STABLE.cmd`, `PLAY_PERFORMANCE.cmd`, `PLAY_DLSS_3X.cmd`, `PLAY_FSR3_FALLBACK.cmd`, `PLAY_DIAGNOSTIC.cmd`
- `nvidia-sdk\`, `amd-sdk\`, `D3D12\`, `LICENSE`
- `tools\victory_monitor.ps1`, `tools\run_benchmark.ps1`, `tools\auto_tune.ps1`
- `patches\` — 14 чистых Git-патчей (`0001..0014`)
- `bench_csv\` — все CSV и JSON-сводки 4 живых прогонов V2
- `logs\` — полные логи `victory.log` всех 4 прогонов V2
- Документация: `CRASH_ANALYSIS.md`, `REGRESSION_ANALYSIS.md`, `BENCHMARK_RESULTS_V2.md`, `CHANGELOG_V2.md`, `FINAL_REPORT_V2.md`
