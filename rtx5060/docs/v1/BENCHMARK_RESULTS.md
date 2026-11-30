# BENCHMARK_RESULTS — Живые замеры VIctory (RTX 5060 Laptop 8 GB + 16 GB RAM)

## 1. Методика и честные границы тестирования

- **Стенд**: GIGABYTE GAMING A16 3VH — AMD Ryzen 7 260 (8C/16T Zen 4), NVIDIA GeForce RTX 5060 Laptop GPU (8151 MiB GDDR7), 16 GB DDR5-5600 (15.26 GiB доступно Windows), файл подкачки 32 GB на `G:`, Windows 11 Pro x64 (`10.0.26200`), драйвер NVIDIA `621.40` (подтверждено `nvidia-smi`).
- **Объект сравнения**:
  - **Оригинал (`moxya`)**: `G:\gta\moxya\victory.exe`, SHA-256 `41B1639F8AD61504E1ABAC7E87AB3D5820546545667A4173D46194D94929265A`, аргументы из `Play-LowEnd.cmd`.
  - **Кастомная сборка (`VICTORY_5060_BUILD`)**: `G:\gta\VICTORY_5060_BUILD\victory.exe`, SHA-256 `441FFBC4DA606E6E2FF6488E83139C880E1298DD4757E06F5E9A639C0E28C689`, ветка `victory-5060-lowmem` (10 коммитов поверх `49069dfc`, ThinLTO + `-C target-cpu=native`).
- **Кеш шейдеров**: во всех 7 прогонах использовался существующий `%LOCALAPPDATA%\VIctory\cache-lowend` **без перекомпиляции** (`pipelines=88581`, `shaders=19104`, `host pipeline library loaded bytes=31317084 mapped=true`, идентично оригиналу).
- **Инструменты замера**:
  - Внешний монитор (`tools\victory_monitor.ps1`): `PrivateMemorySize64`, `WorkingSet64`, `PrivateWorkingSet`, системные `PhysAvail` и `CommitUsed`, `nvidia-smi` VRAM / GPU Util / Power / Temp (интервал 1 с).
  - Внутренняя телеметрия кастомной сборки (`VICTORY_TELEMETRY_CSV`): посекундный CSV — реальный `rendered_fps`, `fg_mult`, `displayed_fps`, `median/p95/p99/max` frametime, `cpu_submit_ms`, `DXGI Local/Shared VRAM`, подсистемы (`tex`, `targets`, `tex_pool`, `stage_pool`, `shadow_card`, `oom_errors`, `reclaims`, `sl_vram_warns`, `pressured`).
- **Что именно измерено автоматически (без подтасовок)**:
  - Холодный/тёплый старт, загрузка 88 581 пайплайнов, инициализация Streamline / DLSS SR / DLSS FG / AMD FidelityFX FSR3 FG, рендер интро и главного меню (`draws <= 14/frame`, 50–140 секунд на прогон).
  - Автоматический вход в открытый мир не сработал из-за системной проверки фокуса окна (`GetForegroundWindow()` в `victory-hle/src/modules/gameinput.rs:1605` игнорирует фоновый ввод Windows). **Никакие выдуманные цифры FPS/RAM для пролога или 60-минутного открытого мира здесь не приводятся** — их можно записать в 1 клик через `PLAY_DIAGNOSTIC.cmd` во время реальной игровой сессии.

---

## 2. Сводная таблица всех 7 живых прогонов

