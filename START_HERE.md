# START HERE — Project VIctory RTX 5060 Low Memory Fork

> **Repository:** `https://github.com/sxgxvx798/gta6---fork`  
> **Target Machine:** GIGABYTE GAMING A16 3VH — AMD Ryzen 7 260 (Zen 4) · NVIDIA GeForce RTX 5060 Laptop GPU (8 GB VRAM) · 16 GB DDR5-5600 RAM · Windows 11 Pro  
> **Current Code State:** Branch `main` = `v5-compaction` (`5aa2b6f5`, V5.4 code) + complete organized project archive in [`rtx5060/`](rtx5060/)

> **V5 (30.11.2026, cloud):** branch `claude/project-thread-xe12zq` adds V5.5–V5.8 (pool compaction that really moves textures, shadow/write-watch lock trims, tapin WC BAR flicker fix) and launchers in [`rtx5060/profiles/v5/`](rtx5060/profiles/v5/) with `VICTORY_WC_BAR=0`. Reports: [`rtx5060/docs/v5/`](rtx5060/docs/v5/) (`FINAL_REPORT_V5.md` first). **Nothing in V5.5+ is verified in gameplay yet.**

If you are an AI agent or developer taking over this project, **read [`rtx5060/handoff/HANDOFF.md`](rtx5060/handoff/HANDOFF.md) first.**

---

## Repository Structure

```text
.
├── START_HERE.md                 # You are here — project overview & entry point
├── crates/ & apps/               # Full VIctory Rust workspace (V5.4 HEAD @ 5aa2b6f5)
└── rtx5060/                      # All custom RTX 5060 Low-Memory work, cleanly separated
    ├── README.md                 # Detailed directory index
    ├── handoff/                  # Context transfer for the next agent
    │   ├── HANDOFF.md            # Complete technical brief, rules, findings & V5 roadmap
    │   ├── PROGRESS.md           # Full chronological log (Phases 1–5)
    │   └── START_PROMPT_FOR_NEXT_AGENT.txt
    ├── docs/                     # All engineering reports & root-cause analyses
    │   ├── v1/                   # Baseline, memory analysis, V1 benchmarks & changelog
    │   ├── v2/                   # E_INVALIDARG crash analysis, regression & V2 reports
    │   ├── v3/                   # 606k→737k descriptor fix analysis & V3 reports
    │   └── v4/                   # V3 real gameplay analysis, foliage artifact, streaming & V4 reports
    ├── profiles/                 # Launchers (.cmd) separated by version
    │   ├── v1/ .. v4/            # Exact launchers used in V1–V4
    │   └── v5-draft/             # Draft V5 diagnostic launcher (WC_BAR=0, POOL_COMPACT=1)
    ├── patches/                  # Exported git patches cleanly split by phase
    │   ├── v1/                   # 10 patches (base..v1-lowmem)
    │   ├── v2/                   #  4 patches (v1-lowmem..v2-crashfix)
    │   ├── v3/                   #  3 patches (v2-crashfix..v3-descriptors)
    │   ├── v4/                   #  3 patches (v3-descriptors..v4-streaming)
    │   └── v5/                   #  6 patches (v4-streaming..v5-compaction)
    ├── benchmarks/               # Raw telemetry CSVs (V1–V4)
    │   ├── v1/                   # V1 A/B CSVs
    │   ├── v2/                   # V2 A/B matched CSVs vs stock moxya
    │   ├── v3/                   # Real 24.6-min open-world gameplay CSVs (diag_20261130-050842)
    │   └── v4/                   # Real 20.9-min open-world gameplay CSVs (diag_20261130-060210)
    └── tools/                    # Telemetry & benchmark tooling
        ├── victory_monitor.ps1   # External RAM/Commit/Hard-Page-Faults/GPU monitor (-StopOnExit)
        ├── analyze_telemetry.ps1 # One-command analyzer for internal + monitor CSVs
        ├── run_benchmark.ps1     # Automated benchmark runner
        └── auto_tune.ps1         # Auto-tuning helper
```

## Branches & Tags

| Branch | Tag | Commit | Milestone |
|---|---|---|---|
| `base` | — | `49069dfc` | `Leandroazc/Azc-Low-End` upstream base |
| `v1-lowmem` | `v1` | `85abe427` | Telemetry, 16 GB residency, VRAM pool gate, Streamline GC, 4 CPU PRs, ThinLTO |
| `v2-crashfix` | `v2` | `f33692ae` | Fixed `E_INVALIDARG (0x80070057)`, `--no-menu-override`, 1 Hz cache-nuke stutter, `midrange 1154064d` |
| `v3-descriptors` | `v3` | `a4414ab0` | Restored 737,855 NVIDIA title view slots (`null_slot_clips=0`), removed `ullAvailPhys` upload block, terrain UAV fix |
| `v4-streaming` | `v4` | `2644f70d` | `VICTORY_XMEM_USED=title`, `VICTORY_QUEUE_FRESH_FIRST`, `VICTORY_RESIDENCY_PRIORITY`, adaptive eviction, shared-GPU hysteresis |
| `v5-compaction` | `v5.4-wip` | `5aa2b6f5` | Parallel small copies (`c267dc88`), `tapin` texture pool drain & compaction (`VICTORY_POOL_DRAIN/COMPACT`, `drain_moves()`) |
| `main` | — | HEAD | Latest `v5-compaction` source + `rtx5060/` organized project archive |

## Real Open-World Gameplay Progress (V3 → V4 Measured)

| Metric | V3 (24.6 min) | V4 (20.9 min) | Change |
|---|---:|---:|---:|
| Median `rendered_fps` | 8.3 | **10.9** | **+31.3%** |
| Median `displayed_fps` (DLSS FG 2X) | 16.4 | **21.7** | **+32.3%** |
| Median `p95_ms` / `p99_ms` | 184.7 / 186.2 ms | **125.3 / 133.0 ms** | **−32% / −29%** |
| Streamline `>100ms` freeze warnings | 3,546 | **1,647** | **−53.6%** |
| `sl_vram_warns` / emergency `reclaims` | 69 / 58 | **0 / 0** | **−100%** |
| `tex_wait_no_place` | 10,941 | **0** | **−100%** |
| `dxgi_shared_used_mb` (median) | 4,418 MB | **3,917 MB** | **−501 MB** |
| `proc_private_mb` (median) | 18,993 MB | **18,432 MB** | **−561 MB** |
| GPU Temp (median) | 84.6 °C | **75.7 °C** | **−8.9 °C** |
| Crashes / OOM / `null_slot_clips` | 0 / 0 / 0 | **0 / 0 / 0** | Stable |

> **Critical Note for V5:** V4 launchers enabled `VICTORY_WC_BAR=1` without `tapin`'s `7343b3e6` flicker fix, causing whole-screen/ground flickering. Keep `VICTORY_WC_BAR=0` until `7343b3e6` is ported! See [`rtx5060/handoff/HANDOFF.md`](rtx5060/handoff/HANDOFF.md) for the exact V5 priorities.

## Non-Negotiable Constraints
1. Preserve `VICTORY_TRANSLATOR` hash `b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89` (100% existing shader cache compatibility).
2. Keep Cargo builds on `G:`: `$env:CARGO_TARGET_DIR = "G:\gta\VICTORY_5060_DEV\target"`.
3. Never commit proprietary SDK DLLs (`nvidia-sdk/`, `amd-sdk/`), `.exe`/`.pdb` binaries, or game dump files.
