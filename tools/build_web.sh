#!/usr/bin/env bash
# Builds the web version for itch.io: builds/web/ (index.html and the rest) and
# builds/greytown_web.zip (upload that zip to itch.io as an HTML game).
#
#   tools/build_web.sh            release build
#   tools/build_web.sh --debug    debug build (Ctrl/Alt debug keys work)
#
# Needs the Godot 4.7.2 web export templates: in the editor, Editor > Manage
# Export Templates > Download and Install (or copy the web_*.zip files into the
# folder below). The "Web" preset is in export_presets.cfg.
#
# It exports from this folder, so it reuses the editor's import cache (.godot/):
# after the first build only changed assets are re-imported, which keeps later
# builds fast. Close the editor first if it is busy importing.
set -euo pipefail

GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
TEMPLATES="$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable"
MODE="--export-release"
[[ "${1:-}" == "--debug" ]] && MODE="--export-debug"

cd "$(dirname "$0")/.."
if [[ ! -f "$TEMPLATES/web_nothreads_release.zip" ]]; then
	echo "Missing web export templates in: $TEMPLATES" >&2
	exit 1
fi

start=$(date +%s)
# Empty the folder rather than delete it, so a local test server started inside
# it (python3 -m http.server) keeps working across builds.
mkdir -p builds/web
find builds/web -mindepth 1 -delete
"$GODOT" --headless --path . "$MODE" "Web" builds/web/index.html
exported=$(date +%s)

rm -f builds/greytown_web.zip
(cd builds/web && zip -q -r ../greytown_web.zip .)
end=$(date +%s)

echo "Export: $((exported - start)) s, zip: $((end - exported)) s, total: $((end - start)) s"
echo "Upload builds/greytown_web.zip to itch.io (Kind of project: HTML)."
