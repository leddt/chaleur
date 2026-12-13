#!/usr/bin/env bash
# Export release builds into build/<platform>/ (presets in game/export_presets.cfg).
#   tools/export.sh                 # Linux + Windows
#   tools/export.sh linux           # one platform (linux | windows)
#   tools/export.sh --zip [linux]   # also package build/dist/Chaleur-<version>-<platform>.zip
# Needs the Godot 4.7.2 export templates (~/.local/share/godot/export_templates/4.7.2.stable).
# Uses tools/godot.sh, so GODOT=/path/to/godot overrides the binary (CI).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ZIP=0
PLATFORMS=()
for arg in "$@"; do
	case "$arg" in
		--zip) ZIP=1 ;;
		linux|windows) PLATFORMS+=("$arg") ;;
		*) echo "usage: tools/export.sh [--zip] [linux] [windows]" >&2; exit 2 ;;
	esac
done
if [[ ${#PLATFORMS[@]} -eq 0 ]]; then PLATFORMS=(linux windows); fi

VERSION="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$ROOT/game/project.godot")"
VERSION="${CHALEUR_VERSION:-${VERSION:-dev}}"

"$ROOT/tools/godot.sh" --headless --import >/dev/null 2>&1 || true

for platform in "${PLATFORMS[@]}"; do
	case "$platform" in
		linux) preset="Linux"; out="$ROOT/build/linux/Chaleur.x86_64" ;;
		windows) preset="Windows"; out="$ROOT/build/windows/Chaleur.exe" ;;
	esac
	rm -rf "$(dirname "$out")"
	mkdir -p "$(dirname "$out")"
	echo "== Export $preset -> ${out#"$ROOT"/}"
	"$ROOT/tools/godot.sh" --headless --export-release "$preset" "$out"
	if [[ ! -s "$out" ]]; then
		echo "export failed: $out missing" >&2
		exit 1
	fi
	if [[ "$ZIP" == "1" ]]; then
		mkdir -p "$ROOT/build/dist"
		zip_path="$ROOT/build/dist/Chaleur-$VERSION-$platform-x86_64.zip"
		rm -f "$zip_path"
		if command -v zip >/dev/null; then
			(cd "$(dirname "$out")" && zip -qr "$zip_path" .)
		else
			(cd "$(dirname "$out")" && python3 -m zipfile -c "$zip_path" ./*)
		fi
		echo "   packaged ${zip_path#"$ROOT"/}"
	fi
done
