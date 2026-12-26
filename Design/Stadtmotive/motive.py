#!/usr/bin/env python3
"""Zeichnet die Stadtmotive im Stil von ReisePrag und ReisePorto als SVG, 1200 × 600.

  python3 Design/Stadtmotive/motive.py <Zielordner> [Stadt …]

Danach rendert `rendern.js` daraus PNG für `Album/Assets.xcassets`.
Das Wahrzeichen steht bei etwa 62 Prozent der Breite: Hochkant zeigt die App 43 bis 89 Prozent, als Vorschaubild 25 bis 75.
"""
import math
import pathlib
import random
import sys

B, H = 1200, 600


class Bild:
    def __init__(self, name, himmel, sonne, sonnenfarbe="#FFF4CC", vogel="#26375C", wolke="#FFFFFF"):
        self.name, self.teile, self.defs = name, [], []
        self.zufall = random.Random(name)
        stops = "".join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in himmel)
        self.defs.append(f'<linearGradient id="himmel" x1="0" y1="0" x2="0" y2="1">{stops}</linearGradient>')
        self.rect(0, 0, B, H, "url(#himmel)")
        x, y, r = sonne
        for faktor, deck in ((2.05, 0.13), (1.42, 0.2)):
            self.kreis(x, y, r * faktor, sonnenfarbe, deck)
        self.kreis(x, y, r, sonnenfarbe)
        for wx, wy, wb in ((60, 74, 250), (430, 40, 210), (860, 92, 280), (1010, 36, 170)):
            self.pfad(f"M{wx} {wy} Q{wx + wb * 0.45} {wy - 14} {wx + wb} {wy} Q{wx + wb * 0.5} {wy + 3} {wx} {wy}Z", wolke, 0.32)
        self.vogel = vogel

    def add(self, s): self.teile.append(s)
    def rect(self, x, y, b, h, f, r=0, o=1): self.add(f'<rect x="{x:.1f}" y="{y:.1f}" width="{b:.1f}" height="{h:.1f}" rx="{r}" fill="{f}" opacity="{o}"/>')
    def kreis(self, x, y, r, f, o=1): self.add(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{f}" opacity="{o}"/>')
    def pfad(self, d, f="none", o=1, s=None, w=0): self.add(f'<path d="{d}" fill="{f}" opacity="{o}"' + (f' stroke="{s}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"' if s else "") + "/>")
    def poly(self, punkte, f, o=1): self.add('<polygon points="' + " ".join(f"{x:.1f},{y:.1f}" for x, y in punkte) + f'" fill="{f}" opacity="{o}"/>')
    def linie(self, x1, y1, x2, y2, f, w=3, o=1): self.pfad(f"M{x1:.1f} {y1:.1f}L{x2:.1f} {y2:.1f}", "none", o, f, w)
    def bogen(self, x, y, b, h, f, o=1):
        """Rundbogen: x links, y unten."""
        r = b / 2
        self.pfad(f"M{x:.1f} {y:.1f}V{y - h + r:.1f}A{r:.1f} {r:.1f} 0 0 1 {x + b:.1f} {y - h + r:.1f}V{y:.1f}Z", f, o)

    def voegel(self, x, y, n=4):
        for i in range(n):
            vx, vy = x + i * 38 + self.zufall.randint(-6, 6), y + self.zufall.randint(-14, 14)
            self.pfad(f"M{vx - 15} {vy - 3}Q{vx - 7} {vy - 9} {vx} {vy + 4}Q{vx + 7} {vy - 9} {vx + 15} {vy - 3}", "none", 1, self.vogel, 3.4)

    def huegel(self, hoehen, f, unten=H, o=1):
        schritt = B / (len(hoehen) - 1)
        d = f"M0 {hoehen[0]}"
        for i in range(1, len(hoehen)):
            x0, x1 = (i - 1) * schritt, i * schritt
            d += f"C{x0 + schritt / 2:.0f} {hoehen[i - 1]} {x1 - schritt / 2:.0f} {hoehen[i]} {x1:.0f} {hoehen[i]}"
        self.pfad(d + f"L{B} {unten}L0 {unten}Z", f, o)

    def fenster(self, x, y, b, h, f, spalten, zeilen, fb=6, fh=9, chance=1.0, o=0.9):
        for i in range(spalten):
            for j in range(zeilen):
                if self.zufall.random() <= chance:
                    self.rect(x + (i + 0.5) * b / spalten - fb / 2, y + (j + 0.5) * h / zeilen - fh / 2, fb, fh, f, 0.8, o)

    def zeile(self, von, bis, boden, hmin, hmax, farben, dach="giebel", licht="#F9DF9B", bmin=36, bmax=62, chance=0.55, dachfarben=None):
        """Eine Häuserreihe von `von` bis `bis` auf der Höhe `boden`."""
        x = von
        while x < bis:
            b = self.zufall.randint(bmin, bmax)
            h = self.zufall.randint(hmin, hmax)
            f = self.zufall.choice(farben)
            df = self.zufall.choice(dachfarben) if dachfarben else f
            y = boden - h
            self.rect(x, y, b + 0.6, h, f)
            if dach == "giebel": self.poly([(x - 2, y), (x + b / 2, y - b * 0.42), (x + b + 2, y)], df)
            elif dach == "walm": self.poly([(x - 3, y), (x + 7, y - 15), (x + b - 7, y - 15), (x + b + 3, y)], df)
            elif dach == "mansarde":
                self.poly([(x - 1, y), (x + 5, y - 17), (x + b - 5, y - 17), (x + b + 1, y)], df)
                self.rect(x + b * 0.7, y - 27, 6, 12, df)
            elif dach == "flach" and self.zufall.random() < 0.35: self.rect(x + b * 0.3, y - 9, b * 0.35, 10, f)
            self.fenster(x + 3, y + 5, b - 6, h - 10, licht, max(1, b // 15), max(1, h // 23), 5, 8, chance)
            x += b

    def wasser(self, y, oben, unten, glanz="#FFFFFF", n=46):
        self.defs.append(f'<linearGradient id="wasser" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{oben}"/><stop offset="1" stop-color="{unten}"/></linearGradient>')
        self.rect(0, y, B, H - y, "url(#wasser)")
        for _ in range(n):
            gx, gy, gb = self.zufall.randint(0, B), self.zufall.randint(int(y) + 8, H - 6), self.zufall.randint(14, 58)
            self.rect(gx, gy, gb, 2.4, glanz, 1.2, self.zufall.uniform(0.16, 0.5))

    def laternen(self, y, f, abstand=92, start=30):
        for x in range(start, B, abstand):
            self.rect(x - 1.5, y - 34, 3, 34, f); self.kreis(x, y - 37, 5.5, "#FCE39A")

    def boot(self, x, y, rumpf="#26375C", segel=("#F6C98A", "#FBF3E2")):
        self.poly([(x - 4, y - 66), (x - 4, y - 8), (x - 34, y - 8)], segel[0])
        self.poly([(x + 3, y - 74), (x + 3, y - 8), (x + 44, y - 8)], segel[1])
        self.rect(x - 1.5, y - 80, 3, 76, rumpf); self.poly([(x - 46, y - 4), (x + 50, y - 4), (x + 38, y + 9), (x - 32, y + 9)], rumpf)

    def baum(self, x, y, r, f, stamm):
        self.rect(x - 2.5, y - r * 1.2, 5, r * 1.2, stamm); self.kreis(x, y - r * 1.75, r, f); self.kreis(x - r * 0.6, y - r * 1.35, r * 0.7, f); self.kreis(x + r * 0.6, y - r * 1.35, r * 0.7, f)

    def svg(self):
        return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {B} {H}"><defs>{"".join(self.defs)}</defs>{"".join(self.teile)}</svg>'


BLAU, NACHT, SCHIEFER, DUNST = "#24365C", "#182642", "#3F5878", "#6B7FA0"


def rom():
    b = Bild("Rom", [(0, "#F2A777"), (0.5, "#FBCF9B"), (1, "#FDE6BF")], (1010, 175, 74), "#FFF3D2", "#6B3A3A")
    b.huegel([330, 290, 340, 310, 330, 300], "#D99A7B"); b.voegel(470, 105)
    # Petersdom in der Ferne
    f = "#B9735F"
    b.rect(215, 340, 190, 110, f); b.rect(262, 300, 96, 42, f); b.pfad("M262 302C262 222 358 222 358 302Z", f); b.rect(302, 218, 16, 28, f); b.rect(308.5, 196, 3, 24, f); b.rect(303, 203, 14, 3, f)
    for i in range(6): b.rect(270 + i * 15, 308, 5, 26, "#F6CE9C", 1, 0.8)
    b.fenster(222, 350, 176, 60, "#F6CE9C", 9, 2, 6, 11)
    b.zeile(0, B, 470, 40, 92, ["#C9805F", "#D79468", "#BF7359"], "walm", "#FBE0AE", dachfarben=["#A4543F", "#B5614A"])
    # Kolosseum
    x0, x1, unten = 560, 950, 505
    stein, schatten, loch = "#F0C48E", "#DCA470", "#8A4A3C"
    b.pfad(f"M{x0} {unten}V262Q{(x0 + x1) / 2 - 60} 232 {x0 + 232} 243L{x0 + 246} 268L{x0 + 262} 272L{x0 + 274} 306L{x0 + 292} 310L{x0 + 300} 338Q{x1 - 40} 340 {x1} 350V{unten}Z", stein)
    b.pfad(f"M{x0 + 232} 243L{x0 + 246} 268L{x0 + 262} 272L{x0 + 274} 306L{x0 + 292} 310L{x0 + 300} 338Q{x1 - 40} 340 {x1} 350V{unten}H{x0 + 300}V360L{x0 + 232} 300Z", schatten, 0.55)
    for y, h, bis in ((312, 40, x0 + 262), (372, 44, x1), (434, 46, x1), (497, 48, x1)):
        n = int((bis - x0 - 12) // 32)
        for i in range(n): b.bogen(x0 + 13 + i * 32, y, 19, h, loch, 0.9)
        b.rect(x0 - 3, y + 5, bis - x0 + (3 if bis < x1 else 6), 5, "#FBE0B4")
    for i in range(7): b.rect(x0 + 17 + i * 32, 256 - (0 if i else -4), 9, 11, loch, 1, 0.75)
    # Pinien
    for x, y, s in ((120, 520, 1.15), (500, 520, 0.8), (1040, 520, 1.1), (1130, 525, 0.85)):
        b.rect(x - 4 * s, y - 150 * s, 8 * s, 150 * s, "#5B3230"); b.pfad(f"M{x - 78 * s} {y - 140 * s}C{x - 70 * s} {y - 205 * s} {x + 70 * s} {y - 205 * s} {x + 78 * s} {y - 140 * s}Q{x} {y - 124 * s} {x - 78 * s} {y - 140 * s}Z", "#4F6A52"); b.pfad(f"M{x - 60 * s} {y - 158 * s}C{x - 40 * s} {y - 196 * s} {x + 30 * s} {y - 198 * s} {x + 48 * s} {y - 170 * s}Q{x} {y - 160 * s} {x - 60 * s} {y - 158 * s}Z", "#6A8560")
    b.huegel([508, 498, 506, 500, 504], "#8A4A3C"); b.huegel([560, 540, 556, 545, 560], "#643430")
    return b


def barcelona():
    b = Bild("Barcelona", [(0, "#7FB6D6"), (0.55, "#F9D9B0"), (1, "#FCE8CB")], (985, 170, 70), "#FFF5D8", "#3B4A66")
    b.huegel([330, 270, 250, 300, 280, 320], "#9DB3BE"); b.voegel(330, 120)
    b.zeile(0, B, 470, 60, 125, ["#C9A79A", "#D8B7A0", "#B99A97"], "flach", "#FFF0CC", chance=0.5)
    st, st2, dunkel = "#B9785A", "#9F6249", "#6F3F35"
    cx = 745
    b.rect(cx - 128, 372, 256, 110, st2)
    def turm(x, oben, br, f):
        b.pfad(f"M{x - br} 482V{oben + 120}C{x - br} {oben + 60} {x - br * 0.45} {oben + 25} {x - 3} {oben}H{x + 3}C{x + br * 0.45} {oben + 25} {x + br} {oben + 60} {x + br} {oben + 120}V482Z", f)
        for i in range(7):
            w = br * (0.42 + 0.09 * i); b.rect(x - w / 2, oben + 38 + i * 21, w, 9, dunkel, 2, 0.62)
        b.kreis(x, oben - 4, 6, "#F5CE72"); b.rect(x - 2, oben - 22, 4, 16, "#F5CE72"); b.rect(x - 7, oben - 17, 14, 4, "#F5CE72")
    turm(cx, 92, 31, st2)
    for x, o in ((cx - 58, 158), (cx + 58, 158)): turm(x, o, 23, st2)
    for x, o in ((cx - 104, 212), (cx - 36, 184), (cx + 36, 184), (cx + 104, 212)): turm(x, o, 21, st)
    b.poly([(cx - 78, 420), (cx, 336), (cx + 78, 420), (cx + 78, 482), (cx - 78, 482)], "#D39A72")
    b.bogen(cx - 22, 482, 44, 84, dunkel); b.bogen(cx - 62, 482, 26, 54, dunkel); b.bogen(cx + 36, 482, 26, 54, dunkel); b.kreis(cx, 384, 11, "#FCE4A8")
    b.zeile(0, 585, 512, 70, 118, ["#E98C6A", "#F3C27A", "#E7A98A", "#F6E0BC", "#8FB7B4"], "walm", "#6B4A4A", chance=0.9, dachfarben=["#C0593F", "#A94C3A"])
    b.zeile(912, B, 512, 70, 118, ["#F3C27A", "#E98C6A", "#F6E0BC", "#8FB7B4"], "walm", "#6B4A4A", chance=0.9, dachfarben=["#C0593F", "#A94C3A"])
    b.rect(0, 480, B, 34, "#6F8F6E")
    for x in range(10, B, 46): b.baum(x, 520, 17, "#5F8464" if x % 4 else "#739A70", "#4A4038")
    b.wasser(516, "#5FA6B4", "#3E7F95"); b.boot(355, 566)
    return b


def lissabon():
    b = Bild("Lissabon", [(0, "#8CC3DE"), (0.55, "#FBE3BE"), (1, "#FDEBD0")], (1000, 150, 68), "#FFF6DC", "#3B4A66")
    b.huegel([360, 350, 330, 340, 322, 335], "#A9C2C4"); b.voegel(560, 92)
    rot = "#C4523F"
    for x in (700, 1080):
        for dx in (-9, 9): b.rect(x + dx - 3, 176, 6, 250, rot)
        for y in (200, 250, 300): b.rect(x - 12, y, 24, 5, rot)
    b.rect(480, 338, 720, 9, rot)
    for d in ("M480 330Q600 330 700 180", "M700 180Q890 470 1080 180", "M1080 180Q1150 300 1200 316"): b.pfad(d, "none", 1, rot, 4)
    for x in range(720, 1080, 20):
        t = (x - 700) / 380; b.linie(x, (1 - t) ** 2 * 180 + 2 * t * (1 - t) * 470 + t * t * 180, x, 338, rot, 1.6)
    b.wasser(405, "#7FBBC6", "#4C93A8", n=30)
    # Burg und Häuser am Hang
    b.pfad("M0 200Q150 170 290 220T560 420L640 520H0Z", "#7E9B78")
    b.rect(70, 150, 210, 60, "#C8A77E")
    for x in (70, 150, 236): b.rect(x, 126, 40, 86, "#D8B88C"); [b.rect(x + i * 14, 118, 8, 10, "#D8B88C") for i in range(3)]
    farben, dach = ["#F7E3C4", "#F2B7A0", "#F5D07F", "#9CC7CF", "#FBF1E2", "#E99B7C"], ["#C95F45", "#B8513C"]
    for y, bis in ((290, 330), (355, 430), (425, 540), (500, 620)): b.zeile(-10, bis, y, 46, 74, farben, "walm", "#6A5560", 38, 58, 0.85, dach)
    b.pfad("M0 505Q600 470 1200 500V600H0Z", "#8B7F86"); b.pfad("M0 540Q600 505 1200 532V600H0Z", "#6E6470")
    b.pfad("M0 556Q600 521 1200 548", "none", 1, "#C7BEC4", 3); b.pfad("M0 580Q600 545 1200 572", "none", 1, "#C7BEC4", 3)
    # Straßenbahn 28
    x, y = 640, 400
    b.rect(x, y, 230, 122, "#F4B93A", 12); b.rect(x, y + 64, 230, 10, "#FFF3D8"); b.rect(x + 8, y - 12, 214, 18, "#FFF3D8", 7)
    for i in range(5): b.rect(x + 16 + i * 41, y + 15, 32, 40, "#36506B", 4); b.rect(x + 20 + i * 41, y + 19, 10, 32, "#7FA5B8", 3, 0.6)
    b.rect(x + 12, y + 108, 206, 18, "#4A3B3B", 5); b.kreis(x + 60, y + 128, 13, "#33292C"); b.kreis(x + 170, y + 128, 13, "#33292C"); b.kreis(x + 60, y + 128, 5, "#8B7F86"); b.kreis(x + 170, y + 128, 5, "#8B7F86")
    b.rect(x + 92, y + 82, 46, 18, "#C4523F", 4); b.kreis(x + 218, y + 88, 7, "#FFF3D8")
    b.linie(x + 120, y - 12, x + 150, y - 60, "#4A3B3B", 4); b.linie(0, 330, 1200, 344, "#4A3B3B", 2, 0.7)
    return b


def london():
    b = Bild("London", [(0, "#8FA6CC"), (0.5, "#F4CDB2"), (1, "#FBE3C6")], (560, 170, 70), "#FFF2CF")
    b.huegel([360, 345, 355, 340, 352], "#A9AFC6"); b.voegel(300, 90)
    # Riesenrad
    rx, ry, r = 1010, 300, 132
    b.linie(rx, ry, rx - 60, 470, SCHIEFER, 7); b.linie(rx, ry, rx + 60, 470, SCHIEFER, 7)
    b.pfad(f"M{rx - r} {ry}a{r} {r} 0 1 0 {2 * r} 0a{r} {r} 0 1 0 {-2 * r} 0", "none", 1, SCHIEFER, 6)
    for i in range(24):
        a = i * math.pi / 12; b.linie(rx, ry, rx + r * math.cos(a), ry + r * math.sin(a), DUNST, 1.4, 0.8); b.kreis(rx + (r + 7) * math.cos(a), ry + (r + 7) * math.sin(a), 6, BLAU)
    b.kreis(rx, ry, 9, BLAU)
    # Saint Paul's
    f = DUNST
    b.rect(150, 330, 170, 130, f); b.rect(194, 290, 82, 44, f); b.pfad("M194 292C194 222 276 222 276 292Z", f); b.rect(229, 212, 12, 28, f); b.rect(233.5, 190, 3, 24, f); b.rect(228, 197, 14, 3, f)
    b.zeile(0, B, 470, 50, 112, [DUNST, "#7588A8", "#5F7496"], "mansarde", chance=0.45)
    # Parlament und Elizabeth Tower
    b.rect(330, 372, 400, 110, BLAU)
    for i in range(18): b.poly([(334 + i * 22, 374), (340 + i * 22, 350), (346 + i * 22, 374)], BLAU); b.rect(336 + i * 22, 392, 7, 22, "#F9DF9B", 2, 0.85 if i % 3 else 0.35); b.rect(336 + i * 22, 430, 7, 22, "#F9DF9B", 2, 0.35 if i % 4 else 0.85)
    b.rect(330, 268, 62, 210, NACHT); [b.rect(x, 246, 8, 30, NACHT) for x in (328, 386)]; b.rect(358, 214, 5, 56, NACHT); b.poly([(363, 216), (396, 226), (363, 238)], "#C4523F"); b.fenster(336, 285, 50, 170, "#F9DF9B", 3, 6, 6, 16, 0.6)
    x = 712
    b.rect(x, 210, 66, 274, NACHT); b.rect(x - 5, 200, 76, 12, NACHT); b.rect(x - 5, 278, 76, 7, "#C9A25E")
    b.kreis(x + 33, 243, 25, "#C9A25E"); b.kreis(x + 33, 243, 21.5, "#FFF4D6"); b.linie(x + 33, 243, x + 33, 228, NACHT, 3.4); b.linie(x + 33, 243, x + 44, 249, NACHT, 3.4)
    b.poly([(x - 3, 200), (x + 10, 164), (x + 56, 164), (x + 69, 200)], BLAU); b.rect(x + 12, 146, 42, 20, NACHT); b.fenster(x + 13, 146, 40, 19, "#F9DF9B", 5, 1, 4, 12); b.poly([(x + 9, 147), (x + 33, 82), (x + 57, 147)], BLAU); b.rect(x + 31.5, 58, 3, 28, "#C9A25E")
    for i in range(3): b.rect(x + 12 + i * 17, 296, 7, 170, "#5C7093", 2, 0.65)
    # Brücke
    b.rect(0, 466, B, 34, NACHT); b.rect(0, 462, B, 5, "#4C6A5E")
    b.wasser(500, "#E9BFAF", "#7F88A8", "#FCE9B8")
    for i in range(-1, 6):
        bx = 40 + i * 230; b.pfad(f"M{bx - 24} 498H{bx + 24}V552H{bx - 24}Z", NACHT); b.pfad(f"M{bx + 24} 500V540Q{bx + 115} 488 {bx + 206} 540V500Z", NACHT)
    b.rect(452, 420, 128, 46, "#C4392F", 5); b.rect(458, 426, 116, 13, "#F6E3C2", 2); b.rect(458, 445, 116, 11, "#F6E3C2", 2); [b.rect(458 + i * 20, 424, 3, 34, "#C4392F") for i in range(1, 6)]; b.kreis(478, 467, 8, "#101A30"); b.kreis(556, 467, 8, "#101A30")
    b.laternen(464, NACHT, 115, 20)
    return b


def amsterdam():
    b = Bild("Amsterdam", [(0, "#8DB8D2"), (0.5, "#F8DDBB"), (1, "#FCE9CE")], (300, 160, 66), "#FFF5D8", "#3A4760")
    b.huegel([380, 370, 380, 372, 380], "#B9C4C2"); b.voegel(420, 88)
    # Westerturm
    x, f = 885, "#7D8CA0"
    b.rect(x - 34, 210, 68, 250, f); b.rect(x - 26, 160, 52, 52, "#92A0B0"); b.rect(x - 18, 118, 36, 44, f); b.pfad(f"M{x - 20} 120C{x - 22} 88 {x + 22} 88 {x + 20} 120Z", "#4E7C93"); b.rect(x - 2, 62, 4, 34, "#E3B04B"); b.kreis(x, 90, 7, "#E3B04B"); b.kreis(x, 186, 14, "#FFF4D6"); b.linie(x, 186, x, 177, f, 2.4); b.linie(x, 186, x + 6, 189, f, 2.4)
    farben = ["#A9493C", "#3F5A6B", "#D9A45B", "#7A3B3A", "#E8D7BC", "#56736A", "#C46A4A", "#39465C", "#B98A6A", "#8F4C44"]
    x, i, boden = -20, 0, 478
    while x < B:
        w = [84, 72, 90, 76, 82][i % 5]; h = [236, 204, 252, 218, 190, 242, 210][i % 7]; c = farben[i % len(farben)]; y = boden - h
        weiss = "#FBF3E4" if c != "#E8D7BC" else "#8B6F57"
        b.rect(x, y, w, h, c)
        art = i % 4
        if art == 0:  # Treppengiebel
            for k in range(4): b.rect(x + k * w / 9, y - (k + 1) * 13, w - 2 * k * w / 9, 14, c); b.rect(x + k * w / 9 - 1, y - (k + 1) * 13 - 3, w / 9 + 2, 4, weiss); b.rect(x + w - (k + 1) * w / 9 - 1, y - (k + 1) * 13 - 3, w / 9 + 2, 4, weiss)
            oben = y - 52
        elif art == 1:  # Glockengiebel
            b.pfad(f"M{x} {y}C{x + 16} {y - 8} {x + 12} {y - 42} {x + w / 2 - 14} {y - 50}H{x + w / 2 + 14}C{x + w - 12} {y - 42} {x + w - 16} {y - 8} {x + w} {y}Z", c, 1, weiss, 3.4); oben = y - 50
        elif art == 2:  # Halsgiebel
            b.rect(x + w * 0.28, y - 52, w * 0.44, 54, c); b.pfad(f"M{x} {y}Q{x + w * 0.24} {y - 4} {x + w * 0.28} {y - 40}V{y}Z", weiss); b.pfad(f"M{x + w} {y}Q{x + w * 0.76} {y - 4} {x + w * 0.72} {y - 40}V{y}Z", weiss); b.poly([(x + w * 0.24, y - 50), (x + w / 2, y - 70), (x + w * 0.76, y - 50)], weiss); oben = y - 52
        else:
            b.poly([(x, y), (x + w / 2, y - 48), (x + w, y)], c); b.pfad(f"M{x} {y}L{x + w / 2} {y - 48}L{x + w} {y}", "none", 1, weiss, 3.4); oben = y - 40
        b.rect(x + w / 2 - 7, oben + 22, 14, 20, "#FCE3A6", 1); b.linie(x + w / 2, oben + 12, x + w / 2 + 10, oben + 12, weiss, 3)
        z = int(h // 52)
        for r in range(z):
            for s in range(3):
                fx, fy = x + 9 + s * (w - 18) / 3 + ((w - 18) / 3 - 15) / 2, y + 12 + r * 48
                if fy + 30 < boden - 40: b.rect(fx - 2, fy - 2, 19, 32, weiss, 1); b.rect(fx, fy, 15, 28, "#FCE3A6" if b.zufall.random() < 0.4 else "#5F7F92"); b.rect(fx + 6.6, fy, 1.8, 28, weiss); b.rect(fx, fy + 13, 15, 1.8, weiss)
        b.rect(x + w / 2 - 9, boden - 36, 18, 36, "#2F3F3C", 1); b.rect(x + 9, boden - 30, 16, 24, "#FCE3A6", 1, 0.9); b.rect(x + w - 25, boden - 30, 16, 24, "#FCE3A6", 1, 0.9)
        x += w; i += 1
    b.rect(0, 474, B, 30, "#6A4B45"); b.rect(0, 472, B, 5, "#C9AE93")
    for x in (120, 470, 1080): b.baum(x, 474, 30, "#7E9A5F", "#4B3A33"); b.kreis(x + 14, 420, 18, "#94AE6C")
    b.wasser(502, "#6E98A2", "#3F6675", "#FFF0C6")
    # Hausboot und Fahrrad
    b.pfad("M560 540H860L838 570H586Z", "#2F3F4D"); b.rect(600, 508, 210, 34, "#C4523F", 4); b.rect(592, 503, 226, 8, "#FBF3E4", 3); [b.rect(614 + k * 38, 517, 24, 15, "#FCE3A6", 2) for k in range(5)]
    for kx in (300, 344): b.pfad(f"M{kx - 15} 459a15 15 0 1 0 30 0a15 15 0 1 0 -30 0", "none", 1, "#1F2A3A", 3)
    b.pfad("M300 459L314 434H336L322 459H300M322 459L310 428M344 459L332 424H342M304 428H316", "none", 1, "#1F2A3A", 3)
    return b


def kopenhagen():
    b = Bild("Kopenhagen", [(0, "#79B4D8"), (0.55, "#CFE4E4"), (1, "#FBEBCB")], (950, 140, 62), "#FFF7DF", "#33506B")
    b.huegel([390, 380, 388, 380, 390], "#AFC8CF"); b.voegel(250, 95)
    # Erlöserkirche mit gewundener Spitze
    x, f = 480, "#5F7F93"
    b.rect(x - 34, 250, 68, 220, f); b.rect(x - 26, 214, 52, 38, "#6F90A3")
    for k in range(7): w = 27 - k * 3.5; y = 214 - k * 17; b.poly([(x - w, y), (x + w, y - 7), (x + w - 3.5, y - 18), (x - w + 3.5, y - 11)], "#476577"); b.linie(x - w - 2, y, x + w + 2, y - 7, "#E3B04B", 3.4)
    b.kreis(x, 86, 6, "#E3B04B"); b.rect(x - 1.5, 62, 3, 22, "#E3B04B")
    farben = ["#E4B23F", "#C9523F", "#EDE3D0", "#4F86A6", "#E58A4B", "#7FAE98", "#D97A78", "#F0CF7A", "#A8433A", "#5D93B4"]
    x, i, boden = -30, 0, 486
    while x < B:
        w = [88, 102, 76, 94, 82][i % 5]; h = [176, 206, 160, 190, 218, 170][i % 6]; c = farben[i % 10]; y = boden - h; dach = "#B4543D" if i % 3 else "#4A5563"
        b.rect(x, y, w, h, c); b.poly([(x - 3, y), (x + 9, y - 40), (x + w - 9, y - 40), (x + w + 3, y)], dach); b.rect(x + w * 0.68, y - 58, 12, 24, "#8A4A3C")
        for s in range(2): gx = x + w * (0.27 + 0.44 * s); b.poly([(gx - 11, y - 14), (gx, y - 28), (gx + 11, y - 14)], "#FBF3E4"); b.rect(gx - 9, y - 15, 18, 15, "#FBF3E4"); b.rect(gx - 5, y - 13, 10, 11, "#3F5A6B")
        n = 4 if w > 90 else 3
        for r in range(int((h - 50) // 38)):
            for s in range(n): fx = x + (s + 0.5) * w / n - 7; b.rect(fx - 1.6, y + 12 + r * 38 - 1.6, 17.2, 27.2, "#FBF3E4"); b.rect(fx, y + 12 + r * 38, 14, 24, "#FCE3A6" if b.zufall.random() < 0.3 else "#4A6A80"); b.rect(fx + 6.2, y + 12 + r * 38, 1.6, 24, "#FBF3E4")
        b.rect(x, boden - 34, w, 34, "#33454F", 0, 0.32); b.poly([(x + 6, boden - 34), (x + w - 6, boden - 34), (x + w, boden - 20), (x, boden - 20)], ["#FBF3E4", "#C9523F", "#33506B"][i % 3])
        x += w; i += 1
    b.rect(0, 484, B, 22, "#7A6A66"); b.rect(0, 481, B, 5, "#D8CBB8"); b.wasser(505, "#5E9DB4", "#35708C")
    for x, s, rumpf in ((730, 1.0, "#26405A"), (930, 0.82, "#7A3B3A"), (200, 0.9, "#26405A")):
        y = 556
        for dx, hh in ((-42, 270), (34, 300)):
            b.rect(x + dx * s - 2.5, y - hh * s, 5, hh * s, "#5B3F33"); b.linie(x + dx * s - 26 * s, y - hh * s * 0.72, x + dx * s + 26 * s, y - hh * s * 0.72, "#5B3F33", 3.4); b.linie(x + dx * s, y - hh * s, x - 104 * s, y - 24 * s, "#5B3F33", 1.5, 0.8); b.linie(x + dx * s, y - hh * s, x + 110 * s, y - 24 * s, "#5B3F33", 1.5, 0.8)
        b.pfad(f"M{x - 112 * s} {y - 26 * s}Q{x} {y - 8 * s} {x + 122 * s} {y - 30 * s}L{x + 96 * s} {y + 12 * s}Q{x} {y + 20 * s} {x - 84 * s} {y + 12 * s}Z", rumpf); b.pfad(f"M{x - 106 * s} {y - 17 * s}Q{x} {y + 1 * s} {x + 115 * s} {y - 21 * s}", "none", 1, "#FBF3E4", 3.4)
        b.poly([(x + 34 * s, y - 300 * s), (x + 62 * s, y - 293 * s), (x + 34 * s, y - 284 * s)], "#C9393A")
    return b


def budapest():
    b = Bild("Budapest", [(0, "#5B4E8C"), (0.45, "#E88F86"), (0.8, "#FBC99A"), (1, "#FCD9AE")], (985, 190, 72), "#FFEFC4", "#33285A")
    b.huegel([300, 330, 370, 350, 330, 300], "#A97A9C"); b.voegel(420, 110)
    b.zeile(0, B, 470, 44, 96, ["#7A5C8E", "#876599", "#6C5284"], "mansarde", "#FCD98F", chance=0.5)
    # Burgberg
    b.pfad("M0 330Q130 300 260 350T430 480H0Z", "#5B4578"); b.rect(40, 266, 210, 60, "#6C5288"); b.pfad("M122 268C122 226 168 226 168 268Z", "#4C7F86"); b.rect(143, 214, 4, 24, "#4C7F86"); b.fenster(46, 274, 198, 44, "#FCD98F", 13, 2, 6, 11, 0.8)
    # Parlament
    cx, wand, dach, hell = 750, "#F4D3AE", "#8C3F4A", "#5B3A5A"
    b.rect(cx - 262, 388, 524, 104, wand)
    b.poly([(cx - 262, 390), (cx - 246, 352), (cx - 96, 352), (cx - 84, 390)], dach); b.poly([(cx + 262, 390), (cx + 246, 352), (cx + 96, 352), (cx + 84, 390)], dach)
    for i in range(24): fx = cx - 252 + i * 22; b.bogen(fx, 432, 10, 28, hell, 0.85); b.bogen(fx, 480, 10, 34, hell, 0.85)
    b.rect(cx - 262, 438, 524, 4, "#E0B48C")
    def spitze(x, y, br, h, basis=490): b.rect(x - br / 2, y, br, basis - y, wand); b.poly([(x - br / 2 - 2, y), (x, y - h), (x + br / 2 + 2, y)], dach); b.rect(x - 1, y - h - 12, 2, 14, "#E3B04B"); b.rect(x - br * 0.18, y + 12, br * 0.36, 26, hell, 2, 0.8)
    for x in (cx - 262, cx - 176, cx + 176, cx + 262): spitze(x, 336, 24, 58)
    for x in (cx - 90, cx + 90): spitze(x, 270, 28, 86)
    b.rect(cx - 68, 330, 136, 162, "#FADFBE"); [b.bogen(cx - 58 + i * 24, 392, 14, 46, hell, 0.85) for i in range(5)]; [b.bogen(cx - 58 + i * 24, 484, 14, 62, hell, 0.85) for i in range(5)]
    b.rect(cx - 58, 262, 116, 72, wand); [b.bogen(cx - 50 + i * 18, 322, 10, 44, hell, 0.85) for i in range(6)]
    for i in range(7): b.poly([(cx - 60 + i * 20 - 4, 264), (cx - 60 + i * 20, 238), (cx - 60 + i * 20 + 4, 264)], wand)
    b.pfad(f"M{cx - 54} 260C{cx - 54} 196 {cx - 24} 172 {cx} 160C{cx + 24} 172 {cx + 54} 196 {cx + 54} 260Z", dach)
    for dx in (-30, 0, 30): b.pfad(f"M{cx + dx} 260Q{cx + dx * 0.8} 200 {cx} 162", "none", 1, "#C98A6A", 2.4)
    b.rect(cx - 8, 134, 16, 30, wand); b.poly([(cx - 9, 136), (cx, 84), (cx + 9, 136)], dach); b.rect(cx - 1.2, 64, 2.4, 24, "#E3B04B")
    b.rect(0, 488, B, 18, "#43305F"); b.laternen(488, "#43305F", 96, 40); b.wasser(505, "#D98B88", "#5A4A86", "#FFE2A8", 60)
    b.poly([(270, 548), (440, 548), (424, 566), (288, 566)], "#33285A"); b.rect(300, 530, 112, 19, "#F4E3CC", 3); [b.rect(308 + k * 17, 535, 10, 8, "#5B4E8C") for k in range(6)]
    return b


def tokio():
    b = Bild("Tokio", [(0, "#8E9FD6"), (0.5, "#F7B9BC"), (1, "#FDDFCB")], (980, 180, 72), "#FFF1D6", "#3A3D6B")
    b.poly([(60, 430), (300, 178), (344, 178), (610, 430)], "#8389BE"); b.poly([(300, 178), (344, 178), (420, 250), (392, 244), (374, 268), (346, 238), (322, 272), (300, 242), (268, 262), (232, 250)], "#FDF4F1")
    b.voegel(470, 96); b.huegel([400, 412, 396, 408, 400], "#A79AC4")
    b.zeile(0, B, 480, 60, 170, ["#8E86B8", "#9B92C2", "#7F79AD"], "flach", "#FCE3B4", 34, 60, 0.45)
    cx, rot, weiss = 745, "#D9503F", "#FBEFE6"
    # Tokyo Tower
    def halb(y): t = (y - 96) / 400; return 5 + 9 * t + 92 * t ** 2.6
    for i, (y0, y1) in enumerate(((112, 176), (176, 226), (226, 300), (300, 372), (372, 496))):
        f = rot if i % 2 == 0 else weiss
        d = f"M{cx - halb(y0):.1f} {y0}" + "".join(f"L{cx - halb(y0 + (y1 - y0) * k / 8):.1f} {y0 + (y1 - y0) * k / 8:.1f}" for k in range(1, 9)); innen = 0.42
        links = [(cx - halb(y0 + (y1 - y0) * k / 8), y0 + (y1 - y0) * k / 8) for k in range(9)]
        dick = lambda y: 5 + 13 * (y - 96) / 400
        for s in (-1, 1):
            aussen = [(cx + s * (cx - x), y) for x, y in links]; b.poly(aussen + [(x - s * dick(y), y) for x, y in reversed(aussen)], f)
    y = 116
    while y < 420:
        y2 = y + 13 + (y - 100) * 0.07; f = rot if (y < 176 or 226 <= y < 300 or y >= 372) else weiss
        b.linie(cx - halb(y) + 2, y, cx + halb(y2) - 2, y2, f, 2.6); b.linie(cx + halb(y) - 2, y, cx - halb(y2) + 2, y2, f, 2.6); b.linie(cx - halb(y) + 2, y, cx + halb(y) - 2, y, f, 2.4); y = y2
    b.pfad(f"M{cx - 62} 496Q{cx} 386 {cx + 62} 496", "none", 1, rot, 8)
    b.rect(cx - 2.5, 40, 5, 76, weiss); b.rect(cx - 2.5, 40, 5, 22, rot); b.rect(cx - 2.5, 80, 5, 16, rot)
    b.rect(cx - 21, 188, 42, 17, weiss, 3); b.rect(cx - 21, 193, 42, 5, "#5C6096"); b.rect(cx - 43, 318, 86, 32, weiss, 4); b.rect(cx - 43, 325, 86, 7, "#5C6096"); b.rect(cx - 43, 338, 86, 6, "#5C6096")
    b.zeile(-10, 585, 506, 50, 128, ["#4F4F86", "#5C5B95", "#454579"], "flach", "#FCDD9C", 40, 66, 0.6)
    b.zeile(850, B, 506, 50, 138, ["#4F4F86", "#5C5B95", "#454579"], "flach", "#FCDD9C", 40, 66, 0.6)
    # Pagode
    x = 205
    for k in range(5): w = 62 - k * 8; y = 452 - k * 38; b.rect(x - w * 0.62, y, w * 1.24, 40, "#B9473B"); b.pfad(f"M{x - w - 16} {y + 6}Q{x - w * 0.7} {y - 4} {x - w * 0.55} {y - 14}H{x + w * 0.55}Q{x + w * 0.7} {y - 4} {x + w + 16} {y + 6}Z", "#2F2F5C"); b.fenster(x - w * 0.6, y + 10, w * 1.2, 24, "#FCDD9C", 3, 1, 8, 13)
    b.rect(x - 2, 236, 4, 56, "#2F2F5C"); [b.rect(x - 7, 244 + k * 9, 14, 3, "#2F2F5C") for k in range(4)]
    b.rect(0, 500, B, 100, "#3A3A6B")
    for x in range(-10, B + 40, 64): r = 34 + (x * 7) % 14; b.kreis(x, 528, r, "#EFA3B4"); b.kreis(x + 26, 512, r * 0.62, "#F8C3CC")
    b.huegel([560, 548, 562, 550, 560], "#2F2F5C")
    return b


def berlin():
    b = Bild("Berlin", [(0, "#7E9CC9"), (0.5, "#F6CDB0"), (1, "#FCE4C4")], (380, 165, 72), "#FFF2CF")
    b.huegel([395, 385, 392, 384, 392], "#AEB4C8"); b.voegel(560, 90)
    b.zeile(0, B, 480, 50, 120, [DUNST, "#7A8CAB", "#60769A"], "flach", chance=0.45)
    x = 930
    b.poly([(x - 9, 200), (x + 9, 200), (x + 17, 490), (x - 17, 490)], "#8E9DB8"); b.poly([(x, 200), (x + 9, 200), (x + 17, 490), (x, 490)], "#74859F"); b.kreis(x, 186, 35, "#A9B6CB"); b.pfad(f"M{x} 151a35 35 0 0 1 0 70Z", "#8896B2"); b.rect(x - 36, 181, 72, 8, BLAU); b.fenster(x - 34, 180, 68, 10, "#FCE39A", 9, 1, 4, 5); b.rect(x - 6, 128, 12, 26, "#8E9DB8"); b.rect(x - 3, 84, 6, 46, "#C4523F"); b.rect(x - 3, 94, 6, 9, "#FBF3E4"); b.rect(x - 3, 112, 6, 9, "#FBF3E4"); b.rect(x - 1.5, 52, 3, 34, "#C4523F")
    # Dom
    x, f = 200, SCHIEFER; k = "#5F8E8C"
    b.rect(x - 110, 372, 220, 118, f); b.rect(x - 48, 322, 96, 54, f); b.pfad(f"M{x - 50} 324C{x - 50} 250 {x + 50} 250 {x + 50} 324Z", k); b.rect(x - 9, 236, 18, 28, k); b.rect(x - 2, 208, 4, 30, "#E3B04B"); b.rect(x - 8, 216, 16, 4, "#E3B04B")
    for dx in (-88, 88): b.rect(x + dx - 22, 340, 44, 60, f); b.pfad(f"M{x + dx - 23} 342C{x + dx - 23} 302 {x + dx + 23} 302 {x + dx + 23} 342Z", k); b.rect(x + dx - 1.5, 292, 3, 22, "#E3B04B")
    b.fenster(x - 100, 396, 200, 76, "#F9DF9B", 9, 2, 8, 22, 0.8)
    # Brandenburger Tor
    x0, x1, st, sch = 520, 860, "#F2D3A6", "#C99E74"
    b.rect(x0 + 14, 352, x1 - x0 - 28, 140, "#7C5B57"); b.rect(x0, 306, x1 - x0, 22, st); b.rect(x0 - 8, 326, x1 - x0 + 16, 10, "#FBE5C2"); b.rect(x0 + 4, 336, x1 - x0 - 8, 22, st); b.rect(x0 + 60, 276, x1 - x0 - 120, 32, st); b.rect(x0 + 52, 270, x1 - x0 - 104, 8, "#FBE5C2")
    for i in range(6): sx = x0 + 10 + i * (x1 - x0 - 46) / 5; b.rect(sx, 358, 26, 134, st); b.rect(sx + 17, 358, 9, 134, sch); b.rect(sx - 4, 354, 34, 8, "#FBE5C2"); b.rect(sx - 4, 484, 34, 10, "#FBE5C2")
    for i in range(5): sx = x0 + 36 + i * (x1 - x0 - 46) / 5; b.rect(sx + 5, 372, 28, 120, "#F6CDB0", 0, 0.75)
    m, g = (x0 + x1) / 2, "#4E7F7A"
    b.rect(m - 40, 262, 80, 9, g)
    for dx in (-30, -12, 12, 30): b.pfad(f"M{m + dx - 9} 262V240L{m + dx - 4} 226L{m + dx + 6} 222L{m + dx + 9} 232L{m + dx + 4} 262Z", g)
    b.rect(m - 14, 214, 28, 34, g, 5); b.kreis(m, 204, 8, g); b.pfad(f"M{m - 4} 214Q{m - 32} 196 {m - 26} 226Z", g); b.pfad(f"M{m + 4} 214Q{m + 32} 196 {m + 26} 226Z", g); b.rect(m + 11, 172, 3, 62, g); b.kreis(m + 12.5, 172, 7, "#E3B04B")
    b.rect(0, 490, B, 110, "#B79A92"); b.pfad("M0 514H1200", "none", 0.5, "#FBE5C2", 3)
    for x in (30, 96, 420, 476, 905, 990, 1062, 1140): b.baum(x, 510, 27, "#4C6B5D" if x % 4 else "#5F8068", "#3A3535")
    b.huegel([560, 545, 552, 546, 560], "#6E5A64"); b.laternen(520, NACHT, 188, 68)
    return b


def wien():
    b = Bild("Wien", [(0, "#8C8FC4"), (0.5, "#F6BFA6"), (1, "#FDE0BC")], (400, 170, 70), "#FFF1CE", "#363462")
    b.huegel([350, 320, 345, 325, 350, 335], "#A79BBE"); b.voegel(500, 92)
    b.zeile(0, B, 480, 50, 104, ["#8279A8", "#8F86B4", "#756D9C"], "mansarde", "#FCDFA2", chance=0.45)
    # Riesenrad
    x, y, r, f = 1015, 300, 142, "#A8473F"
    b.linie(x, y, x - 74, 492, "#6B2F36", 9); b.linie(x, y, x + 74, 492, "#6B2F36", 9)
    for i in range(20): a = i * math.pi / 10; b.linie(x, y, x + r * math.cos(a), y + r * math.sin(a), "#6B2F36", 1.5, 0.75)
    for rr, w in ((r, 5), (r - 15, 3)): b.pfad(f"M{x - rr} {y}a{rr} {rr} 0 1 0 {2 * rr} 0a{rr} {rr} 0 1 0 {-2 * rr} 0", "none", 1, "#6B2F36", w)
    for i in range(15): a = i * 2 * math.pi / 15 + 0.1; gx, gy = x + (r + 6) * math.cos(a), y + (r + 6) * math.sin(a); b.rect(gx - 11, gy - 7, 22, 16, f, 3); b.rect(gx - 7, gy - 3, 14, 6, "#FCE3B4", 1)
    b.kreis(x, y, 11, "#6B2F36")
    # Karlskirche
    x, k = 190, "#5D938C"
    b.rect(x - 92, 392, 184, 98, "#EBCFAE"); b.rect(x - 44, 322, 88, 72, "#EBCFAE"); b.pfad(f"M{x - 47} 324C{x - 47} 238 {x + 47} 238 {x + 47} 324Z", k); b.rect(x - 8, 226, 16, 30, "#EBCFAE"); b.rect(x - 1.5, 200, 3, 28, "#E3B04B"); b.rect(x - 7, 207, 14, 3, "#E3B04B"); b.poly([(x - 34, 394), (x, 368), (x + 34, 394)], "#FBE5C2"); [b.rect(x - 32 + i * 13, 398, 6, 92, "#FBE5C2") for i in range(6)]
    for dx in (-70, 70): b.rect(x + dx - 11, 306, 22, 184, "#FBE5C2"); b.pfad(f"M{x + dx - 13} 308C{x + dx - 13} 286 {x + dx + 13} 286 {x + dx + 13} 308Z", k); [b.linie(x + dx - 11, 330 + j * 22, x + dx + 11, 318 + j * 22, "#CFAE8C", 3) for j in range(7)]
    b.fenster(x - 40, 330, 80, 56, "#5B4A78", 4, 1, 9, 28)
    # Stephansdom
    x, st, dk = 700, "#5A4F7F", "#40376A"
    b.rect(x + 20, 392, 190, 100, st); dx0, dx1, dy0, dy1 = x + 14, x + 216, 392, 300
    b.poly([(dx0, dy0), (dx0 + 16, dy1), (dx1 - 16, dy1), (dx1, dy0)], "#E9D9A8")
    for r in range(5):
        for s in range(11):
            u = lambda k, rr: dx0 + 16 * (1 - rr / 5) * 0 + (dx1 - dx0) * k / 11
            xm = dx0 + 8 + (dx1 - dx0 - 16) * (s + 0.5) / 11; ym = dy1 + 10 + r * 18
            b.pfad(f"M{xm - 8.5} {ym + 6}L{xm} {ym - 6}L{xm + 8.5} {ym + 6}", "none", 1, ["#4F8F7C", "#C9873F", "#40376A"][r % 3], 4)
    for i in range(6): b.bogen(x + 40 + i * 28, 482, 12, 62, "#FCDFA2", 0.85); b.poly([(x + 28 + i * 34, 394), (x + 33 + i * 34, 372), (x + 38 + i * 34, 394)], st)
    b.rect(x - 34, 262, 68, 230, dk); b.poly([(x - 34, 264), (x - 22, 210), (x + 22, 210), (x + 34, 264)], dk); b.poly([(x - 22, 212), (x, 62), (x + 22, 212)], dk); b.rect(x - 1.5, 40, 3, 26, "#E3B04B"); b.kreis(x, 58, 4.5, "#E3B04B")
    for px, py, ph in ((-36, 264, 54), (36, 264, 54), (-23, 212, 44), (23, 212, 44), (-14, 160, 28), (14, 160, 28)): b.poly([(x + px - 6, py), (x + px, py - ph), (x + px + 6, py)], st)
    b.bogen(x - 12, 330, 24, 56, "#FCDFA2", 0.9); b.bogen(x - 14, 490, 28, 74, "#2C2550"); b.bogen(x - 12, 402, 24, 48, "#FCDFA2", 0.5); b.bogen(x - 6, 252, 12, 32, "#FCDFA2", 0.9)
    b.zeile(300, 640, 508, 52, 92, ["#F0C89A", "#E9A98C", "#F6DFBE", "#D99A8E"], "mansarde", "#5B4A78", 50, 74, 0.95, ["#8C4A4E", "#6E4660"])
    b.rect(0, 490, B, 110, "#4C6A5C")
    for x in range(0, B, 58): b.baum(x, 522, 24, "#54785F" if x % 4 else "#688C68", "#3A3048")
    b.huegel([560, 542, 556, 540, 556], "#2F2850"); b.laternen(548, "#1F1A3A", 150, 70)
    return b


def istanbul():
    b = Bild("Istanbul", [(0, "#6C6FB0"), (0.45, "#F0A08E"), (0.8, "#FCD2A0"), (1, "#FDE0B8")], (430, 185, 76), "#FFF0C8", "#33305E")
    b.huegel([370, 340, 360, 345, 330, 350], "#B58BA0"); b.voegel(510, 100, 5)
    b.zeile(0, B, 482, 34, 76, ["#8C6C92", "#99779C", "#7D6088"], "walm", "#FCDD9C", chance=0.5)
    # Galataturm
    x, f = 180, "#5E4A7A"
    b.rect(x - 34, 268, 68, 216, f); b.rect(x - 40, 262, 80, 12, "#77608F"); b.rect(x - 30, 236, 60, 28, f); b.poly([(x - 35, 238), (x, 150), (x + 35, 238)], "#3E3260"); b.rect(x - 1.5, 126, 3, 28, "#E3B04B"); [b.bogen(x - 25 + i * 18, 260, 11, 20, "#FCDD9C") for i in range(3)]; b.fenster(x - 28, 290, 56, 170, "#FCDD9C", 3, 5, 7, 13, 0.6)
    # Moschee
    cx, w, k, d = 755, "#E9C7A8", "#7C8FB0", "#54476F"
    def minarett(x, oben):
        b.rect(x - 7, oben, 14, 490 - oben, "#F6DEC0"); b.poly([(x - 8, oben), (x, oben - 52), (x + 8, oben)], "#5D6F96"); b.rect(x - 1, oben - 64, 2, 14, "#E3B04B")
        for y in (oben + 38, oben + 88): b.rect(x - 11, y, 22, 7, "#D9AE8C", 2)
    for x, o in ((cx - 246, 196), (cx + 246, 196), (cx - 150, 160), (cx + 150, 160)): minarett(x, o)
    def kuppel(x, y, r, h, f=k): b.pfad(f"M{x - r} {y}C{x - r} {y - h * 1.28} {x + r} {y - h * 1.28} {x + r} {y}Z", f); b.pfad(f"M{x + r * 0.2} {y - h * 0.94}C{x + r * 0.86} {y - h * 0.8} {x + r} {y - h * 0.45} {x + r} {y}H{x + r * 0.45}C{x + r * 0.5} {y - h * 0.4} {x + r * 0.4} {y - h * 0.75} {x + r * 0.2} {y - h * 0.94}Z", "#5D6F96", 0.6); b.rect(x - 1.5, y - h - 18, 3, 20, "#E3B04B"); b.kreis(x, y - h - 18, 3.4, "#E3B04B")
    b.rect(cx - 84, 276, 168, 60, w); kuppel(cx, 280, 86, 92); [b.bogen(cx - 76 + i * 20, 304, 10, 20, d, 0.8) for i in range(8)]
    for dx in (-104, 104): b.rect(cx + dx - 46, 334, 92, 50, w); kuppel(cx + dx, 338, 48, 42)
    b.rect(cx - 160, 372, 320, 118, w); kuppel(cx, 374, 72, 44); b.rect(cx - 226, 416, 452, 76, "#F2D5B4")
    for i in range(9): kuppel(cx - 200 + i * 50, 418, 19, 17)
    for i in range(12): b.bogen(cx - 214 + i * 37, 486, 21, 50, d, 0.85)
    for i in range(3): b.bogen(cx - 40 + i * 30, 408, 18, 26, d, 0.7)
    b.rect(0, 486, B, 18, "#4A3C66")
    for x in list(range(20, 520, 66)) + list(range(1020, B, 58)): b.baum(x, 494, 20, "#4F6A62", "#33284C")
    b.wasser(503, "#E5A093", "#5C5C96", "#FFE6B0", 60)
    # Fähre
    x, y = 420, 556
    b.pfad(f"M{x - 98} {y - 20}H{x + 104}L{x + 84} {y + 10}H{x - 84}Z", "#33305E"); b.rect(x - 78, y - 42, 156, 23, "#FBF3E4", 3); b.rect(x - 56, y - 61, 104, 20, "#FBF3E4", 3); b.rect(x - 8, y - 88, 20, 28, "#E3A33B"); b.rect(x - 8, y - 88, 20, 7, "#33305E"); b.fenster(x - 74, y - 40, 148, 18, "#5C5C96", 10, 1, 8, 9); b.fenster(x - 52, y - 59, 96, 16, "#5C5C96", 7, 1, 8, 8)
    return b


def madrid():
    b = Bild("Madrid", [(0, "#74A8D6"), (0.5, "#F9D3A6"), (1, "#FDE8C6")], (985, 165, 72), "#FFF5D4", "#4A3B4E")
    b.huegel([350, 300, 330, 290, 335, 320], "#B7B7C6"); b.voegel(440, 92)
    b.zeile(0, B, 490, 60, 128, ["#D9AE95", "#C99B8A", "#E3BFA0"], "mansarde", "#FFF0CC", chance=0.6, dachfarben=["#9B6A66", "#8A5D60"])
    # Edificio Metrópolis
    x, st, dk = 205, "#F4DFBF", "#3F4658"
    b.rect(x - 78, 282, 156, 212, st); b.rect(x - 84, 276, 168, 9, "#FFF1D8"); b.rect(x - 40, 226, 80, 54, st); [b.rect(x - 34 + i * 17, 230, 7, 46, "#FFF1D8") for i in range(5)]
    b.pfad(f"M{x - 43} 228C{x - 43} 158 {x + 43} 158 {x + 43} 228Z", dk); [b.pfad(f"M{x + dx} 226Q{x + dx * 0.8} 184 {x} 174", "none", 1, "#E3B04B", 3) for dx in (-26, 0, 26)]; b.rect(x - 9, 156, 18, 18, "#E3B04B", 3); b.kreis(x, 128, 6, dk); b.rect(x - 5, 132, 10, 26, dk, 3); b.pfad(f"M{x} 136Q{x - 28} 112 {x - 30} 138Z", dk); b.pfad(f"M{x} 136Q{x + 28} 112 {x + 30} 138Z", dk)
    for r in range(4):
        for s in range(5): b.bogen(x - 66 + s * 28, 330 + r * 46, 15, 33, "#6B5A66", 0.85)
        b.rect(x - 78, 335 + r * 46, 156, 4, "#DDBF98")
    # Puerta de Alcalá
    x0, x1, g, s2, tief = 530, 950, "#F1CFA0", "#D3A578", "#7A4F4C"
    m = (x0 + x1) / 2
    b.rect(x0, 330, x1 - x0, 164, g); b.rect(x0 - 8, 320, x1 - x0 + 16, 12, "#FCE6C4"); b.rect(m - 92, 256, 184, 66, g); b.rect(m - 98, 248, 196, 10, "#FCE6C4"); b.pfad(f"M{m - 92} 250Q{m} 184 {m + 92} 250Z", g); b.pfad(f"M{m - 92} 250Q{m} 184 {m + 92} 250", "none", 1, "#FCE6C4", 6)
    b.rect(m - 56, 270, 112, 34, "#FCE6C4", 2); [b.rect(m - 44, 277 + i * 8, 88, 3, s2) for i in range(3)]; b.rect(m - 20, 184, 40, 28, "#FCE6C4", 6); b.kreis(m, 180, 11, s2); [b.poly([(m + d * 26, 214), (m + d * 44, 184), (m + d * 50, 220)], "#FCE6C4") for d in (-1, 1)]
    for dx in (-60, 0, 60): b.bogen(m + dx - (23 if dx == 0 else 21) - (3 if dx < 0 else -3 if dx > 0 else 0) - 8 * (dx > 0) * 0, 494, 46 if dx == 0 else 42, 138, tief)
    for sx in (x0 + 24, x1 - 24 - 50): b.rect(sx, 404, 50, 90, tief); b.rect(sx - 4, 398, 58, 7, "#FCE6C4")
    for sx in (x0 + 6, x0 + 84, x0 + 108, m - 98, m - 34, m + 24, m + 88, x1 - 118, x1 - 94, x1 - 16): b.rect(sx, 344, 10, 150, "#FCE6C4"); b.rect(sx + 7, 344, 3, 150, s2); b.rect(sx - 3, 338, 16, 7, "#FFF1D8")
    for sx in (x0 + 12, x0 + 60, x0 + 110, x1 - 110, x1 - 60, x1 - 12): b.pfad(f"M{sx - 8} 320Q{sx - 10} 300 {sx} 290Q{sx + 10} 300 {sx + 8} 320Z", "#FCE6C4")
    b.rect(0, 492, B, 108, "#7F9B69"); b.pfad("M0 536Q600 500 1200 536V600H0Z", "#A98C84")
    for x in (40, 100, 330, 400, 462, 1010, 1075, 1150): b.baum(x, 512, 26, "#5C7F55" if x % 4 else "#759864", "#4B3A35")
    for i in range(26): b.kreis(480 + i * 21, 516 + (i % 3) * 4, 6, ["#D9503F", "#F2B84B", "#FBEFE6"][i % 3])
    b.pfad("M0 572Q600 538 1200 572", "none", 0.8, "#F6E3C8", 4)
    return b


def dubrovnik():
    b = Bild("Dubrovnik", [(0, "#5FAFDB"), (0.55, "#CDE7E6"), (1, "#FCEBC8")], (960, 140, 62), "#FFF7DC", "#2F5570")
    b.pfad("M0 300Q160 190 330 250T640 210T930 270T1200 220V600H0Z", "#8FAE9C"); b.pfad("M0 350Q200 280 420 320T820 300T1200 310V600H0Z", "#6E967F"); b.voegel(420, 96)
    farben, dach = ["#F8E6C8", "#F2D6B0", "#FBF1E0", "#EBC79C"], ["#D0653F", "#C05535", "#DB7A4E"]
    for y in (345, 385, 425): b.zeile(250, B, y, 28, 52, farben, "walm", "#7C6A62", 36, 60, 0.75, dach)
    # Kirchturm und Kuppel
    x = 700
    b.rect(x - 20, 212, 40, 190, "#F6E0BC"); b.rect(x - 24, 208, 48, 7, "#FFF4DD"); b.bogen(x - 9, 256, 18, 32, "#6B7F86"); b.pfad(f"M{x - 20} 210C{x - 20} 178 {x + 20} 178 {x + 20} 210Z", "#7F9BA5"); b.rect(x - 1.5, 162, 3, 26, "#E3B04B"); b.kreis(x, 286, 11, "#FFF9EC"); b.linie(x, 286, x, 279, "#6B7F86", 2); b.linie(x, 286, x + 5, 288, "#6B7F86", 2)
    x = 880; b.rect(x - 44, 312, 88, 80, "#F2D6B0"); b.rect(x - 28, 282, 56, 34, "#F6E0BC"); b.pfad(f"M{x - 31} 284C{x - 31} 226 {x + 31} 226 {x + 31} 284Z", "#7F9BA5"); b.rect(x - 1.5, 216, 3, 28, "#E3B04B"); b.fenster(x - 25, 286, 50, 26, "#6B7F86", 4, 1, 6, 15)
    # Stadtmauer
    st, sch = "#E6CDA4", "#C9AA7F"
    b.rect(300, 412, 900, 98, st); [b.rect(300 + i * 24, 401, 14, 13, st) for i in range(38)]; b.rect(300, 424, 900, 5, sch)
    for i in range(70): b.rect(b.zufall.randint(305, 1180), b.zufall.randint(436, 498), b.zufall.randint(12, 26), 5, sch, 1, 0.5)
    for x, w, o in ((560, 96, 356), (985, 110, 344)): b.poly([(x - w / 2, o), (x + w / 2, o), (x + w / 2 + 9, 512), (x - w / 2 - 9, 512)], "#EED7B0"); b.poly([(x + w * 0.12, o), (x + w / 2, o), (x + w / 2 + 9, 512), (x + w * 0.14, 512)], sch, 0.55); b.rect(x - w / 2 - 6, o - 6, w + 12, 9, "#F8E6C8"); [b.rect(x - w / 2 - 5 + i * (w + 2) / 5, o - 19, 13, 14, "#EED7B0") for i in range(6)]; b.bogen(x - 6, o + 50, 12, 28, "#6B5648"); b.bogen(x - 6, o + 104, 12, 28, "#6B5648")
    b.pfad("M260 520Q420 488 640 506T1200 500V540H260Z", "#A08F7C")
    # Festung auf dem Felsen
    b.pfad("M0 420Q40 380 110 372Q190 372 220 420Q250 470 292 524H0Z", "#8B7D70"); b.pfad("M0 460Q90 430 150 470T230 524H0Z", "#75685F"); b.rect(40, 286, 150, 96, "#EED7B0"); b.rect(120, 286, 70, 96, sch, 0, 0.6); [b.rect(38 + i * 24, 274, 14, 14, "#EED7B0") for i in range(7)]; b.fenster(48, 308, 134, 36, "#6B5648", 4, 1, 9, 17); b.rect(113, 226, 3, 50, "#6B5648"); b.poly([(116, 228), (152, 238), (116, 250)], "#C9393A")
    b.wasser(518, "#3FA3BE", "#1F6F93", n=64); b.boot(760, 574, "#234A60"); b.boot(400, 556, "#234A60", ("#FBF3E2", "#F2B78A"))
    return b


def mexiko():
    b = Bild("Mexiko-Stadt", [(0, "#8E7FC0"), (0.45, "#F5A48A"), (0.8, "#FBD19A"), (1, "#FDE1B6")], (975, 190, 74), "#FFF0C6", "#3E2F5C")
    b.poly([(20, 440), (250, 200), (306, 200), (560, 440)], "#8A6FA6"); b.poly([(250, 200), (306, 200), (366, 257), (338, 252), (318, 280), (290, 250), (262, 276), (244, 244), (206, 246)], "#FBEFE6"); b.pfad("M270 196Q250 160 290 140T300 92Q340 120 316 150T292 196Z", "#FBEFE6", 0.55)
    b.poly([(420, 440), (560, 320), (640, 340), (760, 300), (960, 440)], "#9C7FAE", 0.8); b.voegel(420, 110)
    b.zeile(0, B, 486, 50, 150, ["#A07AA0", "#8D6B96", "#B0869F"], "flach", "#FCE0A6", 38, 64, 0.5)
    b.rect(1040, 206, 54, 284, "#7A5A8C"); b.rect(1052, 176, 30, 32, "#7A5A8C"); b.rect(1064, 122, 6, 56, "#7A5A8C"); b.fenster(1044, 214, 46, 260, "#FCE0A6", 4, 14, 5, 9, 0.6)
    # Palacio de Bellas Artes
    x, w = 300, "#FBEAD2"
    b.rect(x - 170, 404, 340, 90, w); b.rect(x - 178, 397, 356, 9, "#FFFFFF"); b.rect(x - 70, 350, 140, 60, w); b.pfad(f"M{x - 72} 352C{x - 72} 262 {x + 72} 262 {x + 72} 352Z", "#E08A3C"); b.pfad(f"M{x + 12} 285C{x + 50} 288 {x + 72} 312 {x + 72} 352H{x + 34}C{x + 38} 320 {x + 30} 298 {x + 12} 285Z", "#C46D30"); [b.pfad(f"M{x + d} 350Q{x + d * 0.85} 300 {x} 285", "none", 1, "#FBEAD2", 2.6) for d in (-38, 0, 38)]; b.rect(x - 10, 262, 20, 24, w); b.rect(x - 2, 240, 4, 24, "#4E7F7A")
    for d in (-126, 126): b.pfad(f"M{x + d - 34} 398C{x + d - 34} 352 {x + d + 34} 352 {x + d + 34} 398Z", "#E08A3C")
    for i in range(12): b.bogen(x - 160 + i * 27.5, 486, 15, 58, "#7A5A6E", 0.8)
    # Ángel de la Independencia
    x, st, g = 745, "#F3D8B4", "#E8AE3A"
    b.poly([(x - 118, 512), (x - 94, 486), (x + 94, 486), (x + 118, 512)], "#E3BF96"); b.rect(x - 78, 462, 156, 26, st); b.rect(x - 56, 416, 112, 48, "#FBEAD2"); b.rect(x - 62, 410, 124, 8, st)
    for d in (-66, 66): b.rect(x + d - 13, 440, 26, 24, "#6E5A64", 4); b.kreis(x + d, 432, 9, "#6E5A64")
    b.rect(x - 28, 428, 56, 24, "#C99E74", 2); b.poly([(x - 17, 190), (x + 17, 190), (x + 23, 412), (x - 23, 412)], st); b.poly([(x + 4, 190), (x + 17, 190), (x + 23, 412), (x + 6, 412)], "#D3AC84")
    for y in (250, 310, 366): b.rect(x - 22, y, 44, 6, g)
    b.poly([(x - 18, 192), (x - 30, 172), (x + 30, 172), (x + 18, 192)], "#FBEAD2"); b.rect(x - 32, 166, 64, 8, st); b.rect(x - 13, 148, 26, 20, st, 3)
    b.pfad(f"M{x - 8} 150L{x - 3} 106H{x + 6}L{x + 12} 150Z", g); b.kreis(x + 1, 98, 8, g); b.pfad(f"M{x - 2} 112Q{x - 26} 66 {x - 62} 72Q{x - 54} 106 {x - 2} 126Z", g); b.pfad(f"M{x + 4} 112Q{x + 28} 66 {x + 64} 72Q{x + 56} 106 {x + 4} 126Z", g); b.linie(x + 4, 108, x + 20, 72, g, 5); b.pfad(f"M{x + 12} 66a9 9 0 1 0 18 0a9 9 0 1 0 -18 0", "none", 1, g, 3)
    b.rect(0, 500, B, 100, "#6E8A5C")
    for x in list(range(10, 610, 70)) + list(range(890, B, 62)): b.kreis(x, 506, 26, "#A986C9"); b.kreis(x + 22, 494, 19, "#BFA0DA"); b.kreis(x - 18, 496, 17, "#9674B8"); b.rect(x - 3, 520, 6, 24, "#4E3A48")
    b.pfad("M0 560Q600 512 1200 560V600H0Z", "#5B4660"); b.pfad("M0 584Q600 540 1200 584", "none", 0.8, "#FBEAD2", 3)
    return b


STAEDTE = dict(Rom=rom, Barcelona=barcelona, Lissabon=lissabon, London=london, Amsterdam=amsterdam, Kopenhagen=kopenhagen, Budapest=budapest,
               Tokio=tokio, Berlin=berlin, Wien=wien, Istanbul=istanbul, Madrid=madrid, Dubrovnik=dubrovnik, Mexiko=mexiko)

if __name__ == "__main__":
    ziel = pathlib.Path(sys.argv[1]); ziel.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[2:] or STAEDTE:
        (ziel / f"Reise{name}.svg").write_text(STAEDTE[name]().svg(), encoding="utf-8")
