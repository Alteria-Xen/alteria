#!/bin/sh
# Compares the Godot version with the web version: both play the same seeded matches and
# every log line must match. Usage: tests/parity.sh [games per card] [solver iterations] [seed]
# Needs node, and Godot on the PATH (or GODOT=/path/to/godot).
cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-godot}
N=${1:-2}; ITERS=${2:-300}; SEED=${3:-1}
TMP=$(mktemp -d)
node tests/make_games.js "$N" "$SEED" > "$TMP/games.json" || exit 1
node tests/parity_web.js "$TMP/games.json" "$ITERS" > "$TMP/web.txt" || exit 1
"$GODOT" --headless --path . -s tests/parity.gd -- "$TMP/games.json" "$TMP/godot.txt" "$ITERS" > "$TMP/godot.log" 2>&1
if [ ! -s "$TMP/godot.txt" ]; then echo "Godot run failed:"; tail -40 "$TMP/godot.log"; exit 1; fi
node tests/compare.js "$TMP/web.txt" "$TMP/godot.txt"
