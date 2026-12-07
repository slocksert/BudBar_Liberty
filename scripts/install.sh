#!/usr/bin/env bash
# Builds the latest BudBar Liberty, installs it to /Applications and launches it.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/bundle.sh
osascript -e 'tell application "BudBar Liberty" to quit' >/dev/null 2>&1 || true
sleep 1
rm -rf "/Applications/BudBar Liberty.app"
cp -R "build/BudBar Liberty.app" "/Applications/BudBar Liberty.app"
open "/Applications/BudBar Liberty.app"
echo "Installed /Applications/BudBar Liberty.app"
