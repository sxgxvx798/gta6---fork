# CHANGELOG — PROJECT VICTORY RTX 5060 LOW MEMORY

Базовая ветка создана от точного коммита, из которого собран оригинальный `G:\gta\moxya\victory.exe`:
- **Base repo**: `Leandroazc/Azc-Low-End`
- **Base commit**: `49069dfc024f8cb0eabc68928d2fdd7664fe140c`
- **Original `victory.exe` SHA-256**: `41b1639f8ad61504e1abac7e87ab3d5820546545667a4173d46194d94929265a`
- **Shader Translator Fingerprint (`VICTORY_TRANSLATOR`)**: `b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89` (**100% сохранён — перекомпиляция шейдеров не требуется!**)

---

## Коммиты ветки `victory-5060-lowmem`

### 1. `05078ecd` — `telemetry: per-second RAM/VRAM/DXGI/subsystem CSV logger (VICTORY_TELEMETRY_CSV)`
- **Файлы**: `crates/victory-gpu/src/telemetry.rs`, `lib.rs`, `pool.rs`, `host.rs`, `apps/victory/src/play.rs`
- **Суть**:
  - Встроена посекундная телеметрия без нагрузки на горячий путь кадра (вызов раз в секунду из `Meter::frame`, полная нулевая стоимость без `VICTORY_TELEMETRY_CSV`).
  - Раздельно фиксирует: настоящий rendered FPS, множитель FG, отображаемый FPS, median/P95/P99/max frametime, CPU submit ms, GPU wait ms, Process Private Bytes / Working Set / Peak WS, System Physical Avail / Commit Used / Commit Limit, DXGI Local (VRAM) Usage & Budget, DXGI Non-Local (Shared GPU) Usage & Budget, а также разбивку по подсистемам VIctory (текстуры, тайлы, render targets, блоки пула, staging, shadow buffers, spare scratch, OOM-ошибки, emergency reclaims, предупреждения Streamline `eWarnOutOfVRAM`).
  - Добавлена `VICTORY_TELEMETRY_CSV` в белый список `KEPT` лаунчера `play.rs`.

### 2. `009f4ef3` — `memory(16gb): physical-RAM-aware residency, OOM reclaim+retry, idle trim, scratch-at-landing, fetch shrink, XMem spare`
- **Файлы**: `crates/victory-gpu/src/residency.rs`, `host.rs`, `list.rs`, `pool.rs`, `crates/victory-hle/src/modules/xmem.rs`, `crates/victory-hle/src/lib.rs`, `apps/victory/src/main.rs`
- **Суть**:
  - **16 ГБ RAM режим (`tight_host_ram()` / `VICTORY_LOW_RAM_MODE`)**:
    - Устранена критическая ошибка `residency.rs`, при которой с файлом подкачки 32 ГБ `ullAvailPageFile` оставался > 20 ГБ, и загрузчик текстур продолжал бесконтрольно выделять 64 МБ upload-блоки даже при полном исчерпании физической ОЗУ.
    - Теперь `admit_texture_pass()` и `allow_staging_growth()` проверяют **и commit, и доступную физическую ОЗУ (`ullAvailPhys`)**.
    - Снижен порог срабатывания `shared_nearly_full()` на 16 ГБ системах с 95% до **80%** (`VICTORY_SHARED_RECLAIM_PERCENT`), чтобы `emergency_reclaim()` запускался ДО начала тяжёлого свопинга.
    - Пустые блоки `STAGING`-пула ограничены 2 блоками (128 МБ) в норме и 0 при давлении (вместо 8 = 512 МБ).
    - Пустые VRAM-блоки текстурного пула на картах <= 9 ГБ VRAM ограничены 2 блоками (128 МБ) вместо 64 блоков (4 ГБ).
  - **Восстановление после `E_OUTOFMEMORY (0x8007000E)`**:
    - В `Host::upload_buffer`, `shared_buffer_now`, `uav_buffer`, `read_back_buffer` добавлено подробное логирование операции/heap/размера/бюджетов VRAM+Shared+RAM, вызов `emergency_reclaim(true, ...)` и однократный повтор аллокации (вместо мгновенного каскада `no upload buffer` → `DXGI_ERROR_DEVICE_REMOVED`).
  - **Портировано из `trustno1-coder/VIctory-NVIDIA` (`1b4b6cd4`, `f72cec77`)**:
    - `list::trim_idle()` — освобождение простаивающих командных листов и их аллокаторов под давлением памяти (8 warm-листов на 16 ГБ RAM).
    - `HostList::release_scratch()` (`VICTORY_SCRATCH_AT_LANDING=1`) — возврат scratch-буферов сразу после завершения GPU fence сабмита, не дожидаясь 16–64 кадров `bury_lag`.
    - `Host::resize_fetch()` — сжатие разросшихся fetch-буферов `CardWork` и `RelayFetch` через 2 секунды под давлением памяти.
    - `xmem::reserve_title_spare()` (`VICTORY_TITLE_SPARE_MB=8192`) — резервирование адресного пространства (0 байт физической RAM) в `[4 GiB, 2^40)` на старте для предотвращения отказа 6.5 ГБ кучи игры.

