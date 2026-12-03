#!/usr/bin/env bash
# Runs the permission-free checks for BackQ's core logic.
# Usage: bash Scripts/run-tests.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(mktemp -d)/backq-tests"
mkdir -p "$OUT"

echo "Compiling checks…"
swiftc -O \
  "$ROOT/BackQ/Core/EventTapController.swift" \
  "$ROOT/Scripts/tests/main.swift" \
  -o "$OUT/lifecycle"

"$OUT/lifecycle"
