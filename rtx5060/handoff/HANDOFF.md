# HANDOFF — Project VIctory RTX 5060 Low Memory (GTA VI on 16 GB RAM / 8 GB VRAM)

> **Location:** `G:\gta\fork\HANDOFF.md`  
> **Snapshot Date:** 2026-11-30 22:35 MSK  
> **Current Git Branch & HEAD:** `victory-5060-v5` @ `5aa2b6f5` (clean working tree)  
> **Purpose:** Complete, verified technical handoff covering all work from V1 through V5.4 so the next agent can continue immediately without repeating past mistakes or losing any context.

---

## 1. Mission & Exact Target Hardware

- **Goal:** Build a crash-free, visually correct, high-FPS custom fork of **VIctory** (`victory.exe`) for GTA VI Xbox Series build (`G:\gta\GTA6.Xbox.v1.0.2.1-CYBERLEEK\game_scarlett_master.exe`) tuned for an 8 GB VRAM / 16 GB RAM laptop.
- **Target Machine:**
  - Laptop: **GIGABYTE GAMING A16 3VH**
  - CPU: **AMD Ryzen 7 260** (8C/16T Zen 4 — build with `RUSTFLAGS="-C target-cpu=znver4"`)
  - GPU: **NVIDIA GeForce RTX 5060 Laptop GPU** (**8,151 MiB GDDR7**, Windows DXGI VRAM budget ~**6,944–7,131 MiB**, NVIDIA driver **621.40**)
  - RAM: **16 GB DDR5-5600** (15.26 GiB usable), **32 GB pagefile on `G:`**, **Windows 11 Pro x64 (`10.0.26200`)**, **Memory Compression ON**
- **Strict Priority Order:**
  1. **Visual correctness** (no screen flicker, no solid black/missing textures, no opaque grey angular triangles on trees/bushes/particles)
  2. **Smooth texture streaming while driving** in open world
  3. **Zero crashes** (zero `E_INVALIDARG`, zero `E_OUTOFMEMORY`, zero device removal)
  4. **Eliminate frequent freezes** (`>100ms` / P99 spikes)
  5. **Maximize real rendered FPS** (`rendered_fps`, not just FG multiplier)
  6. **Balanced 16 GB RAM & 8 GB VRAM usage** (no 1 Hz cache nuking like V1, no unbounded 19–20 GB RAM / 100% VRAM spillover like V3)
  - Preserve **DLSS Frame Generation 2X & 3X** (Blackwell RTX 50-series) and **FSR3 fallback**.

---

## 2. Hard Rules & Non-Negotiable Constraints

1. **NEVER modify:**
   - Original stock build: `G:\gta\moxya`
   - Completed build folders: `G:\gta\VICTORY_5060_BUILD` (V1), `G:\gta\VICTORY_5060_BUILD_V2` (V2), `G:\gta\VICTORY_5060_BUILD_V3` (V3), `G:\gta\VICTORY_5060_BUILD_V4` (V4)
   - Game dump (`G:\gta\GTA6.Xbox.v1.0.2.1-CYBERLEEK`), saves, F1 settings (`%LOCALAPPDATA%\victory\victory-settings.txt`), Windows OS settings
   - Existing shader cache: **`%LOCALAPPDATA%\VIctory\cache-lowend`** (~46 minutes to recompile!)
2. **Shader Translator Hash Parity (CRITICAL):**
   - `VICTORY_TRANSLATOR` hash inside every `victory.exe` MUST remain:
     `b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89`
   - Verify after EVERY build:
     ```powershell
     [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes("...\victory.exe")).Contains("b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89")
     ```
   - Only if a shader translator change is strictly proven necessary for graphics correctness may you create a **separate experimental build with a separate `VICTORY_CACHE_DIR`**.
3. **Engineering Hygiene:**
   - Always keep Cargo build artifacts on `G:`: `$env:CARGO_TARGET_DIR = "G:\gta\VICTORY_5060_DEV\target"`
   - Never run two `victory.exe` processes simultaneously.
   - Never treat main-menu runs as proof of open-world gameplay performance. Always compare matched settings (same `--res`, `--dlss`, `--framegen`, `--fps`, `--no-menu-override`, `VICTORY_LOG=warn`).
   - Keep experimental optimizations togglable via `VICTORY_*` env vars and isolated in small commits.
   - Never confuse `PROCESS_MEMORY_COUNTERS_EX::PageFaultCount` (soft + hard faults, includes normal write-watch/guard faults) with real hard page faults (`\Memory\Page Reads/sec`, `\Memory\Pages Input/sec`).

