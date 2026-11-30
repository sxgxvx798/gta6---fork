# MEMORY_ANALYSIS.md — Глубокий анализ памяти (16 ГБ RAM / 8 ГБ VRAM) и исследование форков

## 1. Почему счётчики показывают ~18–24 ГБ памяти при физически установленных 16 ГБ ОЗУ

Измерение на вашей системе (`16 005 404 КБ ≈ 15.26 GiB` физической RAM + `32 768 МБ` `G:\pagefile.sys`, `Commit Limit = 48 398 МБ`) показало, что путаница вызвана тем, **какой именно счётчик Windows отображают оверлеи и диспетчер задач**:

| Счётчик Windows / DXGI | Что реально измеряет | Замерено на стоковом moxya (титульный экран) |
|---|---|---|
| **System Commit Used** (`TotalPageFile - AvailPageFile`) | Суммарный коммит ОС + всех процессов + файла подкачки + `XMemAllocatePhysicalPages` + D3D12 upload/shared heaps | **24 630 МБ (24.6 ГБ)** (даже ДО входа в открытый мир!) |
| **Process Private Bytes** (`PROCESS_MEMORY_COUNTERS_EX.PrivateUsage`) | Приватный коммит процесса `victory.exe` (включая выгруженные в pagefile страницы и L0-буферы) | **7 185.9 МБ (7.2 ГБ)** |
| **Process Working Set** (`WorkingSetSize`) | Реальные страницы процесса в физической ОЗУ (включая shared DLL/file-mapped views) | **4 060.6 МБ (4.0 ГБ)** |
| **Process Private Working Set** (`WorkingSetPrivate`) | Уникальные физические страницы процесса в ОЗУ | **3 497.1 МБ (3.5 ГБ)** |
| **Available Physical RAM** (`GlobalMemoryStatusEx.ullAvailPhys`) | Реально свободная физическая ОЗУ до начала активного свопинга | **3 584.8 МБ** минимум на меню |

**Главный вывод**: значение ~18–24 ГБ, видимое в счётчиках, — это **System Commit / Process Commit + Shared GPU Memory**, а не мгновенное физическое потребление ОЗУ. Однако в стоковом moxya этот высокий коммит действительно перерастал в **физическое исчерпание ОЗУ, свопинг и `E_OUTOFMEMORY (0x8007000E)`** по **семи конкретным причинам в исходном коде**.

---

## 2. Семь доказанных первопричин проблем с RAM, VRAM и вылетами в исходном коде (`49069dfc`)

### Причина 1 — `VICTORY_TEXTURE_BUDGET_MB=4096` полностью отключал динамический DXGI VRAM-бюджет
- **Файл**: `crates/victory-gpu/src/resource.rs:L1876-1878`
- **Механизм**: в оригинальном коде:
  ```rust
  if let Some(limit) = limit {
      return filled < limit;
  }
  ```
  Как только `Play-LowEnd.cmd` передавал `--set VICTORY_TEXTURE_BUDGET_MB=4096`, функция `resource::room()` **немедленно возвращала `filled < 4096 MiB`** и полностью игнорировала:
  - DXGI `QueryVideoMemoryInfo` (`budget ≈ 6.8–7.1 ГБ` на 8 ГБ RTX 5060);
  - `VICTORY_CARD_ROOM_FOR_TARGETS_MB=2048` (параметр фактически не работал!);
  - `VICTORY_CARD_BUFFERS_MB=1536`;
  - `VICTORY_TEXTURE_ROOM_PERCENT=80` (запас под DLSS FG).
- **Последствие**: сумма `4096 МБ текстур + 1536 МБ card buffers + ~1800 МБ render targets + ~1000 МБ DLSS/MFG 3X` превышала 8 ГБ VRAM → WDDM вытеснял видеопамять в **Shared GPU Memory (системную ОЗУ)** → Streamline возвращал `eWarnOutOfVRAM (39)` → ОЗУ 16 ГБ переполнялась → `no upload buffer (0x8007000E)` → `DXGI_ERROR_DEVICE_REMOVED (0x887A0005)`.
- **Исправление**: коммит `4817e3b9` — `VICTORY_TEXTURE_BUDGET_MB` теперь работает как **верхний предел ПОВЕРХ динамического DXGI-бюджета** (`VICTORY_TEXTURE_BUDGET_HARD=1`).

