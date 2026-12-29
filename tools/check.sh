#!/usr/bin/env bash
# Import and list script errors.
cd "$(dirname "$0")/.."
godot_console --headless --path . --import 2>&1 | grep -E "ERROR|at:" | grep -v "at: load\|Failed to load" | head -${1:-40}
timeout 20 godot_console --headless --path . --quit-after 2 2>&1 | grep -A1 -E "SCRIPT ERROR|Parse Error" | head -20