---

## 3. Complete Directory, Branch & Remote Map

### Paths on Disk
| Path | Status / Contents |
|---|---|
| `G:\gta\VICTORY_5060_DEV\victory-src` | Main Git repo (base: `Leandroazc/Azc-Low-End @ 49069dfc`) |
| `G:\gta\VICTORY_5060_DEV\target` | Cargo target dir on `G:` |
| `G:\gta\VICTORY_5060_DEV\PROGRESS.md` | Full chronological log of Phases 1–5 |
| `G:\gta\VICTORY_5060_DEV\victory_v5.4.exe` | Latest V5.4 Release binary (SHA-256 `6543567D...E6E411F`, `VICTORY_TRANSLATOR` parity = **`True`**) — **NOT YET packaged into `G:\gta\VICTORY_5060_BUILD_V5\`!** |
| `G:\gta\moxya` | Original stock reference build (DO NOT MODIFY) |
| `G:\gta\VICTORY_5060_BUILD` | V1 release (`victory-5060-lowmem @ 85abe427`) |
| `G:\gta\VICTORY_5060_BUILD_V2` | V2 release + diag + reports (`victory-5060-v2 @ f33692ae`) |
| `G:\gta\VICTORY_5060_BUILD_V3` | V3 release + diag + **24.6-min real gameplay CSV/logs** (`victory-5060-v3 @ a4414ab0`) |
| `G:\gta\VICTORY_5060_BUILD_V4` | V4 release + diag + **20.9-min real gameplay CSV/logs** (`victory-5060-v4 @ 2644f70d`) |
| `%LOCALAPPDATA%\victory\logs\` | Runtime `victory-nvidia-play-*.log` and crash logs |
| `%LOCALAPPDATA%\VIctory\cache-lowend` | Shared precompiled shader cache (DO NOT INVALIDATE) |

### Git Branches in `G:\gta\VICTORY_5060_DEV\victory-src`
- `main` (`49069dfc`): `Leandroazc/Azc-Low-End` base
- `victory-5060-lowmem` (`85abe427`): V1 (10 commits)
- `victory-5060-v2` (`f33692ae`): V2 (+4 commits)
- `victory-5060-v3` (`a4414ab0`): V3 (+3 commits)
- `victory-5060-v4` (`2644f70d`): V4 (+3 commits)
- **`victory-5060-v5` (`5aa2b6f5`, ACTIVE HEAD)**: V5 (+6 commits, work in progress)

### Configured Git Remotes (Already Fetched Locally)
- `origin`: `Leandroazc/Azc-Low-End`
- `trustno1`: `trustno1-coder/VIctory-NVIDIA` (has Nov 29 CPU perf PRs: `#2530`, `#2509`, `#2604`, `#2607`, `#2814`, `#2854`, `#2834`, `#2971`, `#2116`)
- `tapin`: `crbns/victory-tapin` (built specifically for 8 GB VRAM cards! Key commits: `7343b3e6` **WC BAR flicker fix**, `5244fd49` r21 8 GB memory stack, `1dbb8f85` r24 texture correctness + fast paths, `3dba942c` r35 pool compaction + `VICTORY_TEXTURE_SAFE_SHOW` + `VICTORY_TEXTURE_RESCUE` + `VICTORY_FILL_TITLE_FAST` + `VICTORY_CARD_STEPS_FAST` + `VICTORY_AMBIENT_FAST`)
- `midrange`: `sh4rron/VIctory-Midrange` (`cbb78916` 64-shard write-watch + barrier coalescing; `1154064d` already ported in V2)
- `upstream`: `Marvisak/VIctory`
- `skornuta`, `zeitad`, `brport`, `fxceless`, `moxya`, `vilocity`, `anyxbox`, `unified`, `megafork`, `lowvi`

---

## 4. Full History & Lessons Learned (DO NOT REPEAT THESE ERRORS)

