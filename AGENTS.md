# dui Agent Guide

## Testing Tiers

Keep tests fast and leave CPU headroom for the user's machine.

### 1. While iterating (fast, safe any time)
- `mise run test:unit` — unit tests (~0.2s warm).
- `mise run test:fast` — unit + fixed VOPR + shader check (~1.2s warm, ~3s after edit).
- Single VOPR app or saved scenario: `./build/vopr/vopr <app> [seed]` or `./build/vopr/vopr tests/vopr/saved/<file>.txt`.
- Targeted headless behaviours: `nu tests/behaviours.nu --headless-only --threads 2 <ID>`.
- Quick CPU benchmark: `mise run bench --quick` (~1s).

### 2. When finished / before merging
- `mise run test` — unit, fixed VOPR, GPU, shaders, and video (~3s warm, ~5s after edit).
- `mise run e2e` — 17 scripted parts + 33 screenshot diffs (~2.3s warm).
- `mise run e2e:behaviours:fast` — all headless-eligible behaviours (~1.6s warm).
- When running VOPR or `same` while other agents or user apps are active, cap workers with `VOPR_WORKERS=4` (or `taskpolicy -b`).

### 3. Do NOT run locally unless explicitly asked
- `mise run vopr` (soaks) and `mise run stress` (GPU fuzzing) — bug-hunting only; when asked, bound duration and cap workers (`VOPR_WORKERS=4`).
- `mise run test:linux`, `mise run test:windows`, `mise run e2e:behaviours:linux` — heavy Docker/UTM VMs; Blacksmith CI runs Linux and Windows automatically on push/PR. Nothing runs macOS but you: do tier 2 before every merge.
- `mise run e2e:behaviours` (full rendered) and `mise run e2e:behaviours:vm` (8 GB Tart VM) — only on explicit request or final pre-merge check.
- `mise run e2e:a11y` — opens a visible window on the user's desktop.
- `mise run bench` (full) — requires a quiet machine.

## Conventions
- Write scripts in Nushell (`nu`), not bash.
- Never open visible windows on the desktop; use headless/hidden modes or Tart (`--no-graphics`).
- Commit messages are one line, at most 80 characters.