### Причина 2 — Отсутствие VRAM Pool Gate: пул выделял новые 64 МБ D3D12-хипы поверх бюджета
- **Файл**: `crates/victory-gpu/src/pool.rs`, `resource.rs`, `draw.rs`
- **Механизм**: текстуры размещаются в 64 МБ блоках `ID3D12Heap`, которые возвращаются D3D12 только целиком пустыми. Без `VICTORY_POOL_GATE` и `VICTORY_POOL_FULLEST` фрагментированные блоки держали до 1.2–2.5 ГБ свободных «дырок» и продолжали создавать новые 64 МБ хипы, загоняя карту за предел DXGI бюджета. Кроме того, `pool::spares()` держал до **64 пустых блоков (4 ГБ VRAM!)** при загрузке < 85%.
- **Исправление**: коммиты `009f4ef3` + `4817e3b9` — портированы `VICTORY_POOL_GATE=1` и `VICTORY_POOL_FULLEST=1` (`fxceless 2eade68c`), пустые VRAM-блоки на <= 9 ГБ картах ограничены `SPARE=2` (128 МБ), эвикция слотов на <= 9 ГБ картах стартует с 82% до 72%.

### Причина 3 — `residency.rs` слеп к исчерпанию физической ОЗУ при большом файле подкачки (32 ГБ)
- **Файл**: `crates/victory-gpu/src/residency.rs`
- **Механизм**: `admit_texture_pass()` и `allow_staging_growth()` проверяли **только `ullAvailPageFile` (commit >= 512 / 1024 МБ)**. При файле подкачки 32 ГБ на `G:` доступный commit оставался > 20 ГБ даже когда физическая ОЗУ падала ниже 500 МБ и начинался жёсткий свопинг. Кроме того, `limited_host_ram()` приравнивал 16 ГБ ПК к 32 ГБ ПК (`<= 32 GiB`).
- **Исправление**: коммит `009f4ef3` — введён режим 16 ГБ (`tight_host_ram()` / `VICTORY_LOW_RAM_MODE=1`), раздельная проверка `ullAvailPhys` и `ullAvailPageFile`, запрет роста новых 64 МБ staging-блоков при `avail_phys < 1536 МБ` (bake: 768 МБ), ограничение пустых `STAGING`-блоков до 2 (128 МБ) в норме и 0 при давлении (вместо 8 = 512 МБ).

### Причина 4 — Скрытые «залежи» невысвобождаемой памяти в `host/send.rs` (768 МБ) и `ahead.rs` (512 МБ)
- **Файлы**: `crates/victory-gpu/src/host/send.rs:L122-124`, `crates/victory-gpu/src/ahead.rs:L26,50`
- **Механизм**:
  - `host/send.rs::SPARE` копил до **768 МБ** upload-буферов и **никогда не очищался** при `sweep()` или `emergency_reclaim()`.
  - `ahead.rs` в фоне на старте выделял **4096 × 64 КБ Shared + 4096 × 64 КБ VRAM = 512 МБ** и не останавливался при давлении памяти.
  - Списки команд держали свои scratch-буферы на протяжении всего `bury_lag` (16–64 сабмита) после завершения GPU fence.
- **Исправление**: коммиты `009f4ef3` + `85abe427` — лимит `send::SPARE` снижен до 192 МБ на 16 ГБ RAM + добавлен `send::trim_spare()`; `ahead.rs` снижен до 1024 (64+64 МБ) / удержание 256 (16+16 МБ) + пауза при давлении + `ahead::trim()`; включены `list::trim_idle()`, `HostList::release_scratch()` при приземлении сабмита и `Host::resize_fetch()`.

### Причина 5 — Поздний `emergency_reclaim()` (95% Shared GPU) и отсутствие retry при `E_OUTOFMEMORY`
- **Файл**: `crates/victory-gpu/src/host.rs:L504,10098,11530,11662`
- **Механизм**: `shared_nearly_full()` срабатывал только при **95%** Shared GPU Memory (~7.4 ГБ поверх процесса!), а `upload_buffer()`, `shared_buffer_now()`, `uav_buffer()`, `read_back_buffer()` при `0x8007000E` не запускали `emergency_reclaim` и не повторяли аллокацию, что вело к каскадному падению (`a host state prelude did not record (0x8007000E)` / `DXGI_ERROR_DEVICE_REMOVED`).
- **Исправление**: коммит `009f4ef3` — порог снижен до **80%** на 16 ГБ RAM (`VICTORY_SHARED_RECLAIM_PERCENT`), все 4 аллокатора логируют полный снимок VRAM/Shared/RAM/HRESULT, вызывают `emergency_reclaim(true, ...)` и выполняют 1 повторную попытку.

