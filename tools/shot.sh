#!/usr/bin/env bash
# Off-screen render of a scene (screenshots, visual checks, perf) at 1280x720,
# silent, with a throwaway user-data dir. Uses the GPU through a headless
# gamescope when available (~8x faster than software GL), else xvfb + llvmpipe.
#   tools/shot.sh res://presentation/board/board_demo_look.tscn -- --out=/abs/dir
#   tools/shot.sh "" -- --scenario=corner_reveal --shots=/abs/dir   (main scene)
#   CHALEUR_SOFTWARE=1 tools/shot.sh ...     force xvfb (e.g. to compare renders)
#   CHALEUR_SHOT_SIZE=1920x1080 tools/shot.sh ...
# Nothing is shown on the desktop in either mode.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SIZE="${CHALEUR_SHOT_SIZE:-1280x720}"
W="${SIZE%x*}"
H="${SIZE#*x}"
SCENE="${1:-}"
shift || true
ARGS=(--rendering-driver opengl3 --resolution "${W}x${H}")
if [[ -n "$SCENE" ]]; then ARGS+=("$SCENE"); fi
export CHALEUR_ISOLATE="${CHALEUR_ISOLATE:-1}"

if [[ "${CHALEUR_SOFTWARE:-0}" != "1" ]] && command -v gamescope >/dev/null && [[ -e /dev/dri/renderD128 ]]; then
	# gamescope prints harmless Vulkan/Xwayland noise on stderr; keep only Godot's lines.
	gamescope --backend headless -W "$W" -H "$H" -w "$W" -h "$H" -- \
		"$ROOT/tools/godot.sh" "${ARGS[@]}" "$@" 2> >(grep -vE '^\[gamescope\]|^\(EE\)|^Errors from xkbcomp|xkbcomp|^> Warning|NVVM|^vulkan|^wlserver|^xwm|^\s*$' >&2)
	exit $?
fi
exec xvfb-run -a -s "-screen 0 ${W}x${H}x24" "$ROOT/tools/godot.sh" "${ARGS[@]}" "$@"
