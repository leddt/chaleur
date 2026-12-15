# Chaleur v2

Godot 4.7 rewrite of the Heat board game adaptation (v1: /home/david/code/heat, read-only).
- Read `docs/DESIGN.md` first: architecture, binding rules decisions, module contracts.
- Rules spec: `docs/audit/rules-core.md`, `docs/audit/rules-garage.md` (PDFs: /home/david/code/heat/ht_rules_EN.pdf, ht_rules_advanced_EN.pdf).
- Run Godot ONLY via `tools/godot.sh` (imports serialized, silent; never `godot` directly), renders via `tools/shot.sh`. Tests: `tools/test.sh [area]`.
- Player-facing text is French and lives in `game/ui/text/`. Code/comments in English.
- `game/core/` is pure logic: no Nodes, no disk, no dependency on other folders.

## Validation
- Logic: `tools/test.sh <area>` (a folder of `game/tests/unit/`: core, session, scenarios, race…); the full suite (~2 min) before handing over.
- Visuals: `tools/shot.sh "" -- --scenario=<name>[,<name>…] --shots=/abs/dir` opens the real screen at a precise race moment in ~2-5 s (`--scenario-list` for the names: plan_2p, reveal_2p, react_slipstream, discard_step, corner_penalty, spin_out, garage_draft, hotseat_handoff, six_cars_midrace, final_lap, podium, user_track; `game/session/scenarios/README.md`). Board / kit / screens / editor: their shot drivers (`docs/BUILD.md` "Screenshots"). Then LOOK at the PNGs.
- Never play full demo races (`--demo-race`) to validate: they take minutes. Missing moment? Add a scenario.
- Test and shot runs use a private user-data dir each: run them in parallel freely; they never touch the player's data.