### Причина 6 — Баги интеграции NVIDIA Streamline (`presentCommon` и `eWarnOutOfVRAM` код 39)
- **Файлы**: `crates/victory-gpu/src/streamline.rs:L155,2064,2566` + проверено по `NVIDIA-RTX/Streamline/source/plugins/sl.common/commonInterface.cpp:L533-566`
- **Механизм**:
  1. При DLSS без DLSS FG (`VICTORY_STREAMLINE_PRESENT` по умолчанию выключен) swapchain не оборачивался в прокси Streamline → `presentCommon()` не вызывался → ошибка `Streamline presentCommon() was not observed` → внутренний GC Streamline не освобождал ресурсы.
  2. В `commonInterface.cpp:L552-565` Streamline возвращает `Result::eWarnOutOfVRAM (39)` **после** успешного выполнения `evaluateFeature` (`res == Result::eOk`). Однако `streamline.rs:L2064` проверял `if code != 0 { return Err(...) }`, отбрасывая успешный DLSS-кадр и спамя предупреждение каждый кадр!
  3. `options.flags = DLSSG_RETAIN_RESOURCES_WHEN_OFF` удерживал ~1 ГБ VRAM DLSS-G даже после отключения FG в меню F1.
- **Исправление**: коммит `6f7f613b` — `VICTORY_STREAMLINE_PRESENT` включён по умолчанию для DLSS, код `39` обрабатывается как предупреждение с сохранением `output_written` и запуском `emergency_reclaim`, а на <= 9 ГБ картах `DLSSG_RETAIN_RESOURCES_WHEN_OFF` снят по умолчанию.

### Причина 7 — Ошибки конфигурации лаунчера (`play-azc.cmd` и `victory-settings.txt`)
- **Файл**: `apps/victory/src/play.rs:L118-138,294-342`
- **Факты, проверенные по коду**:
  1. `victory.exe play` очищает ВСЕ переменные `VICTORY_*` окружения, кроме белого списка `KEPT` (`L128-138`). Поэтому `call play-azc.cmd` в `Play-LowEnd.cmd` **полностью сбрасывался** и не имел эффекта — применялись только встроенные `SETTINGS` + `victory-settings.txt` + `--set`.
  2. При `--series-s` параметр `--res 1080to1440` **полностью игнорируется** (`if !series_s { match res ... }`).
  3. Файл `%LOCALAPPDATA%\victory\victory-settings.txt` (сохранённый меню F1) **перезаписывал** CLI-флаги `--dlss`, `--fg-type`, `--framegen`. Добавлен флаг `--no-menu-override` для детерминированных профилей и тестов.

---

## 3. Таблица исследования существующих форков (Раздел 11)

Все 10 указанных репозиториев проверены напрямую через Git/GitHub API (все активны, лицензия GPL-3.0, кроме `vilocity` без явного поля SPDX).

