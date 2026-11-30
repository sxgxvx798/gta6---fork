# Final Report — VICTORY RTX 5060 Low Memory V4

## 1. Build Artifacts (`G:\gta\VICTORY_5060_BUILD_V4\`)
- **Release Binary:** `victory.exe` + `victory.pdb` (Zen 4 + ThinLTO, SHA-256: `CEE8FAE45B42903C7034DC5BF3E4791CCA499E85AACD8FD45C7CF2261CB6854F`)
- **Diagnostics Binary:** `victory_diag.exe` + `victory_diag.pdb` (`--features diagnostics`, D3D12 Debug Layer opt-in via `USE_D3D12_DEBUG=1`)
- **Shader Cache Parity:** `VICTORY_TRANSLATOR` hash `b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89` verified `True` on both binaries (zero shader recompilation; `%LOCALAPPDATA%\VIctory\cache-lowend` untouched).
- **Git Branch & Patches:** `victory-5060-v4` (`79d0973f`, `2553ad5e`, `2644f70d`), exported in `patches\`.
- **Untouched Baselines:** `G:\gta\moxya`, `VICTORY_5060_BUILD` (V1), `VICTORY_5060_BUILD_V2` (V2), `VICTORY_5060_BUILD_V3` (V3), game dump, saves, and F1 settings were not modified.

## 2. What V3 Real Gameplay Telemetry Proved
From `G:\gta\VICTORY_5060_BUILD_V3\logs\diag_20261130-050842_internal.csv` (24.6 min, 1,307 open-world rows):
1. **Opaque Grey/White Angular Triangles on Foliage & Particles:** `neutral()` filled its 1×1 RGBA stand-in texture with `0x80` in all 4 bytes (`alpha = 0.502 > 0.5`), passing alpha-test (`clip(alpha - 0.5)`) on foliage leaf cards and alpha-blended particles **8,948,045 times** while textures waited in the upload queue.
2. **Texture Streaming Starvation While Driving:** `VICTORY_POOL_GATE=1` + `VICTORY_TEXTURE_ROOM_PERCENT=85` + fixed 20-second `RETURNED_IDLE_MS` caused `tex_wait_no_room = 21,519` and `tex_wait_no_place = 10,941` even with `1,047 MB` free inside fragmented texture pool blocks.
3. **8 GB VRAM Full & 19.5 GB RAM Bloat:** `dxgi_vram_used_mb = 6,797 / 6,944 MB` (98–100.6%), `dxgi_shared_used_mb = 4,418–5,606 MB` (D3D12 spilling into System RAM), `proc_private_mb = 18,993–20,279 MB`, 69 Streamline VRAM warnings, 50 emergency reclaims.
4. **CPU Submit Bottleneck:** `rendered_fps = 8.3` median (`avg_ms = 120.4 ms`, `cpu_submit_ms = 76.2 ms`, `copy_ms = 39.0 ms`, `card_before` CPU copy-out = `57.56 ms/frame`).
5. **Confirmed V3 Wins Preserved:** 0 crashes, 0 OOM errors, `null_slot_clips = 0` (`max_title_slot = 737,854`).

## 3. Summary of V4 Fixes
1. **Foliage & Particle Opaque-Triangle Fix (`79d0973f`):** `neutral()` now uses `RGBA = (0x80, 0x80, 0x80, 0x00)` (`VICTORY_NEUTRAL_ALPHA=0` default) — opaque surfaces remain neutral grey, while alpha-tested foliage cards and alpha-blended particles cleanly discard until their real texture finishes uploading.
2. **Driving Texture Streaming & 8 GB VRAM Fixes (`79d0973f`, `2553ad5e`):**
   - Adaptive `RETURNED_IDLE_MS` (`20s → 5s → 1.5s → 0ms` as DXGI VRAM crosses `78% / 86% / 92%`).
   - `VICTORY_POOL_GATE=0` + `VICTORY_TEXTURE_ROOM_PERCENT=92` (removes 8 GB upload starvation).
   - `VICTORY_XMEM_USED=title` (title budgets from its own memory, not whole process).
   - `VICTORY_QUEUE_FRESH_FIRST=1` (never-shown visible textures upload before re-checks).
   - `VICTORY_RESIDENCY_PRIORITY=1` (render targets, depth, UAV, card buffers marked `HIGH` residency priority).
3. **Balanced 16 GB RAM Control & CPU/Copy Wins (`2644f70d` + launchers):**
   - DXGI Shared GPU Memory soft-pressure hysteresis (`>= 4,096 MiB` enter / `< 3,584 MiB` exit) without blocking texture uploads or causing 1 Hz cache nuking.
   - Enabled `VICTORY_TEXTURE_LOOK_ONCE=1`, `VICTORY_STAGING_NO_ZERO=1`, `VICTORY_WC_BAR=1`, `VICTORY_CARD_AWAKE=0`.
   - Fixed `telemetry.rs` stall attribution order and upgraded `tools\victory_monitor.ps1` with real Windows hard page fault counters (`hard_page_reads_s`, `hard_pages_input_s`) and `-StopOnExit`.
   - Matched `PLAY_DIAGNOSTIC.cmd` to `PLAY_STABLE.cmd` (`VICTORY_LOG=warn`) and added `DISABLE_FG=1` for base-render A/B checks.

## 4. Verification Status
- **Unit Tests:** All passed (`descriptor::host`, `resource`, `residency`, `pool`, `xmem`).
- **Build & Hash Parity:** Release + Diagnostics built cleanly with 0 warnings; `VICTORY_TRANSLATOR` hash parity `True`.
- **Open-World Gameplay Proof:** Ready for user's real open-world driving test via `G:\gta\VICTORY_5060_BUILD_V4\PLAY_DIAGNOSTIC.cmd` (and `PLAY_STABLE.cmd` / `PLAY_DLSS_3X.cmd` / `PLAY_PERFORMANCE.cmd` / `PLAY_FSR3_FALLBACK.cmd`).
