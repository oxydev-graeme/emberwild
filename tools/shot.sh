#!/usr/bin/env bash
# Take an in-game screenshot without disturbing the desktop.
# tools/shot.sh name "tp beacon 0;hour 12;clean" [--seed=N --wait=2 --then="spawn wolf" --nohud]
cd "$(dirname "$0")/.." && mkdir -p screenshots
n="$1"; c="$2"; shift 2
timeout 45 godot_console --path . --position 4000,4000 --resolution ${RES:-1600x900} --audio-driver Dummy -- --shot="$(cygpath -m "$PWD")/screenshots/$n.png" --cmd="$c" --seed=7 "$@" 2>&1 | grep -E "SHOT|ERROR|at:|WARN" | head -${LINES_MAX:-14}