### V1 (`victory-5060-lowmem`, 10 commits: `05078ecd..85abe427`)
- Added `telemetry.rs` CSV logger, 16 GB `residency.rs`, VRAM pool gate, Streamline GC proxy + `eWarnOutOfVRAM (39)`, 4 `trustno1` CPU patches (`VICTORY_SMALL_COPY`, `VICTORY_REFUSED_KEEP`, coalesce written pages, skip texture journal), ThinLTO + Zen 4, `send::SPARE`/`ahead` caps.
- **Errors discovered in gameplay:**
  1. 2 crashes (`a host state prelude did not record (0x80070057 E_INVALIDARG)`) because `resource.rs` fell back to `CreateCommittedResource` when `pool::waits()` was true, and `host.rs`/`texture.rs` emitted `D3D12_RESOURCE_BARRIER_TYPE_ALIASING` on committed textures.
  2. `--no-menu-override` was lost across the 10-second warmup restart (`play.rs::restart_args`).
  3. 957 `>100ms` freezes caused by `enter_phys=3584 MiB` keeping `pressured=true` 100% of gameplay and nuking staging/ahead/SPARE caches every 1 second.

### V2 (`victory-5060-v2`, +4 commits: `89d70ee3..f33692ae`)
- Fixed `E_INVALIDARG` (`pool::is_pooled()`, `pool::waits()`, `BlockGrowth::Deferred`), fixed `--no-menu-override` persistence, replaced 1 Hz cache nuking with two-tier hysteresis + warm reserves + 15s cooldown + `DLSSG_RETAIN_RESOURCES_WHEN_OFF=1`, ported `midrange 1154064d` (`VICTORY_FRONT_SIFT`, `VICTORY_FLUSH_SIFT`, `VICTORY_COMING_AT_SUBMIT`).
- **21-min gameplay result (`victory-nvidia-play-20261130-011833-21972.log`):** **0 crashes**, but 2,923 `>100ms` stalls and solid black/flickering textures.

### V3 (`victory-5060-v3`, +3 commits: `a1321c66..a4414ab0`)
- Root-caused V2's black textures: `4817e3b9` had raised `PORTABLE_DYNAMIC_DEFAULT` to `393,216`, shrinking NVIDIA title view slots from `737,855` to `606,783` and clipping 130,395 active slots to NULL. Restored `DYNAMIC = 262,144` (`737,855` title slots).
- Removed `ullAvailPhys` blocking from `admit_texture_pass`/`allow_staging_growth`/`critical_commit` (on Windows 11 with Memory Compression ON, `ullAvailPhys` normally sits at 200–600 MiB even with 20+ GiB free commit).
- Ported `71add4c9` (LUT clash), `837b4881` + `2ca4dd49` (`VICTORY_HOLD_UNTIL_READY=1` + 20s `RETURNED_IDLE_MS`), `cf338eab` (`try_lock`), `cfa18bfb` (`VICTORY_UNORDERED_NOW_KB=1024`), and V3 telemetry (`null_slot_clips`, `max_title_slot`, `neutral_standins`, `tex_evicted/returned/wait_no_room/wait_no_place`).
- **24.6-min gameplay result (`G:\gta\VICTORY_5060_BUILD_V3\logs\diag_20261130-050842_internal.csv`):**
  - 0 crashes, 0 OOM, `null_slot_clips = 0` (`max_title_slot = 737,854`).
  - **Problems:** Trees/bushes & particles rendered as huge opaque grey angular triangles (`neutral()` had `RGBA = 0x80, 0x80, 0x80, 0x80`, alpha = `0.502 > 0.5`, fired 8,948,045 times!); driving streaming starved (`tex_wait_no_room = 21,519`, `tex_wait_no_place = 10,941` due to `VICTORY_POOL_GATE=1` + `VICTORY_TEXTURE_ROOM_PERCENT=85` + rigid 20s `RETURNED_IDLE_MS`); VRAM 99.5% full (`6,797/6,944 MB`), Shared GPU spilled to `4.4–5.6 GB`, `proc_private_mb = 19.0–20.3 GB`, 69 Streamline VRAM warns, 58 emergency reclaims, `rendered_fps = 8.3`.

