#!/usr/bin/env bash
# Run the GUT suite (optionally a subdir: tools/test.sh core). Each run gets a
# private user-data dir, so several suites can run in parallel.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIR="res://tests/unit/${1:-}"
CHALEUR_ISOLATE=1 "$ROOT/tools/godot.sh" --headless -s addons/gut/gut_cmdln.gd -gdir="$DIR" -ginclude_subdirs -gexit
