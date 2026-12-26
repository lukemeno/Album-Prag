#!/bin/bash
# Startet das neueste iPhone Pro oder ein iPhone SE, auf Deutsch und mit Berliner Zeit.
set -euo pipefail
sudo systemsetup -settimezone Europe/Berlin >/dev/null 2>&1 || true
if [[ ${GERAET:-Pro} == SE ]]; then
  id=$(xcrun simctl create "Prüf-SE" com.apple.CoreSimulator.SimDeviceType.iPhone-SE-3rd-generation)
else
  id=$(xcrun simctl list devices available -j | python3 -c "
import json, re, sys
devices = json.load(sys.stdin)['devices']
version = lambda r: [int(n) for n in re.findall(r'\d+', r)]
phones = [(version(r), d['name'], d['udid']) for r, items in devices.items() if 'iOS' in r for d in items if d['name'].startswith('iPhone')]
newest = max(r for r, _, _ in phones)
current = sorted((n, u) for r, n, u in phones if r == newest)
print(next((u for n, u in current if n.endswith('Pro')), current[0][1]))")
fi
echo "SIMULATOR=$id" >> "$GITHUB_ENV"
# Sprache vor dem ersten Start setzen, das spart einen Neustart.
prefs="$HOME/Library/Developer/CoreSimulator/Devices/$id/data/Library/Preferences"
mkdir -p "$prefs"
plutil -create xml1 "$prefs/.GlobalPreferences.plist" 2>/dev/null || true
plutil -replace AppleLanguages -json '["de"]' "$prefs/.GlobalPreferences.plist"
plutil -replace AppleLocale -string de_DE "$prefs/.GlobalPreferences.plist"
xcrun simctl boot "$id"
xcrun simctl bootstatus "$id"
xcrun simctl status_bar "$id" override --time 09:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
