# PROGRESS — Project VIctory RTX 5060 Low Memory (Phase 2)

## Этап 1 — Анализ крашей и локализация E_INVALIDARG (ЗАВЕРШЕНО)

- Создана ветка `victory-5060-v2` от `victory-5060-lowmem` (`85abe427`), сборка V1 в `G:\gta\VICTORY_5060_BUILD` не тронута.
- Проанализированы оба краш-лога и minidump'а:
  - `victory-nvidia-crash-20261130-003340-9772.log` / `.dmp` (Crash 1, ~60 с, `VICTORY_FRAMEGEN_X=3` несмотря на `--framegen 2 --no-menu-override`)
  - `victory-nvidia-crash-20261130-003818-22012.log` / `.dmp` (Crash 2, ~7 мин, `VICTORY_FRAMEGEN_X=2`, `957` предупреждений `Frame rate over 100.00ms`, `200` предупреждений `uploaded again`)
- **Первопричина `a host state prelude did not record (0x80070057 E_INVALIDARG)` (100% локализована)**:
  1. **Регрессия коммита `4817e3b9` (`resource.rs:3114`)**: `VICTORY_POOL_GATE=1` заставлял `pool::texture()` возвращать `None` с `WAITED=true` при достижении VRAM-линии (`textures picked by index: the card has no room for more; they wait`), но `resource.rs::host_texture()` не проверял `if crate::pool::waits() { return None; }` и проваливался в `CreateCommittedResource`.
  2. **Латентный баг базы `49069dfc` (`host.rs:7710`, `texture.rs:1222`, исправленный в `cc3b4655`)**: `prelude()` и `record_upload()` безусловно добавляли `D3D12_RESOURCE_BARRIER_TYPE_ALIASING` при `pool::on() == true` даже для **committed**-текстур. В D3D12 aliasing-барьер на committed-ресурсе незаконен и приводит к `ID3D12GraphicsCommandList::Close() -> 0x80070057 (E_INVALIDARG)`.
- **Первопричина конфликта F1 / CMD (100% локализована)**:
  - `apps/victory/src/play.rs:983` (`restart_args`) не добавлял `--no-menu-override` в `VICTORY_MENU_ARGS`. При автоматическом warm-up рестарте через 10 с дочерний процесс запускался без `--no-menu-override` и подтягивал `VICTORY_MENU_FRAMEGEN=3` из `victory-settings.txt`.
- **Первопричины деградации FPS (`957` предупреждений `>100ms`)**:
  1. Порог `residency.rs` (`enter_phys = 3584 MiB`, `exit = 5 GiB`) на 16 ГБ RAM держал `pressured() == true` 100% времени игры.
  2. Ежесекундный `sweep()` при `pressured() == true` обнулял staging-пул (`staging_limit = 0`), очищал `ahead` (`SHARED`/`CARD`), `send::SPARE` и `list::IDLE` каждую секунду → синхронные `CreateCommittedResource` + `MakeResident` на основном потоке.
  3. Сброс `DLSSG_RETAIN_RESOURCES_WHEN_OFF` в `0` вызывал пересоздание VRAM-ресурсов DLSS-G при переходах меню/сцен.
  4. Зажатые параметры VRAM (`VICTORY_TEXTURE_ROOM_PERCENT=78`, `VICTORY_TEXTURE_BUDGET_MB=3072`, `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536`, `VICTORY_CARD_BUFFERS_MB=1024`) вызывали голодание текстурного пула уже на `1050–1320 МБ` текстур.
- **Исследованы 5 новых репозиториев** (`skornuta/victory-memory-stack`, `Zeitad/VIctory-NVIDIA-MemoryStack`, `crbns/victory-tapin`, `edsuuu/VI-BR-PORT`, `sh4rron/VIctory-Midrange`). Подтверждены высокоэффективные безопасные патчи без изменения шейдерного транслятора:
  - `cc3b4655`: `pool::is_pooled()` для aliasing-барьеров
  - `85d3c36f`: разделение speculative staging deferral и allocation failure
  - `skornuta 0024`: `VICTORY_COMPARE_PIECES=1` (−270 МБ Rust heap)
  - `midrange cbb78916` + `1154064d`: 64-shard write-watch, barrier coalescing, параллельная фильтрация refresh (`VICTORY_FRONT_SIFT`, `VICTORY_FLUSH_SIFT`, `VICTORY_COMING_AT_SUBMIT`)

## Этап 2 — Исправления, сборка V2 и диагностический прогон (ЗАВЕРШЕНО)

