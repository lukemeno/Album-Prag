# T7 · Bedienung und Lesbarkeit

16.12.2026 · Album-Prag · Xcode 27.3 · Zwei isolierte iPhone-17-Pro-Simulatoren mit iOS 27.0 · **Abnahme offen**

## Einordnung

Die Arbeitskopie enthält die Tageslicht-Umsetzung und Korrekturen an der Reisebibliothek, am Abgleich und an der Kontolöschung. [R1](QA-RELEASE-R1.md) ist der separate Vergleich vor den Änderungen. Die lokalen Nachweise liegen unter `.qa-results/` und sind von Git ausgenommen. Ein Fall zählt jeweils mit seinem letzten abgeschlossenen Ergebnis. Die Wiederholungen stammen aus mehreren Entwicklungsständen.

Alle 84 auf dem Simulator ausführbaren UI-Testmethoden sind in den Teilläufen vertreten. 80 bestanden und vier blieben mit aktivierten Apple-Audits rot. Die lokale Datei `current/ui-summary.tsv` ordnet jedem Test das verwendete Protokoll zu. Ein Gesamtdurchlauf derselben Version steht aus.

| Test | Letzter Befund mit Audits |
| --- | --- |
| `testCreateIdeaAndPersistence` | „Zeit wählen“, Kartenhinweis und potenziell nicht zugänglicher Text auf der Karte |
| `testAccessibilityAuditMapScreen` | „1 Tag geplant“ und zwei Texte ohne Elementbezug |
| `testAccessibilityAuditSelectedMapScreen` | Kontrast am Rand des sichtbaren Listenbereichs und Schriftanpassung |
| `testMapPinClustersZoomToPlaces` | Kontrast am Rand des sichtbaren Listenbereichs und Schriftanpassung |

Die zwei kombinierten Tests wurden zusätzlich ohne optionale Apple-Audits ausgeführt. Sowohl `testCreateIdeaAndPersistence` als auch `testMapPinClustersZoomToPlaces` bestanden mit dem 21. Build in `current/functional-only-21.xcresult`. Der Zusatzlauf dient zur Eingrenzung und ändert die Tabelle oben nicht.

## Was im Simulator funktioniert

Der Testbuild `current/twenty-first.xcresult` ist erfolgreich. In `current/twenty-first-unit.xcresult` stehen 428 Tests, davon 420 bestanden, acht übersprungen und kein Fehler. Für die acht Ausnahmen gelten die Gründe aus [R1](QA-RELEASE-R1.md). Der Test zur verlorenen Löschantwort belegt, dass die App bei einem Verbindungsabbruch weder Erfolg meldet noch den Auftrag wiederholt. Die nachfolgende Vorschau fragt lediglich den Status ab.

* Reise anlegen, Reisedaten ändern, Namen erfassen, zwei Reisen nach Wechsel und Neustart getrennt halten. Beide Ausgabenfälle einschließlich Bearbeitung, Löschung und Neustart bestanden. Alle 13 Fälle in `release-ui-07CF3EA9-C154-4F89-93DE-605782BBD127` sind grün.
* Sonnenbogen, Darstellungswechsel, Besuch markieren, nach Neustart zurücknehmen, beide Stapelgesten, Plusmenü, Galerie und Öffnen einer lokalen PDF-Unterlage. Für den Rundgang, die Tagesplanung und die Vorschläge sind vorbereitete Beispieldaten erforderlich.
* Die Vorschau der Kontolöschung enthält eigene und fremde Reisen. Der UI-Test bricht die Bestätigung ab. Ein zweiter Test prüft die Ansicht ohne Sitzung. `release-ui-A7FC7AE8-8BD7-44EF-AEFE-3487E15C299E` enthält beide Tests und den Neustart nach dem Besuch. Der synthetische Löschablauf ist getrennt in [R4](QA-RELEASE-R4.md) dokumentiert.
* Galerie, eigener Fotozugriff und die Systemauswahl sind getrennte Fälle. Der iOS-Fotodialog zeigte auf dem kalten Simulator zunächst nur den Ladezustand. Die Prüfung wartet auf die native Bildliste. Öffnen, Abbruch und Übernahme mit Neustart bestanden in `release-ui-CCA7A18B-735C-42FF-A062-883CAC94B92A`.
* Der Rückblick einschließlich Apple-Audits auf den Seiten 1, 2 und 5 und der separate Audit der Reiseansicht bestanden im Lauf `release-ui-35B2E967-50BD-4EC9-ADC8-241451F8E4A5`. Der kombinierte Ablauf zum Anlegen einer Idee hat weitere Zustände. Dort blieben die Kontrastmeldung für „Zeit wählen“, der Hinweistext in der Kartenliste und zwei Meldungen zu potenziell nicht zugänglichem Text auf der Karte übrig. Editor und Ideenübersicht waren in diesem Lauf grün.

## Auffälligkeiten aus den Nachprüfungen

