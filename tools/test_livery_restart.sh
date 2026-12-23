#!/usr/bin/env bash
set -euo pipefail
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
export XDG_DATA_HOME="$scratch"
for phase in earn stock restore verify; do
  godot --headless --script tests/livery_restart.gd -- "$phase" |& tee "$scratch/log"
  if grep -Eq 'SCRIPT ERROR:|ERROR:' "$scratch/log"; then exit 1; fi
  grep -q "RESTART_OK $phase" "$scratch/log"
done
