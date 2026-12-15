#!/usr/bin/env bash
# Renders trailer shots with Godot Movie Maker: 1920x1080, 60 fps fixed, GPU
# off-screen (headless gamescope via tools/shot.sh), dummy audio driver (the
# engine mix goes to a WAV file, never to the speakers), throwaway user data.
#   tools/trailer/capture.sh <id> [--seconds N] [--keep-frames] [--format avi|png]
#   tools/trailer/capture.sh --all [-j N]          every shot and card, N in parallel (2)
#   tools/trailer/capture.sh --list
# <id>: game/trailer/shots/<id>.gd or game/trailer/cards/<id>.json.
# Output: build/trailer/shots/<id>/<id>.mkv (x264 crf 10 yuv420p + FLAC audio
# of the engine mix, footage only: the pre-roll is trimmed with marks.json),
# <id>_sheet.png (contact sheet, 2 frames/s), godot.log. See README.md.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GAME="$ROOT/game"
OUTROOT="$ROOT/build/trailer/shots"
W=1920
H=1080
FPS=60

list_ids() {
	for f in "$GAME"/trailer/shots/*.gd "$GAME"/trailer/cards/*.json; do
		[[ -e "$f" ]] || continue
		[[ "$(basename "$f")" == _* ]] && continue  # shared helpers (shots/_*.gd), not shots
		basename "${f%.*}"
	done
}

case "${1:-}" in
	""|-h|--help) sed -n '2,11p' "$0"; exit 0 ;;
	--list) list_ids; exit 0 ;;
	--all)
		JOBS=2
		[[ "${2:-}" == "-j" ]] && JOBS="${3:-2}"
		list_ids | xargs -P "$JOBS" -I{} "$0" {}
		exit $?
		;;
esac

ID="$1"; shift
SECONDS_ARG=""
KEEP=0
FORMAT=avi
while [[ $# -gt 0 ]]; do
	case "$1" in
		--seconds) SECONDS_ARG="--trailer-seconds=$2"; shift 2 ;;
		--keep-frames) KEEP=1; shift ;;
		--format) FORMAT="$2"; shift 2 ;;
		*) echo "capture: unknown option $1" >&2; exit 2 ;;
	esac
done

if [[ -f "$GAME/trailer/shots/$ID.gd" ]]; then
	WHAT="--trailer-shot=$ID"
elif [[ -f "$GAME/trailer/cards/$ID.json" ]]; then
	WHAT="--trailer-card=$ID"
else
	echo "capture: no shot game/trailer/shots/$ID.gd nor card game/trailer/cards/$ID.json" >&2
	exit 2
fi

OUT="$OUTROOT/$ID"
FRAMES="$OUT/frames"
rm -rf "$FRAMES" "$OUT/marks.json"
mkdir -p "$FRAMES"

# Movie Maker sizes the movie from the window size override project setting,
# not from --resolution. project.godot belongs to the editor, so the run uses
# a throwaway project dir: symlinks to game/ (shared import cache) + override.cfg.
PROJ="$(mktemp -d "${TMPDIR:-/tmp}/chaleur-trailer.XXXXXX")"
trap 'rm -rf "$PROJ"' EXIT
for f in "$GAME"/* "$GAME/.godot"; do ln -s "$f" "$PROJ/$(basename "$f")"; done
cat > "$PROJ/override.cfg" <<EOF
[display]

window/size/window_width_override=$W
window/size/window_height_override=$H

[editor]

movie_writer/mjpeg_quality=0.95
EOF

if [[ "$FORMAT" == "avi" ]]; then MOVIE="$FRAMES/movie.avi"; else MOVIE="$FRAMES/f.png"; fi
t0=$(date +%s.%N)
CHALEUR_ISOLATE=1 CHALEUR_SHOT_SIZE="${W}x${H}" "$ROOT/tools/shot.sh" res://trailer/trailer_main.tscn \
	--path "$PROJ" --write-movie "$MOVIE" --fixed-fps "$FPS" --disable-vsync \
	-- "$WHAT" "--trailer-out=$OUT" $SECONDS_ARG > "$OUT/godot.log" 2>&1
code=$?
t1=$(date +%s.%N)
if [[ $code -ne 0 || ! -f "$OUT/marks.json" ]]; then
	echo "capture $ID: Godot failed (exit $code), see $OUT/godot.log:" >&2
	grep -E "ERROR|Trailer|SCRIPT|Parse" "$OUT/godot.log" | head -20 >&2
	exit 1
fi
read -r START COUNT < <(python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["start_frame"], m["frames"])' "$OUT/marks.json")
SS=$(python3 -c "print($START/$FPS)")
DUR=$(python3 -c "print($COUNT/$FPS)")
WAV="${MOVIE%.*}.wav"
if [[ "$FORMAT" == "avi" ]]; then
	# Godot's MJPEG is JPEG: BT.601 full range.
	VIN=(-i "$MOVIE"); VF="trim=start_frame=$START:end_frame=$((START + COUNT)),setpts=PTS-STARTPTS,scale=in_range=pc:in_color_matrix=bt601:out_range=tv:out_color_matrix=bt709"
	AIN=(-ss "$SS" -t "$DUR" -i "$MOVIE"); WRITTEN=$(ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=nb_read_frames -of csv=p=0 "$MOVIE")
else
	VIN=(-framerate "$FPS" -start_number "$START" -i "$FRAMES/f%08d.png"); VF="scale=out_range=tv:out_color_matrix=bt709"
	AIN=(-ss "$SS" -t "$DUR" -i "$WAV"); WRITTEN=$(find "$FRAMES" -name 'f*.png' | wc -l)
fi
t2=$(date +%s.%N)
ffmpeg -v error -y "${VIN[@]}" "${AIN[@]}" -map 0:v -map 1:a -vf "$VF" -frames:v "$COUNT" -r "$FPS" \
	-c:v libx264 -preset medium -crf 10 -pix_fmt yuv420p -g "$FPS" \
	-color_range tv -colorspace bt709 -color_primaries bt709 -color_trc bt709 -c:a flac "$OUT/$ID.mkv" || { echo "capture $ID: encode failed" >&2; exit 1; }
ROWS=$(( (COUNT / 30 + 3) / 4 ))
ffmpeg -v error -y -i "$OUT/$ID.mkv" -vf "fps=2,scale=480:-1,tile=4x$((ROWS > 0 ? ROWS : 1))" -frames:v 1 "$OUT/${ID}_sheet.png"
t3=$(date +%s.%N)
[[ $KEEP -eq 1 ]] || rm -rf "$FRAMES"
python3 - "$ID" "$WRITTEN" "$COUNT" "$t0" "$t1" "$t2" "$t3" "$OUT/$ID.mkv" <<'EOF'
import sys
i, written, count, t0, t1, t2, t3, out = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), *map(float, sys.argv[4:8]), sys.argv[8]
print(f"capture {i}: {count} frames ({count/60:.2f} s) -> {out}")
print(f"  render {written} frames in {t1-t0:.1f} s ({written/(t1-t0):.1f} fps, pre-roll {written-count} frames), encode {t3-t2:.1f} s")
EOF
