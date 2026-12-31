#!/usr/bin/env bash
# Baut die Browser-Version nach build/web und prüft die Downloadgröße.
set -euo pipefail
cd "$(dirname "$0")/.."
LIMIT_MB=40
rm -rf build/web
mkdir -p build/web
touch build/.gdignore
godot --headless --import >/dev/null 2>&1 || true
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
godot --headless --export-release Web build/web/index.html 2>&1 | tee "$log"
if grep -qE "^(SCRIPT )?ERROR" "$log"; then
  echo "FEHLER: Fehler beim Export"
  exit 1
fi
test -s build/web/index.wasm
test -s build/web/index.pck

total=0
while IFS= read -r -d '' file; do
  total=$((total + $(gzip -c "$file" | wc -c)))
done < <(find build/web -type f -print0)
echo "Download (gzip): $((total / 1024)) KB, Grenze: $((LIMIT_MB * 1024)) KB"
if ((total > LIMIT_MB * 1024 * 1024)); then
  echo "FEHLER: Download ist zu groß"
  exit 1
fi
