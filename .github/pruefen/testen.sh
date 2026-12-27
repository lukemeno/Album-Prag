#!/bin/bash
# Aufruf: testen.sh <Name> <Testziel> ...   z. B. testen.sh katalog AlbumUITests/ScreenKatalogUITests
# Im öffentlichen Protokoll stehen nur Testnamen. Bilder und Einzelheiten kommen verschlüsselt ins Paket.
set -uo pipefail
name=$1; shift
paket="paket/$name"
mkdir -p "$paket/bilder" "roh/$name"
testlauf=$(ls build/Build/Products/*.xctestrun | head -1)
ziele=(); for ziel in "$@"; do ziele+=("-only-testing:$ziel"); done

if [[ $1 == AlbumUITests* ]]; then
  # Einige Tests brauchen vorbereitete Reisen, siehe QA/QA-FIXTURES.md.
  xcrun simctl install "$SIMULATOR" "$(ls -d build/Build/Products/*-iphonesimulator/Album.app | head -1)"
  container=$(xcrun simctl get_app_container "$SIMULATOR" de.privatealbum.prague data)
  export TEST_RUNNER_ALBUM_RUN_ACCESSIBILITY_AUDITS=1 TEST_RUNNER_ALBUM_MAP_ROW_ID=qa-oldtown
  export TEST_RUNNER_ALBUM_PLAN_STORE=slot-plan TEST_RUNNER_ALBUM_JOURNEY_STORE=slot-journey
  export TEST_RUNNER_ALBUM_WALLET_STORE=slot-wallet TEST_RUNNER_ALBUM_AUTOPLAN_STORE=slot-proposal
  reise() { python3 QA/prepare-fixtures.py --app-container "$container" --known-hours --store "$@" >/dev/null; }
  reise slot-plan; reise slot-journey; reise slot-proposal --unassigned; reise slot-wallet --wallet-pdf
fi
export TEST_RUNNER_ALBUM_SHOT_DIR="$PWD/roh/$name"

xcodebuild test-without-building -xctestrun "$testlauf" -destination "id=$SIMULATOR" \
  -parallel-testing-enabled NO -retry-tests-on-failure -test-iterations 2 \
  -resultBundlePath "$name.xcresult" "${ziele[@]}" > "$paket/xcodebuild.log" 2>&1

xcrun xcresulttool get test-results tests --path "$name.xcresult" > "$paket/tests.json"
xcrun xcresulttool export attachments --path "$name.xcresult" --output-path "roh/$name-rot" --only-failures >/dev/null || true
python3 .github/pruefen/auswerten.py "$name"
status=$?
tar czf "$name.tgz" -C paket "$name"
openssl smime -encrypt -binary -aes-256-cbc -in "$name.tgz" -out "$name.enc" -outform DER .github/pruefen/zertifikat.pem
exit $status
