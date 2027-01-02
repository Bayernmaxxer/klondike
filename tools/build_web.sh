#!/usr/bin/env bash
# Baut die Browser-Version nach build/web und prüft die Downloadgröße.
# Mit dem Zusatz "debug" entsteht eine Version mit genauen Fehlermeldungen.
set -euo pipefail
cd "$(dirname "$0")/.."
LIMIT_MB=40
rm -rf build/web
mkdir -p build/web
touch build/.gdignore
godot --headless --import >/dev/null 2>&1 || true
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
godot --headless --export-${1:-release} Web build/web/index.html 2>&1 | tee "$log"
# Dialogue Manager gibt beim Beenden des Editors sein Symbol nicht frei. Nur diese Meldungen sind harmlos.
if grep -E "^(SCRIPT )?ERROR" "$log" | grep -vE "(still in use at exit|were leaked at exit)"; then
  echo "FEHLER: Fehler beim Export"
  exit 1
fi
test -s build/web/index.wasm
test -s build/web/index.pck

# Danach sucht das laufende Spiel, siehe core/updates.gd.
cp data/news.json build/web/version.json

# Weitere Regionen lädt das Spiel erst bei der ersten Reise nach, siehe core/region_store.gd.
for region in chilkoot north; do
  mkdir -p "build/web/regions/$region"
  cp world/regions/$region/data/*.z "build/web/regions/$region/"
  echo "Nachgeladen: $region $(du -sk "build/web/regions/$region" | cut -f1) KB"
done

total=0
while IFS= read -r -d '' file; do
  total=$((total + $(gzip -c "$file" | wc -c)))
done < <(find build/web -type f -not -path "*/regions/*" -print0)
echo "Download (gzip): $((total / 1024)) KB, Grenze: $((LIMIT_MB * 1024)) KB"
if ((total > LIMIT_MB * 1024 * 1024)); then
  echo "FEHLER: Download ist zu groß"
  exit 1
fi
