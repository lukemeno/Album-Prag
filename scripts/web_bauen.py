#!/usr/bin/env python3
"""Stellt die Webseiten aus web/ fertig zusammen. Lädt nichts hoch.

    python3 scripts/web_bauen.py https://album.example <Zielordner>

Setzt die Adresse in die Vorschau ein und legt die Liste angesagter Orte als trends.json dazu.
"""

import pathlib
import shutil
import subprocess
import sys
import urllib.parse

ROOT = pathlib.Path(__file__).resolve().parent.parent


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    base, target = sys.argv[1].rstrip("/"), pathlib.Path(sys.argv[2])
    parts = urllib.parse.urlsplit(base)
    if parts.scheme != "https" or "." not in (parts.hostname or "") or parts.path or parts.query or parts.fragment or parts.username:
        sys.exit("Die Adresse muss die Form https://name.domain haben, ohne Pfad.")
    if target.exists() and any(target.iterdir()):
        sys.exit(f"{target} ist nicht leer.")
    subprocess.run([sys.executable, str(ROOT / "scripts/check_trend_catalog.py")], check=True)
    shutil.copytree(ROOT / "web", target, dirs_exist_ok=True, ignore=shutil.ignore_patterns("README.md"))
    for page in target.glob("*.html"):
        page.write_text(page.read_text(encoding="utf-8").replace("__BASIS__", base), encoding="utf-8")
    shutil.copyfile(ROOT / "Album/Resources/TrendCatalog.json", target / "trends.json")
    print(f"Fertig: {target}")


if __name__ == "__main__":
    main()
