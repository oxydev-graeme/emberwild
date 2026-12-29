#!/usr/bin/env bash
# Builds outside Dropbox (its sync locks the half-written file), then copies the exe into build/.
cd "$(dirname "$0")/.." && mkdir -p build && t=$(mktemp -d)
godot_console --headless --path . --export-release "Windows Desktop" "$(cygpath -m "$t")/Emberwild.exe" 2>&1 | grep -E "ERROR: (Save|Project)"
[ -s "$t/Emberwild.exe" ] && cp "$t/Emberwild.exe" build/Emberwild.exe && ls -la build/Emberwild.exe || { echo "EXPORT FAILED"; exit 1; }
rm -rf "$t"
