# FINAL_REPORT — Итоговый отчёт по кастомной сборке VIctory для RTX 5060 Laptop (8 GB) + 16 GB RAM

## 1. Идентификация сборок и гарантия совместимости кеша шейдеров

| Параметр | Оригинал (`G:\gta\moxya\victory.exe`) | Кастомная сборка (`G:\gta\VICTORY_5060_BUILD\victory.exe`) |
|---|---|---|
| Базовый коммит | `Leandroazc/Azc-Low-End @ 49069dfc024f8cb0eabc68928d2fdd7664fe140c` | `victory-5060-lowmem` (`49069dfc` + 10 инженерных коммитов, патчи `0001..0010`) |
| SHA-256 бинарника | `41B1639F8AD61504E1ABAC7E87AB3D5820546545667A4173D46194D94929265A` | `441FFBC4DA606E6E2FF6488E83139C880E1298DD4757E06F5E9A639C0E28C689` |
| Хэш транслятора (`VICTORY_TRANSLATOR`) | `b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89` | `b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89` (**100% совпадение**) |
| Перекомпиляция 46-минутного кеша | Нет | **Нет** — подтверждено вживую во всех 5 прогонах (`pipelines=88581 shaders=19104`, `31317084` байт) |
| Профиль сборки | Стандартный `release` | `ThinLTO` + `RUSTFLAGS="-C target-cpu=native"` (AMD Ryzen 7 260 Zen 4 AVX2/AVX-512) |
| Исходные файлы `G:\gta\moxya`, игры, сейвов, F1 | Не изменены (проверено по SHA-256) | Не изменены |

---

## 2. Сравнение: Оригинал `moxya` vs Лучшая кастомная сборка (живые замеры)

Сравнение на одном и том же стенде (GIGABYTE A16 3VH: Ryzen 7 260 / RTX 5060 Laptop 8 GB / 16 GB DDR5 / 32 GB pagefile / Win11 26200 / NVIDIA 621.40, меню/старт, `VICTORY_WARMUP_RESTART=0`):

| Метрика | Оригинал `moxya` (`Play-LowEnd`, DLSS 3X, cap 30) | Кастом `PLAY_STABLE` (DLSS 2X, cap 30) | Кастом `PLAY_PERFORMANCE` (DLSS 2X, cap 60) | Кастом `PLAY_DLSS_3X` (DLSS 3X, cap 30) | Изменение (лучший vs оригинал) |
|---|---:|---:|---:|---:|---|
| **Peak Private Bytes (RAM процесса)** | 7185.9 МБ | **6905.9 МБ** | **6842.2 МБ** | 6995.2 МБ | **−343.7 МБ (−4.8%)** уже на старте |
| **Peak System Commit** | 24630.0 МБ | **24238.4 МБ** | **24200.7 МБ** | 24421.5 МБ | **−429.3 МБ** |
| **Peak VRAM (`nvidia-smi`)** | 2792 МБ | **2465 МБ** | 2540 МБ | 2574 МБ | **−327 МБ (−11.7%)** |
| **Upload/Staging пул в RAM (к 90 с)** | Не освобождается (до 512 МБ spares) | **128 → 0 МБ** | **128 → 0 МБ** | **128 → 0 МБ** | **100% idle trim подтверждён** |
| **Загрузка 88 581 пайплайнов** | 4.37 с (первый) / 3.16 с (повтор) | **2.95 с** | **3.08 с** | 3.22 с | **−1.42 с** к холодному прогону |
| **Реальный Rendered FPS (ср.)** | 29.98 FPS | 30.32 FPS | **59.74 FPS** | 30.08 FPS | Полное удержание 60 FPS cap |
| **Steady Median / P95 / P99, мс** | 33.36 / 33.98 / 50.71 | 33.34 / 34.96 / **46.88** | **16.67 / 17.59 / 19.67** | **32.75** / 35.30 / 51.12 | **−7.6% P99** на 30 cap; **19.67 мс P99** на 60 cap |
| **Steady фризы >50 мс / >100 мс** | 46 / 0 | **31 / 0** | 37 / **0** | 41 / 1 | **−32.6% фризов >50 мс** |
| **OOM / SL `eWarnOutOfVRAM(39)` / `presentCommon` / Device Removed** | 0 / 0 / 0 / 0 | **0 / 0 / 0 / 0** | **0 / 0 / 0 / 0** | **0 / 0 / 0 / 0** | Чисто во всех 5 кастомных прогонах |
| **Streamline GC-прокси без DLSS FG** | Выключен (`presentCommon` warning) | Включён по умолчанию | Включён по умолчанию | Включён по умолчанию | **Подтверждено вживую** (`custom_dlss_nofg`: строка 171) |
| **AMD FSR 3 FG Fallback** | В логах moxya были краши | — | — | — | **Подтверждено вживую** (`custom_fsr3_2x`: 0 крашей, 1086 МБ DXGI VRAM) |

