# `rtx5060/` — Organized Project Archive

Every artifact produced across Phases 1–5 is grouped by role and version:

- [`handoff/HANDOFF.md`](handoff/HANDOFF.md) — **Start here.** Master technical brief for continuing V5+.
- [`handoff/PROGRESS.md`](handoff/PROGRESS.md) — Chronological engineering log (Phases 1–5).
- [`handoff/START_PROMPT_FOR_NEXT_AGENT.txt`](handoff/START_PROMPT_FOR_NEXT_AGENT.txt) — Ready-to-use onboarding prompt for a new agent.
- [`docs/`](docs/) — Engineering reports & root-cause analyses separated into `v1/`, `v2/`, `v3/`, `v4/`.
- [`profiles/`](profiles/) — `.cmd` launchers separated into `v1/`, `v2/`, `v3/`, `v4/`, and `v5-draft/`.
- [`patches/`](patches/) — `git format-patch` series separated into `v1/` (10), `v2/` (4), `v3/` (3), `v4/` (3), and `v5/` (6).
- [`benchmarks/`](benchmarks/) — Raw telemetry CSVs separated into `v1/`, `v2/`, `v3/`, `v4/`.
- [`tools/`](tools/) — `victory_monitor.ps1`, `analyze_telemetry.ps1`, `run_benchmark.ps1`, `auto_tune.ps1`.

## Quick Telemetry Analysis Command

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File rtx5060\tools\analyze_telemetry.ps1 `
  -InternalCsv rtx5060\benchmarks\v4\diag_20261130-060210_internal.csv `
  -MonitorCsv  rtx5060\benchmarks\v4\diag_20261130-060210_monitor.csv
```
