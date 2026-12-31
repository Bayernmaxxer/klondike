#!/usr/bin/env bash
# Führt alle Tests ohne Fenster aus.
set -euo pipefail
cd "$(dirname "$0")/.."
godot --headless --import >/dev/null 2>&1 || true
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
# Lädt die Welt nicht, würden die Tests sonst endlos warten.
timeout 180 godot --headless -s addons/gut/gut_cmdln.gd -gexit 2>&1 | tee "$log"
# Ein Skript, das nicht lädt, würde GUT nur überspringen.
if grep -qE "SCRIPT ERROR|Parse Error" "$log"; then
  echo "FEHLER: Skriptfehler im Testlauf"
  exit 1
fi
grep -qE "All tests passed" "$log"
