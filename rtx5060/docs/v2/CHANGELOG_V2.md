# CHANGELOG_V2 — История изменений ветки `victory-5060-v2`

Базовый коммит: `Leandroazc/Azc-Low-End @ 49069dfc024f8cb0eabc68928d2fdd7664fe140c`
Все 14 коммитов экспортированы в `patches\0001..0014*.patch`.
Хэш шейдерного транслятора `VICTORY_TRANSLATOR` сохранён без изменений: `b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89`.

## Фаза 2 — Исправления реальных игровых вылетов, фризов и CPU-оптимизации

### `f33692ae` (`0014`) — `perf(cpu): port midrange 1154064d parallel refresh sifting (VICTORY_FRONT_SIFT, VICTORY_FLUSH_SIFT), VICTORY_COMING_AT_SUBMIT, and chunked wide_each`
- `crates/victory-gpu/src/shadow.rs`: чанковое выделение работы в `wide_each()` (`chunk = (n / (threads * 8)).clamp(1, 16)`) снижает cross-core cache-line bouncing между 16 потоками Ryzen 7 260.
- `crates/victory-gpu/src/host.rs`:
  - `VICTORY_FRONT_SIFT=1` и `VICTORY_FLUSH_SIFT=1`: параллельная фильтрация чистых буферных спанов до `watch::ask_ahead(&ranges)` и до `wide_each`.
  - `VICTORY_COMING_AT_SUBMIT=1`: перенос ожидания фонового прохода по дескрипторам из `HostList::close()` в `Host::submit()` (с безопасным ожиданием в `reset()` для неотправленных списков).
  - Предфильтрация `due.retain(...)` в `refresh_ahead()` перед пробуждением рабочих потоков.

### `d7dd1d55` (`0013`) — `perf(16gb): eliminate 1Hz cache-nuking stutter loop with two-tier hysteresis, warm reserves, cooldowns, and DLSS-G retention`
- `crates/victory-gpu/src/residency.rs`: двухуровневый гистерезис для 16 ГБ RAM — вход в `pressured` при `phys <= 1536 MiB` или `commit <= 3 GiB`, выход при `phys >= 2560 MiB` и `commit >= 4.5 GiB` (вместо `3584 MiB / 5 GiB`, который на 16 ГБ Windows 11 был постоянно активен). `critical_commit()` на 16 ГБ срабатывает при `phys < 768 MiB` или `commit < 1536 MiB`.
- `crates/victory-gpu/src/pool.rs`: поддержка `VICTORY_STAGE_POOL_MB`; при обычном `pressured` остаётся минимум `1` тёплый staging-блок (`64 МБ`), сброс до `0` — только при `critical_commit()`.
- `crates/victory-gpu/src/host.rs`: 15-секундный cooldown для мягкого trim в `sweep()`; полный сброс `ahead::trim()` и `send::trim_spare(true)` только при `critical_commit()` или `emergency_reclaim()`; `resize_fetch()` увеличен cooldown с `2 с` до `15 с`.
- `crates/victory-gpu/src/ahead.rs`: сохраняется тёплый минимум (`128` shared + `64` card буферов по 64 КБ) при `pressured`, остановка заполнения только при `critical_commit()`.
- `crates/victory-gpu/src/host/send.rs`: поддержка `VICTORY_CARD_WINDOW_UPLOAD_MB` (по умолчанию `128 МБ` на 16 ГБ), мягкий `trim_spare(false)` сохраняет `32 МБ` тёплого пола.
- `crates/victory-gpu/src/list.rs`: `trim_idle()` сохраняет `16` тёплых командных списков с возрастом покоя `10 с`.
- `crates/victory-gpu/src/streamline.rs`: возвращён `DLSSG_RETAIN_RESOURCES_WHEN_OFF` по умолчанию (opt-out `VICTORY_DLSSG_RETAIN=0`), чтобы переходы меню/загрузки не пересоздавали VRAM-буферы DLSS-G; добавлена защита от нулевых размеров (`0 x 0`) в `record()` и `present_begins()`.

### `e6c7763b` (`0012`) — `fix(play): preserve --no-menu-override in VICTORY_MENU_ARGS across warm-up restarts`
- `apps/victory/src/play.rs`: `restart_args()` теперь передаёт `--no-menu-override` в `VICTORY_MENU_ARGS`, благодаря чему warm-up перезапуск сохраняет настройки выбранного `.cmd`-лаунчера поверх `victory-settings.txt`.
- Добавлен регрессионный тест `no_menu_override_beats_saved_f1_fg3x_and_survives_restart` (`13/13` `play::tests` PASS).

### `89d70ee3` (`0011`) — `fix(gpu): eliminate E_INVALIDARG in prelude by gating aliasing barriers on pooled textures, respecting pool::waits(), and separating staging deferral`
- `crates/victory-gpu/src/pool.rs`: добавлен `is_pooled(texture)` (`GetPrivateData(&RECLAIM_KEY)`, порт `cc3b4655`) и `BlockGrowth::Deferred` (порт `85d3c36f`), чтобы отложенный спекулятивный staging не ставил 500 мс backoff.
- `crates/victory-gpu/src/host.rs` & `crates/victory-gpu/src/texture.rs`: `D3D12_RESOURCE_BARRIER_TYPE_ALIASING` записывается строго для placed-текстур из пула (`pool::is_pooled`), устраняя `E_INVALIDARG (0x80070057)` в `list.Close()`.
- `crates/victory-gpu/src/resource.rs`: добавлен `if crate::pool::waits() { return None; }` после `pool::texture()`, устраняя провал в `CreateCommittedResource` при срабатывании `VICTORY_POOL_GATE=1`.
- `crates/victory-gpu/src/host.rs`: добавлено детальное логирование этапа (`allocator.Reset` / `list.Reset` / `list.Close`) и числа барьеров/копий при ошибке прелюдии.

## Фаза 1 — Базовые коммиты (`0001..0010`)
- `05078ecd` (`0001`): посекундный CSV-логгер телеметрии (`VICTORY_TELEMETRY_CSV`).
- `009f4ef3` (`0002`): физическая RAM в `residency`, OOM reclaim+retry, `trim_idle`, `release_scratch`, `resize_fetch`, XMem spare.
- `4817e3b9` (`0003`): жёсткий DXGI потолок в `room()`, `POOL_GATE`, `POOL_FULLEST`, 8 ГБ target reserve, фикс `by_address`, 393k dynamic slots.
- `6f7f613b` (`0004`): `presentCommon` GC-прокси по умолчанию для DLSS, мягкая обработка `eWarnOutOfVRAM (39)`, `--no-menu-override`.
- `0a40f7d6` (`0005`): порт `trustno1 36c23d49` (SSE2 small copies <1 KiB).
- `13136fd3` (`0006`): порт `trustno1 06ff01a6` (пропуск write-journal при texture refresh).
- `5ea9ea9b` (`0007`): порт `trustno1 897b0f92` (кеш отказов write-watch на 64 кадра).
- `103f021b` (`0008`): порт `trustno1 9780f5c4` (склейка copy runs).
- `8989ab40` (`0009`): `ThinLTO` в `[profile.release]`.
- `85abe427` (`0010`): ограничение `send::SPARE` и `ahead::fill`.
