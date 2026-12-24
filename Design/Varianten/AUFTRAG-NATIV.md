# Auftrag: Koffer und Weitwinkel als fertige iPhone-App

Stand 22.12.2026. Gilt für beide Richtungen, jede in ihrem eigenen Worktree und Thread.

## Was der Nutzer will

> ich möchte gerne die weitwinkel und koffer optionen weiter entwickeln. kannst du bitte hier in t3 code jeweils einen eigenen worktree dafür anlegen, der jeweils in einem neuen thread under dem projekt album app agiert und dort mit mehreren sonnet 5.6 medium bis high subagents die apps voll funktionsfähig machen. ich möchte, dass du erst aufhörst, wenn die app einwandfrei läuft, alle features funktionieren und es visuell gut aussieht

Früher gesagt und weiter gültig:

- Die App nutzen vor allem Frauen. Das heißt nicht feminin in den Farben, sondern clean, ruhig, hochwertig, wie eine gut kuratierte Pinterest-Pinnwand.
- Sie muss wirklich nach Reisen aussehen.
- Jede Person wählt ihr Reiseziel selbst. Prag ist nur ein Beispiel. Kein Motiv, kein Text und keine Farbe darf nur für Prag funktionieren.
- Kreativ und komplett neu. Das bestehende Aussehen („Tageslicht“, „Reisen“, `DESIGN.md`) ist hier keine Vorgabe mehr, sondern der Ausgangspunkt, der ersetzt wird.

Das ist die Freigabe zum Bauen. Der Plan kommt knapp in `PROGRESS.md`, danach geht es ohne weitere Rückfrage los.

## Ausgangsstand

- Der Branch `design/basis-2026-12-22` enthält die Momentaufnahme des Haupt-Checkouts vom 22.12.2026. Die App läuft, alle Funktionen sind vorhanden. Letzter dokumentierter Teststand in `QA-RELEASE-T7.md`.
- Prototypen: `Design/Varianten/2-koffer.html` und `8-fenster-zur-stadt.html`. Lesbare Quellen und Endbilder unter `Design/Varianten/quellen/`. Gestaltungsvorgaben unter `quellen/vorgaben/` (AESTHETIK.md, BELIEBIGE-ZIELE.md). Bildnachweise in `Design/Varianten/QUELLEN.md`.
- Der Prototyp gibt Idee, Aussehen und Bewegung vor. Er ist keine Pixelvorlage: Auf dem iPhone soll es besser werden als im Browser, mit echter Haptik, Federn, MapKit, Dynamic Type und Materialien des Systems.

## Was neu wird und was bleibt

Neu: alles Sichtbare. Startbildschirm, Navigation, Reiseübersicht, alle Reiter, Blätter, Formulare, Leerzustände, Bewegungen, App-Farben, Schriften. Auch die Nebenansichten (Ausgaben, Unterlagen, Assistent, Profil, Kontolöschung, Ideen eintragen) gehören dazu. Eine neue Startseite mit alten Formularen dahinter ist nicht fertig.

Bleibt: Datenmodelle, Speicherformat, `AlbumStore`, `TripLibrary`, `SupabaseSync`, Dienste, Import, Teilen-Erweiterung, Schutzregeln für Links und Bilder. Gespeicherte Reisen müssen sich nach dem Umbau unverändert öffnen lassen. Findest du dort einen echten Fehler, behebe ihn klein und notiere ihn.

Alte Ansichten, die niemand mehr aufruft, werden am Ende entfernt, damit es nicht zwei Oberflächen gibt.

## Funktionen, die am Ende alle gehen müssen

Jede Zeile wird im Simulator durchgespielt und in `PROGRESS.md` mit Beleg abgehakt.