### V4 (`victory-5060-v4`, +3 commits: `79d0973f..2644f70d`)
- **`79d0973f`:** `VICTORY_NEUTRAL_ALPHA=0` default (transparent neutral stand-in) + adaptive `RETURNED_IDLE_MS` (`20s → 5s → 1.5s → 0ms` at `<78% / 78% / 86% / >=92%`).
- **`2553ad5e`:** Ported from `tapin 5244fd49`: `VICTORY_XMEM_USED=title`, `VICTORY_QUEUE_FRESH_FIRST=1`, `VICTORY_RESIDENCY_PRIORITY=1`.
- **`2644f70d`:** DXGI Shared GPU Memory soft-pressure hysteresis (`4096/3584 MiB`) in `residency.rs`, fixed stall attribution order in `telemetry.rs`, added real hard page fault counters (`hard_page_reads_s`, `hard_pages_input_s`) & `-StopOnExit` in `victory_monitor.ps1`.
- **20.9-min gameplay result (`G:\gta\VICTORY_5060_BUILD_V4\logs\diag_20261130-060210_internal.csv`):**
  - Huge telemetry wins: `rendered_fps` `8.3 → 10.9` (+31%), `displayed_fps` `16.4 → 21.7` (+32%), `p95` `184.7 → 125.3 ms` (−32%), `>100ms` warns `3,546 → 1,647` (−54%), `sl_vram_warns` `69 → 0`, `reclaims` `58 → 0`, `tex_wait_no_place` `10,941 → 0`, `shared_gpu` `4,418 → 3,917 MB` (−501 MB), `proc_private_mb` `18,993 → 18,432 MB` (−561 MB), `gpu_temp` `84.6 → 75.7 °C` (−8.9 °C), 0 crashes.
  - **CRITICAL VISUAL BUG IN V4 (User reported: "просто все изображение мерцало" — whole-screen flickering!):**
    - **ROOT CAUSE #1 (MISSED BY V5.1!):** V4 launchers enabled **`VICTORY_WC_BAR=1`** WITHOUT porting `tapin`'s **`7343b3e6` (`WC BAR flicker fix`)**! In `tapin`'s own `docs/tapin-memory.md`: *"The first version [of `VICTORY_WC_BAR`] flickered (the ground 'discoed', a head's vertices pulled to one point): about 3,200 small buffers that shaders write were left on the card, and refreshes of the title's 64 KiB pages wrote stale bytes over them."* **NEVER enable `VICTORY_WC_BAR=1` unless `tapin 7343b3e6` is ported first!**
    - **ROOT CAUSE #2:** `VICTORY_NEUTRAL_ALPHA=0` with `8.7 million` `neutral_standins` (because `tex_wait_no_room` was still `19,747` due to 545 MB pool fragmentation) caused waiting alpha-tested/blended surfaces to toggle visible/invisible repeatedly.

### V5 (`victory-5060-v5`, +6 commits: `c717734a..5aa2b6f5` — CURRENT WORK IN PROGRESS)
Another agent already made 6 commits on `victory-5060-v5` (all 582/582 tests pass, `victory_v5.4.exe` built with `VICTORY_TRANSLATOR` parity = **`True`**):
1. **`c717734a` (V5.1):** Set `VICTORY_POOL_GATE=0` by default, reverted `VICTORY_NEUTRAL_ALPHA` default back to `128`, raised adaptive `RETURNED_IDLE_MS` thresholds to `95% / 90% / 83%`.
   - **NOTE TO NEXT AGENT:** Because `VICTORY_NEUTRAL_ALPHA` was reverted to `128` without isolating `VICTORY_WC_BAR=1`, **check whether opaque grey foliage/particle triangles return when `VICTORY_NEUTRAL_ALPHA=128`!** Once `VICTORY_WC_BAR=0` (or `7343b3e6` is ported) AND `VICTORY_POOL_COMPACT=1` eliminates `tex_wait_no_room`, test `VICTORY_NEUTRAL_ALPHA=0` vs `128` cleanly with `VICTORY_WC_BAR=0`!
2. **`c7e6a88a` (V5.2):** Ported `trustno1 c267dc88` (`PR #2509` — parallelize 64+ small buffer copy runs in `host/send.rs` & `shadow.rs`).
3. **`fe5281eb`:** Fixed unit tests (`neutral_alpha=128` expectation) and guarded `wide_each` against `n=0`.
4. **`6d574cd1` (V5.3):** Ported `tapin 3dba942c` texture pool drain & compaction (`VICTORY_POOL_DRAIN=1`, `VICTORY_POOL_COMPACT=1`, `VICTORY_POOL_HEADROOM_MB`, `VICTORY_POOL_DRAIN_PCT`, `VICTORY_POOL_DRAIN_MB`, `DRAIN[8]` stats) into `pool.rs`.
5. **`325e187a`:** Added `pool::tracking()` and `pool::moving(hot_too)` API in `pool.rs`.
6. **`5aa2b6f5` (V5.4):** Ported `resource::drain_moves()` + `pool::cold_frames()` (`VICTORY_COLD_FRAMES`) and hooked `resource::drain_moves()` into `host::sweep()` once per second.

