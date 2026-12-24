# Klarstellung vom Nutzer, zwingend

**Jeder sucht sich seine Reiseziele selbst aus.** Prag ist nur die Beispielreise. Die Gestaltung muss mit Kyoto, den Lofoten, Marrakesch oder einem Dorf ohne ein einziges Foto genauso schön funktionieren. In der ersten Fassung des Auftrags fehlte das, deshalb bitte jetzt prüfen und umbauen.

## Regeln
1. **Nichts ist für einen bestimmten Ort gezeichnet.** Keine Illustration, Farbe oder Szene, die an `id` oder Namen hängt (kein Kloster, das nur für Strahov existiert, keine Karlsbrücke, keine Prager Kulisse). Erlaubt sind nur Merkmale, die die echte App von **jedem** Ort kennt: `art` (essen, sehen, aussicht, shopping, unterkunft, idee, flug), Uhrzeit, Koordinaten, Name, Zustimmung, Ticket, Foto falls vorhanden.
2. **Bildsprache je Art, mit Varianten.** Pro `art` zwei bis drei Ausführungen, ausgewählt über einen festen Zahlenwert aus dem Namen (kleine Hash-Funktion), damit ein Ort immer gleich aussieht und trotzdem Abwechslung entsteht. Vorhandene Zeichnungen darfst du so umwidmen, statt sie wegzuwerfen.
3. **Darf sich am Ziel orientieren, aber nur aus Daten:** echte Karte, Himmelsrichtung, Entfernung, Uhrzeitlicht, ein Farbklima aus dem Breitengrad oder aus einem Foto.
4. **Fotos** kommen in der echten App aus dem geteilten Link oder von den Reisenden selbst. Die Gestaltung muss ohne Foto genauso gut aussehen wie mit.

## Neuer sechster Moment: ein Ziel aussuchen
Wo man auf die anderen Reisen schaut, beginnt auch eine **neue Reise**: „Wohin?“ mit einem Eingabefeld (Freitext) und wenigen Vorschlägen aus `ZIELE`, gestaltet in der Sprache deiner Richtung (Globus drehen, neuer Koffer, leeres Schild, leeres Fenster, neues Heft …). Das ist der emotionalste Moment jeder Reise-App, gib ihm Raum.
- **Kyoto** wählen öffnet `REISE2`/`ORTE2` vollständig in deiner Gestaltung, ohne Fotos. Karte dazu: `@@GEO:kyoto@@` (nur wenn deine Richtung eine Karte zeigt, sonst Dateigröße sparen).
- **Jedes andere Ziel oder freier Text** öffnet eine leere, trotzdem schöne Reise mit diesem Namen, bereit für den ersten Link.
- Zurück zu Prag muss jederzeit gehen.

Einbinden: `@@ZIELE@@` direkt nach `@@DATEN@@` ins Skript. Die Oberfläche rendert aus einem austauschbaren Reiseobjekt, nicht aus fest verdrahtetem Prag.

## Prüfen und abgeben
Zusätzlich mit `shot.mjs`: Ziel wählen → Kyoto öffnet sich, offener Ort dort lässt sich entscheiden, Freitextziel „Oma in Husum“ funktioniert, zurück nach Prag. Zwei weitere Endaufnahmen: `final/6.png` (Ziel aussuchen) und `final/7.png` (Kyoto). In der Schlussnachricht kurz nennen, was noch an Prag hängt.
Dateigröße: Obergrenze jetzt 520 KB.
