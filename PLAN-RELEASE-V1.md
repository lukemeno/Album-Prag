# Album 1.0 kostenlos im App Store

Plan vom 15.12.2026 · Stand 16.12.2026 · Codex · Hauptprojekt Album-Prag · main bei 7ffac92

Alexander hat am 15.12. entschieden, Album zunächst kostenlos zu veröffentlichen. Der Reise-Pass folgt später. Diese Entscheidung ersetzt den Kaufumfang aus [Oktober](PLAN-FERTIG-V1.md). Sol hat die Reihenfolge der technischen Arbeit geprüft. Die folgenden Aufgaben sind lokale Entwürfe für [Linear](https://linear.app/codexluke/project/album-app-aa9f43d17d3f). Die Kürzel gelten nur hier. Luna übernimmt die freigegebenen Umsetzungspakete.

## Wann ist Album fertig?

Zwei Menschen installieren Album ohne Vorwissen. Eine Person erstellt eine leere Reise und lädt die andere ein. Beide sammeln Ideen, stimmen ab, planen einen Tag, finden Orte auf der Karte, öffnen Unterlagen, teilen Ausgaben und sehen im Rückblick ihre Fotos. Eine Person verliert unterwegs das Netz. Nach Neustart und Wiederverbindung stimmen die gemeinsamen Daten überein. Eine zweite Reise bleibt davon unberührt.

Dieser Ablauf ist die Abnahme für den TestFlight-Kandidaten. Für den Projektabschluss muss die kostenlose Version im App Store verfügbar sein und der Ablauf mit der ausgelieferten Version erneut funktionieren.

## Arbeitsstand am 16.12.2026

| Paket | Erreicht | Nächste Abnahme |
| --- | --- | --- |
| [R1](QA-RELEASE-R1.md) | Ausgangsstand reproduziert, Fehler im neuen Stand nachgeprüft | Verbleibende Bedienhilfen-Befunde in [T7](QA-RELEASE-T7.md) auflösen |
| [R2 und R3](QA-RELEASE-R2.md) | Produktionsstand gelesen, zwei lokale Stores, Sitzungen und Einladungen geprüft | Isolierte Supabase-Umgebung, echte Dateiübertragung und zwei iPhones |
| [T1 bis T7](QA-RELEASE-T7.md) | T1 bis T6 integriert, Rückblick, Fotoauswahl und Reisewechsel geprüft | Bedienhilfen in Karte und Reiseansicht, Geräte und Gesamtdurchlauf |
| [R4](QA-RELEASE-R4.md) | Lokale Reisehilfe, Papierkorb, Kontolöschung und Bereinigung lokal umgesetzt | Auth, Storage, Datenschutz, Freigabe der einzelnen Serveränderungen |
| [R5](QA-RELEASE-R5.md) und [R6](QA-RELEASE-R6.md) | Unsigniertes iPhone-Archiv geprüft, Store-Texte und Prüfanleitung entworfen | Geräteabnahme, signiertes Archiv, Beta und Veröffentlichung bleiben offen |

## Ausgangslage am 15.12.2026

- SwiftUI, Mindestziel iOS 17, Reisebibliothek und leerer Start, Wechsel, Einladungen, lokaler Speicher, Supabase-Abgleich und die genannten Funktionsbereiche bestehen. Der Einstieg führt über AlbumExperienceRoot zur TripLibraryView. Die alte Oktoberliste führt bereits gelieferte Arbeit als offen.
- [Gerätenachweis](QA-REISEBIBLIOTHEK.md) vom 27.10. umfasst Installation und Start auf einem iPhone. Die vollständige Abnahme zweier Geräte fehlt. Das damalige Profil ist abgelaufen.
- [Letzter dokumentierter Teststand](PROGRESS.md) im November vor dem letzten Merge umfasst 332 Unit-Tests mit 8 übersprungenen und 0 Fehlern sowie 72 UI-Tests mit 12 übersprungenen und 9 Fehlern. Einzelne frühere Wiederholungen waren grün. Die Ursachen sind teilweise ungeklärt.
- [Tageslicht](PLAN-REDESIGN-TAGESLICHT.md) ist seit 11.12. freigegeben. Zu Planbeginn standen alle sieben Pakete aus. Der interaktive Prototyp ist die Gestaltungsvorlage. Nur die native App wird weitergebaut.

## Reihenfolge und Aufwand

Geschätzte Nettoarbeitstage für eine mit Album vertraute Person. Nur die 17 bis 27 Tage für Tageslicht stammen aus der bestehenden Detailplanung. Die übrigen Spannen sind neue Planwerte. Nach R1 und R2 neu schätzen. Wartezeiten auf Geräte, Konto, Freigaben, Beta-Rückmeldungen und Apple Review kommen hinzu.

| Abschnitt | Arbeitstage | Ergebnis |
| --- | ---: | --- |
| R1 und R2 | 2 bis 4 | Vergleichbarer Teststand und frühe Risikoprüfung |
| T1 bis T7 | 17 bis 27 | Vollständiges Tageslicht inklusive paketweiser UI-Korrekturen |
| R3 und R4 | 5 bis 10 | Belastbarer gemeinsamer Ablauf, Datenkontrolle und Kostenbegrenzung |
| R5 und R6 | 4 bis 8 | Geräteabnahme, Beta, Store-Einreichung und Startprüfung |
| Gesamt | 28 bis 49 | Rund 6 bis 10 Arbeitswochen |

Die Spanne setzt voraus, dass die vorhandene Identität und der Abgleich tragfähig bleiben. Falls Wiederherstellung, Löschung oder Synchronisation größere Umbauten erfordern, diese nach R2 gesondert kalkulieren. Vor der ersten Beta keine neuen Produktideen aufnehmen. Nur Fehler, Datenrisiken und notwendige Veröffentlichungsarbeit dürfen den Umfang erweitern.

## Aufgaben für die Umsetzung

### R1 · Ausgangsstand reproduzieren

Sofort. Aktuelle Änderungen erhalten, freigegebene Designunterlagen für die Umsetzung sichern. Debug und Release bauen. AlbumTests und AlbumUITests mit isolierten Daten auf demselben Simulator seriell ausführen, Bedienhilfen-Audits aktivieren. Die neun Novemberfälle und den instabilen Einfügetest separat wiederholen. Für jeden Fehler Testproblem oder App-Fehler, betroffenen Bildschirm und zuständiges Paket dokumentieren. Übersprungene Fälle begründen und nötige Ersatzprüfungen einplanen.

Abgenommen mit Commit, Xcode, Gerät, OS, Testdaten, Ergebnisdatei und Fehlerliste. Nur Startprobleme, Datenverlust und gravierende Abgleichfehler unterbrechen sofort die Designarbeit.

### R2 · Früher Test der gemeinsamen Reise

Ab R1 parallel zu T1. Zunächst Backend-Stand lesend mit dem Repository vergleichen, insbesondere die zuletzt ausstehende Migration 20261105150000_synced_address_checks.sql und abweichende Funktionen. Kein pauschales supabase db push. Änderungen einzeln isoliert testen, Rückfallweg dokumentieren und Produktion gesondert freigeben lassen.

Dann mit zwei getrennten Testidentitäten auf zwei iPhones eine Wegwerfreise anlegen. Einladung zweimal öffnen, Idee und Ausgabe offline erfassen, App schließen, Netz einschalten, PDF und Foto prüfen, Reise wechseln und zurückkehren. Bei fehlender Hardware mit zwei Simulatoren vorprüfen und den Gerätefall offenlassen.

Abgenommen mit Vorher-Nachher-Vergleich beider Geräte, ohne doppelte Einträge, unbemerkten Verlust oder fremde Inhalte. Bei Fehlern Reproduktionsschritte für R3 festhalten.

### T1 bis T7 · Freigegebenes Design vollständig umsetzen

Nach R1 in dieser Reihenfolge. Die [Detailaufgaben und Prüffälle](PLAN-REDESIGN-TAGESLICHT.md) gelten weiter. Jedes Paket endet mit Build, betroffenen Tests, Screenshots und einem manuellen Durchlauf der Interaktion.

| Paket | Abnahme |
| --- | --- |
| T1 Heute | Ortszeit, Sonnenbogen, Automatisch/Hell/Dunkel und Rückkehr zu Jetzt funktionieren. Vorschau schreibt keine Reisedaten. |
| T2 Tagesplan | Reale Stopps lassen sich abhaken. Wallet zeigt belegte Daten und öffnet das Original-PDF auch nach lokalem Download im Flugmodus. |
| T3 Navigation | Alle vier Ziele und Plus sind erreichbar. Abgleichstatus ist sichtbar. Teilen, Abbrechen und Wiederöffnen erzeugen höchstens einen Eintrag. |
| T4 Ideen | Abstimmen per Geste und Taste ergibt denselben Stand. Bilder wählen, abbrechen und erneut laden funktioniert auch bei kleiner Anzeige. |
| T5 Karte | Tagesroute, Ortsblatt und Auswahl bleiben beim Wechsel konsistent. Ohne Route bleiben Stopps zugänglich. |
| T6 Album | Galerie bleibt jederzeit erreichbar. Rückblick nach Reiseende, leeres Album und Kontrast von „Fertig“ sind geprüft. |
| T7 Rest und Integration | Bibliothek, Editoren, Gruppe, Unterlagen, Ausgaben, Entdecken und Assistent sind konsistent. Alle Audits, fünf Beta-Fälle, Entdecken nach Neustart und vollständige Suite erneut prüfen. |

### R3 · Gemeinsame Daten zuverlässig halten

Nach R2, dringende Befunde sofort. Einladung abgelaufen, Mitgliedschaft verloren, Gerät offline, konkurrierende Änderungen, Austritt, Löschen und späte Antworten nach Reisewechsel prüfen. Bestehende Alben nur an Kopien testen. Klären, welche Daten lokal bleiben, welche geteilt werden und was nach Gerätewechsel wiederherstellbar ist. Einschränkungen vor der Nutzung sichtbar machen.

Abgenommen, wenn Nachricht bei Konflikt oder notwendigem Wiederbeitritt verständlich ist, Bestandsdaten erhalten bleiben, unberechtigte Zugriffe im Test abgewiesen werden und die Wiederholung von R2 gelingt.

### R4 · Kostenlosen Betrieb und Datenkontrolle absichern

**Entscheidung vom 16.12.2026.** Vor der Kontolöschung zeigt Album die betroffenen Reisen. Erst nach ausdrücklicher Bestätigung werden alle selbst erstellten Gruppenreisen für alle gelöscht. Bei fremden Gruppenreisen endet nur die eigene Mitgliedschaft. Bei zwischenzeitlichen Änderungen ist erneut zu bestätigen.

Mit R2 beginnen, vor externer Beta abschließen. Für lokale Reisen, anonyme Supabase-Identität, geteilte Dateien, Bilder und Assistenten die Datenflüsse erfassen. Reise verlassen, Reise löschen und vollständige Löschung der eigenen Identität und Daten getrennt prüfen und fehlende Wege ergänzen. Gemeinsame Inhalte anderer Mitglieder schützen. Keine neue Anmeldepflicht einplanen. Falls für Wiederherstellung eine neue Anmeldung nötig wird, separat entscheiden.

Assistent, Entdecken und externe Bilddienste auf Quellen, Limits und Ausfallverhalten prüfen. Kostenpflichtige Nutzung nur mit freigegebenem Budget, wirksamer Obergrenze und Abschaltung. Sonst betroffenen Einstieg inklusive Regenplan ausblenden oder eine lokale Alternative anbieten. Keine Kaufaufforderung.

Abgenommen mit Löschtests für Eigentümer und Mitglied, geprüften Datenschutzangaben, Quellenhinweisen und Tests bei ausgeschöpftem Limit, Dienstfehler und ohne Netz. Der Kernablauf bleibt verfügbar.

### R5 · Kandidat auf echten Geräten und in TestFlight abnehmen

Nach T7, R3 und R4. Signierung für App und Share Extension klären. Nach Abschluss der Funktionen Apple-Mitgliedschaft prüfen und eventuelle Kosten separat freigeben lassen. Release-Archiv prüfen. Auf einem frischen fremden iPhone und einem zweiten Gerät den vollständigen Ablauf oben ausführen. Kamera, Fotozugriff verweigert, Haptik, VoiceOver, große Schrift, reduzierte Bewegung und Hell/Dunkel prüfen. Mindestversion und aktuelle iOS-Version abdecken oder die unterstützte Spanne vor Einreichung bewusst neu entscheiden.

Mit Freigabe an drei bis fünf Testpersonen verteilen. Ziel sind mindestens zwei selbstständig erfolgreich durchgeführte gemeinsame Reisen mit Testdaten. Blockierende Fehler korrigieren und betroffene Abläufe erneut abnehmen. Kein offener Absturz, Datenverlust, unberechtigter Zugriff oder blockierter Kernablauf. Keine ungeklärten roten Tests.

### R6 · Kostenlos veröffentlichen

Nach R5. App-Icon, Screenshots aus dem finalen Build, Beschreibung, Support- und Datenschutzseite, Datenschutzangaben, Altersfreigabe und Review-Anleitung mit Testdaten abschließen. Preis kostenlos, keine Käufe. Nach Alexanders Freigabe einreichen, Rückfragen bearbeiten und Veröffentlichung bestätigen. Frische Store-Installation, Einladung und Abgleich prüfen. Version und Ergebnis im Projektlog festhalten.

## Später

Reise-Pass, StoreKit und kaufbezogene Kontingente bleiben im [Folgeplan](PLAN-FEATURES-NACH-V1.md). Gleiches gilt für neue Social-Importe, Wetter, Widgets, Live Activities, Packlisten, Web-Guide und Exporte. Bestehende Funktionen bleiben im Prüfumfang. Keine zweite Implementierung in Expo, React oder im Scratch-Projekt.
