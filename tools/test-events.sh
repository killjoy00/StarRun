#!/usr/bin/env bash
set -euo pipefail
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
export XDG_DATA_HOME="$scratch"
for phase in start resume verify; do
  godot --headless --script tests/event_restart.gd -- "$phase" |& tee "$scratch/log"
  if grep -Eq 'SCRIPT ERROR:|ERROR:' "$scratch/log"; then exit 1; fi
  grep -q "EVENT_RESTART $phase 0" "$scratch/log"
done
