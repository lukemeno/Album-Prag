# Nacharbeit am Design, Stand 26.12.2026

Abgleich der Prüfliste zu den 13 umgebauten Screens mit dem neuesten Stand auf `claude/project-thread-541ii9` (Commit 7c41088). Geprüft ist nur der Code, Bilder von diesem Stand lagen nicht vor. Zeilennummern gelten für diesen Commit.

## Noch offen

1. **Blattkopf auf allen Blättern, zum Beispiel Unterlagen, Reisedaten und Reisegruppe.** `blattKopf` in `Album/Stitch/StitchChrome.swift:533` nutzt weiter den Systemtitel. Gewünscht: Titel und Schließen mit 20 Punkt Seitenrand, Titel in Tinte statt Schwarz, Schließen weiß und rund mit Schatten wie auf der Ortsseite.
2. **Farben in der Dämmerung.** Die Leiste ist behoben. Diese Flächen mischen ihre Farbe weiter nach Sonnenstand und werden morgens und abends grau: Suchfeld und Nadeln der Karte (`Album/TripMapView.swift:285, 724, 730`), Kartenblatt (`Album/PlacesDrawer.swift:96, 403, 411`), runde Knöpfe (`Album/Native/TageslichtTheme.swift:235`), Unterlagen (`Album/Native/TodayWalletView.swift:108`). Am einfachsten an der Wurzel in `TageslichtPalette` lösen: Flächen nur hell oder dunkel, der Himmel darf weiter gleiten.
3. **Ideen fertig.** Bei mehr als drei Favoriten zeigt der Fächer drei, der Rest fehlt auf dem Screen (`Album/Native/NativeIdeasView.swift:349`). Ohne Reisedaten öffnet „Auf Tage verteilen“ die Reisedaten, der Knopf sollte dann „Zeitraum festlegen“ heißen (Zeile 287).
4. **Ort bearbeiten doppelt.** Oben gibt es jetzt den Stift, der große Knopf unten steht noch da (`Album/TripMapView.swift:898`). Einer reicht.

## An Bildern prüfen

5. **Karte:** Apples Logo und der Rechtslink müssen über dem Blatt sichtbar sein. Standortknopf weiß und rund wie Zurück und Suche. Hin- und Rückweg dürfen nicht aufeinanderliegen. Namensschilder mindestens 20 Punkt vom Rand.
6. **Hauptaktion:** Sie soll auf Reise, Ideen, Tag und Album auf derselben Höhe liegen, auch ohne Reisedaten.
7. **Schnellmenü dunkel:** Die Zeilen müssen sich vom Hintergrund abheben. Vorher lag der Kontrast bei 1,02 zu 1.
8. **Reise in der Dämmerung:** einmal mit einer Uhrzeit kurz nach Sonnenuntergang aufnehmen, Text mindestens 4,5 zu 1.

## Laut Code erledigt

Leiste in der Dämmerung, Hochformat im Rückblick, Meldung über der Hauptaktion, Kante im Schnellmenü, leeres Album mit Bild und Knopf, Namensfeld und „Mehr zu geteilten Daten“, Kachel für fehlende Fotos, Absender und Ziel in der Einladung.