* Beim Anlegen einer Idee meldet XCTest in der Reiseansicht einen Kontrastfehler bei „Zeit wählen“. Die beiden Bildausschnitte `3ECF9A04` und `89F3FEC4` aus dem Lauf `CCA7A18B` zeigen im Textbereich RGB (11, 16, 32) auf Weiß. Der gemessene Kontrast beträgt 18,93 zu 1. Beim gemeldeten „Noch nichts geplant“ zeigt der Ausschnitt nur den unteren Systemrand. Diese Einzelmessungen gelten für die dargestellten Farben. Die automatischen Meldungen bleiben sichtbar.
* In der Karte verändern die Schriftprüfungen die Scrollposition. Im Lauf `30873F8A` liegt die ausgewählte Zeile vor der Prüfung bei y = 579 im Listenbereich von y = 555 bis 764. Danach steht sie im Prüfprotokoll bei y = 296 hinter der Karte. Einige Meldungen enthalten weder Rahmen noch Namen. Der Kontrast wird deshalb im Nachlauf vor den übrigen Prüfungen gemessen. Alle Prüfkategorien bleiben aktiv.
* Im getrennten Lauf `099E3C99` sind alle elf Meldungen bei der Ortsauswahl jetzt zuordenbar. Die betreffenden Elemente liegen ganz oder teilweise außerhalb des sichtbaren Bereichs. „1 Tag geplant“ hat im Screenshot bei RGB (166, 178, 205) auf (19, 26, 42) einen Textkontrast von 8,17 zu 1. Die Karte meldet außerdem potenziell nicht zugänglichen Text und eine fehlende Beschreibung ohne Elementbezug. Die ausgewählten Zeilen beim Scrollen vollständig sichtbar nachprüfen und die Vorlesereihenfolge mit VoiceOver testen.
* Die Rückblickprüfung läuft auch nach einem Befund weiter, damit die fünf Seiten, der Weg zur Galerie und der Rückweg zur Karte getrennt nachvollziehbar sind. Im Lauf `0BA30A33` erreichte der Test die Karte. Nur die Abschlussseite meldete noch Probleme mit den sechs Texten für Tage, Orte und Fotos. Die drei Kennzahlen verwenden nun je eine mehrzeilige Beschriftung und stehen bei Bedienungshilfen-Schriftgrößen untereinander.
* Bei maximaler Schriftgröße verdrängte der Kopf der halben Kartenliste im Hochformat die Ortszeilen. Die Überschrift scrollt nun in beiden Ausrichtungen mit, „Tage planen“ und „Ordnen“ liegen bei Bedienungshilfen-Schriftgrößen im Menü „Listenaktionen“. Im Lauf `91529410` erwartete der ältere Test die Aktionen im Hochformat noch direkt im Kopf. Die neue Prüfung verlangt auch in der halben Ansicht mindestens 100 Punkte Listenhöhe und bedient das Menü in beiden Ausrichtungen. Kartenhöhen, Ortsauswahl und der Durchlauf bis zum Editor und zurück bestanden in `release-ui-0BF584BC-3243-47DF-BD7C-1CAEA3FA662E`. Die separaten Karten-Audits aus `91529410` bleiben offen.
* Die Aufnahmen `current/map-size-*.png` und `current/map-21-*.png` zeigen die Karte vor und nach der Anpassung in drei Schriftgrößen. „Außerhalb der Reise“ und die Ortsanzahl wachsen mit. In der größten Stufe beginnt der scrollbare Inhalt unter der einzeiligen Navigation. Die ursprüngliche Simulator-Schriftgröße ist wieder eingestellt. Die Tageslichtansichten liegen als `current/final-0940.png`, `current/final-1820.png` und `current/final-2230.png` vor.

## Wiederholung

Auf einem eigenen, gestarteten QA-Simulator den aktuellen Testbuild installieren. Aus dem Projektordner zunächst `xcodebuild -project Album.xcodeproj -scheme Album -destination "platform=iOS Simulator,id=$UDID" build-for-testing` verwenden. Der [UI-Runner](QA/run-release-ui.sh) benötigt den App-Container auf diesem Simulator. Er erzeugt getrennte Testreisen, aktiviert die zusätzlichen Apple-Audits und schreibt je Aufruf ein eigenes Ergebnisverzeichnis.

```sh
QA/run-release-ui.sh "$UDID" \
  -only-testing:AlbumUITests/AlbumUITests/testCreateIdeaAndPersistence \
  -only-testing:AlbumUITests/AlbumUITests/testAccessibilityAuditMapScreen \
  -only-testing:AlbumUITests/AlbumUITests/testAccessibilityAuditSelectedMapScreen \
  -only-testing:AlbumUITests/AlbumUITests/testMapPinClustersZoomToPlaces \
  -only-testing:AlbumUITests/TripRecapStoryUITests/testPauseNavigateAndReturnToAlbumAndMap
```

Nach den gezielten Prüfungen die gesamte Suite im selben Build mit `QA/run-release-ui.sh "$UDID"` ausführen. Echte Geräte, VoiceOver, große Schrift, reduzierte Bewegung, verweigerte Berechtigungen und die unterstützte Spanne ab iOS 17 bleiben Teil der [Geräteabnahme](QA-RELEASE-R5.md).
