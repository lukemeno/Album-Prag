#!/usr/bin/env python3
"""Liest aus der Commit-Nachricht, welche Oberflächentests laufen, und verteilt sie auf Jobs.

Zeilen in der Commit-Nachricht (beide optional):
  Pruefen: bauen | schnell | alles | <Gruppe> ... | <Klasse> <Klasse/test> ...
  Geraet: SE
Ohne Angabe gilt "schnell": Unit-Tests und Screenshot-Katalog.
"""
import json, os, pathlib, re, subprocess, sys

GRUPPEN = {
    "album": ["AlbumUITests", "AlbumMotionUITests"],
    "reisen": ["TripLibraryUITests", "TageslichtUITests", "MapDayCarouselUITests"],
    "katalog": ["ScreenKatalogUITests", "TripRecapStoryUITests"],
}
NAME = re.compile(r"[A-Za-z0-9_]+(/[A-Za-z0-9_]+)?")


def klassen():
    gefunden = set()
    for datei in pathlib.Path("AlbumUITests").glob("*.swift"):
        gefunden |= set(re.findall(r"class (\w+)\s*:\s*XCTestCase", datei.read_text()))
    return gefunden


def verteilen(wahl, vorhanden):
    if wahl == ["bauen"]:
        return []
    if wahl == ["schnell"]:
        return [("katalog", ["ScreenKatalogUITests"])]
    if wahl == ["alles"] or set(wahl) <= {*GRUPPEN, "rest"}:
        gruppen = [(name, [k for k in inhalt if k in vorhanden]) for name, inhalt in GRUPPEN.items()]
        # Neue Klassen landen automatisch im Rest, damit keine vergessen wird.
        rest = sorted(vorhanden - {k for inhalt in GRUPPEN.values() for k in inhalt})
        return [(name, inhalt) for name, inhalt in gruppen + [("rest", rest)]
                if inhalt and (wahl == ["alles"] or name in wahl)]
    for test in wahl:
        if not NAME.fullmatch(test) or test.split("/")[0] not in vorhanden:
            sys.exit(f"Unbekannte Auswahl in der Commit-Nachricht: {test!r}")
    return [("auswahl", wahl)]


def main():
    nachricht = subprocess.run(["git", "log", "-1", "--format=%B"], capture_output=True, text=True, check=True).stdout
    wahl = re.search(r"^(?:Pruefen|Prüfen):[ \t]*(.+)$", nachricht, re.M | re.I)
    geraet = re.search(r"^(?:Geraet|Gerät):[ \t]*(\w+)[ \t]*$", nachricht, re.M | re.I)
    geraet = geraet[1] if geraet else "Pro"
    if geraet not in ("Pro", "SE"):
        sys.exit(f"Unbekanntes Gerät: {geraet!r}, möglich sind Pro und SE")
    jobs = verteilen(wahl[1].split() if wahl else ["schnell"], klassen())
    matrix = [{"name": name, "tests": " ".join(tests)} for name, tests in jobs]
    # Eine einzelne Gruppe läuft gleich nach dem Build auf demselben Mac. Das spart einmal Warten und Hochfahren.
    direkt = matrix.pop() if len(matrix) == 1 else {"name": "", "tests": ""}
    with open(os.environ["GITHUB_OUTPUT"], "a") as ausgabe:
        print(f"matrix={json.dumps(matrix)}", file=ausgabe)
        print(f"direkt_name={direkt['name']}\ndirekt_tests={direkt['tests']}", file=ausgabe)
        print(f"geraet={geraet}", file=ausgabe)
    print(geraet, direkt, json.dumps(matrix, indent=2))


if __name__ == "__main__":
    main()
