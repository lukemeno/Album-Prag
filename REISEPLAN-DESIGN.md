# Album · Vom Vorschlag zum Tagesplan

## Entscheidungen aus der Recherche

- **Den Tag überblicken.** Bei [Tripadvisor](https://mobbin.com/screens/ec7a5e5d-b7f8-41f2-998f-e4c5ff204b25?utm_source=codex&utm_medium=ai-assistant&utm_source_platform=mcp) sind einzelne Tage direkt anwählbar. Album lässt den Datumsstreifen oben stehen. Ein Punkt zeigt Tage mit Stopps an. „Alle“ bringt die Reise in der Vorschau wieder zusammen.
- **Wege dort lesen, wo sie entstehen.** [Mindtrip](https://mobbin.com/screens/eb2cce25-171b-4d40-8e7e-de08f487caaf?utm_source=codex&utm_medium=ai-assistant&utm_source_platform=mcp) setzt Wege zwischen die Ziele. Hier verbindet eine Linie die nummerierten Stopps, Gehzeiten stehen jeweils zwischen den richtigen Fotos. Fehlt eine Koordinate, entfällt die Schätzung für diese Verbindung und die Gesamtsumme.
- **Den Plan räumlich prüfen.** [Wanderlog](https://wanderlog.com/travel-maps) und [Mindtrip auf der Karte](https://mobbin.com/screens/fd4c577b-fc6a-4784-9b4c-540a74e03c79?utm_source=codex&utm_medium=ai-assistant&utm_source_platform=mcp) verbinden Reihenfolge und Geografie. In Album zeigt die Karte die echten Positionen mit denselben Nummern wie im Tagesplan. Die gestrichelte Linie gibt die Reihenfolge an. Für die Navigation öffnet „Route“ Apple Karten.
- **Änderungen kontrollieren.** Die Beispiele von [Tripsy](https://tripsy.app/updates) und [Gemini](https://blog.google/products-and-platforms/products/gemini/how-gemini-plans-trips/) waren Anregungen für die Aufteilung in Tage und das Überarbeiten von Vorschlägen. In Album bleiben Verschiebungen lokal im Entwurf. Die Übernahme bezieht sich auf alle Tage, auch wenn gerade ein einzelner Tag geöffnet ist.
- **Das Album wiedererkennen.** Nach [Apples Design-Grundlagen](https://developer.apple.com/videos/play/wwdc2025/359/) und [Markenidentität auf iOS](https://developer.apple.com/videos/play/wwdc2026/251/) prägen eigene Inhalte und die Farben des Reiseplakats die Ansicht. Zwei Fotoabzüge stammen aus der Reise. Ohne Fotos erscheint ein Abzug des illustrierten Reiseplakats. Der Kalender reagiert direkt auf die Auswahl. „Bewegung reduzieren“ schaltet die Rotation beim Scrollen und die gleitende Auswahl ab.

## Aufbau der Reiseansicht

Alle Reisen verwenden dieselbe Anordnung. Unter der Navigation folgen mittig der Titel, der Zeitraum und die Zahl der Reisetage. Das Plakat nimmt die ganze Breite ein. Prag zeigt die Straßenbahn, die Amalfiküste das Segelboot. Für andere Ziele entsteht lokal eine Landschaft aus dem Zielnamen. Während der Reise nimmt das Bild weniger Höhe ein und schafft Platz für den aktuellen Tag.

Unter der perforierten Papierkante folgen Reiseplan, Tageswahl und Stopps. Mitreisende und Reiseordner stehen weiter unten. Der gewählte Tag wird in den Tagesplan übernommen. Eine früher gespeicherte Stilwahl hat keine Wirkung. Die Reiseansicht und der Routenvorschlag sind frei von 3D-Modellen.

## Verhalten und Grenzen

Die lokale Planung steht sofort zur Verfügung. Beim Nachladen der Öffnungszeiten übernimmt ein Entwurf nur passende Angaben für die gleichen Orte. Tagesauswahl und Reihenfolge bleiben erhalten. Die Zeiten sind grobe Planwerte aus Tagesfenstern, Aufenthaltsdauer und Luftlinie mit Umwegfaktor. Die Anzeige rundet auf fünf Minuten. Bei langen Strecken sollte man die echte Verbindung prüfen.

„Entdecken“ übernimmt einen Ort zunächst als Idee. Das Plus neben einer Idee im leeren Tagesplan plant sie direkt für den gewählten Tag ein. Der Reiseassistent fragt vor dem Speichern separat nach. „Unterwegs“ zeigt bei einer vorgeschlagenen Umstellung den neuen nächsten Halt.

## Prüfszenarien

Die UI-Tests verwenden ausschließlich isolierte Testalben. Das Prag-Beispiel hat vier Orte an zwei belegten und zwei freien Tagen. Die Prüfungen decken den Weg von der Idee zum Entwurf, Kartenwechsel, Verschieben, Abbrechen, Übernehmen und Persistenz nach dem Neustart ab. Die Orts- und Assistentenantworten stammen aus lokalen Testdaten.
