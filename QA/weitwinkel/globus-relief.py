"""Färbt das gemeinfreie Relief von Natural Earth (NE2_50M_SR_W) auf die Palette von Weitwinkel um.

Aufruf: python3 QA/weitwinkel/globus-relief.py <NE2 als 4096x2048-PNG> <Ziel.jpg>
Quelle: https://www.naturalearthdata.com/downloads/50m-raster-data/50m-natural-earth-2/ (Public Domain)
"""
import sys
import numpy as np
from PIL import Image

quelle, ziel = sys.argv[1:3]
rgb = np.asarray(Image.open(quelle).convert("RGB")).astype(np.float32) / 255
r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
hell = rgb @ np.array([0.299, 0.587, 0.114], np.float32)

def stufe(x, a, e):
    t = np.clip((x - a) / (e - a), 0, 1)
    return (t * t * (3 - 2 * t))[..., None]

def farbe(*werte):
    return np.array(werte, np.float32) / 255

wasser = stufe(b - r, 0.08, 0.20)
gruen = stufe(g - np.maximum(r, b), 0.0, 0.17)
land = farbe(240, 236, 227) * (1 - gruen) + farbe(214, 220, 201) * gruen
land = land * (1 + (hell[..., None] - 0.80) * 0.34)
tiefe = np.clip((hell[..., None] - 0.45) / 0.22, 0, 1)
meer = farbe(150, 173, 184) * (1 - tiefe) + farbe(184, 202, 208) * tiefe
bild = land * (1 - wasser) + meer * wasser
Image.fromarray((np.clip(bild, 0, 1) * 255).astype(np.uint8)).save(ziel, quality=84, optimize=True, subsampling=0)
