#!/usr/bin/env python3
"""Baut die Screenshots für den App Store (1206 x 2622, ohne Alpha) aus den Aufnahmen des Katalogs.

    python3 scripts/store_bilder.py <Ordner mit 15-ideen.png usw.> <Zielordner>
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

GROESSE = (1206, 2622)
BILDER = [
    ("15-ideen", "Stimmt gemeinsam ab,\nwohin es geht"),
    ("26-tagesplan", "Aus Ideen wird\nein Plan für jeden Tag"),
    ("27-karte", "Alle Orte und Wege\nauf einer Karte"),
    ("62-fertige-reise", "Fertige Reisen,\nsofort übernommen"),
    ("64-ueberraschung-karte", "Kein Ziel?\nLasst euch überraschen"),
    ("41-rueckblick-titel", "Danach bleibt\neuer Rückblick"),
]
PAPIER, TINTE = (247, 246, 244), (23, 23, 29)
HOEHE, OBEN, RAND, RADIUS = 2060, 474, 14, 118
SCHRIFT = Path(__file__).resolve().parent.parent / "Album/Fonts/Inter-Variable.ttf"


def maske(groesse, radius):
    gross = Image.new("L", (groesse[0] * 4, groesse[1] * 4))
    ImageDraw.Draw(gross).rounded_rectangle((0, 0, gross.width - 1, gross.height - 1), radius * 4, fill=255)
    return gross.resize(groesse, Image.LANCZOS)


def baue(aufnahme, text):
    schrift = ImageFont.truetype(str(SCHRIFT), 84)
    schrift.set_variation_by_axes([32 if achse["name"] in (b"Optical Size", "Optical Size") else 700
                                   for achse in schrift.get_variation_axes()])
    bild = Image.new("RGB", GROESSE, PAPIER)
    ImageDraw.Draw(bild).multiline_text((GROESSE[0] / 2, 262), text, font=schrift, fill=TINTE,
                                        anchor="mm", align="center", spacing=22)
    schirm = Image.open(aufnahme).convert("RGB")
    schirm = schirm.resize((round(schirm.width * HOEHE / schirm.height), HOEHE), Image.LANCZOS)
    links = (GROESSE[0] - schirm.width) // 2
    rahmen = (schirm.width + 2 * RAND, HOEHE + 2 * RAND)
    bild.paste(TINTE, (links - RAND, OBEN - RAND), maske(rahmen, RADIUS + RAND))
    bild.paste(schirm, (links, OBEN), maske(schirm.size, RADIUS))
    return bild


def main():
    quelle, ziel = map(Path, sys.argv[1:3])
    ziel.mkdir(parents=True, exist_ok=True)
    for nummer, (name, text) in enumerate(BILDER, 1):
        treffer = next((quelle / (name + e) for e in (".png", ".jpg") if (quelle / (name + e)).exists()), None)
        if treffer is None:
            sys.exit(f"Aufnahme fehlt: {name}")
        baue(treffer, text).save(ziel / f"{nummer}-{name[3:]}.png")
    print(f"{len(BILDER)} Bilder in {ziel}")


if __name__ == "__main__":
    main()