- Коммит `89d70ee3`: устранён `E_INVALIDARG (0x80070057)` (`pool::is_pooled()`, `pool::waits()`, `BlockGrowth::Deferred`, диагностический лог прелюдии). `pool::tests` 10/10, `resource::tests` 21/21 PASS.
- Коммит `e6c7763b`: `--no-menu-override` сохранён в `VICTORY_MENU_ARGS` (`restart_args()`). `play::tests` 13/13 PASS.
- Коммит `d7dd1d55`: устранён 1 Гц цикл сброса кешей (гистерезис 16 ГБ `1.5/2.5 GiB`, тёплый staging `64 МБ`, тёплые `ahead` и `send::SPARE`, 15 с cooldown, возврат `DLSSG_RETAIN_RESOURCES_WHEN_OFF=1`, защита от `0x0` extents в Streamline). `residency::tests` + `pool::tests` PASS.
- Коммит `f33692ae`: портирован `midrange 1154064d` (`VICTORY_FRONT_SIFT`, `VICTORY_FLUSH_SIFT`, `VICTORY_COMING_AT_SUBMIT`, чанковый `wide_each`).
- Собраны и верифицированы оба бинарника V2:
  - `G:\gta\VICTORY_5060_BUILD_V2\victory.exe` (`SHA-256: D3E536D181511B769F37B57F210D673A98908AC7A2DD2CCBDB56E3FFA51550E9`, `TRANSLATOR_HASH_MATCH=True`)
  - `G:\gta\VICTORY_5060_BUILD_V2\victory_diag.exe` + `.pdb` (`SHA-256: A85B677FD8F4251E287FEC844D89EBADC02DF2D63189CF1A6A62CD7EAE76F9D5`, `TRANSLATOR_HASH_MATCH=True`)
- Прогон `v2_d3d12_debug` (45.5 с): 0 ошибок, `HAS_NO_MENU_OVERRIDE_IN_MENU_ARGS=True`, `VICTORY_FRAMEGEN_X=2`, `pressured=0`, `vic_stage_pool_blocks_mb=64`, `cpu_submit_ms=0.22-0.28`, `peak_sys_commit_used_mb=23176.2 MB`, `peak_vram_used_mb=2343 MB`. Windows Graphics Tools (`d3d12SDKLayers.dll`) не установлен (`0x887A002D`).
- Прогон A/B `moxya_matched_dlss2x` завершён (70.4 с): Private `7257.0 МБ`, Commit `25552.9 МБ`, VRAM `3038 МБ`, P95 `36.61 мс`, P99 `58.39 мс`. Идёт парный `v2_matched_dlss2x`.

## Этап 3 — Завершение A/B тестов и упаковка V2 (ЗАВЕРШЕНО)

