#!/usr/bin/env bash
# Headless playthrough of every system, in five parallel parts. tools/test.sh [seed]
cd "$(dirname "$0")/.."; t=$(mktemp -d); s=${1:-7}
for p in build fight quest time input; do
  timeout 75 godot_console --headless --path . --audio-driver Dummy -- --test=$p --seed=$s > "$t/$p" 2>&1 &
done; wait
for p in build fight quest time input; do echo "== $p"
  grep -E "FAIL|RESULT|SCRIPT ERROR|^ERROR|   at: .*res://|landmarks" "$t/$p" | grep -vE "still in use|leaked" | sort | uniq -c | sort -rn | head -14
  grep -q RESULT "$t/$p" || echo "NO RESULT"
done; rm -rf "$t"
