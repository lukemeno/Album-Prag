# R1 · Ausgangsstand vor Tageslicht

15.12.2026 · Album-Prag · main 7ffac92 · Xcode 27.3 (27C47) · iPhone 17 Pro, iOS 27.0 (24A434), Simulator Album-R1-7ffac92.

Der Vergleich verwendet einen unveränderten Export des eingecheckten Xcode-Projekts, der App, der Share Extension und der Testquellen. Separate Buildprodukte und ein neuer Simulator halten den Lauf von den Veränderungen im Arbeitsordner und persönlichen Alben getrennt. Lokale Nachweise liegen unter `.qa-results/release-7ffac92/`. Die Testdaten kommen aus den vorhandenen Testmethoden. Die UI-Suite läuft seriell mit `TEST_RUNNER_ALBUM_RUN_ACCESSIBILITY_AUDITS=1`. Das Log bestätigt den zusätzlichen Start der Apple-Audits. Der Testplan für vorbereitete Wegwerfreisen ist ein eigener Durchlauf.

| Prüfung | Ergebnis | Beleg |
| --- | --- | --- |
| Debug inklusive Testtargets | erfolgreich | debug.xcresult |
| Release für generisches iPhone ohne Signierung | erfolgreich | release.log |
| AlbumTests | 335 Fälle, 327 bestanden, 8 übersprungen, kein Fehler | units.xcresult |
| AlbumUITests | 72 Fälle, 55 bestanden, 12 übersprungen, 5 fehlgeschlagen | ui.log und ui.xcresult |
| Gezielte Wiederholung am 16.12. | 11 Fälle, 8 bestanden, keine übersprungen, 3 fehlgeschlagen | repeat.log und repeat.xcresult |

## Ausgelassene Unit-Tests

Ein echter Buchungsbeleg und die geschützte Kopie des alten persönlichen Albums fehlen im isolierten Simulator. Drei Netzwerkproben für Ortsbilder und drei schreibende Supabase-Integrationsfälle sind opt-in. Die lokalen Ersatzprüfungen decken Parser, Migration und Transportlogik ab. Die echte Kombination von Auth, Storage und Realtime bleibt in [R2](QA-RELEASE-R2.md) offen.

## Befunde des Basislaufs

| Test | Einordnung und Nachprüfung |
| --- | --- |
| `testAccessibilityAuditReiseScreen` | Kontrastbefund in der leeren Reise. T7 prüft auch den unteren Rand des sichtbaren Bereichs. |
| `testCreateIdeaAndPersistence` | Die zusätzlichen Apple-Audits auf Reise, Editor, Ideen und Karte melden Kontrast, Beschriftungen, Schriftanpassung und Abschneiden. Der Ablauf kam bis zur Karte. Editor und Karte separat sowie mit Daten im gesamten Ablauf nachprüfen. |
| `testPopulatedTripMemoriesBrowsePhotosAndPlaces` | Kontrast im Album. Die Galerie im aktuellen Arbeitsstand ist in `sixth-ui.xcresult` mit Audits grün. |
| `testNativeShareCancelSaveAndReactivationAreExactlyOnce` | Test öffnete nach Abbruch zur Kontrolle das Menü erneut. Der folgende Tipp schloss nur dieses Menü. Zudem hatte die Sammlung im Ideen-Tab keine eigene Navigationsleiste mehr. Der korrigierte Test in `fifth-ui.xcresult` besteht mit der echten Simulatorerweiterung einschließlich Wiederstart. |
| `testNewTripKeepsItsDatesAndLiveSearchFindsThePlace` | Der Test legt eine Reise mit dem aktuellen Datum an und erwartete stets November. Im Dezember war die Erwartung falsch. Der neue Test vergleicht die konkreten Kalendertage vor und nach dem Neustart. Die externe Suche bleibt netzabhängig. |

Im zweiten Lauf blieben der Kontrast auf Reise, die gefüllte Galerie und das Teilen über die Erweiterung reproduzierbar rot. Die Bildauswahl samt Abbruch, die globale Bildkorrektur, Entdecken mit Neustart, der Einfügetest sowie die Audits auf Ideen, Karte und Ortseditor bestanden erneut. Die beiden übrigen Fehler des vollständigen Laufs werden im geänderten Arbeitsstand geprüft.

## Übersprungene UI-Fälle der Basis

* `testSyncIsland` war explizit ausgesetzt. Die neue bedienbare Testanzeige wurde in `updated-ui.xcresult` erfolgreich geprüft.
* Sechs Fälle für Tagesplan, automatischen Vorschlag, Kartenauswahl, Listenhöhen, Cluster und Rundgang brauchten eigene Beispieldaten oder einen Zielordner.
* Fünf längere Journeys setzten einen vorbereiteten Reiseordner voraus. Die zwei Fotoabläufe verwenden nun getrennte lokale Beispieldaten. Der [QA-Runner](QA/run-release-ui.sh) erzeugt für den aktuellen Stand die noch benötigten getrennten Reisen.

Der Export bleibt unverändert. Die Weiterentwicklung liegt auf einem separaten Simulator gleicher Baureihe und OS-Version. Die Mengen der unterschiedlich ausgewählten Teilläufe lassen sich nicht zu einem vollständigen neuen Suite-Ergebnis addieren.
