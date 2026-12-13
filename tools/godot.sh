#!/usr/bin/env bash
# Godot runner shared by agents and terminals working on one project.
#   tools/godot.sh --headless --import            (refresh imports / class cache)
#   tools/godot.sh --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
#   tools/godot.sh -- --demo-race                 (windowed)
#   tools/shot.sh <scene> -- <args>               (off-screen renders: see that script)
#
# Concurrency: only the import step is serialized. Concurrent imports corrupt
# .godot/, so imports take an exclusive flock, and every other run first
# re-imports (under the lock) only when a source file is newer than the last
# import, then runs WITHOUT any lock, so runs proceed in parallel.
#
# Audio is OFF by default (dummy driver) so test runs never make sound.
#   CHALEUR_AUDIO=1     hear the game.
#   CHALEUR_ISOLATE=1   run with a private, throwaway user-data dir (XDG_DATA_HOME),
#                       so parallel runs never share saves, settings or test files.
#   GODOT=/path/to/godot overrides the binary (CI).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="${GODOT:-godot}"
LOCK="${TMPDIR:-/tmp}/chaleur-godot.lock"
STAMP="$ROOT/game/.godot/chaleur_import.stamp"
AUDIO=(--audio-driver Dummy)
if [[ "${CHALEUR_AUDIO:-0}" == "1" ]]; then AUDIO=(); fi
RUN=("$GODOT_BIN" --path "$ROOT/game" "${AUDIO[@]}")

is_import_run=0
for arg in "$@"; do
	case "$arg" in
		--import|--editor|-e) is_import_run=1 ;;
	esac
done

# Sources that the import scan must see (new class_name scripts, assets, scenes).
sources_changed() {
	[[ ! -f "$STAMP" ]] && return 0
	[[ -n "$(find "$ROOT/game" -path "$ROOT/game/.godot" -prune -o -newer "$STAMP" -type f \
		\( -name '*.gd' -o -name '*.tscn' -o -name '*.tres' -o -name '*.gdshader' -o -name '*.gdshaderinc' \
		-o -name '*.png' -o -name '*.svg' -o -name '*.jpg' -o -name '*.wav' -o -name '*.ogg' -o -name '*.mp3' \
		-o -name '*.ttf' -o -name '*.otf' -o -name '*.json' -o -name 'project.godot' -o -name '*.cfg' \) \
		-print -quit)" ]]
}

if [[ $is_import_run == 1 ]]; then
	mkdir -p "$(dirname "$STAMP")"
	touch "$STAMP"
	exec flock "$LOCK" "${RUN[@]}" "$@"
fi

if sources_changed; then
	(
		flock 9
		# Another run may have imported while we waited for the lock.
		if sources_changed; then
			mkdir -p "$(dirname "$STAMP")"
			touch "$STAMP" # before importing: edits made during the import re-trigger
			"${RUN[@]}" --headless --import >/dev/null 2>&1 || true
		fi
	) 9>"$LOCK"
fi

if [[ "${CHALEUR_ISOLATE:-0}" == "1" ]]; then
	DATA="$(mktemp -d "${TMPDIR:-/tmp}/chaleur-data.XXXXXX")"
	trap 'rm -rf "$DATA"' EXIT
	status=0
	XDG_DATA_HOME="$DATA" "${RUN[@]}" "$@" || status=$?
	exit $status
fi
exec "${RUN[@]}" "$@"
