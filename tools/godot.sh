#!/usr/bin/env bash
# Serialized Godot runner. Several agents/terminals share one project; concurrent
# imports corrupt .godot/. Always run Godot through this script.
#   tools/godot.sh --headless --import            (refresh imports / class cache)
#   tools/godot.sh --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
#   tools/godot.sh -- --demo-race                 (windowed)
# Audio is OFF by default (dummy audio driver) so test runs never make sound.
# Set CHALEUR_AUDIO=1 to hear the game. GODOT=/path/to/godot overrides the binary (CI).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOCK="${TMPDIR:-/tmp}/chaleur-godot.lock"
AUDIO=(--audio-driver Dummy)
if [[ "${CHALEUR_AUDIO:-0}" == "1" ]]; then AUDIO=(); fi
exec flock "$LOCK" "${GODOT:-godot}" --path "$ROOT/game" "${AUDIO[@]}" "$@"
