# Phase 4 — Real V3 Gameplay Telemetry Analysis

**Source Data:**
- Internal CSV: `G:\gta\VICTORY_5060_BUILD_V3\logs\diag_20261130-050842_internal.csv` (1,351 rows; 1,307 open-world gameplay rows; 24.6 minutes)
- External Monitor CSV: `G:\gta\VICTORY_5060_BUILD_V3\logs\diag_20261130-050842_monitor.csv` (1,399 rows)
- Runtime Log: `%LOCALAPPDATA%\victory\logs\victory-nvidia-play-20261130-021008-19492.log` (24.7 MB, 85,574 lines)
- Comparison Baseline: V2 21-minute gameplay log (`victory-nvidia-play-20261130-011833-21972.log`)

## 1. Key Measured Metrics (Open-World Gameplay, 1,307 samples)

| Metric | Min | Median | Mean | P95 | Max | Final |
|---|---:|---:|---:|---:|---:|---:|
| `rendered_fps` | 1.6 | **8.3** | 8.4 | 12.8 | 32.0 | 8.5 |
| `displayed_fps` (DLSS FG 2X) | 2.8 | **16.4** | 15.7 | 25.1 | 51.2 | 17.0 |
| `avg_ms` / `median_ms` | 31.3 / 33.1 | **120.4 / 109.5** | 151.5 / 160.2 | 333.8 / 481.0 | 632.5 / 1011.2 | — |
| `p95_ms` / `p99_ms` | 33.9 / 34.2 | **184.7 / 186.2** | 248.5 / 258.2 | 550.4 / 550.8 | 1443.2 / 8924.1 | 300.2 |
| `cpu_submit_ms` | 0.6 | **76.2** | 78.4 | 119.1 | 207.6 | — |
| `copy_ms` / `copy_mb` | 0.3 / 0.0 | **39.0 / 57.9** | 41.3 / 60.5 | 68.5 / 95.0 | 104.1 / 135.7 | — |
| `readback_ms` / `tex_ms` | 0.0 / 0.0 | 9.6 / 2.4 | 9.6 / 3.0 | 14.5 / 5.6 | 26.4 / 27.1 | — |
| `gpu_wait_ms` | 0.0 | **3.8** | 11.9 | 51.8 | 265.1 | — |
| `dxgi_vram_used_mb` / `budget` | 2,748 / 6,760 | **6,797 / 6,944** | 6,688 / 6,944 | **6,933 / 6,966** | **6,984 / 7,131** | 6,910 / 6,966 |
| `dxgi_shared_used_mb` | 564 | **4,418** | 4,482 | **4,982** | **5,606** | 4,853 |
| `proc_private_mb` | 8,910 | **18,993** | 18,828 | 19,570 | **20,279** | 19,481 |
| `proc_ws_mb` | 3,625 | 6,452 | 6,388 | 9,272 | 9,693 | 4,716 |
| `sys_commit_used_mb` | 22,771 | 32,817 | 32,722 | 33,540 | 34,132 | 33,497 |
| `vic_tex_filled_mb` | 1,506 | 2,405 | 2,145 | 2,475 | 2,715 | 1,832 |
| `vic_tex_pool_blocks_mb` / `free_mb` | 1,600 / 28 | **2,880 / 444** | 2,874 / 716 | 2,880 / 1,118 | 2,880 / **1,154** | 2,880 / 1,047 |
| `null_slot_clips` / `max_title_slot` | 0 / 737,178 | **0 / 737,854** | 0 / 737,844 | 0 / 737,854 | 0 / 737,854 | **0 / 737,854** |
| `neutral_standins` | 59,244 | 5,096,688 | 4,643,014 | 8,578,808 | **8,948,045** | **8,948,045** |
| `tex_wait_no_room` / `no_place` | 0 / 0 | 9,851 / 10,941 | 9,664 / 10,807 | 20,021 / 10,941 | **21,519 / 10,941** | 21,519 / 10,941 |
| `tex_evicted` / `tex_returned` | 0 / 0 | 11,428 / 461 | 23,861 / 922 | 49,563 / 2,441 | 49,819 / 2,499 | 49,819 / 2,499 |
| `oom_errors` / `reclaims` / `sl_vram_warns` | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 11.5 / 13.8 | 0 / 57 / 68 | **0 / 58 / 69** | 0 / 58 / 69 |

## 2. V3 vs V2 Comparison

- **Crashes & OOM:** 0 crashes, 0 `E_OUTOFMEMORY` errors (parity with V2).
- **Descriptor Heap Fix Verified:** `null_slot_clips = 0` across all 1,351 seconds (`max_title_slot = 737,854`), confirming V3's NVIDIA 737,855 title-slot restoration completely eliminated the V2 606k descriptor clipping bug.
- **Streamline `>100ms` Warnings:** 3,546 in V3 (24.6 min) vs 2,923 in V2 (21 min) — still bottlenecked by CPU submit time (`cpu_submit_ms = 76.2 ms`, `card_before` copy-out = `57.56 ms/frame`) and VRAM saturation (`6,797 / 6,944 MB`, 69 Streamline VRAM warnings, 50 emergency reclaims).
- **Diagnostic Profile Audit:** V3's `PLAY_DIAGNOSTIC.cmd` did NOT enable D3D12 Debug Layer, but it set `VICTORY_LOG=info` (vs `warn` in `PLAY_STABLE.cmd`), writing 85,574 log lines (24.7 MB) to disk, and launched `victory_monitor.ps1` with `-WaitForProcess` (invalid switch) instead of `-StopOnExit`, leaving an orphan monitor process running after game exit. Both are fixed in V4.
