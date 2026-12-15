#!/usr/bin/env bash
# Off-screen render of a scene (screenshots, visual checks, perf) at 1280x720,
# silent, with a throwaway user-data dir. Uses the GPU through a headless
# gamescope when available (~8x faster than software GL), else xvfb + llvmpipe.
#   tools/shot.sh res://presentation/board/board_demo_look.tscn -- --out=/abs/dir
#   tools/shot.sh "" -- --scenario=corner_penalty --shots=/abs/dir   (main scene, see session/scenarios)
#   CHALEUR_SOFTWARE=1 tools/shot.sh ...     force xvfb (e.g. to compare renders)
#   CHALEUR_SHOT_SIZE=1920x1080 tools/shot.sh ...
# Nothing is shown on the desktop in either mode. Exit code: Godot's.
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
	# gamescope does not return its child's exit code: the child writes it to a file.
	STATUS="$(mktemp "${TMPDIR:-/tmp}/chaleur-shot.XXXXXX")"
	{ gamescope --backend headless -W "$W" -H "$H" -w "$W" -h "$H" -- \
		bash -c '"${@:2}"; echo $? > "$1"' _ "$STATUS" "$ROOT/tools/godot.sh" "${ARGS[@]}" "$@" \
		2>&1 1>&3 3>&- | grep -vE '^\[gamescope\]|^\(EE\)|^Errors from xkbcomp|xkbcomp|^>|CAP_SYS_NICE|^Performance will be affected|NVVM|^vulkan|^wlserver|^xwm|^\s*$' >&2; } 3>&1
	gs=${PIPESTATUS[0]}
	code="$(cat "$STATUS" 2>/dev/null)"
	rm -f "$STATUS"
	exit "${code:-$gs}"
fi
exec xvfb-run -a -s "-screen 0 ${W}x${H}x24" "$ROOT/tools/godot.sh" "${ARGS[@]}" "$@"
