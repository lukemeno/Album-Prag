#!/usr/bin/env python3
"""Stellt die Webseiten aus web/ fertig zusammen. Lädt nichts hoch.

    python3 scripts/web_bauen.py https://album.example <Zielordner> <Angaben.json>

Setzt die Adresse in die Vorschau ein und legt die Liste angesagter Orte als trends.json dazu.
Angaben.json enthält "name", "anschrift", "mail" und "region" für die Seiten zu Datenschutz und Hilfe.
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


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    base, target = sys.argv[1].rstrip("/"), pathlib.Path(sys.argv[2])
    parts = urllib.parse.urlsplit(base)
    if parts.scheme != "https" or "." not in (parts.hostname or "") or parts.path or parts.query or parts.fragment or parts.username:
        sys.exit("Die Adresse muss die Form https://name.domain haben, ohne Pfad.")
    details = json.loads(pathlib.Path(sys.argv[3]).read_text(encoding="utf-8"))
    fields = {key: str(details.get(key, "")).strip() for key in ("name", "anschrift", "mail", "region")}
    missing = [key for key, value in fields.items() if not value]
    if missing or not re.fullmatch(r"[\w.+-]+@[\w-]+(\.[\w-]+)+", fields["mail"]):
        sys.exit(f"In {sys.argv[3]} fehlt etwas oder die Mailadresse stimmt nicht: {', '.join(missing) or 'mail'}")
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
    shutil.copyfile(ROOT / "Album/Resources/TrendCatalog.json", target / "trends.json")
    print(f"Fertig: {target}")


if __name__ == "__main__":
    main()
