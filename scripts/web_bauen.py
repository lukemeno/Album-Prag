#!/usr/bin/env python3
"""Stellt die Webseiten aus web/ fertig zusammen. Lädt nichts hoch.

    python3 scripts/web_bauen.py https://album.example <Zielordner> <Angaben.json>

Setzt die Adresse in die Vorschau ein und legt die Liste angesagter Orte als trends.json dazu.
Die Adresse darf bei GitHub Pages einen Ordner enthalten, etwa https://konto.github.io/Repo.
Angaben.json enthält "name", "anschrift", "mail" und "region" für die Seiten zu Datenschutz und Hilfe,
bei einer eigenen Domain auch "webhoster", also wer die Webseiten ausliefert.
Die Datei gehört nicht ins öffentliche Repo.
"""

import datetime
import html
import json
import pathlib
import re
import shutil
import subprocess
import sys
import urllib.parse

ROOT = pathlib.Path(__file__).resolve().parent.parent
HOSTER = {"github.io": "GitHub Inc. (GitHub Pages)", "pages.dev": "Cloudflare Inc. (Cloudflare Pages)"}


def ohne_kopfzeilen(target, ordner):
    """GitHub Pages wertet _headers nicht aus. Was geht, steht dann in der Seite selbst."""
    regel = re.search(r"Content-Security-Policy: (.+)", (target / "_headers").read_text(encoding="utf-8")).group(1)
    # Diese Regel gilt nur als Kopfzeile, in der Seite meldet der Browser sie als Fehler.
    regel = regel.replace("; frame-ancestors 'none'", "")
    for page in target.glob("*.html"):
        text = page.read_text(encoding="utf-8")
        meta = f'<meta charset="utf-8">\n  <meta http-equiv="Content-Security-Policy" content="{regel}">'
        page.write_text(text.replace('<meta charset="utf-8">', meta, 1), encoding="utf-8")
    (target / "_headers").unlink()
    (target / ".nojekyll").touch()
    # iOS sucht die Datei nur direkt unter der Domain.
    if ordner:
        shutil.rmtree(target / ".well-known")


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    base, target = sys.argv[1].rstrip("/"), pathlib.Path(sys.argv[2])
    parts = urllib.parse.urlsplit(base)
    host = parts.hostname or ""
    github = host.endswith(".github.io")
    if parts.scheme != "https" or "." not in host or parts.query or parts.fragment or parts.username or (
            parts.path and not (github and re.fullmatch(r"/[\w.-]+", parts.path))):
        sys.exit("Die Adresse muss die Form https://name.domain haben. Ein Ordner geht nur bei GitHub Pages.")
    details = json.loads(pathlib.Path(sys.argv[3]).read_text(encoding="utf-8"))
    fields = {key: str(details.get(key, "")).strip() for key in ("name", "anschrift", "mail", "region")}
    missing = [key for key, value in fields.items() if not value]
    if missing or not re.fullmatch(r"[\w.+-]+@[\w-]+(\.[\w-]+)+", fields["mail"]):
        sys.exit(f"In {sys.argv[3]} fehlt etwas oder die Mailadresse stimmt nicht: {', '.join(missing) or 'mail'}")
    bekannt = next((name for ende, name in HOSTER.items() if host.endswith("." + ende)), "")
    fields["webhoster"] = bekannt or str(details.get("webhoster", "")).strip()
    if not fields["webhoster"]:
        sys.exit(f'In {sys.argv[3]} fehlt "webhoster": Wer liefert die Webseiten aus?')
    fields["stand"] = datetime.date.today().strftime("%d.%m.%Y")
    if target.exists() and any(target.iterdir()):
        sys.exit(f"{target} ist nicht leer.")
    subprocess.run([sys.executable, str(ROOT / "scripts/check_trend_catalog.py")], check=True)
    shutil.copytree(ROOT / "web", target, dirs_exist_ok=True, ignore=shutil.ignore_patterns("README.md"))
    for page in target.glob("*.html"):
        text = page.read_text(encoding="utf-8").replace("__BASIS__", base)
        for key, value in fields.items():
            text = text.replace(f"__{key.upper()}__", html.escape(value))
        page.write_text(text, encoding="utf-8")
    if github:
        ohne_kopfzeilen(target, parts.path)
    shutil.copyfile(ROOT / "Album/Resources/TrendCatalog.json", target / "trends.json")
    print(f"Fertig: {target}")


if __name__ == "__main__":
    main()
