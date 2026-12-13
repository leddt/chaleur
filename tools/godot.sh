#!/usr/bin/env bash
# Serialized Godot runner. Several agents/terminals share one project; concurrent
# imports corrupt .godot/. Always run Godot through this script.
#   tools/godot.sh --headless --import            (refresh imports / class cache)
#   tools/godot.sh --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
#   tools/godot.sh -- --demo-race                 (windowed)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOCK="${TMPDIR:-/tmp}/chaleur-godot.lock"
exec flock "$LOCK" godot --path "$ROOT/game" "$@"
