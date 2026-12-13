#!/usr/bin/env bash
# Smoke-run an exported build headless and silent: an all-bot demo race for a
# while, failing on script/load errors or an early crash.
#   tools/smoke.sh [build/linux/Chaleur.x86_64] [seconds=20]
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="${1:-$ROOT/build/linux/Chaleur.x86_64}"
SECONDS_TO_RUN="${2:-20}"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT
if [[ ! -x "$BIN" ]]; then
	echo "smoke: $BIN not found or not executable" >&2
	exit 1
fi
LINEBUF=()
if command -v stdbuf >/dev/null; then LINEBUF=(stdbuf -oL); fi
# Normal pacing: exercises the animated race for the whole window.
timeout "$SECONDS_TO_RUN" "${LINEBUF[@]}" "$BIN" --headless --audio-driver Dummy \
	-- --demo-race=7 --bots=3 --laps=1 >"$LOG" 2>&1
code=$?
if grep -nE "^ERROR:|SCRIPT ERROR|Parse Error|Failed to load|Cannot open file|Failed loading resource" "$LOG" >&2; then
	echo "smoke: errors in output (exit $code)" >&2
	exit 1
fi
# 124 = still running when the timeout hit (expected); 0 = clean quit.
if [[ $code -ne 124 && $code -ne 0 ]]; then
	tail -n 40 "$LOG" >&2
	echo "smoke: build exited with code $code" >&2
	exit 1
fi
if ! grep -m1 "Race demo" "$LOG"; then
	echo "smoke: the demo race never started" >&2
	exit 1
fi
echo "smoke: OK ($BIN, exit $code after ≤${SECONDS_TO_RUN}s)"
