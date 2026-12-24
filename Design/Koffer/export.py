#!/usr/bin/env python3
"""Rendert Gegenstände und Stoffe aus den JS-Zeichnungen nach Album/Assets.xcassets/Koffer.

Aufruf: python3 Design/Koffer/export.py   (braucht nur Google Chrome)
"""
import base64, json, pathlib, re, subprocess
hier = pathlib.Path(__file__).resolve().parent
ziel = hier.parents[1] / "Album/Assets.xcassets/Koffer"
chrome = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
dom = subprocess.run([chrome, "--headless=new", "--disable-gpu", "--allow-file-access-from-files",
                      "--virtual-time-budget=60000", "--dump-dom", f"file://{hier}/export.html"],
                     capture_output=True, text=True, check=True).stdout
bilder = re.findall(r'<pre id="([^"]+)">data:image/(png|jpeg);base64,([^<]+)</pre>', dom)
assert len(bilder) > 40, f"nur {len(bilder)} Bilder"
info = {"info": {"author": "xcode", "version": 1}}
def ordner(p):
    p.mkdir(parents=True, exist_ok=True)
    (p / "Contents.json").write_text(json.dumps({**info, "properties": {"provides-namespace": True}}, indent=1))
ordner(ziel)
# Zoll je Punkt: Gegenstände und Kacheln 3x, Leinen 2x, Laub 1x
skala = {"leinenHell": "2x", "leinenAbend": "2x", "laub": "1x"}
for name, art, daten in bilder:
    gruppe, bild = name.split("/")
    ordner(ziel / gruppe)
    satz = ziel / gruppe / f"{bild}.imageset"
    satz.mkdir(exist_ok=True)
    datei = f"{bild}.{'jpg' if art == 'jpeg' else 'png'}"
    (satz / datei).write_bytes(base64.b64decode(daten))
    eintrag = {"images": [{"idiom": "universal", "filename": datei, "scale": skala.get(bild, "3x")}], **info}
    if gruppe == "Gegenstand":
        eintrag["properties"] = {"compression-type": "lossy"}
    (satz / "Contents.json").write_text(json.dumps(eintrag, indent=1))
print(len(bilder), "Bilder nach", ziel)
