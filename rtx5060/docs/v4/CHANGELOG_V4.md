# Changelog — VICTORY RTX 5060 Low Memory V4

Branch: `victory-5060-v4` (3 commits on top of `victory-5060-v3 @ a4414ab0`)

## Commits
1. **`79d0973f` — V4.1: neutral stand-in alpha=0 for foliage/particles + adaptive RETURNED_IDLE_MS**
   - `crates/victory-gpu/src/descriptor/host.rs`: `neutral()` now writes `[0x80, 0x80, 0x80, neutral_alpha()]` with `VICTORY_NEUTRAL_ALPHA=0` by default (transparent alpha for alpha-tested foliage cards and alpha-blended particles, mid-grey RGB for opaque geometry). Added unit test `neutral_alpha_defaults_to_transparent_for_foliage_and_particles`.
   - `crates/victory-gpu/src/resource.rs`: `RETURNED_IDLE_MS` now adapts to DXGI VRAM utilization (`20s → 5s → 1.5s → 0ms` at `<78% / 78% / 86% / >=92%`, overridable via `VICTORY_RETURNED_IDLE_MS`). Added unit test `returned_idle_ms_adapts_to_vram_pressure`.

2. **`2553ad5e` — V4.2: port tapin 8GB VRAM & streaming fixes (`5244fd49`)**
   - `crates/victory-hle/src/modules/xmem.rs`: `VICTORY_XMEM_USED=title` reports title's own physical pages and committed memory to `XMemGetWorkingSetStatistics`.
   - `crates/victory-gpu/src/descriptor/host.rs`: `VICTORY_QUEUE_FRESH_FIRST=1` serves never-shown visible textures ahead of re-checks.
   - `crates/victory-gpu/src/host.rs` & `resource.rs`: `VICTORY_RESIDENCY_PRIORITY=1` marks render targets, depth, UAV textures, and card buffers `D3D12_RESIDENCY_PRIORITY_HIGH`.

3. **`2644f70d` — V4.3: shared-GPU-memory pressure hysteresis + accurate stall attribution**
   - `crates/victory-gpu/src/residency.rs`: added DXGI Shared GPU Memory soft-pressure hysteresis (`>= 4096 MiB` enter, `< 3584 MiB` exit) on 16 GB hosts without blocking `admit_texture_pass`. Extended `residency::tests`.
   - `crates/victory-gpu/src/telemetry.rs`: fixed `>100ms` stall attribution order so normal soft write-watch/guard page faults no longer mask `cpu_submit` / `buffer_copy` / `gpu_fence_wait` bottlenecks.

## Launcher & Tooling Updates (`G:\gta\VICTORY_5060_BUILD_V4\`)
- Disabled `VICTORY_POOL_GATE=0`, raised `VICTORY_TEXTURE_ROOM_PERCENT=92`, enabled `VICTORY_NEUTRAL_ALPHA=0`, `VICTORY_XMEM_USED=title`, `VICTORY_QUEUE_FRESH_FIRST=1`, `VICTORY_RESIDENCY_PRIORITY=1`, `VICTORY_TEXTURE_LOOK_ONCE=1`, `VICTORY_STAGING_NO_ZERO=1`, `VICTORY_WC_BAR=1`, `VICTORY_CARD_AWAKE=0`.
- Matched `PLAY_DIAGNOSTIC.cmd` to `PLAY_STABLE.cmd` (`VICTORY_LOG=warn`), added `DISABLE_FG=1` A/B flag, and fixed `-StopOnExit` in `tools\victory_monitor.ps1` + added real hard page fault counters (`hard_page_reads_s`, `hard_pages_input_s`, `pages_per_sec`).
- Preserved DLSS FG 2X (`PLAY_STABLE.cmd`, `PLAY_PERFORMANCE.cmd`), DLSS FG 3X (`PLAY_DLSS_3X.cmd`), FSR3 fallback (`PLAY_FSR3_FALLBACK.cmd`), and 100% shader cache compatibility (`VICTORY_TRANSLATOR` hash unchanged).
