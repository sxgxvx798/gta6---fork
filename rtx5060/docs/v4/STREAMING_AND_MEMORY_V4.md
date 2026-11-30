# Phase 4 — Texture Streaming, 8 GB VRAM & 16 GB RAM Balance (V4)

## 1. Root Causes Identified in V3
1. **`VICTORY_POOL_GATE=1` Starved Texture Streaming on 8 GB VRAM:**
   - Confirmed both by our V3 telemetry (`tex_wait_no_room = 21,519`, `tex_wait_no_place = 10,941`) and by `crbns/victory-tapin` (`docs/tapin-memory.md`), which independently proved `VICTORY_POOL_GATE=1` starves texture uploads on 8 GB cards.
2. **Rigid 20-Second `RETURNED_IDLE_MS` Blocked District Eviction While Driving:**
   - When VRAM sat at 98–100% of budget (`6,797 / 6,944 MB`), textures from abandoned city districts stayed protected for 20s instead of freeing room for incoming street/building/foliage textures.
3. **Process-Wide `XMemGetWorkingSetStatistics` Misled the Game's Streamer:**
   - The title was told the whole process's commit (~19 GB) instead of its own allocations, causing erratic streaming decisions.
4. **Unmarked Render Targets & Buffers Spilled to Shared GPU Memory (4.4–5.6 GB):**
   - Without `SetResidencyPriority(HIGH)` on render targets/depth/UAV/card buffers, Windows demoted frame-critical resources into Shared GPU Memory, inflating `proc_private_mb` to 19.5–20.3 GB and triggering 69 Streamline VRAM warnings + 50 emergency reclaims.
5. **Upload Queue Served Re-Checks Ahead of Never-Shown Textures:**
   - While driving, newly visible textures waited behind thousands of already-uploaded textures being re-checked.
6. **Soft vs Hard Page Fault Attribution Bug:**
   - `telemetry.rs` checked `page_faults_s >= 10_000` (which includes write-watch/guard soft faults!) before checking `cpu_submit_ms` / `copy_ms`, misattributing CPU submit stalls as `"paging/page_faults"`.

## 2. V4 Architecture & Switches (All Independently Togglable)
- **Adaptive `RETURNED_IDLE_MS` (`resource.rs`, Commit `79d0973f`):**
  - Scales automatically with DXGI VRAM utilization: `<78% → 20s`, `78–85% → 5s`, `86–91% → 1.5s`, `>=92% → 0ms` (override via `VICTORY_RETURNED_IDLE_MS`).
- **`VICTORY_XMEM_USED=title` (`xmem.rs`, Commit `2553ad5e`, ported from `tapin 5244fd49`):**
  - Reports the title's own physical pages and committed memory to `XMemGetWorkingSetStatistics`.
- **`VICTORY_QUEUE_FRESH_FIRST=1` (`descriptor/host.rs`, Commit `2553ad5e`, ported from `tapin 5244fd49`):**
  - Serves never-shown visible textures first ahead of re-checks of already-uploaded textures.
- **`VICTORY_RESIDENCY_PRIORITY=1` (`host.rs`, `resource.rs`, Commit `2553ad5e`, ported from `tapin 5244fd49`):**
  - Marks render targets, depth buffers, UAV textures, and card buffers `D3D12_RESIDENCY_PRIORITY_HIGH`.
- **`VICTORY_POOL_GATE=0` + `VICTORY_TEXTURE_ROOM_PERCENT=92`:**
  - Removes hard pool-block starvation on 8 GB VRAM while preserving `VICTORY_POOL_FULLEST=1` and 2-block spare cap on `<=9 GiB` GPUs.
- **Shared-GPU-Memory Hysteresis (`residency.rs`, Commit `2644f70d`):**
  - Enters soft pressure when `dxgi_shared_used >= 4,096 MiB` on 16 GB hosts (exits `< 3,584 MiB`), gently trimming idle staging/ahead buffers without ever starving `admit_texture_pass` or triggering 1 Hz cache nuking.
- **CPU & Copy Throughput Switches (Already Present, Enabled in V4 Launchers):**
  - `VICTORY_TEXTURE_LOOK_ONCE=1` (eliminates 16 MB/frame of duplicate whole-texture reads logged in V3)
  - `VICTORY_STAGING_NO_ZERO=1` (skips redundant staging zeroing)
  - `VICTORY_WC_BAR=1` (Resizable BAR direct CPU buffer writes, reducing duplicate System RAM copies & copy passes)
  - `VICTORY_CARD_AWAKE=0` (disables keep-awake compute loop between submissions)
- **Accurate Hard Page Fault Monitoring:**
  - `tools\victory_monitor.ps1` now records real Windows hard page fault counters (`hard_page_reads_s`, `hard_pages_input_s`, `pages_per_sec`) via `Win32_PerfFormattedData_PerfOS_Memory` and cleanly auto-exits via `-StopOnExit`.
