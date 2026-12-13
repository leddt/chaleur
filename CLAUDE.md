# Chaleur v2

Godot 4.7 rewrite of the Heat board game adaptation (v1: /home/david/code/heat, read-only).
- Read `docs/DESIGN.md` first: architecture, binding rules decisions, module contracts.
- Rules spec: `docs/audit/rules-core.md`, `docs/audit/rules-garage.md` (PDFs: /home/david/code/heat/ht_rules_EN.pdf, ht_rules_advanced_EN.pdf).
- Run Godot ONLY via `tools/godot.sh` (serialized with flock). Tests: `tools/test.sh [area]`.
- Player-facing text is French and lives in `game/ui/text/`. Code/comments in English.
- `game/core/` is pure logic: no Nodes, no disk, no dependency on other folders.
