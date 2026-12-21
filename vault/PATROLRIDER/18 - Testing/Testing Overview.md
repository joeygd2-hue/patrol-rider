# Testing overview

- Strategy and feature × test matrix: `docs/TESTING.md`
- Harness guide: `tests/README.md`
- One command: `tools/check.sh` (Rojo build → strict type check → Lune test suite)

Offline tests execute the real modules in an emulated Roblox (property names and types validated, virtual clock, fake players and remotes). They do **not** cover physics, rendering, audio, layout or real networking; those are listed as in-engine manual checks.
