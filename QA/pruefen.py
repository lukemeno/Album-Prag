#!/usr/bin/env python3
"""Holt das Ergebnis des Laufs "Prüfen" für einen Commit, ohne Mac. Anleitung: QA-PRUEFSCHLEIFE.md

  python3 QA/pruefen.py                     Ergebnis des aktuellen Commits
  python3 QA/pruefen.py --gegen <Commit>    zusätzlich zeigen, welche Bilder sich geändert haben
"""
import argparse, io, json, os, pathlib, re, subprocess, sys, tarfile, zipfile

SCHLUESSEL = os.environ.get("PRUEF_SCHLUESSEL", "/mnt/project-files/pruefschleife/schluessel.pem")


def git(*args):
    return subprocess.run(["git", *args], capture_output=True, text=True, check=True).stdout.strip()


def gh(pfad, roh=False):
    lauf = subprocess.run(["gh", "api", pfad], capture_output=True)
    if lauf.returncode:
        sys.exit(f"GitHub antwortet nicht auf {pfad}: {lauf.stderr.decode()[:300]}")
    return lauf.stdout if roh else json.loads(lauf.stdout)


def repo():
    return re.search(r"([\w.-]+/[\w.-]+?)(?:\.git)?/?$", git("remote", "get-url", "origin"))[1]


def letzter_lauf(basis, commit):
    laeufe = gh(f"{basis}/actions/workflows/pruefen.yml/runs?head_sha={commit}")["workflow_runs"]
    return laeufe[0] if laeufe else None


def holen(basis, lauf, ziel):
    """Lädt, entschlüsselt und entpackt alle fertigen Ergebnisse eines Laufs."""
    artefakte = gh(f"{basis}/actions/runs/{lauf['id']}/artifacts?per_page=100")["artifacts"]
    for artefakt in artefakte:
        name = artefakt["name"].removeprefix("ergebnis-")
        if name == artefakt["name"] or (ziel / name / "ergebnis.json").exists():
            continue
        with zipfile.ZipFile(io.BytesIO(gh(f"{basis}/actions/artifacts/{artefakt['id']}/zip", roh=True))) as archiv:
            daten = archiv.read(archiv.namelist()[0])
        klar = subprocess.run(["openssl", "smime", "-decrypt", "-binary", "-inform", "DER", "-inkey", SCHLUESSEL],
                              input=daten, capture_output=True, check=True).stdout
        ziel.mkdir(parents=True, exist_ok=True)
        with tarfile.open(fileobj=io.BytesIO(klar)) as tar:
            tar.extractall(ziel, filter="data")
    return sorted(ziel.glob("*/ergebnis.json"))


def bilder(ziel):
    return {b.stem: b for b in sorted(ziel.glob("*/bilder/*.jpg"))}


def boegen(auswahl, ziel, name):
    """Kontaktbögen zu je acht Bildern, damit sich viele Screens mit wenigen Blicken prüfen lassen."""
    from PIL import Image, ImageDraw
    for alt in ziel.glob(f"{name}-*.jpg"):
        alt.unlink()
    fertig = []
    for start in range(0, len(auswahl), 8):
        bogen = Image.new("RGB", (4 * 420, 2 * 920), "white")
        for i, (titel, datei) in enumerate(auswahl[start:start + 8]):
            with Image.open(datei) as bild:
                bild.thumbnail((400, 880))
                x, y = i % 4 * 420 + 10, i // 4 * 920 + 30
                bogen.paste(bild, (x, y))
            ImageDraw.Draw(bogen).text((x, y - 20), titel, fill="black")
        fertig.append(ziel / f"{name}-{start // 8 + 1:02}.jpg")
        bogen.save(fertig[-1], quality=85)
    return fertig


def anders(a, b):
    from PIL import Image, ImageChops
    with Image.open(a) as x, Image.open(b) as y:
        if x.size != y.size:
            return True
        unterschied = ImageChops.difference(x.convert("L"), y.convert("L")).point(lambda p: 255 if p > 24 else 0)
        return unterschied.histogram()[255] > x.width * x.height * 0.001


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--commit", default="HEAD")
    p.add_argument("--gegen", metavar="COMMIT", help="Commit eines früheren Laufs zum Bildvergleich")
    a = p.parse_args()
    basis = f"repos/{repo()}"
    commit = git("rev-parse", a.commit)
    lauf = letzter_lauf(basis, commit)
    if not lauf:
        sys.exit(f"Kein Lauf für {commit[:8]}. Gepusht? Commits, die nur .md ändern, werden nicht geprüft.")
    print(f"{lauf['html_url']}\n{commit[:8]}: {lauf['status']} {lauf['conclusion'] or ''}")
    for job in gh(f"{basis}/actions/runs/{lauf['id']}/jobs?per_page=100")["jobs"]:
        schritt = next((s["name"] for s in job.get("steps", []) if s["status"] == "in_progress"), "")
        print(f"  {job['name']}: {job['conclusion'] or job['status']} {schritt}")
        if job["name"] == "bauen" and job["conclusion"] == "failure":
            protokoll = gh(f"{basis}/actions/jobs/{job['id']}/logs", roh=True).decode(errors="replace")
            fehler = dict.fromkeys(z.split(" ", 1)[-1] for z in protokoll.splitlines() if re.search(r"\.swift:\d+.*error:", z))
            print("\n".join(f"    {z}" for z in list(fehler)[:30]))

    ziel = pathlib.Path(".qa-results/cloud") / f"{commit[:8]}-{lauf['id']}-{lauf['run_attempt']}"
    for datei in holen(basis, lauf, ziel):
        e = json.loads(datei.read_text())
        print(f"\n{e['name']}: {e['gruen']} grün, {len(e['neu_rot'])} neu rot, {len(e['bekannt_rot'])} bekannt rot, "
              f"{len(e['uebersprungen'])} übersprungen")
        for titel, schluessel in [("NEU ROT", "neu_rot"), ("wieder grün, bitte austragen", "wieder_gruen"), ("wacklig", "wacklig")]:
            for test in e[schluessel]:
                meldung = " ".join(e["tests"][test]["meldungen"])[:300]
                print(f"  {titel}: {test}\n    {meldung}" if meldung else f"  {titel}: {test}")
    alle = bilder(ziel)
    if alle:
        print("\nBilder:", ziel)
        for bogen in boegen(list(alle.items()), ziel, "bogen"):
            print(" ", bogen)
    if a.gegen:
        frueher = git("rev-parse", a.gegen)
        alter_lauf = letzter_lauf(basis, frueher)
        if not alter_lauf:
            sys.exit(f"Kein Lauf für {frueher[:8]} zum Vergleichen")
        alter_ordner = pathlib.Path(".qa-results/cloud") / f"{frueher[:8]}-{alter_lauf['id']}-{alter_lauf['run_attempt']}"
        holen(basis, alter_lauf, alter_ordner)
        vorher = bilder(alter_ordner)
        paare = []
        for name in alle:
            if name in vorher and anders(vorher[name], alle[name]):
                paare += [(f"{name} vorher", vorher[name]), (f"{name} jetzt", alle[name])]
        print(f"\nGeändert: {len(paare) // 2}, neu: {sorted(alle.keys() - vorher.keys())}, fehlt: {sorted(vorher.keys() - alle.keys())}")
        for bogen in boegen(paare, ziel, "vergleich"):
            print(" ", bogen)


if __name__ == "__main__":
    main()