1. Erster Start: leere Übersicht, Name erfassen, Beispielreisen öffnen
2. Reise anlegen mit einem Feld, mit und ohne Datum, Ziel frei wählbar, auch ohne auffindbaren Ort („Oma in Husum“)
3. Mehrere Reisen, wechseln, bearbeiten, löschen mit Rückfrage, Papierkorb, Daten bleiben getrennt
4. Idee hinzufügen per Link, Ortssuche, freiem Text, Zwischenablage und Teilen-Menü
5. Ideen entscheiden per Wischen: rechts dafür, links dagegen, oben später. Rückgängig. Keine sichtbaren Ja/Nein-Tasten. VoiceOver bietet dieselben Aktionen an
6. Stimmen der Gruppe, gemeinsame Zustimmung, Ideen nach Status ansehen, Aussortiertes zurückholen
7. Tag planen: Tage wählen, Orte zuordnen, Reihenfolge ändern, Uhrzeit setzen, automatischer Vorschlag mit Vorschau
8. Unterwegs: nächster Halt zuerst, Uhrzeit und Weg, als besucht markieren und zurücknehmen, Ortszeit
9. Karte: Orte, Tagesroute, Auswahl und Liste stimmen überein, Gruppierung, offene Ideen, Weg in Apple Karten, Orte ohne Koordinaten bleiben erreichbar
10. Ortsdetail: Bild wählen, eigenes Foto, Notiz, Öffnungszeiten, Kommentare und Herzen, bearbeiten, löschen
11. Unterlagen: PDF hinzufügen und auslesen, Flüge, Unterkunft, Tickets, Original öffnen, auch ohne Netz
12. Reisekosten: eintragen, bearbeiten, löschen, aufteilen, wer wem was schuldet
13. Gruppe: Einladung erstellen, einlösen, Hinweis was geteilt wird, Mitglieder, Abgleichstatus
14. Erinnerungen: Kamera und Fotos, Galerie, Rückblick nach der Reise
15. Entdecken, Sammlungen, Assistent mit lokalen Reisehilfen
16. Profil: Darstellung Automatisch, Hell, Dunkel, Kontolöschung mit Vorschau und Abbruch
17. Ohne Netz: alles Lokale geht, nach Neustart ist nichts verloren, der Abgleichstatus ist verständlich

## Gestaltung

- Ruhe vor Effekt. Viel Luft, wenige Farben, eine klare Hauptsache je Bildschirm, wenig Text. Kurze deutsche Texte, wie ein Mensch sie sagt. Keine Gedankenstriche.
- Die Hauptaktion liegt unten mittig, direkt über dem sicheren Rand oder der Leiste. Trefferflächen mindestens 44 mal 44 pt.
- Der Finger führt jede Geste, sie ist unterbrechbar und federt zurück. Bei „Bewegung reduzieren“ wird überblendet.
- Ohne Fotos muss es genauso schön aussehen. Neue Reisen haben noch keine. Das ist der häufigste erste Eindruck.
- Mit diesen Zielen ansehen: Prag, Kyoto, Lissabon, Reykjavík, eine Reise ganz ohne Koordinaten, ein sehr langer Name. Mit 0, 1, 5 und 30 Ideen, mit 1, 3 und 14 Tagen, mit 1 und 6 Personen.
- Hell und Dunkel, iPhone SE bis Pro Max, Querformat wo es heute geht, Schriftgrößen bis zur größten Bedienungshilfen-Stufe. Kontrast für Text mindestens 4,5 zu 1, auch auf Fotos.
- Bilder und Schriften nur mit Lizenz, die eine App erlaubt. Nachweis in `Design/Varianten/QUELLEN.md`. Fotos aus den Prototypen nur in den Beispielreisen.

## Arbeitsweise

- Der Hauptchat plant, verteilt, baut zusammen und prüft selbst. Umsetzung durch mehrere Subagents mit dem eingebauten `Agent`-Werkzeug, `model: "sonnet"`, `effort: "medium"` für klar umrissene Teile, `"high"` für Startansicht, Übergänge, Karte und schwierige Fehler. Diese Vorgabe des Nutzers ersetzt für diesen Auftrag den Sol/Luna-Ablauf in `AGENTS.md`. pstack nicht verwenden.
- Zuerst das gemeinsame Fundament (Farben, Schrift, Bausteine, Navigation) fertigstellen und bauen, dann die Bereiche parallel. Höchstens drei bis vier Subagents gleichzeitig, jede Datei gehört genau einem. `project.yml` und `Album.xcodeproj` ändert nur der Hauptchat (`xcodegen generate`, danach prüfen, dass Schemata und Pakete stimmen).
- Jeder Subagent bekommt: diese Datei, das Fundament, seine Dateien, die betroffenen Nummern aus der Funktionsliste und das Kriterium, woran er selbst erkennt, dass es fertig ist.
- Ein Bericht eines Subagents gilt erst nach eigener Prüfung an Diff, Build und Bildschirmfoto.
- Bilder wirklich ansehen, neben das Bild des Prototyps legen und ehrlich beurteilen: Würde das jemand gern auf Pinterest merken? Wenn nein, weiterarbeiten.
- `PROGRESS.md` nach jedem Meilenstein kurz ergänzen: Ziel, Entscheidungen, erledigt, offen, nächster Schritt.
- Lokale Commits auf dem eigenen Design-Branch nach jedem geprüften Meilenstein sind in Ordnung, damit nichts verloren geht. Kein Push, kein Merge, kein Rebase.

## Bauen und Testen auf diesem Mac

