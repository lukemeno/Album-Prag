#!/bin/bash
# Wählt das neueste iPhone Pro und stellt es auf Deutsch und Berliner Zeit.
set -euo pipefail
sudo systemsetup -settimezone Europe/Berlin >/dev/null 2>&1 || true
id=$(xcrun simctl list devices available -j | python3 -c "
import json, sys
devices = json.load(sys.stdin)['devices']
phones = [(r, d['name'], d['udid']) for r, items in devices.items() if 'iOS' in r for d in items if d['name'].startswith('iPhone')]
runtime = max(r for r, _, _ in phones)
current = sorted((n, u) for r, n, u in phones if r == runtime)
print(next((u for n, u in current if n.endswith('Pro')), current[0][1]))")
echo "SIMULATOR=$id" >> "$GITHUB_ENV"
xcrun simctl boot "$id"
xcrun simctl bootstatus "$id"
xcrun simctl spawn "$id" defaults write -g AppleLanguages -array de
xcrun simctl spawn "$id" defaults write -g AppleLocale de_DE
xcrun simctl shutdown "$id"
xcrun simctl boot "$id"
xcrun simctl bootstatus "$id"
xcrun simctl status_bar "$id" override --time 09:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