| Репозиторий | Коммит / PR | Назначение | Изменённые файлы | Совместимость с базой `49069dfc` | Ожидаемое влияние | Риски | Статус в нашей сборке |
|---|---|---|---|---|---|---|---|
| `Leandroazc/Azc-Low-End` | `49069dfc` (база) | Базовый релиз moxya (`lowend-8gb-2026.11.29`): слияние `trustno1` + memory stack + `emergency_reclaim` | Базовое дерево | 100% (точка ветвления) | Исходная база | — | **База ветки** |
| `mmmoxya-tech/moxya_gta6` | `ab75ac3e` | Backoff при отказе роста GPU pool и defer uploads при низком commit | `pool.rs`, `residency.rs`, `draw.rs`, `host.rs`, `resource.rs` | Уже частично в `49069dfc` (`retry_growth_at` уже есть) | Убирает спам отказов `CreateHeap` | Низкий | **Подтверждено в базе + усилено в `009f4ef3`** |
| `mmmoxya-tech/moxya_gta6` | `73cbf3c6` | Трансляция wave64 шейдеров дальних сцен и катсцен | `victory-shader/**` | Ломает хэш `VICTORY_TRANSLATOR`! | Меньше пропущенных шейдеров | **Инвалидирует 46-мин кэш шейдеров!** | **Отложено** (защита кэша) |
| `trustno1-coder/VIctory-NVIDIA` | `1b4b6cd4` | Idle list trimming (`trim_idle`), `release_scratch` при приземлении, сжатие fetch-буферов | `host.rs`, `list.rs`, `pool.rs`, `residency.rs` | Высокая (без `shader_cache.rs`!) | -100..300 МБ RAM/Shared, устраняет мерцание деревьев | Низкий | **Портировано (`009f4ef3`), тесты OK** |
| `trustno1-coder/VIctory-NVIDIA` | `f72cec77` | Резерв 8 ГБ VA top-down в `[4 GiB, 2^40)` для 6.5 ГБ кучи XMem | `xmem.rs`, `main.rs` | Полная | Устраняет краш `+0x1e6c284` при фрагментации VA | Нулевой (0 байт RAM) | **Портировано (`009f4ef3`), тесты OK** |
| `trustno1-coder/VIctory-NVIDIA` | `d7c2d8a7` | Увеличение динамических дескрипторов NVIDIA с 262 144 до 393 216 | `descriptor/host.rs` | Полная | Убирает сброс draw calls и прозрачные патчи в открытом мире | Низкий (остаётся 606k слотов игры) | **Портировано (`4817e3b9`)** |
| `trustno1-coder/VIctory-NVIDIA` | `36c23d49`, `06ff01a6`, `897b0f92`, `9780f5c4` | SSE2 small copies (<1 КБ для Zen), пропуск write journal для текстур, кэш отклонённых write-watch, коалесцирование copy runs | `safecopy.rs`, `watch.rs`, `texture.rs`, `shadow.rs` | Чистый cherry-pick | Снижение CPU-стоимости сабмита на Ryzen 7 260 | Низкий | **Портировано (`0a40f7d6`..`103f021b`), 47/47 тестов OK** |
| `trustno1-coder/VIctory-NVIDIA` | `5c604fec`, `f37bf099`, `2fe2d4cc`, `abf4fe07`, `789d1ed0` | Однопроходный `ask_once`, оптимизация `shadow::refresh`, компакция `RemapQueue`, параллелизация малых копий | `watch.rs`, `shadow.rs`, `descriptor/host.rs`, `host/send.rs` | Конфликт контекста (требуют промежуточных рефакторов `trustno1`) | Дополнительный прирост CPU | Средний риск регрессий при ручном бэкпорте | **Кандидаты на Итерацию 3** |
| `fxceless/victory-fork` | `2eade68c` | VRAM Pool Gate + Fullest-Fit packing + `by_address_room` | `pool.rs`, `resource.rs`, `draw.rs`, `shadow.rs` | Высокая | Удерживает карту СТРОГО ниже DXGI VRAM-бюджета | Низкий (отключаемо `VICTORY_POOL_GATE=0`) | **Портировано (`4817e3b9`), 30/30 тестов OK** |
| `fxceless/victory-fork` | `9e907466` | Детерминированный порядок static samplers в PSO | `pipeline/samplers.rs` | Уже присутствует в базе `49069dfc` | Исключает перекомпиляцию PSO при рестарте | — | **Уже в базе** |
| `LooperSalty/AnyXboxX` | `0d63fa5c` | Масштабирование `targets_room_most` под DXGI бюджет 8 ГБ карт | `resource.rs` | Полная | Не душит текстуры на 8 ГБ GPU фиксированным резервом 3 ГБ | Низкий | **Портировано (`4817e3b9`)** |
| `LooperSalty/AnyXboxX` | `d13ab9a9` | Исправление утечки счётчика `BY_ADDRESS_CARD_BYTES` в `shadow::by_address` | `shadow.rs` | Полная | Устраняет ложный сброс BVH/arenas в системную ОЗУ | Нулевой | **Портировано (`4817e3b9`)** |
| `LooperSalty/AnyXboxX` | `66b92fbe` / `06744005` / `7c925c18` | Отложенный GPU readback на guarded pages (`lazy-back`) | `host/lazy_readback.rs`, `watch/lazy_back.rs`, `files/lazy_io.rs` | Крупный инвазивный патч (+1400 строк) | Снижение readback CPU/GPU | Высокий риск гонок памяти и вылетов | **Отклонено для стабильной ветки** |
| `voidopcode/vilocity` | `1c646f11` | Backpressure при нехватке descriptor slots (1 сабмит вперёд + короткое ожидание) | `descriptor/host.rs`, `draw.rs`, `queue/behind.rs` | Средняя (переименованный крейт `vilocity-gpu`) | Защита от потери таблиц на 4K | Избыточно при 393k слотах в Series S | **Не требуется (покрыто `d7c2d8a7`)** |
| `Itsbatt/victory-unified` | `34061929` / `92dc8785` | Renderer port 7 (`VICTORY_PORT_JOURNAL` 64 шарда), RTX 3070 wave64 | `victory-gpu`, `victory-shader` | Частичная (touching shader ломает кэш) | ~1–2 ms CPU lane | Риск инвалидации кэша шейдеров | **Отклонено (защита кэша)** |
| `voop1x/VIctory-NVIDIA-megafork` | `fe191bde`, `b29f527c` | Lookup cache, ru-RU locale; сам автор откатил `HEAP_WORKER`, `SETTLE_ROOM`, `PARALLEL_REFRESH` как ухудшившие FPS | `scripts/`, `hle`, `gpu` | Средняя | Незначительный прирост | Повышенная нестабильность | **Отклонено** |
| `shadany7824/LowVI` | `9aef3d9c` | Диагностика Windows commit limit (ветка устарела с 2026-11-24) | `xmem.rs` | Устарело относительно `49069dfc` | Покрыто нашей телеметрией | — | **Покрыто `telemetry.rs`** |
| `Marvisak/VIctory` | `main` (2026-11-25) | Оригинальный апстрим (предок `49069dfc`) | Все крейты | Предок базы | Все ключевые фиксы уже в `49069dfc` | — | **Уже в базе** |
