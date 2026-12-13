#!/usr/bin/env bash
# Run the GUT suite (optionally a subdir: tools/test.sh core).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIR="res://tests/unit/${1:-}"
"$ROOT/tools/godot.sh" --headless --import >/dev/null 2>&1 || true
"$ROOT/tools/godot.sh" --headless -s addons/gut/gut_cmdln.gd -gdir="$DIR" -ginclude_subdirs -gexit
