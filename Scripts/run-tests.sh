#!/usr/bin/env bash
# Runs the permission-free checks for BackQ's core logic.
# Usage: bash Scripts/run-tests.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT

echo "Compiling engine lifecycle checks…"
swiftc -O \
  "$ROOT/BackQ/Core/EventTapController.swift" \
  "$ROOT/Scripts/tests/main.swift" \
  -o "$OUT/lifecycle"

echo "Compiling permission dedupe checks…"
swiftc -O \
  "$ROOT/BackQ/Core/PermissionManager.swift" \
  "$ROOT/Scripts/tests/permission/main.swift" \
  -o "$OUT/permission"

echo "Compiling quit decision checks…"
swiftc -O \
  "$ROOT/BackQ/Core/EventTapController.swift" \
  "$ROOT/Scripts/tests/decision/main.swift" \
  -o "$OUT/decision"

echo "Compiling model integration checks…"
swiftc -O "$ROOT"/BackQ/Core/{EventTapController,AppModel,AppRuleStore,PermissionManager,LoginItemManager}.swift \
  "$ROOT/BackQ/Localization/LanguageManager.swift" \
  "$ROOT/Scripts/tests/model/main.swift" -o "$OUT/model"

echo
"$OUT/lifecycle"
echo
"$OUT/permission"
echo
"$OUT/decision"

echo
"$OUT/model"
