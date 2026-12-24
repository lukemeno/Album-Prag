#!/bin/zsh
set -eu
cd "${0:A:h:h}"
: "${SIMULATOR_ID:?Bitte die UDID eines iPhone-Simulators angeben}"
results=$(mktemp -d)
swiftc -O Tools/Plates.swift -o "$results/plates"
"$results/plates"
swift Tools/CheckLayers.swift
for src in Art/*.jpeg; do
  sips -Z 650 "$src" --out "Layers/${src:t:r}-tile.jpeg" >/dev/null
done
xcodegen generate
xcodebuild test -scheme AlbumGalerie -project AlbumGalerie.xcodeproj \
  -destination "platform=iOS Simulator,id=$SIMULATOR_ID" \
  -parallel-testing-enabled NO -resultBundlePath "$results/Galerie.xcresult" CODE_SIGNING_ALLOWED=NO
xcrun xcresulttool export attachments --path "$results/Galerie.xcresult" --output-path "$results/Bilder"
echo "$results/Bilder"