### IMPORTANT: State of the 07:43 Test Run of `victory_v5.4.exe`
- `%LOCALAPPDATA%\victory\logs\victory-nvidia-play-20261130-043648-22004.log` (7 MB, ~7 min, 0 crashes, 630 `>100ms` warns) ran `victory_v5.4.exe` directly via F1 defaults (`--res 1440`, `VICTORY_TEXTURE_ROOM_PERCENT=80`, **`VICTORY_POOL_COMPACT` OFF**, **`VICTORY_POOL_DRAIN` OFF**, **`VICTORY_XMEM_USED` OFF**, **`VICTORY_RESIDENCY_PRIORITY` OFF**, **`VICTORY_QUEUE_FRESH_FIRST` OFF**, no `VICTORY_TELEMETRY_CSV`).
- **So V5.4's new compaction (`VICTORY_POOL_COMPACT=1`) has NOT yet been tested in real gameplay or packaged into `G:\gta\VICTORY_5060_BUILD_V5\`!**

---

## 5. Measured V3 vs V4 Open-World Gameplay Comparison

| Metric (Open-World Gameplay) | V3 (24.6 min) | **V4 (20.9 min)** | Delta |
|---|---:|---:|---:|
| Rendered FPS (median) | 8.3 | **10.9** | **+31.3%** |
| Displayed FPS w/ DLSS FG 2X (median) | 16.4 | **21.7** | **+32.3%** |
| `p95_ms` / `p99_ms` (median) | 184.7 / 186.2 ms | **125.3 / 133.0 ms** | **−32% / −29%** |
| Streamline `>100ms` freeze warnings | 3,546 | **1,647** | **−53.6%** |
| `cpu_submit_ms` / `copy_ms` (median) | 76.2 / 39.0 ms | **63.5 / 29.4 ms** | **−17% / −25%** |
| `gpu_wait_ms` (median) | 3.8 ms | **1.0 ms** | **−73.7%** |
| `sl_vram_warns` / emergency `reclaims` | 69 / 58 | **0 / 0** | **−100%** |
| `tex_wait_no_place` / `tex_wait_no_room` | 10,941 / 21,519 | **0 / 19,747** | `no_place` fixed; `no_room` needs compaction |
| `dxgi_vram_used_mb` / `budget` (median) | 6,797 / 6,944 MB | **6,842 / 6,978 MB** | stayed under budget |
| `dxgi_shared_used_mb` (med / max) | 4,418 / 5,606 MB | **3,917 / 5,027 MB** | **−501 / −579 MB** |
| `proc_private_mb` (med / max) | 18,993 / 20,279 MB | **18,432 / 19,799 MB** | **−561 / −480 MB** |
| `sys_phys_avail_mb` (median) | 634 MB | **1,466 MB** | **+832 MB free RAM** |
| `vic_tex_filled_mb` / `pool_blocks_mb` | 2,405 / 2,880 MB | **2,841 / 3,392 MB** | **545 MB fragmented free in blocks!** |
| Real `hard_page_reads_s` (med / P95 / max) | N/A | **11 / 1,137 / 12,839** | newly measured in V4 monitor |
| GPU Util% / Temp (median) | 85% / 84.6 °C | **38% / 75.7 °C** | **100% CPU-bound!** |
| Crashes / OOM / `null_slot_clips` | 0 / 0 / 0 | **0 / 0 / 0** | Rock-solid |

---

## 6. Exact Priority Roadmap for Next Agent (Completing V5)