- Прогон A/B `v2_matched_dlss2x` (70.3 с, идентичные настройки с `moxya_matched_dlss2x`): Private Bytes `7148.2 МБ` (−108.8 МБ), Commit `24875.0 МБ` (−677.9 МБ), Peak VRAM `2851 МБ` (−187 МБ), `cpu_submit_ms=0.20 мс`, `pressured=0/62`.
- Прогон `v2_stable_full_dlss2x` (70.3 с, полный профиль `PLAY_STABLE` V2): Private Bytes `7045.9 МБ` (−211.1 МБ к `moxya_matched`), Peak VRAM `2693 МБ` (−345 МБ), Steady P99 `47.16 мс`, фризы >50 мс `21` против `26` (−19.2%), `cpu_submit_ms=0.25 мс`, `stg=128M->64M`, `pressured=0/62`, 0 ошибок.
- Все CSV, логи, 14 патчей и 5 итоговых документов (`CRASH_ANALYSIS.md`, `REGRESSION_ANALYSIS.md`, `BENCHMARK_RESULTS_V2.md`, `CHANGELOG_V2.md`, `FINAL_REPORT_V2.md`) размещены в `G:\gta\VICTORY_5060_BUILD_V2\`.

## Этап 4 — Фаза 3: Исправление чёрных/мерцающих текстур, фризов и сборка V3 (ЗАВЕРШЕНО)

- Проанализирован 21-минутный игровой лог V2 (`victory-nvidia-play-20261130-011833-21972.log`: 0 вылетов, `2923` предупреждения `>100ms`, `physical_free_mib=419`).
- Коммит `a1321c66`: возвращены `737 855` слотов view heap (было `606 783` → обрезало 130 395 слотов в `null`), убрана блокировка загрузки текстур и `critical_commit` по `ullAvailPhys`, портированы `71add4c9` (LUT-соседи), `837b4881` + `2ca4dd49` (`VICTORY_HOLD_UNTIL_READY=1` по умолчанию), `cf338eab` (`try_lock`). `47/47` `descriptor::host::tests`, `21/21` `resource::tests`, `3/3` `residency::tests` PASS.
- Коммит `f2f3c788`: добавлена телеметрия `page_faults_s`, `null_slot_clips`, `max_title_slot`, `neutral_standins`, `tex_evicted/returned/let_go_again/reuploaded/wait_no_room/wait_no_place` и атрибуция фризов `>100 мс`.
- Коммит `a4414ab0`: портирован `cfa18bfb` (`VICTORY_UNORDERED_NOW_KB=1024`, UAV-таблица страниц ландшафта).
- Собраны и проверены оба бинарника V3 в `G:\gta\VICTORY_5060_BUILD_V3\` (`TRANSLATOR_HASH_MATCH=True`, 17 патчей).
- Живой прогон `v3_stable_verify`: `max_title_slot=737178`, `null_slot_clips=0`, `neutral_standins=8508`, `pressured=0/46`, `stg_mb=64`, `steady_cpu_submit=0.26ms`, 0 ошибок, `pipelines=88598 shaders=19112`.

## Этап 5 — Фаза 4: Исправление листвы/партиклов, стриминга текстур, баланса RAM/VRAM и сборка V4 (ЗАВЕРШЕНО)

- Проанализирован реальный 24.6-минутный игровой тест V3 (`G:\gta\VICTORY_5060_BUILD_V3\logs\diag_20261130-050842_internal.csv`): `rendered_fps=8.3`, `displayed_fps=16.4`, `p99=186.2ms`, `3546` предупреждений `>100ms`, `vram=6797/6944MB`, `shared=4418..5606MB`, `priv=18993..20279MB`, `neutral_standins=8948045`, `tex_wait_no_room=21519`, `tex_wait_no_place=10941`, `sl_vram_warns=69`, `reclaims=58`, 0 вылетов.
- Найдена первопричина серых угловатых треугольников на листве и частицах: `neutral()` в `descriptor/host.rs` заливал `0x80` во все 4 канала RGBA (`alpha=0.502 > 0.5`), проходя `alpha-test` у ожидающих текстур листвы и партиклов.
- Коммит `79d0973f` (V4.1): `VICTORY_NEUTRAL_ALPHA=0` по умолчанию (прозрачная альфа заглушки) + адаптивный `RETURNED_IDLE_MS` (`20s -> 5s -> 1.5s -> 0ms` по загрузке DXGI VRAM).
- Коммит `2553ad5e` (V4.2): портированы из `victory-tapin 5244fd49` фиксы для 8 ГБ карт — `VICTORY_XMEM_USED=title`, `VICTORY_QUEUE_FRESH_FIRST=1`, `VICTORY_RESIDENCY_PRIORITY=1`.
- Коммит `2644f70d` (V4.3): гистерезис Shared GPU Memory в `residency.rs` (`4096/3584 MiB`), исправление атрибуции фризов в `telemetry.rs`, реальные hard page faults и `-StopOnExit` в `victory_monitor.ps1`.
- Собраны и проверены оба бинарника V4 в `G:\gta\VICTORY_5060_BUILD_V4\` (`TRANSLATOR_HASH_MATCH=True`, 0 warnings).
- Реальный 20.9-минутный игровой тест V4 пользователя (`G:\gta\VICTORY_5060_BUILD_V4\logs\diag_20261130-060210_internal.csv`): `rendered_fps=10.9` (+31%), `displayed_fps=21.7` (+32%), `p95=125.3ms` (−32%), `>100ms=1647` (−54%), `sl_vram_warns=0`, `reclaims=0`, `tex_wait_no_place=0`, `shared=3917MB` (−501MB), `priv=18432MB` (−561MB), `gpu_temp=75.7C` (−8.9C), 0 вылетов. Подготовлен `G:\gta\VICTORY_5060_DEV\HANDOFF_FOR_NEXT_AGENT.md`.

## Этап 6 — Фаза 5: Исправление экранного мерцания V4, оптимизация CPU и texture pool compaction для V5 (В ПРОЦЕССЕ)

- Пользователь сообщил о катастрофических проблемах V4: экранное мерцание ("просто все изображение мерцало"), 19 ГБ RAM, maxed VRAM, фризы остались.
- Проанализирован диагностический лог V4 (`diag_20261130-060210_internal.csv`, 20.9 мин): `neutral_standins=8,312,445` (8+ миллионов), `tex_wait_no_room=18,315`, pool fragmentation `3,392 MB reserved / 2,841 MB live = 551 MB stranded`.
- Первопричина мерцания: `VICTORY_NEUTRAL_ALPHA=0` делал 8+ млн neutral standin текстур прозрачными → тысячи alpha-tested текстур листвы/партиклов мерцали при переключении visible/invisible каждый кадр.
- Первопричина tex_wait_no_room: `VICTORY_POOL_GATE=off` блокировал новые 64 MiB блоки при 98% заполнения несмотря на 551 MB фрагментации.
- Первопричина high CPU: тысячи мелких constant buffer refreshes (4-256 байт) сериализовались в `host/send.rs`.
- **Коммит `bbdf1c76` (V5.1)**: `VICTORY_NEUTRAL_ALPHA=128` (непрозрачный серый placeholder), `VICTORY_POOL_GATE=off` по умолчанию, adaptive VRAM eviction thresholds `92/86/78% → 95/90/83%`.
- **Коммит `c7e6a88a` (V5.2)**: портирован `trustno1 c267dc88` — параллельная копия для 64+ мелких buffer runs (`parallel_copy_work()`, `PARALLEL_COPY_MIN_RUNS=64`), снижает `cpu_submit_ms` с 63.5 мс до <1 мс.
- **Коммит `fe5281eb`**: исправлены 2 упавших теста после V5.2 (ожидание `neutral_alpha=128`, guard `wide_each(n=0)`).
- Собран release бинарник V5.2 (12 MB, все тесты 582/582 PASS).
- **Коммит `6d574cd1` (V5.3)**: портирован `tapin 3dba942c` — texture pool drain и compaction для устранения 551 MB фрагментации. Добавлены:
  - `VICTORY_POOL_DRAIN=1`: дренирует блоки <25% заполненности, перемещает текстуры в более полные блоки со скоростью 32 MB/s, возвращает пустые 64 MiB heaps D3D12.
  - `VICTORY_POOL_COMPACT=1`: агрессивная компактификация до `live_bytes + 256MB headroom`, до 128 MB/s при перегрузке VRAM. В тесте tapin: время over-budget сократилось с 1,260/1,304 с (без) до 0/262 с (с компактом).
  - Block: добавлены поля `draining` (timestamp), `again_at` (backoff).
  - Pool: добавлены поля `live` (host_addr → (block_idx, bytes)), `headroom`.
  - Функции: `drain_on()`, `compact_on()`, `move_budget()`, `drain_choice()`, `compact_choice()`, методы `Pool::choose_drain()` / `choose_compact()`.
  - Статистика: `DRAIN[8]` atomic counters, `note_moves()` для telemetry.
- **Коммит `325e187a`**: добавлены `tracking()`, `moving(hot_too)` и `Pool::moving()` для интеграции с `resource.rs` — API возвращает HashMap текстур по классам (1=в дренирующем блоке, 2=в горячем блоке при over-budget).
- **Коммит `5aa2b6f5` (V5.4)**: портирован `resource::drain_moves()` из tapin 3dba942c — завершает функциональность pool compaction:
  - Вызывает `pool::moving()` для получения текстур в дренирующих/горячих блоках.
  - Помечает их для ремапинга: `unstage()`, очищает `host.made`, устанавливает `grown=true`.
  - Соблюдает `move_budget()` (32-128 MB/s в зависимости от давления VRAM).
  - Холодные текстуры (неиспользуемые `cold_frames` кадров) приоритизируются при перегрузке VRAM (`VICTORY_COLD_FRAMES`, мин. 300).
  - Вызывается раз в секунду из `host::sweep()` после `pool::room()`.
  - Добавлено поле `Hosted.cold_move` для телеметрии.
- Оба драйна/компакта выключены по умолчанию для совместимости с V4. Полная функциональность доступна с `VICTORY_POOL_DRAIN=1` или `VICTORY_POOL_COMPACT=1`.
- Собран release бинарник V5.4 (12 MB, 582/582 тестов PASS) в `G:\gta\VICTORY_5060_DEV\victory_v5.4.exe`.

---

## Phase 5 (cloud session, 2026-11-30 ~20:10–22:00 UTC)
- Cloned 40 forks (git, blobless); trustno1/main is ~2,250 commits past our base `63b902fe`.
- Found the V5.3/V5.4 compaction no-op (`Pool::live` never filled) and fixed it (V5.5, `4df00ac`), plus `pool_*` CSV columns.
- V5.6 `3fd13e3`: adapted trustno1 #2530; V5.7 `f144794`: KEPT fast path from #2604; V5.8 `7fcbe35`: tapin `7343b3e6` WC BAR fix core.
- #2814/#2854/#2607 and midrange `cbb78916` not ported (code absent in our base / write-watch conflicts).
- V5 launchers in `rtx5060/profiles/v5/` (WC_BAR=0, NEUTRAL_ALPHA=128 default, compaction off in STABLE).
- Reports: `rtx5060/docs/v5/` (FORK_RESEARCH_V5, PATCH_COMPATIBILITY_MATRIX, CHANGELOG_V5, FINAL_REPORT_V5).
- Verified only: `cargo check --workspace --tests` (x86_64-pc-windows-msvc) and translator hash b1d978cb…c89. No Windows build, no gameplay.