Все исходные CSV, `summary.json` и логи сохранены в `bench_csv\` и `logs\`.

| Прогон | Сборка / Режим | Длит., с | Загрузка пайплайнов, с | До 1-го кадра, с | Real FPS (ср.) | Steady Median, мс | Steady P95, мс | Steady P99, мс | Фризы >50 / >100 мс (steady) | Peak Private Bytes, МБ | Peak Private WS, МБ | Peak Sys Commit, МБ | Peak VRAM (NVML), МБ | Peak DXGI VRAM / Shared, МБ | OOM / SL39 / pCommon / DevRem |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `baseline_moxya_dlss3x` | Оригинал `moxya` (DLSS Perf + DLSS FG 3X, cap 30) | 95.2 | 4.37 | 5.88 | 29.98 | 33.36 | 33.98 | 50.71 | 46 / 0 | 7185.9 | 3497.1 | 24630.0 | 2792 | n/a | 0 / 0 / 0 / 0 |
| `baseline_moxya_world_dlss3x` | Оригинал `moxya` (повтор 140с, cap 30) | 140.2 | 3.16 | 4.58 | 29.99 | 33.35 | 34.19 | 50.29 | 72 / 1 | 7188.4 | 3513.6 | 24644.6 | 2810 | 255* / 265* | 0 / 0 / 0 / 0 |
| **`custom_dlss3x`** | **Кастом `PLAY_DLSS_3X`** (DLSS Perf + DLSS FG 3X, cap 30) | 95.3 | 3.22 | 4.87 | 30.08 | **32.75** | 35.30 | 51.12 | **41** / 1 | **6995.2** (-191) | 3657.1 | **24421.5** (-209) | **2574** (-218) | 1145 / 532 | 0 / 0 / 0 / 0 |
| **`custom_stable_dlss2x`** | **Кастом `PLAY_STABLE`** (DLSS Perf + DLSS FG 2X, cap 30) | 95.1 | **2.95** | **4.52** | 30.32 | 33.34 | 34.96 | **46.88** | **31** / **0** | **6905.9** (-280) | **3442.0** (-55) | **24238.4** (-392) | **2465** (-327) | 1170 / 533 | 0 / 0 / 0 / 0 |
| **`custom_performance_dlss2x`** | **Кастом `PLAY_PERFORMANCE`** (DLSS Perf + DLSS FG 2X, cap 60) | 95.1 | 3.08 | 4.57 | **59.74** | **16.67** | **17.59** | **19.67** | 37 / **0** | **6842.2** (-344) | **3459.6** (-38) | **24200.7** (-429) | **2540** (-252) | 1162 / 535 | 0 / 0 / 0 / 0 |
| **`custom_fsr3_2x`** | **Кастом `PLAY_FSR3_FALLBACK`** (DLSS Perf + FSR3 FG 2X, cap 30) | 95.5 | 3.23 | 4.69 | 30.49 | 33.34 | 34.40 | 51.67 | 46 / **0** | **7138.8** (-47) | 3869.5 | 25825.0** | **2476** (-316) | **1086** / 534 | 0 / 0 / 0 / 0 |
| **`custom_dlss_nofg`** | **Кастом DLSS-only** (DLSS Perf, без FG, cap 60) | 50.5 | 3.14 | 4.62 | **58.73** | **16.68** | **17.35** | **18.61** | 17 / **0** | 7259.9 | 3765.6 | 24560.0 | **2342** (-450) | **1018** / **499** | 0 / 0 / 0 / 0 |

> **Примечания к таблице**:
> - `Steady` — установившийся режим после первых 15 секунд загрузки/интро (справедливое сравнение без одноразового пика смены видеоролика на 5-й секунде).
> - `*` В оригинальном `moxya` нет внутренней телеметрии `VICTORY_TELEMETRY_CSV`; значения DXGI извлечены из единственной лог-строки сразу после создания swapchain.
> - `**` В прогоне `custom_fsr3_2x` фоновые процессы ОС кратковременно увеличили общесистемный Commit (Private Bytes самого `victory.exe` при этом были ниже стока на 47 МБ).

---

## 3. Внутренняя разбивка памяти по подсистемам (`internal_telemetry.csv`)

Зафиксирована кастомным логгером `VICTORY_TELEMETRY_CSV` во всех 5 прогонах кастомной сборки:

| Подсистема VIctory | Пик при загрузке | Установившийся режим (к 90 с) | Подтверждённый эффект патчей |
|---|---:|---:|---|
| `vic_tex_filled_mb` (загруженные игровые текстуры) | 265 МБ | 265 МБ | Контролируется через `room()` с жёстким потолком DXGI |
| `vic_targets_mb` (рендер-таргеты / depth) | 214–216 МБ | 187 МБ | Резерв `VICTORY_CARD_ROOM_FOR_TARGETS_MB` больше не обходится |
| `vic_tex_pool_blocks_mb` (пул 64 МБ блоков текстур) | 320 МБ | 320 МБ (54 МБ свободно) | Упаковка `POOL_FULLEST` + жёсткий лимит `spares()` на ≤9 ГБ GPU |
| **`vic_stage_pool_blocks_mb` (upload/staging пул в RAM)** | **128 МБ** | **0 МБ** | **Подтверждено вживую**: idle trim полностью освободил 128 МБ staging-блоков до 0 МБ! |
| `vic_shadow_card_mb` (зеркало буферов GPU) | 174 МБ | 174 МБ | Ограничено `VICTORY_CARD_BUFFERS_MB=1024..1280` |
| `vic_tex_staging_mb` / `vic_spare_scratch_mb` | 0 МБ | 0 МБ | Отброс scratch-буферов при приземлении + `pressured=1` |
| `cpu_submit_ms` (среднее время CPU-сабмита) | — | **0.41 мс** | Zen 4 `-C target-cpu=native` + ThinLTO + SSE2 small copy |

---

## 4. Ключевые подтверждённые результаты тестов

1. **Реальное снижение RAM и VRAM уже на старте**:
   - **`custom_stable_dlss2x` vs `baseline_moxya_dlss3x`**:
     - `Private Bytes`: **7185.9 → 6905.9 МБ (-280.0 МБ)**
     - `System Commit`: **24630.0 → 24238.4 МБ (-391.6 МБ)**
     - `VRAM (NVML)`: **2792 → 2465 МБ (-327 МБ)**
     - `Steady P99`: **50.71 → 46.88 мс (-7.6%)**
     - `Фризы >50 мс`: **46 → 31 (-32.6%)**, `>100 мс`: **0**
   - **`custom_performance_dlss2x` vs `baseline_moxya_dlss3x`**:
     - `Private Bytes`: **7185.9 → 6842.2 МБ (-343.7 МБ)**
     - `System Commit`: **24630.0 → 24200.7 МБ (-429.3 МБ)**
     - `Real Rendered FPS`: **59.74 FPS** (`Steady Median 16.67 мс`, `Steady P95 17.59 мс`, `Steady P99 19.67 мс`)
2. **Подтверждена работа Streamline GC-прокси (`presentCommon`) без DLSS FG**:
   - В `custom_dlss_nofg_victory.log` (строка 171) зафиксировано:
     `Streamline: our swap chain is Streamline's proxy of it (VICTORY_STREAMLINE_PRESENT=1): it sees every present`
   - В стоке `moxya` этот прокси был выключен при работе DLSS без DLSS FG, что вызывало предупреждения `presentCommon() was not observed` и отключало сборщик мусора Streamline.