### 3. `4817e3b9` — `vram(8gb): hard DXGI budget cap, pool gate + fullest-fit packing, 8GB target reserve, by_address leak fix, 393k dynamic slots`
- **Файлы**: `crates/victory-gpu/src/pool.rs`, `resource.rs`, `draw.rs`, `shadow.rs`, `descriptor/host.rs`
- **Суть**:
  - **Устранён критический баг `VICTORY_TEXTURE_BUDGET_MB`**: ранее установка `VICTORY_TEXTURE_BUDGET_MB=4096` полностью отключала проверку DXGI `QueryVideoMemoryInfo`, `VICTORY_CARD_ROOM_FOR_TARGETS_MB` и `VICTORY_TEXTURE_ROOM_PERCENT`. Теперь `VICTORY_TEXTURE_BUDGET_MB` работает как **верхний потолок ПОВЕРХ динамического DXGI VRAM-бюджета** (`VICTORY_TEXTURE_BUDGET_HARD=1` по умолчанию).
  - **Портирован VRAM Pool Gate + Fullest-Fit Packing (`fxceless/victory-fork` `2eade68c`)**:
    - `VICTORY_POOL_GATE=1` запрещает создание новых 64 МБ D3D12-хипов текстур, если реальное потребление VRAM + 64 МБ + буферы карты + render targets превышает линию бюджета (`room_line`).
    - `VICTORY_POOL_FULLEST=1` размещает новые текстуры сначала в наиболее заполненных блоках, позволяя полупустым 64 МБ хипам полностью освобождаться и возвращаться в D3D12.
  - **Адаптивный резерв Render Targets для 8 ГБ карт (`LooperSalty/AnyXboxX` `0d63fa5c`)**: автоматическое масштабирование дефолтного резерва под DXGI бюджет 8 ГБ GPU (~1.5–1.7 ГБ вместо жёстких 3072 МБ для 12–16 ГБ карт).
  - **Исправлена утечка счётчика VRAM `by_address` (`LooperSalty/AnyXboxX` `d13ab9a9`)**: `BY_ADDRESS_CARD_BYTES` корректно уменьшается при отказе аллокации и в `Drop for Shadow`, а также проверяет `by_address_room()` с учётом render targets.
  - **Снижен порог эвикции слотов на <= 9 ГБ VRAM**: старт эвикции при 82% бюджета (до 72%) вместо 85%→75%, удерживая RTX 5060 ниже порога `eWarnOutOfVRAM`.
  - **393 216 динамических дескрипторов на NVIDIA (`trustno1-coder/VIctory-NVIDIA` `d7c2d8a7`)**: устраняет сброс draw calls (прозрачные участки персонажей и артефакты) при подгрузке открытого мира.

