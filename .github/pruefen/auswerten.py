#!/usr/bin/env python3
"""Fasst einen Testlauf zusammen. Rot wird der Job nur bei Fehlern, die nicht in bekannt-rot.txt stehen."""
import json, os, pathlib, re, subprocess, sys

ROT = {"Failed", "failed"}


def faelle(knoten, buendel=""):
    if knoten.get("nodeType") in ("UI test bundle", "Unit test bundle"):
        buendel = knoten["name"]
    if knoten.get("nodeType") == "Test Case":
        yield buendel, knoten
        return
    for kind in knoten.get("children", []):
        yield from faelle(kind, buendel)


def meldungen(knoten):
    if knoten.get("nodeType") == "Failure Message":
        yield knoten.get("name", "")
    for kind in knoten.get("children", []):
        yield from meldungen(kind)


def ergebnis(fall):
    laeufe = [k for k in fall.get("children", []) if k.get("nodeType") == "Repetition"]
    if not laeufe:
        return fall.get("result", "unknown"), False
    letzter = laeufe[-1].get("result", "unknown")
    return letzter, letzter not in ROT and any(k.get("result") in ROT for k in laeufe)


# Vorlagen für die Bilder im App Store, siehe store/README.md. Sie bleiben zusätzlich in voller Auflösung erhalten.
STORE = {"15-ideen", "26-tagesplan", "27-karte", "62-fertige-reise", "64-ueberraschung-karte", "41-rueckblick-titel"}


def verkleinern(quelle, ziel):
    subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "75", "--resampleWidth", "804",
                    str(quelle), "--out", str(ziel)], check=True, stdout=subprocess.DEVNULL)


def main():
    name = sys.argv[1]
    paket = pathlib.Path("paket", name)
    datei = pathlib.Path(__file__).with_name("bekannt-rot.txt")
    bekannt = {z.split("#")[0].strip() for z in datei.read_text().splitlines()} - {""}
    text = (paket / "tests.json").read_text()
    baum = json.loads(text) if text.strip() else {}
    tests = {}
    for wurzel in baum.get("testNodes", []):
        for buendel, fall in faelle(wurzel):
            kennung = f"{buendel}/{fall.get('nodeIdentifier', fall['name'])}".replace("()", "")
            wert, wacklig = ergebnis(fall)
            tests[kennung] = {"ergebnis": wert, "wacklig": wacklig, "dauer": fall.get("durationInSeconds"),
                              "meldungen": list(meldungen(fall)) if wert in ROT or wacklig else []}
    rot = {k for k, t in tests.items() if t["ergebnis"] in ROT}
    bericht = {
        "name": name,
        "neu_rot": sorted(rot - bekannt),
        "bekannt_rot": sorted(rot & bekannt),
        "wieder_gruen": sorted(k for k in bekannt & tests.keys() if tests[k]["ergebnis"] == "Passed" and not tests[k]["wacklig"]),
        "wacklig": sorted(k for k, t in tests.items() if t["wacklig"]),
        "uebersprungen": sorted(k for k, t in tests.items() if t["ergebnis"] == "Skipped"),
        "gruen": sum(t["ergebnis"] == "Passed" for t in tests.values()),
        "tests": tests,
    }
    (paket / "ergebnis.json").write_text(json.dumps(bericht, ensure_ascii=False, indent=1))

    for bild in pathlib.Path("roh", name).rglob("*.png"):
        verkleinern(bild, paket / "bilder" / f"{bild.stem}.jpg")
        if bild.stem in STORE:
            (paket / "store").mkdir(exist_ok=True)
            (paket / "store" / bild.name).write_bytes(bild.read_bytes())
    ordner = pathlib.Path("roh", f"{name}-rot")
    if (ordner / "manifest.json").exists():
        for test in json.loads((ordner / "manifest.json").read_text()):
            kurz = re.sub(r"\W+", "-", test.get("testIdentifier", "test").replace("()", ""))
            for nummer, anhang in enumerate(test["attachments"]):
                quelle = ordner / anhang["exportedFileName"]
                ziel = paket / "bilder" / f"rot-{kurz}-{nummer}"
                if quelle.suffix.lower() in (".png", ".heic", ".jpg", ".jpeg"):
                    verkleinern(quelle, ziel.with_suffix(".jpg"))
                elif quelle.suffix.lower() in (".txt", ".mp4", ".mov"):
                    ziel.with_suffix(quelle.suffix.lower()).write_bytes(quelle.read_bytes())

    zeilen = [f"### {name}: {bericht['gruen']} grün, {len(rot)} rot, {len(bericht['uebersprungen'])} übersprungen"]
    for titel, schluessel in [("Neu rot", "neu_rot"), ("Bekannt rot", "bekannt_rot"), ("Wieder grün", "wieder_gruen"), ("Erst im zweiten Anlauf grün", "wacklig")]:
        zeilen += [f"- {titel}: `{k}`" for k in bericht[schluessel]]
    if not tests:
        zeilen.append("- Kein Test ist gelaufen, siehe xcodebuild.log im Paket")
    print("\n".join(zeilen))
    with open(os.environ.get("GITHUB_STEP_SUMMARY", os.devnull), "a") as ausgabe:
        print("\n".join(zeilen), file=ausgabe)
    sys.exit(1 if bericht["neu_rot"] or not tests else 0)


if __name__ == "__main__":
    main()
