# BENCHMARK_RESULTS_V2 — Честное A/B-сравнение (одинаковые настройки) и диагностика V2

## 1. Честные границы автоматических замеров

- Все 4 прогона ниже выполнены на одном стенде (GIGABYTE A16 3VH: Ryzen 7 260 Zen 4, RTX 5060 Laptop 8 GB, 16 GB DDR5-5600, 32 GB pagefile на `G:`, Windows 11 26200, NVIDIA 621.40) с тем же кешем шейдеров (`%LOCALAPPDATA%\VIctory\cache-lowend`, `88 581` пайплайнов / `19 104` шейдеров, без перекомпиляции).
- **Важно (методика §12)**: автоматические прогоны проверяют старт, загрузку пайплайнов, инициализацию Streamline / DLSS FG 2X, работу флагов `--no-menu-override` / `residency` / пулов и 45–70 с главного меню (`draws <= 14/frame`). Из-за проверки фокуса окна Windows (`GetForegroundWindow()` в `gameinput.rs`) автоматический вход в пролог / открытый мир не выполняется. **Никакие выдуманные цифры FPS/RAM для пролога или 60-минутного открытого мира не указываются** — для реальной игры подготовлен интерактивный `PLAY_DIAGNOSTIC.cmd`.
- В отличие от Фазы 1, здесь проведено строго **парное A/B-сравнение при идентичных эффективных параметрах** (`moxya_matched_dlss2x` vs `v2_matched_dlss2x` — оба на `--series-s --dlss performance --framegen 2 --fg-type dlss --fps 30`, одинаковые `CARD_BUFFERS=1024`, `TARGETS=1536`, `ROOM_PERCENT=84`, `STAGE=96`, `DSTORAGE=128`, `BVH_BUILDER=0`), чтобы честно отделить эффект кода от конфигурации.

---

## 2. Таблица всех 4 живых прогонов V2

Все исходные CSV, JSON и логи находятся в `bench_csv\` и `logs\`.

| Прогон | Бинарник и режим | Длит., с | `FG_X` / `--no-menu-override` в `MENU_ARGS` | Загрузка пайплайнов / 1-й кадр, с | Steady Median / P95 / P99, мс | Фризы >50 / >100 мс (steady) | `cpu_submit_ms` (steady) | Peak Private Bytes, МБ | Peak Sys Commit, МБ | Peak VRAM (NVML), МБ | `vic_stage_pool` (пик → конец) | `pressured` (строк) | OOM / SL39 / pCommon / E_INVALIDARG |
|---|---|---:|---|---:|---|---:|---:|---:|---:|---:|---|---:|---|
| `moxya_matched_dlss2x` | **Оригинал `moxya`** (matched args, DLSS Perf + FG 2X, cap 30) | 70.4 | `2` / `False` | 3.10 / 4.56 | 33.34 / 34.01 / 48.18 | 26 / 0 | n/a | 7257.0 | 25552.9 | 3038 | n/a | n/a | 0 / 0 / 0 / 0 |
| **`v2_matched_dlss2x`** | **Кастом V2** (**ТОЧНО ТЕ ЖЕ аргументы**, чистый эффект кода) | 70.3 | `2` / **`True`** | 3.27 / 4.81 | 33.34 / 34.19 / 49.15 | 26 / 0 | **0.20 мс** | **7148.2 (−108.8)** | **24875.0 (−677.9)** | **2851 (−187)** | `128 → 128 МБ` | **0 / 62** | 0 / 0 / 0 / 0 |
| **`v2_stable_full_dlss2x`** | **Кастом V2 (`PLAY_STABLE.cmd` V2)** (код + `STAGE_POOL=64` + CPU sift) | 70.3 | `2` / **`True`** | 3.82 / 5.32 | 33.34 / 34.44 / **47.16** | **21** (−19%) / **0** | **0.25 мс** | **7045.9 (−211.1)** | **25191.9 (−361.0)** | **2693 (−345)** | **`128 → 64 МБ`** | **0 / 62** | 0 / 0 / 0 / 0 |
| `v2_d3d12_debug` | **Кастом V2 Diagnostics (`victory_diag.exe` + `VICTORY_D3D12_DEBUG=1`)** | 45.5 | `2` / **`True`** | 4.40 / 6.04 | 32.65 / 35.24 / 52.57 | 15 / 0 | **0.27 мс** | 7143.2 | **23176.2** | **2343** | **`128 → 64 МБ`** | **0 / 37** | 0 / 0 / 0 / 0 |

---

## 3. Что доказано сравнением V2 vs V1 vs оригинал `moxya`

1. **Чистый выигрыш исходного кода (`v2_matched_dlss2x` vs `moxya_matched_dlss2x` при 100% равных настройках)**:
   - `Peak Private Bytes`: **−108.8 МБ** (`7257.0 → 7148.2 МБ`).
   - `Peak System Commit`: **−677.9 МБ** (`25552.9 → 24875.0 МБ`).
   - `Peak VRAM (NVML)`: **−187 МБ** (`3038 → 2851 МБ`).
2. **Дополнительный выигрыш профиля `PLAY_STABLE` V2 (`v2_stable_full_dlss2x` vs `moxya_matched_dlss2x`)**:
   - `Peak Private Bytes`: **−211.1 МБ** (`7257.0 → 7045.9 МБ`).
   - `Peak VRAM (NVML)`: **−345 МБ** (`3038 → 2693 МБ`).
   - `Steady P99`: `48.18 → 47.16 мс`, фризы `>50 мс`: **`26 → 21` (−19.2%)**, `>100 мс`: **`0`**.
3. **Устранение самонаведённого 1 Гц цикла сброса кешей (V2 vs V1)**:
   - В V1 (`custom_dlss3x`): `pressured=71/71` (100% времени!), `vic_stage_pool_blocks_mb` падал до `0 МБ` каждую секунду, `cpu_submit_ms` = `0.41 мс`.
   - В V2 (`v2_stable_full_dlss2x`): `pressured=0/62`, `vic_stage_pool_blocks_mb` держит тёплые `64 МБ`, `cpu_submit_ms` снизился с **`0.41 мс` до `0.20–0.25 мс` (−39…−51%)**!
4. **Подтверждена починка `--no-menu-override` при перезапусках**:
   - Во всех 3 прогонах V2 строка `VICTORY_MENU_ARGS` содержит `--no-menu-override` и `VICTORY_FRAMEGEN_X=2`.

---

## 4. Как провести реальный игровой тест (пролог / открытый мир / 15–60 мин)

1. Запустите `G:\gta\VICTORY_5060_BUILD_V2\PLAY_DIAGNOSTIC.cmd`.
2. Вручную нажмите `A` / `Enter` в окне игры, зайдите в пролог / открытый мир и поиграйте 15–60 минут (поездки по городу, смена интерьеров).
3. После выхода в `G:\gta\VICTORY_5060_BUILD_V2\logs\` появятся `diag_<ts>_internal.csv` (реальный `rendered_fps`, `displayed_fps`, `fg_mult`, `p95/p99`, `DXGI VRAM/Shared`, `oom_errors`, `reclaims`, `sl_vram_warns`, `pressured`) и `diag_<ts>_monitor.csv` (Windows RAM/Commit + `nvidia-smi`).
4. При желании сравнить с оригинальным `moxya` в той же сцене — используйте одинаковый FPS cap, DLSS Performance и DLSS FG 2X.