### 4. `6f7f613b` — `streamline: enable presentCommon GC proxy by default for DLSS, handle eWarnOutOfVRAM (39) with reclaim, release DLSS-G VRAM on 8GB, adaptive 3X room & --no-menu-override`
- **Файлы**: `crates/victory-gpu/src/streamline.rs`, `apps/victory/src/play.rs`
- **Суть**:
  - **Исправлена причина предупреждения `Streamline presentCommon() was not observed`**: `VICTORY_STREAMLINE_PRESENT` теперь включён по умолчанию при активном DLSS без DLSS FG (отключение через `=0`), обеспечивая запуск внутреннего GC Streamline на каждом кадре.
  - **Исправлена обработка `slEvaluateFeature` код 39 (`eWarnOutOfVRAM`)**: по исходникам `NVIDIA-RTX/Streamline/source/plugins/sl.common/commonInterface.cpp` (`slEvaluateFeatureInternal`), код 39 возвращается *после* успешного выполнения DLSS (`res == Result::eOk`). Ранее VIctory ошибочно трактовал его как провал и спамил ошибку на каждом кадре. Теперь код 39 фиксируется с троттлингом, сохраняет `output_written` и немедленно запускает `emergency_reclaim`.
  - **Освобождение VRAM DLSS-G при выключении на 8 ГБ GPU**: снятие флага `DLSSG_RETAIN_RESOURCES_WHEN_OFF` на картах с бюджетом <= 9 ГБ VRAM (`VICTORY_DLSSG_RETAIN=0/1`).
  - **Адаптивный запас VRAM для MFG 3X+**: `VICTORY_TEXTURE_ROOM_PERCENT=76` при `framegen >= 3` (против 80 для 2X).
  - Добавлены `--no-menu-override` (чтобы `victory-settings.txt` не перезаписывал профиль CMD-лаунчера) и поддержка `--dlss ultraperformance`.

### 5. `0a40f7d6`..`103f021b` — CPU Hot-Path Optimizations (порт из `trustno1-coder/VIctory-NVIDIA`)
- `0a40f7d6` (порт `36c23d49`): SSE2 копирование для блоков < 1 КБ в `safecopy.rs` (ускорение мелких копий на AMD Ryzen в 2–4× по сравнению с `rep movsb`).
- `13136fd3` (порт `06ff01a6`): пропуск сбора страниц write journal при обновлении текстур (`texture.rs`, `watch.rs`).
- `5ea9ea9b` (порт `897b0f92`): кэширование отклонённых ядром write-watch диапазонов на 64 кадра (`VICTORY_REFUSED_KEEP=1`).
- `103f021b` (порт `9780f5c4`): объединение соседних записанных страниц в непрерывные copy runs (`watch.rs`, `shadow.rs`).

### 6. `8989ab40` — `build: enable ThinLTO in release profile`
- Включён `lto = "thin"` в `[profile.release]` + сборка с `RUSTFLAGS="-C target-cpu=native"` под AMD Ryzen 7 260 (Zen 4: AVX2, FMA, BMI2).

### 7. `85abe427` — `memory(16gb): cap and trim 768MB send::SPARE upload hoard and 512MB ahead::fill pre-allocations`
- **Файлы**: `crates/victory-gpu/src/host/send.rs`, `crates/victory-gpu/src/ahead.rs`, `crates/victory-gpu/src/host.rs`
- **Суть**:
  - Устранено неконтролируемое удержание до **768 МБ** upload-буферов в `host/send.rs::SPARE`: на 16 ГБ ОЗУ потолок снижен до **192 МБ**, добавлен `send::trim_spare()` при `sweep()` и `emergency_reclaim()`.
  - Устранена фоновая преаллокация **512 МБ** (256 МБ RAM + 256 МБ VRAM) в `ahead.rs` при запуске: на 16 ГБ ОЗУ лимит снижен до 1024 буферов (64+64 МБ) и удержание до 256 (16+16 МБ), добавлена пауза при давлении памяти и `ahead::trim()`.