1. **Audit V5.4 (`5aa2b6f5`) Pool Compaction & Flicker Root Causes FIRST:**
   - **Disable `VICTORY_WC_BAR=0`** in all V5 launchers (OR port `tapin 7343b3e6`'s small-shader-buffer flicker fix before ever enabling `VICTORY_WC_BAR=1`!). This was the true root cause of V4's whole-screen/ground flickering!
   - **Verify `resource::drain_moves()` (`5aa2b6f5`) thoroughly:** check whether clearing `host.made` and unstaging textures in `drain_moves()` causes any descriptor race, black frame, or `E_INVALIDARG` when `VICTORY_POOL_COMPACT=1` is enabled (check `tapin 3dba942c`'s `VICTORY_TEXTURE_SAFE_SHOW` + `VICTORY_POOL_BURST_HOLD` + `VICTORY_POOL_SPARE_BLOCKS=4`!).
   - **Solve foliage/particle opaque triangles cleanly without flicker:** once `VICTORY_WC_BAR=0` stops whole-screen flicker and `VICTORY_POOL_COMPACT=1` eliminates the 545 MB fragmentation + `tex_wait_no_room` starvation, A/B test `VICTORY_NEUTRAL_ALPHA=0` vs `128` (keep `VICTORY_NEUTRAL_ALPHA` easy to toggle in launchers).

2. **Attack the #1 Performance Bottleneck — CPU Submit & Buffer Copy (`cpu_submit_ms = 63.5 ms`, `copy_ms = 29.4 ms`, `gpu_util = 38%`):**
   - Port remaining high-impact CPU PRs already fetched in local remotes:
     - `trustno1/main`:
       - `1ae4ca89` (`PR #2530`): `shadow: avoid redundant locks, wide_each allocs, and per-page dirty/counter churn in refresh hot path`
       - `d3035ad9` (`PR #2604`): `perf(watch): single-pass ask_once with hoisted OWNED/tell_watch and KEPT fast-path skips`
       - `f366c825` (`PR #2814`): `gpu(watch): spin-backoff before yielding in fault-ask open wait`
       - `2a5b86ad` (`PR #2854`): `GPU: bound split write-watch retries to their merged range`
       - `d052b34d` (`PR #2607`): `gpu: compact unpublished RemapQueue bursts and advance cursor on empty refreshes`
     - `midrange cbb78916`: 64-shard write-watch journal + barrier coalescing on host list.
     - `tapin 3dba942c`: `VICTORY_FILL_TITLE_FAST`, `VICTORY_CARD_STEPS_FAST`, `VICTORY_AMBIENT_FAST`, `VICTORY_QUEUE_SCAN_CHUNK`.
   - Note: `c267dc88` (`PR #2509`), `36c23d49` (`PR #2116`), `897b0f92` (`PR #2834`), `9780f5c4` (`PR #2971`), `06ff01a6` are **ALREADY ported**.

3. **Package Complete V5 Release into `G:\gta\VICTORY_5060_BUILD_V5\`:**
   - Release (`victory.exe` + `victory.pdb`) + Diagnostics (`victory_diag.exe` + `victory_diag.pdb`) — verify `VICTORY_TRANSLATOR` hash parity (`True`) on BOTH!
   - Launchers (`PLAY_STABLE.cmd`, `PLAY_PERFORMANCE.cmd`, `PLAY_DLSS_3X.cmd`, `PLAY_FSR3_FALLBACK.cmd`, `PLAY_DIAGNOSTIC.cmd`) with `VICTORY_POOL_COMPACT=1`, `VICTORY_POOL_DRAIN=1`, `VICTORY_POOL_FULLEST=1`, `VICTORY_POOL_GATE=0`, `VICTORY_WC_BAR=0` (until `7343b3e6` is ported), `VICTORY_XMEM_USED=title`, `VICTORY_QUEUE_FRESH_FIRST=1`, `VICTORY_RESIDENCY_PRIORITY=1`, `VICTORY_TEXTURE_LOOK_ONCE=1`, `VICTORY_STAGING_NO_ZERO=1`, `VICTORY_CARD_AWAKE=0`, `VICTORY_LOG=warn`, `--no-menu-override`.
   - Copy `nvidia-sdk`, `amd-sdk`, upgraded `tools\victory_monitor.ps1` (with `hard_page_reads_s` & `-StopOnExit`), exported git patches, and V5 engineering reports.

---

## 7. Quick Build & Verify Commands

```powershell
# Repo & target setup (always keep Cargo target on G:)
$env:CARGO_TARGET_DIR = "G:\gta\VICTORY_5060_DEV\target"
Set-Location G:\gta\VICTORY_5060_DEV\victory-src

# Run unit tests
cargo test -p victory-gpu --lib

# Build Release (Zen 4 + ThinLTO)
$env:RUSTFLAGS = "-C target-cpu=znver4"
$env:CARGO_PROFILE_RELEASE_LTO = "thin"
$env:CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1"
cargo build --release --bin victory

# Build Diagnostics (PDB + diagnostics feature)
cargo build --profile diag -p victory --features diagnostics

# Verify shader cache compatibility (MUST print True!)
[System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes("G:\gta\VICTORY_5060_DEV\target\release\victory.exe")).Contains("b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89")
```