Der Mac hat 16 GB Speicher, rund 14 GB freie Platte und zwei Threads bauen gleichzeitig.

- Jeder `xcodebuild`-Bau läuft über `QA/mit-bausperre.sh`, zum Beispiel `QA/mit-bausperre.sh xcodebuild … build-for-testing`. Das Skript wartet, bis der andere Thread fertig gebaut hat. Tests mit `test-without-building` laufen ohne Sperre.
- Ein einziger Ordner für DerivedData je Worktree: `.build/dd`. Subagents bauen nicht selbst, wenn der Hauptchat gerade baut. Mit `COMPILER_INDEX_STORE_ENABLE=NO` bauen, das spart Platz.
- Eigene Simulatoren anlegen, benannt nach der Richtung („Koffer 18 Pro“, „Koffer SE“ oder „Weitwinkel 18 Pro“, „Weitwinkel SE“). Höchstens zwei gleichzeitig gestartet. Fremde Simulatoren nicht verwenden, zurücksetzen oder löschen.
- Unter 5 GB freier Platte: eigene alte Ergebnisse unter `.qa-results/` und den eigenen DerivedData-Ordner aufräumen. Nichts Fremdes löschen.
- Testdaten: Startargument `-AlbumBeispielreisen`, die Umgebungsvariablen `ALBUM_TEST_STORE`, `ALBUM_TODAY`, `ALBUM_START_TAB` und `QA/prepare-fixtures.py`. Kein Lauf gegen echte Reisen.
- Keine Unit-Tests für bereits geschriebenen Code. Bestehende Tests bleiben grün. UI-Tests sind der Nachweis: Wo sich ein Weg geändert hat, den Test auf den neuen Weg umstellen, ohne die Aussage abzuschwächen. Vorhandene `accessibilityIdentifier` behalten, solange die Funktion dieselbe ist.
- Nach einer Änderung die betroffenen Tests, die ganze Suite einmal am Ende.

## Fertig heißt

- [ ] Debug und Release bauen ohne Fehler, keine neuen Warnungen
- [ ] Alle 17 Punkte oben im Simulator durchgespielt, mit Beleg
- [ ] Unit-Suite vollständig grün, bekannte Auslassungen wie in `QA-RELEASE-T7.md`
- [ ] Alle UI-Tests im selben Build grün. Bleibt einer rot, steht die Ursache belegt dabei. Die vier Audit-Fälle aus `QA-RELEASE-T7.md` waren schon vorher rot, sie sollen möglichst mit gelöst werden
- [ ] Eine vor dem Umbau gespeicherte Reise öffnet sich vollständig
- [ ] Bildreihe für jeden Hauptbildschirm: hell und dunkel, iPhone SE und Pro, große Schrift, drei Ziele, ohne Fotos. Abgelegt unter `Design/Abnahme/`, eigene Sichtprüfung notiert
- [ ] Unabhängiger Review durch einen frischen Subagent nach `~/.claude/REVIEW.md`, Befunde geprüft und behoben
- [ ] Skill `design-gates` als Abnahme, soweit seine Kriterien auf eine native App passen
- [ ] `DESIGN.md`, `PROJECT-MAP.md` und `PROGRESS.md` beschreiben den neuen Stand

Erst dann aufhören. Lücken offen nennen statt sie zu übergehen.

## Grenzen des Nutzers

- Vorher fragen: Dependencies installieren, DB-Migrationen, Auth- oder Payment-Logik, Dateien löschen, `git push`, alles Außenwirksame.
- Nie eigenständig: Production-Deploys, Umgang mit echten Kundendaten, Abrechnungsrelevantes, sicherheitskritische Änderungen.
- Ohne Rückfrage: lesen, suchen, analysieren, lokale Tests, Änderungen im Arbeitsverzeichnis, Dokumentation.
- Dateien, die durch das neue Design überflüssig werden, im eigenen Branch zu entfernen gehört zum Auftrag. Alles andere wird nicht gelöscht.
- Kein Zugriff auf die Produktionsdatenbank, keine Migration, kein `supabase db push`, keine Installation auf dem echten iPhone, keine Reise echter Nutzer anfassen. Kostenpflichtige Bild- oder KI-Dienste nicht verwenden.
- Nur im eigenen Worktree arbeiten. Den Haupt-Checkout unter `~/Projects/Album-Prag` und die anderen Worktrees nicht verändern, dort läuft andere Arbeit. Kein nacktes `git stash`.
- Echte Kamera, Haptik, VoiceOver am Gerät, zwei iPhones und iOS 17 lassen sich hier nicht prüfen. Als offen aufführen, nicht als geprüft.
