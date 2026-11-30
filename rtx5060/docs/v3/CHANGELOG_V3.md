# CHANGELOG_V3 — История изменений ветки `victory-5060-v3`

Базовый коммит: `Leandroazc/Azc-Low-End @ 49069dfc024f8cb0eabc68928d2fdd7664fe140c`
Всего 17 коммитов поверх базы (`patches\0001..0017*.patch`).
Хэш транслятора `VICTORY_TRANSLATOR` сохранён на 100%: `b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89`.

## Фаза 3 — Исправление чёрных/мерцающих текстур, фризов при сжатии памяти и телеметрия статтеров

### `a4414ab0` (`0017`) — `GPU: small unordered-access textures get their host copies with their views (the terrain's page table)` (порт `cfa18bfb`)
- `crates/victory-gpu/src/descriptor.rs`, `resource.rs`: мелкие UAV-текстуры (≤ 1 МБ, `VICTORY_UNORDERED_NOW_KB=1024`, суммарно ~1.9 МБ VRAM) получают host-копию сразу при записи view, устраняя чтение `null` для `terrain_indirection_texture`.

### `f2f3c788` (`0016`) — `telemetry(v3): add page_faults_s, texture-health counters, and >100ms stall attribution`
- `crates/victory-gpu/src/telemetry.rs`, `descriptor/host.rs`, `draw.rs`:
  - добавлены `page_faults_s` (дельта `PageFaultCount` в секунду), `null_slot_clips`, `max_title_slot`, `neutral_standins`, `tex_evicted`, `tex_returned`, `tex_let_go_again`, `tex_reuploaded`, `tex_wait_no_room`, `tex_wait_no_place`;
  - добавлена автоматическая атрибуция причин фризов `>100 мс` (`paging/page_faults`, `gpu_fence_wait`, `texture_upload`, `cpu_submit`, `buffer_copy`, `gpu_readback`, `title_or_streamline`).

### `a1321c66` (`0015`) — `fix(textures): restore 737k NVIDIA title view slots, stop phys-RAM upload starvation, port 71add4c9/837b4881/2ca4dd49/cf338eab to eliminate black & flickering textures`
- `crates/victory-gpu/src/descriptor/host.rs`:
  - возвращён `DYNAMIC = 262 144` по умолчанию на `1 000 000`-лимитных GPU → игра снова получает `737 855` слотов вместо `606 783` (исправлена обрезка ~113 000 bindless-слотов текстур в `null` = чёрные текстуры);
  - портирован `71add4c9` (`heads_meet` + игнорирование адреса `0`) — соседние 256-байтные цветовые таблицы больше не затирают друг друга в `null` (чёрные здания);
  - портирован `837b4881` — ожидающие слоты текстур показывают нейтральный stand-in вместо `null` (чёрного);
  - портирован `cf338eab` (`Made::try_lock`) — `slot_evict` больше не блокируется на слоте, который сейчас создаёт поток `victory-views`.
- `crates/victory-gpu/src/resource.rs`, `descriptor.rs`:
  - портирован `2ca4dd49` (`VICTORY_HOLD_UNTIL_READY=1` по умолчанию) — вернувшиеся текстуры защищены на 20 с и вытесняются последними (против мерцания);
  - `evict_slots` возвращает `(u64, bool)` для `cf338eab`.
- `crates/victory-gpu/src/residency.rs`:
  - убрана блокировка `admit_texture_pass`, `allow_staging_growth` и `critical_commit` по `ullAvailPhys`, которая при сжатии памяти Windows 11 (`physical_free_mib=419 МБ` при `21.4 ГБ` Commit) останавливала загрузку текстур и запускала ежесекундный сброс пулов (2 923 фриза >100 мс).

## Фаза 2 (`0011..0014`) и Фаза 1 (`0001..0010`)
- Все исправления стабильности V2 (`89d70ee3` фикс `E_INVALIDARG`, `e6c7763b` сохранение `--no-menu-override` при warm-up рестарте, `d7dd1d55` тёплые резервы и `DLSSG_RETAIN_RESOURCES_WHEN_OFF=1`, `f33692ae` параллельная фильтрация refresh) и базовые оптимизации Фазы 1 полностью сохранены.
