#!/usr/bin/env bash
# Führt alle Tests ohne Fenster aus. Jeder lange Test (mit ganzer Spielwelt) läuft als eigener Teil neben den anderen.
set -euo pipefail
cd "$(dirname "$0")/.."
godot --headless --import >/dev/null 2>&1 || true
logs="$(mktemp -d)"
trap 'rm -rf "$logs"' EXIT

long=(tests/test_*_flow.gd tests/test_cinema.gd)
short=()
for file in tests/test_*.gd; do
  [[ " ${long[*]} " == *" $file "* ]] || short+=("res://$file")
done
run() {
  # Lädt die Welt nicht, würden die Tests sonst endlos warten.
  timeout 300 godot --headless --fixed-fps 60 -s addons/gut/gut_cmdln.gd -gexit -gdir= -gtest="$2" >"$logs/$1" 2>&1 || true
}
run rest "$(IFS=,; echo "${short[*]}")" &
for file in "${long[@]}"; do
  run "$(basename "$file" .gd)" "res://$file" &
done
wait

failed=0
for log in "$logs"/*; do
  echo "== $(basename "$log"): $(grep -E "^(Passing|Failing) Tests|^Time" "$log" | tr -s ' ' | paste -sd' ')"
  # Ein Skript, das nicht lädt, würde GUT nur überspringen.
  if grep -qE "SCRIPT ERROR|Parse Error" "$log" || ! grep -q "All tests passed" "$log"; then
    failed=1
    echo "FEHLER in $(basename "$log"):"
    grep -E "SCRIPT ERROR|Parse Error|\[Failed\]" -B3 -A6 "$log" | head -60 || tail -30 "$log"
  fi
done
exit $failed
