#!/usr/bin/env bash
# Lädt Godot und die Web-Exportvorlagen und prüft die offiziellen Prüfsummen.
set -euo pipefail
VERSION="4.8-stable"
URL="https://github.com/godotengine/godot/releases/download/$VERSION"
BIN_DIR="${GODOT_BIN_DIR:-$HOME/.local/bin}"
TEMPLATES="$HOME/.local/share/godot/export_templates/${VERSION/-/.}"
EDITOR_ZIP="Godot_v${VERSION}_linux.x86_64.zip"
TEMPLATES_ZIP="Godot_v${VERSION}_export_templates.tpz"

if [[ -x "$BIN_DIR/godot" && -f "$TEMPLATES/web_nothreads_release.zip" ]]; then
  echo "Godot $VERSION ist schon da."
  exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
curl -fsSL --retry 3 -O "$URL/SHA512-SUMS.txt"
curl -fsSL --retry 3 -O "$URL/$EDITOR_ZIP" &
editor=$!
curl -fsSL --retry 3 -O "$URL/$TEMPLATES_ZIP" &
templates=$!
wait "$editor"
wait "$templates"
grep -E "  ($EDITOR_ZIP|$TEMPLATES_ZIP)\$" SHA512-SUMS.txt | sha512sum -c -

mkdir -p "$BIN_DIR" "$TEMPLATES"
unzip -qo "$EDITOR_ZIP"
mv "Godot_v${VERSION}_linux.x86_64" "$BIN_DIR/godot"
unzip -qoj "$TEMPLATES_ZIP" 'templates/web_nothreads_*' templates/version.txt -d "$TEMPLATES"
