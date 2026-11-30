# RTX 5060 low-memory fork: Strategy B (V5B)

This branch (`victory-5060-v5b`) is trustno1-coder/VIctory-NVIDIA v2026.11.30.03 (`e1251c31`) plus the
RTX 5060 fork's 16 GB RAM / 8 GB VRAM fixes. It is experimental and does not replace V2/V4/V5.

- What was ported and why, build steps, isolation and test plan: [docs/v5b/STRATEGY_B.md](docs/v5b/STRATEGY_B.md) (Russian).
- Launchers: `profiles/v5b/*.cmd`. Use only these: they name their own shader cache (`cache-strategyB`) and keep
  their own settings and a copy of the saves. The base's own `Play-*.cmd` share `%LOCALAPPDATA%\victory`.
- Translator hash of this branch: `7ff85b12936e93f69f07941fe030b7a316b1232d759aaa2e34b8644d6964148f`
  (main line: `b1d978cb...c89`).