---

## 3. Разделение результатов: что доказано сейчас, а что требует игровой сессии

### A. Подтверждено живыми прогонами и unit-тестами (95/95 тестов PASS)
1. **Физическая RAM учитывается в `residency.rs`** (`4/4` unit-теста + живой лог `tight_ram=true, physical_free_mib=3582, available_commit_mib=24485`). Ранее при 32 GB файле подкачки проверка `ullAvailPageFile` никогда не срабатывала.
2. **Освобождение пустого staging/upload-пула до 0 МБ** подтверждено вживую во всех 5 кастомных прогонах (`vic_stage_pool_blocks_mb: 128 -> 0 MB`).
3. **Устранены скрытые накопители RAM** (в сумме до **1.25 ГБ** в длительной сессии):
   - `host/send.rs::SPARE` (до 768 МБ вечно удерживаемых upload-буферов) → лимит 128 МБ на 16 ГБ RAM + очистка при давлении и в `emergency_reclaim`.
   - `ahead.rs` (512 МБ предвыделений 256 RAM + 256 VRAM) → лимит 64 МБ на 16 ГБ RAM + пауза при давлении.
   - `pool.rs::spares()` (до 4 ГБ VRAM + 512 МБ staging spares) → жёсткий лимит на ≤9 ГБ GPU.
4. **Исправлена критическая ошибка `VICTORY_TEXTURE_BUDGET_MB`** (`resource.rs`, `21/21` unit-теста): ранее установка этого флага в `Play-LowEnd.cmd` (`4096`) **обнуляла** проверку DXGI VRAM budget и `VICTORY_CARD_ROOM_FOR_TARGETS_MB=2048`. Теперь `room()` берёт `min(явный_лимит, динамический_DXGI_потолок)`.
5. **Исправлена обработка Streamline `eWarnOutOfVRAM (39)` и `presentCommon()`** (проверено по исходникам NVIDIA Streamline `commonInterface.cpp:533-566`):
   - `eWarnOutOfVRAM (39)` больше не отбрасывает успешно отрендеренный DLSS-кадр и инициирует мягкий `reclaim`.
   - `VICTORY_STREAMLINE_PRESENT` включён по умолчанию при активном DLSS — подтверждено вживую в `custom_dlss_nofg_victory.log`.
   - Добавлен `--no-menu-override` (`12/12` unit-тестов), чтобы F1-файл `victory-settings.txt` не ломал выбранный `.cmd`-профиль.
6. **Портированы 4 проверенных CPU-патча из `trustno1`** (`safecopy` SSE2 для <1 КБ на AMD Zen, пропуск журнала записи при обновлении текстур, кеш отказов write-watch на 64 кадра, склейка соседних страниц в один copy run — `47/47` unit-тестов PASS).
7. **Добавлена встроенная телеметрия `VICTORY_TELEMETRY_CSV`** — 46 метрик каждую секунду в CSV.

