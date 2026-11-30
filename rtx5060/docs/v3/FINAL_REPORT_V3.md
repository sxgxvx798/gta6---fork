# FINAL_REPORT_V3 — Итоговый отчёт Фазы 3 (Исправление чёрных/мерцающих текстур, фризов и телеметрия V3)

## 1. Идентификация сборки V3 и гарантия совместимости кеша

| Параметр | Оригинал `moxya` | V2 (`VICTORY_5060_BUILD_V2`) | **V3 (`VICTORY_5060_BUILD_V3`)** |
|---|---|---|---|
| Git-ветка / коммиты | `49069dfc` | `victory-5060-v2` (+14) | **`victory-5060-v3` (+17 коммитов, `a4414ab0`)** |
| SHA-256 (Release) | `41B1639F...9265A` | `D3E536D1...1550E9` | **`05B48B932BA2B3D6797CFE87FE85A0CF4CF67CCA585DEE0DF43804779C3A1A8C`** |
| SHA-256 (Diagnostics + PDB) | — | `A85B677F...76F9D5` | **`586EC797E41919623D62D4ECFA265C4BB697B0177E428AC1D68BFF30AD4A8B8B`** |
| `VICTORY_TRANSLATOR` хэш | `b1d978cbe...daf7c89` | `b1d978cbe...daf7c89` | **`b1d978cbe...daf7c89` (100% совпадение на обоих бинарниках)** |
| Кеш шейдеров | Совместим | Совместим | **Совместим (подтверждено вживую: `pipelines=88598 shaders=19112`)** |

---

## 2. Главные открытия и исправления Фазы 3 (подтверждены живыми данными)

### 1. Чёрные и мерцающие текстуры — 5 устранённых причин (`TEXTURE_FIX_ANALYSIS.md`)
1. **Главная регрессия V1/V2 (`descriptor/host.rs`, коммит `4817e3b9`) — доказана цифрами вживую**:
   - В живом замере `v3_stable_verify` зафиксировано: **`max_title_slot = 737 178`**!
   - В V1/V2 мы урезали область слотов игры на NVIDIA (`1 000 000` предел) с `737 855` до **`606 783`**, из-за чего **130 395 активных слотов текстур (`606 783 .. 737 178`)** обрезались в `null`-дескриптор и становились **полностью чёрными**!
   - В V3 возвращён `DYNAMIC = 262 144` → область игры снова **`737 855` слотов**, в живом тесте **`null_slot_clips = 0`**!
2. **Остановка загрузки текстур и 2 923 фриза `>100 мс` при сжатии памяти Windows 11 (`residency.rs`)**:
   - В твоём 21-минутном логе V2 (`01:19:37`) Windows 11 со сжатием памяти снизил `physical_free_mib` до **`419 МБ`** (при `21.4 ГБ` свободного Commit), из-за чего наши проверки `has_phys_reserve` (`<512 МБ`) остановили загрузку новых bindless-текстур (чёрные текстуры), а `critical_commit` (`<768 МБ`) заново включил ежесекундный сброс пулов на 20 минут.
   - В V3 `admit_texture_pass`, `allow_staging_growth` и `critical_commit` ориентируются строго на **OS Commit (`ullAvailPageFile`)** и реальный `E_OUTOFMEMORY` backoff — сжатие памяти Windows 11 больше не душит стриминг текстур и не запускает 1 Гц сброс пулов.
3. **Нейтральный stand-in вместо чёрного + защита от циклического мерцания (`837b4881` + `2ca4dd49`)**:
   - `VICTORY_HOLD_UNTIL_READY=1` включён по умолчанию: в живом замере **`neutral_standins = 8 508`** слотов показали нейтральную текстуру вместо `null` (чёрного); вернувшиеся текстуры защищены на `20 с` и вытесняются последними.
4. **Соседние 256-байтные цветовые таблицы больше не затирают друг друга в `null` (`71add4c9`)** — устраняет чёрные здания вдалеке.
5. **UAV-таблица страниц ландшафта (`cfa18bfb`, `VICTORY_UNORDERED_NOW_KB=1024`) и lock-free `slot_evict` (`cf338eab`)**:
   - В живом замере уже на старте создано **`16+` host-копий** мелких UAV-текстур вместо чтения `null`.
   - `texture_slot_evicted` использует `try_lock`, устраняя риск зависания между `victory-submit` и `victory-views`.

### 2. Новая телеметрия фризов `>100 мс` и здоровья текстур (`f2f3c788`)
- В `VICTORY_TELEMETRY_CSV` добавлены: `page_faults_s`, `null_slot_clips`, `max_title_slot`, `neutral_standins`, `tex_evicted`, `tex_returned`, `tex_let_go_again`, `tex_reuploaded`, `tex_wait_no_room`, `tex_wait_no_place`.
- Для окон с кадрами `>100 мс` в лог пишется автоматическая атрибуция причины (`paging/page_faults`, `gpu_fence_wait`, `texture_upload`, `cpu_submit`, `buffer_copy`, `gpu_readback`, `title_or_streamline`) — уже подтверждено вживую в `v3_stable_verify_victory.log`.

### 3. Честные итоги контрольного живого прогона V3 (`v3_stable_verify`, 55 с)
- `crashed = False`, `oom_errors = 0`, `sl_vram_warns = 0`, `present_common_warns = 0`, `device_removed = 0`.
- `null_slot_clips = 0`, `max_title_slot = 737178`, `neutral_standins = 8508`, `pressured = 0/46`, `stg_mb = 64`, `steady_cpu_submit = 0.26 ms`, `peak_sys_commit_used_mb = 23665.4 MB`, `peak_vram_used_mb = 2591 MB`.
- **Важно**: автоматический прогон подтверждает исправность бинарника, кеша и счётчиков на старте/меню; реальное исчезновение чёрных/мерцающих текстур и снижение фризов в открытом мире проверяется в твоём живом игровом тесте через `PLAY_DIAGNOSTIC.cmd` (он запишет посекундный CSV в `logs\`).

---

## 3. Состав готового пакета `G:\gta\VICTORY_5060_BUILD_V3\`

- `victory.exe` + `victory_diag.exe` + `victory_diag.pdb` (и копии в `diagnostics\`)
- `PLAY_STABLE.cmd`, `PLAY_PERFORMANCE.cmd`, `PLAY_DLSS_3X.cmd`, `PLAY_FSR3_FALLBACK.cmd`, `PLAY_DIAGNOSTIC.cmd`
- `nvidia-sdk\`, `amd-sdk\`, `D3D12\`, `LICENSE`, `tools\`
- `patches\` (17 чистых Git-патчей `0001..0017`)
- `bench_csv\` и `logs\` (результаты контрольного прогона V3)
- Документация: `TEXTURE_FIX_ANALYSIS.md`, `CHANGELOG_V3.md`, `FINAL_REPORT_V3.md`
