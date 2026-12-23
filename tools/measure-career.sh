#!/usr/bin/env bash
set -euo pipefail
log="$1-$2-$3.log"
godot --headless --script tests/careers.gd -- "$@" 2>&1 | tee "$log"
if grep -Eq 'SCRIPT ERROR:|ERROR:|"status":"fault"' "$log"; then exit 1; fi
expected="$3"
if [[ "$1" == probe ]]; then expected=21; else grep -q '^TUTOR ' "$log"; fi
test "$(grep -c '^ROW ' "$log")" = "$expected"
