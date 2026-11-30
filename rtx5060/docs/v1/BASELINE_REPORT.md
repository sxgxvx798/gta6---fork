# BASELINE_REPORT.md — Базовые измерения оригинальной сборки moxya

## 1. Подтверждённая конфигурация тестовой системы

| Параметр | Замеренное значение на системе |
|---|---|
| **Ноутбук** | GIGABYTE GAMING A16 3VH |
| **Процессор** | AMD Ryzen 7 260 (8 ядер / 16 потоков, Zen 4) |
| **Видеокарта** | NVIDIA GeForce RTX 5060 Laptop GPU, **8151 MiB GDDR7** |
| **Драйвер NVIDIA** | **`621.40`** (в ТЗ было указано 621.14 — перепроверено через `nvidia-smi` и лог Streamline: `621.40.0`) |
| **Оперативная память** | 16 ГБ DDR5-5600 (`TotalVisibleMemorySize = 16 005 404 КБ ≈ 15.26 GiB`) |
| **Файл подкачки** | `G:\pagefile.sys` — `32 768 МБ` (32 ГБ), `Commit Limit = 48 398 МБ` |
| **ОС** | Windows 11 Pro x64 (`10.0.26200`), HAGS включён, D3D12 SM 6.6 + Mesh Shaders |
| **Свободно на дисках** | `C:` — 22.73 ГБ, `G:` — 261.55 ГБ (сборка и кэш артефактов вынесены на `G:`) |
| **Игровой дамп** | `G:\gta\GTA6.Xbox.v1.0.2.1-CYBERLEEK\game_scarlett_master.exe` |
| **Кэш шейдеров** | `%LOCALAPPDATA%\VIctory\cache-lowend` (сохранён нетронутым) |

---

## 2. Идентификация базового бинарника и исходников

- **Оригинальный файл**: `G:\gta\moxya\victory.exe` (`12 099 584` байт)
- **SHA-256 (проверен локально)**: `41B1639F8AD61504E1ABAC7E87AB3D5820546545667A4173D46194D94929265A` (**точное совпадение**)
- **Базовый исходный коммит**: `Leandroazc/Azc-Low-End` @ `49069dfc024f8cb0eabc68928d2fdd7664fe140c`
- **Отпечаток транслятора шейдеров (`VICTORY_TRANSLATOR`)**: `b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89`
- **Резервная копия оригинальных конфигов и exe**: `G:\gta\VICTORY_5060_DEV\backup_moxya\`

---

## 3. Анализ 7 существующих краш-логов пользователя в `G:\gta\moxya\` и `%LOCALAPPDATA%\victory\logs\`

До начала модификации проанализированы все накопленные логи предыдущих запусков оригинального `moxya`:

1. **`victory-nvidia-crash-20261129-211032-9440.log` (17.1 МБ)**:
   - Массовый каскад ошибок `WARN victory_gpu::host: no upload buffer error=0x8007000E (E_OUTOFMEMORY) size=262144` и `no unordered-access buffer error=0x8007000E size=65536`.
   - Фатальный вылет: `VIctory: host GPU failure: a host state prelude did not record (0x8007000E)`.
2. **`victory-nvidia-crash-20261129-221925-20472.log` (1.2 МБ, режим FSR 3 FG)**:
   - `ERROR streamline: commonInterface.cpp:559[slEvaluateFeatureInternal] Streamline presentCommon() was not observed. Without presentCommon(), internal bookkeeping and garbage collection will not run.`
   - `WARN victory_gpu::host: no upload buffer error=0x8007000E size=4194304` (повторяется десятки раз без reclaim/retry).
   - Фатальный вылет: `DXGI_ERROR_DEVICE_REMOVED (0x887A0005)`.
3. **`victory-nvidia-play-20261129-233323-19416.log` (режим DLSS Performance + DLSS FG 3X)**:
   - `WARN streamline: commonInterface.cpp:581[slEvaluateFeatureInternal] Exceeded VRAM budget, various performance issues including stuttering can be expected`
   - `WARN victory_gpu::streamline: DLSS: the upscaling was not recorded: slEvaluateFeature: warning: out of VRAM (39)` — повторялось **на каждом кадре** (свыше 300 раз подряд!).
   - `WARN streamline: dlfgPresent.cpp:1323[presentCommon] Frame rate over 100.00ms, reseting frame timer` — сброс таймера генерации кадров из-за переполнения VRAM.

---

## 4. Живые базовые замеры стокового `G:\gta\moxya\victory.exe`

Проведены два воспроизводимых автоматических замера оригинального `G:\gta\moxya\victory.exe` с точными параметрами `Play-LowEnd.cmd` (`--series-s --res 1080to1440 --dlss performance --framegen 3 --fg-type dlss --fps 30`, `VICTORY_CARD_BUFFERS_MB=1536`, `VICTORY_TEXTURE_BUDGET_MB=4096`, `VICTORY_CARD_ROOM_FOR_TARGETS_MB=2048`, `VICTORY_TEXTURE_STAGE_MB=128`) и внешним монитором памяти/GPU (`victory_monitor.ps1`):

| Метрика | Базовый прогон #1 (95s, загрузка + титульное меню) | Базовый прогон #2 (140s, загрузка + титульное меню) |
|---|---|---|
| Вылет / краш | Нет (95.2s) | Нет (140.2s) |
| Средний настоящий FPS (меню, cap 30) | **29.98 FPS** | **29.99 FPS** |
| Средний P95 frametime | **35.94 ms** | **34.69 ms** |
| Средний P99 frametime | **56.20 ms** | **52.81 ms** |
| Пиковый P99 frametime (фриз при старте/стриминге) | **313.4 ms** | **277.2 ms** |
| **Process Private Bytes (пик)** | **7 185.9 МБ** | **7 188.4 МБ** |
| **Process Working Set (пик)** | **4 060.6 МБ** | **4 072.9 МБ** |
| **Process Private Working Set (пик)** | **3 497.1 МБ** | **3 513.6 МБ** |
| **System Commit Used (пик)** | **24 630.0 МБ (24.6 ГБ)** | **24 644.6 МБ (24.6 ГБ)** |
| **Доступная физическая ОЗУ (минимум)** | **3 584.8 МБ** | **3 414.2 МБ** |
| **Dedicated VRAM (`nvidia-smi`, пик)** | **2 792 МБ** | **2 810 МБ** |
| Средняя загрузка GPU | 94.59% | 94.01% |
| Средняя мощность GPU / пиковая температура | 30.37 Вт / 70.47 °C | 31.41 Вт / 71.81 °C |
| Кэш шейдеров | 100% hit (перекомпиляции нет) | 100% hit (перекомпиляции нет) |

**Примечание по доступности сцен**: автоматический вход с титульного экрана в пролог через фоновый `keybd_event` блокируется проверкой активного окна `GetForegroundWindow()` в `victory-hle/src/modules/gameinput.rs:L1605` (Windows запрещает фоновому процессу перехват фокуса). Поэтому автоматические A/B-замеры проведены на идентичной воспроизводимой фазе **загрузки игры + главного меню + фоновой подгрузки ресурсов**, а проблемы 3D-сцены/открытого мира подтверждены напрямую по 7 краш-логам пользователя (`0x8007000E`, `eWarnOutOfVRAM (39)`, `presentCommon()`) и верифицированы юнит-тестами (`cargo test`).
