#!/bin/bash
# Builds:
#   dist/BuffaloPayroll.love            - for PC (love BuffaloPayroll.love) and LÖVE for Android
#   dist/BuffaloPayroll_PortMaster.zip  - unzip into the handheld's ports folder
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
GAME="$ROOT/game"
PM="$ROOT/tools/portmaster"
rm -rf "$DIST"
mkdir -p "$DIST"

# 1) Syntax check every Lua file
if command -v luajit >/dev/null; then
  find "$GAME" -name '*.lua' -print0 | while IFS= read -r -d '' f; do
    luajit -bl "$f" > /dev/null || { echo "Syntax error in $f"; exit 1; }
  done
  echo "Lua syntax OK"
fi

# 2) .love = zip with main.lua at the root (developer test tools left out)
(cd "$GAME" && zip -9 -q -r "$DIST/BuffaloPayroll.love" . -x "tools/*" -x "*.DS_Store")
unzip -l "$DIST/BuffaloPayroll.love" | grep -q " main.lua$" || { echo "main.lua not at root!"; exit 1; }
echo "Built dist/BuffaloPayroll.love"

# 3) PortMaster package
STAGE="$DIST/portmaster"
mkdir -p "$STAGE/buffalopayroll/conf" "$STAGE/buffalopayroll/licenses"
cp "$PM/Buffalo Payroll.sh" "$STAGE/"
chmod +x "$STAGE/Buffalo Payroll.sh"
cp "$DIST/BuffaloPayroll.love" "$STAGE/buffalopayroll/buffalopayroll.love"
cp "$PM/port.json" "$PM/gameinfo.xml" "$PM/README.md" "$STAGE/buffalopayroll/"
cp "$PM"/licenses/* "$STAGE/buffalopayroll/licenses/"
[ -f "$PM/screenshot.png" ] && cp "$PM/screenshot.png" "$STAGE/buffalopayroll/"
touch "$STAGE/buffalopayroll/conf/.keep"
(cd "$STAGE" && zip -9 -q -r "$DIST/BuffaloPayroll_PortMaster.zip" "Buffalo Payroll.sh" buffalopayroll)
echo "Built dist/BuffaloPayroll_PortMaster.zip"
ls -la "$DIST"
