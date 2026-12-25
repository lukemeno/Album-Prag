#!/bin/bash
# Aufruf: testen.sh <Name> <-only-testing:...>. Ergebnis und Bilder landen verschlüsselt im Protokoll.
set -uo pipefail
name=$1; shift
mkdir -p "aufnahmen/$name" klein
export TEST_RUNNER_ALBUM_SHOT_DIR="$PWD/aufnahmen/$name"
xcodebuild test-without-building -xctestrun "$(ls build/Build/Products/*.xctestrun | head -1)" \
  -destination "id=$SIMULATOR" -resultBundlePath "$name.xcresult" "$@" > "$name.log" 2>&1
status=$?
grep -E "error:|Test Case.*(failed|passed|skipped)|Executed|TEST" "$name.log" | cut -c1-500
xcrun xcresulttool export attachments --path "$name.xcresult" --output-path fehler --only-failures || true
python3 - "$name" <<'PY'
import json, pathlib, subprocess, sys
name = sys.argv[1]
def small(source, label):
    subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "72", "--resampleWidth", "804",
                    str(source), "--out", f"klein/{label}.jpg"], stdout=subprocess.DEVNULL)
for shot in pathlib.Path(f"aufnahmen/{name}").rglob("*.png"):
    small(shot, shot.stem)
manifest = pathlib.Path("fehler/manifest.json")
if manifest.exists():
    for test in json.loads(manifest.read_text()):
        for i, item in enumerate(test["attachments"]):
            source = pathlib.Path("fehler", item["exportedFileName"])
            label = "rot-" + test.get("testIdentifier", "test").replace("/", "-").replace("()", "") + f"-{i}"
            if source.suffix in (".png", ".heic", ".jpg", ".jpeg"): small(source, label)
            elif source.suffix == ".txt": pathlib.Path(f"klein/{label}.txt").write_bytes(source.read_bytes())
PY
cp "$name.log" klein/
tar czf paket.tgz klein
openssl smime -encrypt -binary -aes-256-cbc -in paket.tgz -out paket.enc -outform DER .github/design-shots.pem
echo "SHOTS-BEGIN"; base64 -b 4000 -i paket.enc; echo "SHOTS-END"
exit $status
