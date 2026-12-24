#!/bin/zsh
# Für einen bereits gebauten Teststand mit installierter App auf einem QA-Simulator.
set -eu
cd "${0:A:h}/.."
device=${1:?Bitte die UDID des gestarteten QA-Simulators angeben}
shift
container=$(xcrun simctl get_app_container "$device" de.privatealbum.prague data)
run=$(uuidgen)
out="$PWD/.qa-results/release-ui-$run"
mkdir -p "$out/shots"
export TEST_RUNNER_ALBUM_RUN_ACCESSIBILITY_AUDITS=1
export TEST_RUNNER_ALBUM_PLAN_STORE=slot-plan-$run
export TEST_RUNNER_ALBUM_MAP_ROW_ID=qa-oldtown
export TEST_RUNNER_ALBUM_JOURNEY_STORE=slot-journey-$run
export TEST_RUNNER_ALBUM_WALLET_STORE=slot-wallet-$run
export TEST_RUNNER_ALBUM_AUTOPLAN_STORE=slot-proposal-$run
export TEST_RUNNER_ALBUM_SHOT_DIR="$out/shots"
for slot in "$TEST_RUNNER_ALBUM_PLAN_STORE" "$TEST_RUNNER_ALBUM_JOURNEY_STORE"; do
    python3 QA/prepare-fixtures.py --app-container "$container" --store "$slot" --known-hours
done
python3 QA/prepare-fixtures.py --app-container "$container" --store "$TEST_RUNNER_ALBUM_AUTOPLAN_STORE" --known-hours --unassigned
python3 QA/prepare-fixtures.py --app-container "$container" --store "$TEST_RUNNER_ALBUM_WALLET_STORE" --known-hours --wallet-pdf
if [[ $# == 0 ]]; then
    set -- -only-testing:AlbumUITests
fi
echo "Ergebnisse in $out"
xcodebuild -project Album.xcodeproj -scheme Album -skipPackageUpdates -disableAutomaticPackageResolution \
    -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO -jobs 4 \
    -resultBundlePath "$out/UI.xcresult" test-without-building "$@" > "$out/ui.log" 2>&1 || {
    grep -E '^Test Case .*failed|: error:|^error:' "$out/ui.log" | cut -c1-240 | head -25
    exit 1
}
tail -7 "$out/ui.log"