### B. Инженерные механизмы, ожидающие вашей игровой проверки в открытом мире (пролог / город / 60 мин)
Из-за того, что `gameinput.rs` требует активного фокуса окна Windows, автоматические тесты проверяли старт, инициализацию SDK, рендер меню и 95-секундную стабильность. Следующие защитные механизмы встроены в бинарник и покрыты unit-тестами, но их реальный эффект под пиковым стримингом города (5–7 ГБ VRAM, 10–14 ГБ RAM) подтверждается в вашей реальной игре через `PLAY_DIAGNOSTIC.cmd`:
- **`emergency_reclaim` + автоматический повтор аллокации на `E_OUTOFMEMORY (0x8007000E)`** в `upload_buffer`, `shared_buffer_now`, `uav_buffer`, `read_back_buffer` и при создании текстур/пулов.
- **Освобождение VRAM буферов DLSS-G** при отключении/паузе FG и адаптивный запас VRAM под **DLSS FG 3X** на 8 ГБ GPU.
- **Ограничение утечки словаря `by_address`** и расширение динамических дескрипторов до `393 216` слотов.
- **Реальный FPS и 1% low в открытом мире** (ориентир для RTX 5060 Laptop 8 GB в 1080p с DLSS Performance + DLSS FG 2X/3X — проверить через `PLAY_DIAGNOSTIC.cmd` и `PLAY_STABLE.cmd`).

### C. Осознанно отклонённые / пропущенные изменения (чтобы не сломать стабильность и кеш)
- **Не тронуты** `crates/victory-shader/**`, `shader_cache.rs`, `Cargo.lock`, `rust-toolchain.toml` — чтобы сохранить 46-минутный кеш шейдеров на 100%.
- **Отклонены 6 из 10 CPU-коммитов `trustno1`** (`3a9bb049`, `789d1ed0`, `5c604fec`, `2fe2d4cc`, `f37bf099`, `abf4fe07`), т.к. они конфликтовали с архитектурой базы `49069dfc` (требовали рефакторинг `fault_asks()` / `COPY_TASK_BYTES` с риском регрессий синхронизации памяти).
- **Отключён `VICTORY_BVH_BUILDER=0`** в профилях — на 8 ГБ GPU экономит сотни МБ VRAM и снимает лишнюю нагрузку RT-ускорения.

---

## 4. Какой лаунчер использовать

1. **`PLAY_STABLE.cmd` (рекомендуемый основной профиль)**: DLSS Performance + DLSS FG 2X, лимит 30 реальных FPS (60 итоговых FPS), максимальный запас по RAM/VRAM, лучший P99 и минимум фризов (`-32.6%` >50 мс в замере).
2. **`PLAY_PERFORMANCE.cmd`**: DLSS Performance + DLSS FG 2X, лимит 60 реальных FPS (до 120 итоговых FPS), если в городе хочется выше отзывчивости.
3. **`PLAY_DLSS_3X.cmd`**: DLSS Performance + DLSS FG 3X (30 → 90 FPS) с ужесточённым резервом VRAM (`2816` МБ текстур, `74%` room) специально под 8 ГБ RTX 5060.
4. **`PLAY_FSR3_FALLBACK.cmd`**: DLSS Performance + AMD FSR 3 FG 2X — полностью рабочий запасной вариант.
5. **`PLAY_DIAGNOSTIC.cmd`**: запуск с записью внутренней + внешней телеметрии (`logs\diag_*.csv`) для проверки открытого мира.

---

## 5. Состав готового пакета `G:\gta\VICTORY_5060_BUILD\`

- `victory.exe` — собранный бинарник (Zen 4 + ThinLTO, 100% совместим с `cache-lowend`)
- `nvidia-sdk\`, `amd-sdk\`, `D3D12\`, `LICENSE` — рантайм-зависимости (Streamline 2.14.16 / NGX 310.9.16, FidelityFX FSR3, D3D12 Agility SDK 1.620)
- `PLAY_STABLE.cmd`, `PLAY_PERFORMANCE.cmd`, `PLAY_DLSS_3X.cmd`, `PLAY_FSR3_FALLBACK.cmd`, `PLAY_DIAGNOSTIC.cmd` — готовые лаунчеры
- `tools\victory_monitor.ps1`, `tools\run_benchmark.ps1`, `tools\auto_tune.ps1` — инструменты телеметрии, бенчмарков и автоподбора профилей
- `bench_csv\` — все 19 файлов CSV и JSON-сводок по 7 живым прогонам
- `logs\` — полные логи `victory.log` всех 7 прогонов
- `patches\` — 10 чистых `git format-patch` файлов (`0001`..`0010`)
- Документация: `ИНСТРУКЦИЯ_ЗАПУСКА_RU.md`, `BASELINE_REPORT.md`, `MEMORY_ANALYSIS.md`, `BENCHMARK_RESULTS.md`, `CHANGELOG.md`, `FINAL_REPORT.md`