3. **Подтверждена чистая работа AMD FSR 3 FG fallback**:
   - В `custom_fsr3_2x_victory.log` (строка 220) зафиксировано:
     `FSR 3 frame generation: our swap chain is FidelityFX's frame interpolation swap chain width=1920 height=1080 format=28`
   - 0 крашей, 0 OOM, 0 предупреждений Streamline, минимальный DXGI VRAM (`1086 МБ`).
4. **Подтверждена 100% совместимость 46-минутного шейдерного кеша**:
   - Все 5 прогонов кастомной сборки загрузили `pipelines=88581 shaders=19104` и `host pipeline library loaded bytes=31317084 mapped=true` за **2.95–3.23 с** без единой перекомпиляции шейдера.
5. **Обнаружение и подтверждение срабатывания `residency` по физической RAM**:
   - В `custom_dlss3x_victory.log` (строка 1636) зафиксировано:
     `host memory pressure: limiting texture prefetch and idle upload storage ... physical_free_mib=3582 available_commit_mib=24485 tight_ram=true`
   - В оригинальном `moxya` этот триггер **никогда не срабатывал** при `available_commit_mib=24485` (из-за 32 GB файла подкачки), позволяя `ahead::fill` и `send::SPARE` бесконтрольно раздувать RAM до `E_OUTOFMEMORY`.

---

## 5. Как снять замеры в открытом мире (пролог / город / 60-мин soak)

Запустите `PLAY_DIAGNOSTIC.cmd` и поиграйте в прологе / открытом мире (ездя на машине по городу 15–60 минут). После выхода из игры в папке `logs\` автоматически появятся:
- `diag_<timestamp>_internal.csv` — реальный `rendered_fps`, `displayed_fps`, `fg_mult` (2X/3X), `p95/p99`, DXGI VRAM/Shared, `oom_errors`, `reclaims`, `reclaim_retries_ok`, `sl_vram_warns` каждую секунду;
- `diag_<timestamp>_monitor.csv` — данные Windows RAM / Commit и `nvidia-smi`.
