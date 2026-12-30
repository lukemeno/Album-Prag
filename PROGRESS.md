# Album – aktueller Einstieg, 20.10.2026

> Neuester Stand und offene Arbeit: Abschnitt „24.12.2026 · Übergabe an andere Agenten“ am Ende dieser Datei.

## Projektzuordnung geklärt
- Dieses Repository ist das Hauptprojekt für die iOS-Entwicklung. `Album.xcodeproj` / Schema `Album`, Einstieg `AlbumExperienceRoot`.
- Der HTML-Scratch-Ordner bleibt Design-/Interaktionsreferenz; sein separates iOS-W0-Gerüst (`aa40422`) wird nicht als zweite App weiterentwickelt.
- Keine Codebasen zusammengeführt, keine Dateien verschoben oder gelöscht, keine Nutzerdaten geändert. Vorhandene uncommittete Nutzerarbeit bleibt erhalten.
- Verbindliche Pfade, Zuständigkeiten und Prüfgrenzen: `PROJECT-MAP.md`. Native Umsetzung und zusätzliche Simulator-/Sync-Abnahme sind in den Checkpoints vom 19.10.2026 dokumentiert.
- Die folgenden älteren Design- und Testangaben sind historisch; für den aktuellen Port gelten `PROJECT-MAP.md` und `NATIVE-PORT.md`.

## Historischer Stand vom 02.10.2026
- Native SwiftUI-App für die gemeinsame Prag-Reise (4.–9.10.2026): Ideen sammeln und abstimmen, Orte auf Karte und Tagesplan verbinden, Flüge/Hotel/PDFs ablegen, offline verfügbar halten und nach der Reise Fotos ansehen.
- Supabase ist im Projekt konfiguriert; gemeinsame Einladungen, lokale Warteschlange, Realtime und private PDF-Dateien sind implementiert. Die Ortsbildsuche wurde im bestehenden Backend aktualisiert und live geprüft.
- Aktuelles Designsystem: Briefmarken-Album, dokumentierte Farben/Typografie/Abstände/Radien, komponierte Text- und Flächenbuttons sowie Bewegungsmuster A–F mit gemeinsamen Timings in `Stitch.Motion` und Reduce-Motion-Varianten. Die kreative Motion-Richtung ist sichtbar in Kartenstapeln mit Fächerung/Neigung (Ideen und Fotos), gefülltem Wischfortschritt (Entscheidungen) und dem gemeinsamen Kapsel-zu-Blatt-Übergang (Karte).
- Karte und Liste teilen Auswahl, Scrollanker und Kamerakontext. Das Ortsblatt öffnet sich unten in Hochformat und links im Querformat; `Info.plist` deklariert alle vier Orientierungen. iOS ignoriert Hochkant umgedreht auf iPhone-Modellen ohne Home-Button.
- Release-Archiv und lokale Entwicklungs-IPA erfolgreich erstellt. IPA-ZIP intakt, Codesignatur gültig, Bundle-ID `de.privatealbum.prague`, arm64 und alle vier Orientierungen verifiziert. Das Entwicklungsprofil läuft am 08.10.2026 ab und enthält genau ein registriertes iPhone; keine Geräteinstallation wurde behauptet.
- Prüfung: jüngster Unit-Testlauf 47 bestanden, 1 übersprungen, 0 Fehler; darunter 3 Karten-Cluster-Tests und ein Offline-Retry-Test. Übersprungen wurde nur der optionale Parser-Test mit einem echten Reise-PDF, weil kein Dateipfad dafür bereitgestellt ist; synthetischer PDF-Import und -Parser sind getestet. Der vollständige Simulatorlauf davor hatte 45 bestanden, 14 optionale Prüfungen übersprungen, 0 Fehler. Die Accessibility-Audits für Reise, Editor, Ideen und die Karte mit ausgewähltem Ort bestehen mit 0 app-eigenen Funden. Der Karten-Audit deckte zusätzlich einen bei großer Schrift abgeschnittenen Textknopf auf; Kopfzeile und gemeinsame Textaktion passen sich jetzt an. MapKits Rechtslink erscheint in iOS 26.5 als anonymer Systemknoten und ist nur auf diesem Karten-Audit eng ausgenommen. Der Neustarttest bestätigt: Nach einer mit „Offen“ ausgeblendeten Karte erscheint die Idee wieder unentschieden; nur Ja/Nein werden als Stimme gespeichert. `git diff --check` ist sauber. Supabase Swift 2.55.2 meldet im Test eine nicht blockierende Warnung zur künftigen `authStateChanges`-Initialsession; die App verwendet aktuell direkt `auth.session`.
- Offen: Mac/iPhone entsperren und zwei echte iPhones mit persönlichen Konten verbinden; Einladung, Abgleich, Offline-Änderungen, PDF-Upload, echte Orientierung, VoiceOver und Touch-Gesten durchspielen. Für den 09.10. muss das Entwicklungsprofil vor Ablauf erneuert oder eine länger gültige Verteilung vorbereitet werden. TestFlight setzt ein bezahltes Apple-Developer-Konto voraus.
- Karten-Regression nachgezogen: Die Ziehgeste des Listengriffs wird nicht mehr als zusätzlicher Button-Tap gewertet. Der fokussierte UI-Test wählt einen Ort aus, schließt die Liste vollständig, öffnet sie wieder und prüft Hochkant, beide Querformate sowie die Rückkehr ins Hochformat anhand der Fenstergeometrie. Ergebnis auf iPhone-17-Pro-Simulator/iOS 26.5: 1 bestanden, 0 Fehler. Hochkant umgedreht bleibt in der App-Deklaration enthalten; iOS ignoriert es auf diesem Gerät ohne Home-Button. Screenshots: `/Users/alexandergorny/Documents/Codex/2026-10-01/such/work/album-qa/screens/map-*.png`.

## 23.09.2026 – Redesign „Kreuzstich“ (Branch `design/kreuzstich`)
- Neue Welt: Leinen, Garn, Kreuzstiche (alles von SwiftUI gezeichnet, keine Bilddateien). Produktgrundlage in `PRODUCT.md`, Interaktionen in `Design/INTERAKTIONEN.md`.
- Tabs heißen jetzt Reise, Ideen, Karte (native iOS-Tab-Leiste). „Frankieren/Zurücklegen“ heißt jetzt „Dafür/Später“.
- App-Sprache ist Deutsch (`CFBundleDevelopmentRegion: de`), damit auch System-Knöpfe deutsch sind.
- Gemeinsam entscheiden pro Person: Vorschläge der anderen Person bleiben in den eigenen Ideen, bis man selbst abstimmt; beide dafür = Magnet-Klick. Stimmen werden beim Abgleich vereinigt.
- Tagesplan mit Reihenfolge, Dunkelmodus.
- Behoben: „new row violates row-level security policy“. Ursache: unsignierte Test-Builds (`CODE_SIGNING_ALLOWED=NO`) können die Sitzung nicht im Schlüsselbund speichern und schreiben ohne Token (HTTP 401). Außerdem prüft die App jetzt vor jedem Abgleich ihre Mitgliedschaft und tritt mit der gemerkten Einladung wieder bei; beide iPhones merken sich die Einladung. Live geprüft am 23.09. mit signiertem Simulator-Build.
- Offen: Test auf zwei echten iPhones.

## 24.09.2026 – Design-Politur (Critique → Polish)
- Einheitliche Bausteine in `Stitch.swift`: Abstände 4/8/12/16/24/32, Radien 8/16/24, drei Schattenstufen, `stitchCard()`, `PerforationLine`. Alle Bildschirme nutzen sie; `AlbumStyle`, `AlbumButton`, `StampPin`, `TabHeader` und `BoardingPassView` sind entfernt.
- Navigation: echte Navigationsleisten mit Titel (Ideen, Karte), „Idee hinzufügen“ immer oben rechts, Unterlagen/Tagesplan/Teilen im „Mehr“-Menü. Tab-Leiste bleibt die native Glas-Leiste; Ideen-Tab zeigt, wie viele neue Ideen die andere Person gesammelt hat.
- Schrift nur noch über System-Textstile (skaliert mit Dynamic Type). Die vier Schriftdateien werden nicht mehr registriert.
- Kontrast: gefüllte Flächen nutzen im Dunkelmodus `redFill`, Text `red` (hell genug).
- Alle Tippziele mindestens 44 pt (Filter, Tag-Menü, Rückgängig, Stecknadeln als echte Buttons).
- Text: durchgehend „du“, Erklärsätze nur dort, wo noch nichts passiert ist; Autor nur, wenn es nicht du selbst bist; Linkvorschau lädt von selbst.
- Tagesplan mit Wochentagen und „Bearbeiten“-Knopf statt Dauer-Sortiermodus.

## 28.09.2026 – Typischere Ortsfotos (Edge Function `place-photo`)
- Ursache falscher Fotos: Es wurde nur das Wikidata-Hauptbild genommen (Letná → Obstgarten statt Moldaublick).
- Jetzt: Kandidaten aus Hauptbild, Commons-Kategorie des Orts und Fotos im Umkreis von 400 m; Bewertung in `_shared/place_photo.ts` (Verwendung in Wikipedia, Auszeichnungen, Stichworte je Kategorie, Ortsname in allen Sprachen, Serien nur einmal, „View from …“ bei Sehenswürdigkeiten abgewertet, Demos/Karten/Logos raus). Antwort enthält zusätzlich `candidates` (bis 8) für eine spätere Auswahl in der App.
- Wikimedia drosselt Anfrageschwälle (HTTP 429): Anfragen gebündelt und nacheinander, bei 429 einmal warten, sonst Fehler statt still „kein Bild“.
- Live geprüft am 28.09.: Letná → „Vltava in Prague at sunset“, Karlsbrücke → Brücke von oben. Deployt (place-photo).
- Bestehende Wikimedia-Fotos werden einmal automatisch neu ausgewählt (`ranking` am Bild); eine Straßenansicht ersetzt nie ein altes Wikimedia-Foto.

## 28.09.2026 – Automatischer Tagesplan
- Tagesplan → „Automatisch planen“ zeigt einen Vorschlag (Tag + Reihenfolge + ungefähre Tageszeit), erst „Übernehmen“ ändert etwas. Schon geplante Orte bleiben (abschaltbar).
- Rechnung lokal auf dem iPhone, ohne KI-Modell (`DayPlanGenerator.swift`): nahe Orte an denselben Tag, neue Viertel an lange Tage, höchstens zwei Mal Essen & Trinken pro Tag, Runde ab Hotel (nächster Nachbar + 2-opt), Anreise-/Abreisetag aus den Flugzeiten verkürzt.
- Öffnungszeiten aus OpenStreetMap (Overpass, ohne Schlüssel), eigener Parser für die übliche Form (`OpeningHours.swift`); Exotisches gilt als unbekannt. Gescheiterte Abfragen werden beim nächsten Planen wiederholt. Gespeichert am Ort (`openingHours`, im JSON, keine Migration).
- UI-Test `testAutomaticDayPlanPreview` läuft nur mit vorbereiteten Orten (`ALBUM_PLAN_STORE`) und Netz.
- Später möglich: Agent obendrauf für Wünsche in Worten; Apple Foundation Models für Tagesnamen.
- Zwei Mal Essen & Trinken nie direkt hintereinander (`separateMeals`).

## 29.09.2026 – Karte mit Orts-Übersicht (impeccable shape → Bau)
- Blatt von unten auf der Karte (`PlacesDrawer.swift`) mit drei Höhen, gesticktem Griff (Tippen oder Ziehen), Filtern, „Automatisch planen“ und „Bearbeiten“. Bewusst Teil der Ansicht statt Systemblatt, damit die Tab-Leiste erreichbar bleibt.
- Liste nach Tagen (Unterkunft zuerst, „Noch ohne Tag“ zuletzt, während der Reise „Heute“ mit Sprung dorthin). Jeder Ort als Stoffkarte: Art, Tageszeit, „bis 18:00“, Foto-Streifen (bis zu 3 Fotos), Route · Tag ändern · Details.
- Ersetzt das Tagesplan-Blatt und die schwebende Ortskarte; „Tagesplan“ im Mehr-Menü öffnet die Karte mit ausgeklappter Liste.
- Karte und Liste verbunden: Ort antippen → Karte fliegt hin, Rahmen im Heftstich; Nadel antippen → Liste springt zum Ort.
- Fotos: `Place.gallery` (bis zu zwei weitere Wikimedia-Fotos samt Urheber, im JSON, keine Migration); Vorschaubilder in festen Wikimedia-Breiten (andere liefern HTTP 400); größerer URL-Zwischenspeicher für schwaches Netz.
- Behoben dabei: Fotos, die über ihren Rahmen hinausragen, fingen Tipps auf Knöpfe darüber ab (`AlbumPhoto` hat jetzt eine begrenzte Tippfläche).

## 29.09.2026 – Designschema festgehalten und durchgesetzt (impeccable layout)
- `DESIGN.md` (+ `.impeccable/design.json`) beschreibt das Schema: Farben als Tag/Nacht-Paare, Systemtextstile, Abstände 4/8/12/16/24/32 mit Rand 16, Radien 8/16/24, drei Höhenstufen, feste Größen (`Stitch.Size`: Tippfläche 44, Knopf 56, Vorschaubild 44), Regeln wie „12 zusammen, 32 getrennt“.
- Durchgesetzt: Flug-/Hotelkarten als flache Stoffkarten ohne Heftstich, „Heute“ mit Wochentag und 16 innen, Liste auf der Karte im selben Rhythmus wie Unterlagen, Lücke im Ortsdetail entfernt, eigene Schatten und feste Schriftgrößen ersetzt, Griff-Tippfläche 44.
- Bewusst ausgenommen (Zeichnungsmaße): Nadel-Ring, Herzhälften, Briefschlitz, Kalendergröße; Polaroid-Schatten beim Ziehen.
- UI-Test `testScreenTour` fährt alle Bildschirme ab (mit `ALBUM_TODAY` auch während der Reise).

## 30.09.2026 – Briefkasten per Finger
- Die Karte wird nicht mehr automatisch eingeworfen: Der Finger zieht sie nach oben in den Schlitz (nur Y, halbe Geste = halber Zustand, Maske an der Schlitzkante bleibt). Ab 40 % Weg (oder vorhergesagtem Ende) wirft sie von selbst ein, Selection-Haptik beim Überschreiten, Klappe mit `.impact(.heavy)`; zu früh losgelassen federt sie zurück.
- Erfolg ohne Grün: die gestrichelte rote Naht schließt sich (`SeamRing`), danach kommt aus demselben Schlitz ein Zettel „Liegt bei Ideen“ (mit Partnernamen, wenn genau ein weiterer Name im Album vorkommt). Der Knopf unten wird „Nach oben einwerfen“ → „Wird eingeworfen …“ → „Eingeworfen“; Tippen wirft automatisch ein, VoiceOver hat die Aktion „Einwerfen“.
- Speichern bleibt unverändert beim Tipp auf „Sichern“ (`store.upsert`); das Ziehen ist nur Ritual, keine Idee geht verloren oder wird doppelt gespeichert („Speichern“ ist während des Rituals gesperrt).
- Bewegung reduzieren: keine Karte zum Ziehen, Zettel wird eingeblendet, dann schließt der Editor (vorher wurde direkt geschlossen).
- Behoben dabei: Die Tastatur blieb nach „Speichern“ offen und verdeckte Karte und Knopf.
- UI-Test `testLetterSlotThrow` läuft nur mit Wegwerf-Store (`ALBUM_SLOT_STORE=slot-…`).

## 30.09.2026 – Ideen-Stapel lebendig (Auffächern, Anheben, Foto groß, Schild)
- `InboxView.swift`: hintere Karten fächern beim Erscheinen auf und federn zurück; die oberste Karte hebt sich beim Ziehen (1,05, tieferer Schatten) und neigt sich mit der Geschwindigkeit; Foto im Vollbild (`PhotoViewer`, eigener Zoom aus dem Polaroid-Rahmen, kein `matchedGeometryEffect`, weil das Polaroid gedreht ist und die Zielansicht ein `fullScreenCover` ist); das Entscheidungsschild füllt sich mit Garn und rastet an der Schwelle ein.
- Briefkasten nachgebessert: deckender Hintergrund, erledigter Knopf mit Häkchen.
- UI-Test `testInboxStack` läuft nur mit Wegwerf-Store (`ALBUM_INBOX_STORE=slot-…`) mit offenen Ideen.

## 30.09.2026 – Eingabefeld mit Vorstich und Nadel
- `StitchTextField` (Namensabfrage und Einstellungen): Vorstich unter dem Text, Nadel folgt mit kleiner Verzögerung; die Breite misst ein unsichtbarer Text in gleicher Schrift (`onGeometryChange`). `NamePrompt`: Hand-Plopp beim ersten Buchstaben.
- UI-Test `testNamePromptStitch` startet die App mit `-album.myName ""`, tippt nie „Los geht’s“ und hängt sein Standbild direkt an den Testbericht; der gespeicherte Name bleibt unberührt.

## 01.10.2026 – Ja, Nein, Offen
- Ideen: rechts „Ja“, links „Nein“, eigener Knopf „Offen“; VoiceOver bietet alle drei Aktionen.
- „Nein“ ist eine persönliche Stimme (`passedBy`), keine globale Zurückstellung. Andere Personen können weiterhin entscheiden.
- „Offen“ stellt die Idee nur für den aktuellen Durchgang zurück, ohne Speicherung oder Synchronisierung einer Stimme. „Offene Ideen ansehen“ holt sie zurück; Rückgängig funktioniert auch hier.
- Bestehende Aufnahme auf die Karte bei einer Ja-Stimme bleibt unverändert.
- Prüfung: Simulator-Build erfolgreich; 39 Unit-Tests (1 übersprungen) und 1 UI-Test ohne Fehler.

## 01.10.2026 – Einladung einlösen (impeccable animate)
- Ein Einladungslink öffnet jetzt ein Vollbild statt still beizutreten (`Stitch/InvitationMoment.swift`, eingehängt in `AlbumApp.swift`): gestickte Fahrkarte „Prag · 4.–9. Oktober“ (Absender nur, wenn bekannt; der Link trägt heute keinen). Karte nach oben in den Schlitz ziehen oder „Einladung einlösen“ tippen; erst ab der Schwelle beginnt `store.joinSharedTrip` (unverändert). Knopf: „Einladung einlösen“ → „Album wird geöffnet …“ → „Album ansehen“, dazu druckt der Schlitz einen Zettel („13 Orte · 5 Tage“ aus den geladenen Daten).
- Fehler: Klappe öffnet sich, Karte federt zurück, Fehlertext ruhig über dem Knopf (kein Alert), erneut versuchbar. Schließen-Knopf oben rechts, solange kein Beitritt läuft.
- Mechanik herausgezogen: `SlotScene` in `Stitch/LetterSlot.swift` (Schlitz, Zug-Geste, Schwelle 40 %, Naht, Zettel, Knopf-Morph, `commit`-Hook). `LetterSlotDrop` (Briefkasten) ist jetzt ein dünner Aufsatz darauf; Verhalten und Zeiten unverändert, `testLetterSlotThrow` läuft wie vorher.
- Bewegung reduzieren: Karte bleibt stehen (keine Geste), Knopf löst aus, Karte und Zettel werden überblendet.
- Debug: `ALBUM_DEMO_INVITE=ok|fail|failthenok` (optional `ALBUM_DEMO_SENDER`) zeigt den Moment mit simuliertem Beitritt, ruft nie Supabase auf. UI-Test `testInvitationMoment` in `AlbumUITests/AlbumMotionUITests.swift` benötigt `ALBUM_MOTION_STORE=slot-…` mit vorbereitetem Einladungszustand.

## 01.10.2026 – Abgleich-Insel (impeccable animate)
- `Stitch/SyncIsland.swift`: kleine Kapsel links in der Leiste der Reise-Seite (dort steht sonst nichts). Pulsiert dezent, wenn ein Abgleich länger als 0,5 s dauert (kurze bleiben unsichtbar). Bringt der Abgleich etwas von der anderen Person, wächst sie auf („Mia hat 2 Ideen eingeworfen · 1× Ja“, Text blendet nach der Hülle ein) und klappt nach 5 s oder per Tipp zu; jederzeit unterbrechbar. Ohne Neuigkeit bleibt sie klein und verschwindet.
- Ermittlung in `AlbumStore.sync`: Stand vorher/nachher vergleichen (`SyncChange.between`): neue Orte anderer Autoren, neue Ja-Stimmen anderer auf schon bekannten Orten. Eigene Ideen und Stimmen zählen nicht, ebenso wenig Stimmen auf neuen Ideen und der erste Abgleich nach dem Beitritt. Keine Schema- oder Supabase-Änderung.
- Beim Herunterziehen zum Abgleichen wartet die Insel (`refreshing`), damit sie nicht mit Spinner und Tram-Klingel kollidiert; Neuigkeiten erscheinen danach.
- Bewegung reduzieren: kein Pulsieren, Hülle springt, Text blendet ein.
- Debug: `ALBUM_DEMO_SYNC=1|none` simuliert Abgleich mit/ohne Neuigkeiten, schreibt nichts. UI-Test `testSyncIsland` (`AlbumMotionUITests.swift`) erzeugt einen leeren, isolierten Store selbst; fixtureabhängige Motion-Tests benötigen `ALBUM_MOTION_STORE=slot-…`.

## 01.10.2026 – Foto-Stapel im Ortsdetail (impeccable animate)
- `Stitch/PhotoStack.swift`: Hat ein Ort mehrere Fotos (Hauptfoto + `gallery`), liegen sie im Ortsdetail (`TripMapView.swift`, `PlaceDetail`) als kleiner Stapel: die hinteren leicht versetzt und gedreht (±2,5°). Horizontal wischen blättert zyklisch; die oberste Karte folgt dem Finger (Neigung mit dem Weg), die hinteren rücken anteilig nach vorn (halbe Geste = halbe Bewegung). Ab 80 pt oder vorhergesagtem Ende fliegt sie seitlich weg und gleitet von hinten wieder in den Stapel; zu früh losgelassen federt zurück. Senkrechtes Wischen scrollt weiter die Seite.
- Gleichwertig ohne Geste: Zähler „1 / 3“ oben rechts (44 × 44 Tippfläche) blättert weiter, VoiceOver hat „Nächstes Foto“ und „Foto vergrößern“. Tippen aufs Foto öffnet `PhotoViewer` (aus `InboxView.swift`, jetzt nicht mehr privat, mit optionalem `photo`) mit dem Bildnachweis des gewählten Fotos.
- Ein einziges Foto: unverändert `PhotoCard`, kein Stapel. Bewegung reduzieren: nur die vorderste Karte, Blättern per Wisch oder Zähler überblendet.
- `PhotoCard` bekam `thumbnailWidth` (der Stapel lädt vorn 960 pt breit wie die Liste, sonst luden Galerie-Fotos nicht).
- UI-Test `testPhotoStack` (`AlbumMotionUITests.swift`, Café Savoy im Demo-Store).
- Ungeprüft: Das Standbild mitten im Zug zeigt wegen langsamer Wikimedia-Antwort einen Platzhalter; die Bewegung selbst sah ich nur an Standbildern vorher/nachher und am Zählerstand.

## 01.10.2026 – Flug wird Bordkarte (impeccable animate)
- `Stitch/BoardingPass.swift` (`FlightTicket`): Das angeheftete Anreise-Ticket unter „Angeheftet“ (bisher `PinnedTicket`, das nur zu den Unterlagen führte) wächst bei Tippen an Ort und Stelle zur Bordkarte (Hülle mit weichem Überschwingen, response 0,5 / damping 0,72; nach 150 ms blendet der Inhalt ein): Abflug- und Ankunftszeit, Route, Flugnummer, Datum, „Am Flughafen“, Rückflug in einer Zeile. Schließen (Knopf oder Tippen) kehrt um und ist jederzeit unterbrechbar. Der Weg zu den Unterlagen bleibt: Knopf „Reiseunterlagen“ in der offenen Karte. Ohne Flugdaten führt das Tippen wie vorher direkt zu den Unterlagen.
- Beim Aufwachsen rollt die Reise-Seite so weit, dass die Karte über der Tab-Leiste steht (`ScrollViewReader` in `ReiseView`). `PinnedTicket` hat dafür `chrome: false` (nur Inhalt).
- Bewegung reduzieren: Hülle springt, Inhalt blendet über. UI-Test `testBoardingPass`.

## 01.10.2026 – Als besucht markieren per Wisch-Spur (impeccable animate)
- `Stitch/VisitedTrack.swift`: Im Ortsdetail ersetzt die Spur den Knopf „Als besucht markieren“. Daumen nach rechts, Garn füllt die Spur, Label „Als besucht markieren“ → „Loslassen“ (ab 85 %, Selection-Haptik) → „Besucht ✓“ (gesperrt). Zu früh losgelassen federt zurück. Tippen füllt die Spur von selbst, VoiceOver aktiviert sie. Erfolg setzt `visited = true` per `store.upsert`; ist der Ort schon besucht, steht sie eingerastet da. Rückgängig weiter über „Schon besucht“ im Editor.
- Gestickter Stempel (`VisitedStamp`) landet mit Feder auf dem Foto (oben links); bei „Bewegung reduzieren“ blendet er nur ein.
- UI-Test `testVisitedTrack` auf einer Wegwerf-Kopie.

## 01.10.2026 – Papier & Marke, erste Umsetzungsstufe
- Grundlage: flacher Papiergrund, Tinte/Burgunder, Hell/Dunkel-Paare, Haarlinien und ruhigere Schatten. Abstandsskala 4/8/12/16/24/32/48, Seitenrand 20; Radien 12/20/28; Tippziel 44, Button 52, Vorschaubild 56.
- Gemeinsame Komponenten in Stitch.swift: native Symbole, Buttonzustände inklusive Laden/Gesperrt/Bewegung reduzieren, AlbumSectionHeader, AlbumPlaceRow, StampPhoto/StampBorder. API-Namen bleiben kompatibel.
- Reise: kompakter Prag-Kopf, reales Ortsfoto, Tagesauswahl 4–9, Plan des gewählten Tages, Unterkunft/Unterlagen, beschlossene Orte als Markenfotos. Kalender/Glocke/Brückenmotiv entfernt; Bordkarten- und Sync-Abläufe erhalten.
- Unterlagen: gemeinsame Überschrift und konsistente Fertig/Bearbeiten-Kopfzeile. Teilen: Ladezustände.
- DESIGN.md und generierter Designkatalog beschreiben die neue Grundlage und kennzeichnen ausstehende Ansichten ausdrücklich.
- Prüfung: Simulator-Build erfolgreich, 39 Unit-Tests (1 übersprungen), 4 UI-Tests ohne Fehler. Tagesauswahl zusätzlich im Dunkelmodus mit Accessibility-Medium geprüft; Feldhöhe nach Screenshotbefund mit @ScaledMetric korrigiert und erneut geprüft. Screenshots des Rundgangs gespeichert. Modelle, Speicherung und Backend unverändert.
- Offen: gezieltes Layout für Ideen (Ja/Nein gleichwertig, Offen separate Textaktion), Kartenblatt/Ortsdetail/Fotostapel/Namensfeld. Externer Opus-Worker hat nach 4 UI-Dateien wegen Berechtigungsgrenzen abgebrochen; gleicher Modell-Retry meldet Sitzungslimit bis 13:10 Europe/Berlin. Zustimmung zum Modellwechsel auf Codex angefragt, noch nicht erhalten. Keine automatische Fortsetzung eingerichtet.

## 01.10.2026 – Papier & Marke, restliche Ansichten
- Nach Zustimmung zum Wechsel auf Codex im isolierten Checkout fortgesetzt; die bereits überarbeitete Reiseansicht bleibt erhalten.
- `InboxView.swift`: ruhende Karte aufrecht, Briefmarkenkante nur am Foto, natives Ja-Siegel statt Heftkreuz; Ja/Nein gleich breit und mindestens 52 hoch, Offen separat und mindestens 44 hoch. Auffächern, Ziehphysik, Geschwindigkeitsneigung, Magnet-Herzen bei gemeinsamer Zustimmung, Vollbildfoto und die abgeschlossenen Commit-Callbacks bleiben erhalten. Offen bleibt sitzungsbezogen; persönliche Nein-Stimme, Ja und Rückgängig verwenden dieselben Store-Aufrufe.
- `PlacesDrawer.swift`: ruhiger Kapselgriff, native Filter mit neutraler Haarlinie/Auswahlzustand, gemeinsame Abschnittsüberschriften und kompakte `AlbumPlaceRow` statt großer Fotostreifen. Kategorie, Zeitabschnitt, Schließzeit-Hinweis, Route, Tageszuordnung, Umsortieren, drei Höhen, Kartenauswahl und Heute-Sprung bleiben erhalten. Ortsaktionen verwenden bei Accessibility-Schriftgrößen zwei Zeilen.
- `TripMapView.swift`: native Kategoriesymbole auf Papier, durchgehende ruhigere Tageslinien; Kamera-, Auswahl- und Standortlogik erhalten. Ortsdetail mit aufrechten Fotos und Name/Kategorie/Adresse darunter, Route als Hauptaktion, Notizen/Bildnachweise als Gruppen; einzelne Fotos lassen sich ebenfalls vergrößern. Quelllinks, Lizenzhinweise, Bearbeiten/Fertig und Löschbestätigung bleiben erhalten.
- `Stitch/PhotoStack.swift`: konstante Ruhe-Neigung entfernt, Bildbeschriftung unter dem Foto; Galeriegesten, Zähler, Vollbild und Reduce-Motion-Pfad erhalten. `Stitch/VisitedTrack.swift`: neutrale Nebenaktion, skalierende Höhe und umbrechbares Label; Erfolg mit Cobalt auf dezent getönter Papierfläche. Geste, Speicherung, Zustände und IDs erhalten.
- `AlbumRoot.swift`: natives `StitchTextField` ohne Stickunterlinie/Nadel; Namensbindung, Fokus, Submit und Los-geht’s-Verhalten bleiben erhalten.
- `DESIGN.md` und `.impeccable/design.json`: tatsächliche Komponenten, Zustände, Typografie, Bewegung und Accessibility dokumentiert; ausdrückliche Legacy-Ausnahme für Einladung, Briefkasten und Bordkarte erhalten. Modelle, Backend und Stimmenstruktur unverändert.
- Prüfung: eigener generischer Simulator-Build unbestätigt; Abhängigkeiten aufgelöst, anschließend bei `actool --print-asset-tag-combinations` ohne Compilerdiagnosen stehengeblieben. Auf Parent-Anweisung beendet; Parent übernimmt den Build mit bestehendem Cache sowie Integration und Verhaltenstests. Keine Unit- oder UI-Tests durch diesen Worker.
- Integration: Patch in den Hauptcheckout übernommen, Designkatalog als JSON validiert und 13 geschützte Modell-/Speicher-/Backenddateien gegen 9251d67 geprüft: unverändert. Simulator-Build mit Xcode/iOS-SDK 27 erfolgreich; 39 Unit-Tests mit einem vorgesehenen Skip und ohne Fehler. UI-Rundgang und Gestenprüfung laufen noch; Simulator-Start unter hoher Systemlast verzögert.
- Abschlussprüfung: sechs UI-Regressionen/Rundgang bestanden; Fotostapel und Besucht-Spur bestanden; Ideenstapel mit Vollbild, Teilgeste, Ja-Commit, Nein und Rückgängig-Verfügbarkeit bestanden. Namensfeld nach Screenshotbefund von 76 auf mindestens 52 Gesamthöhe korrigiert und erneut geprüft. Tagesauswahl im Dunkelmodus mit Accessibility-Medium bestanden; Reise, Ideen und Karte anhand tatsächlicher Simulator-Screenshots visuell geprüft. Insgesamt neun unterschiedliche UI-Tests / elf Ausführungen ohne Fehler. Computer/Device Hub weiterhin Timeout; kein Computer-Audit vorgetäuscht. Simulator auf Hell/Standardgröße zurückgestellt. Designregeln und Zustände dokumentiert; Einladungs-, Briefkasten- und Bordkartenrituale bleiben die dokumentierte gestalterische Ausnahme.

## 01.10.2026 – Button-Typografie und Zentrierung
- StitchButton: Subheadline Semibold (15 Punkt Standard), horizontal/vertikal zentriert, mehrzeilig zentriert; 16 Punkte horizontal und 12 vertikal innen, 8 zwischen Symbol/Spinner und Text. Mindesthöhe 52, längere Beschriftungen wachsen ohne Kürzung oder Schriftverkleinerung.
- Besucht-Spur: derselbe Textstil und dazu passende skalierende Höhe; Geste und Speicherung erhalten. DESIGN.md und Designkatalog aktualisiert; Nutzerpräferenz für ruhige Schriftgrößen und ausreichende Abstände gespeichert.
- Prüfung: Simulator-Build erfolgreich. Rundgang, Ideenstapel und Besucht-Geste bei Standardgröße bestanden; Tagesauswahl und Rundgang im Dunkelmodus mit Accessibility-Medium bestanden (fünf erfolgreiche Ausführungen, vier unterschiedliche Tests). Gerenderte Button-Layouts visuell geprüft. Zwei erste große Rundgänge scheiterten allein an der Startannahme, dass „Mehr“ sichtbar sein müsse; die native Toolbar ist dort zusammengeklappt. Rundgang wartet jetzt auf Tagesinhalt wie der Tagesauswahltest; Menüinteraktionen unverändert und abschließend bestanden.
- Designkatalog validiert, Diff geprüft, 13 Modell-/Speicher-/Backenddateien gegen 10cad29 unverändert. Keine neuen Kommentare. Simulator auf Hell/Standardgröße zurückgestellt.

## 01.10.2026 – Claude-Design übernommen
- Auf Nutzerwunsch Branch redesign/claude (85f9107) als Designgrundlage zusammengeführt. Fraunces/Instrument Serif, Pastell-Briefmarken, Papier/Poststempelrot, Tagesstreifen, Tickets und neue Navigation übernommen. Bildsuche und Speichermodelle werden separat bearbeitet.
- Offen statt Später entscheiden; zentrierte kleinere Buttontexte mit Innenabständen sowie umbrechende skalierende Besucht-Spur übertragen. Bestehende Offen-Persistenz- und Tagesauswahltests erhalten und an die neue Navigation angepasst.
- Prüfung: Simulator-Build und fünf UI-Prüfungen bestanden (Rundgang, Tagesauswahl, Offen/Neustart, Ideenstapel, Besucht-Geste). Der Neustarttest bestätigt, dass die Idee offen und ohne gespeicherte Stimme wieder erscheint. Echte Screens von Reise und Ortsdetail geprüft. Computer/Device Hub meldet Timeout; Simulator-Screens als tatsächliche Layout-Prüfung verwendet.

## 01.10.2026 – Präzisere Ortsbilder
- Ortsidentität: strengere Name-/Distanzprüfung, mehrsprachige Aliase, Adress-/Hausnummernprüfung und Ablehnung ähnlich guter unterschiedlicher Orte. Motivqualität und Ortsbezug getrennt; Hauptbild, Dateiname, Commons-Kategorie und strukturierte P180-Motivangaben fließen ein. Generische Umgebungspanoramen und Bilder vom Blick aus einem anderen Ort werden nicht automatisch gewählt.
- Auswahlversion 3: automatische Übernahme nur explizit zugeordneter Bilder; unsichere Treffer im manuellen Bildwähler mit Foto, Urheber und Quelle. Manuelle Auswahl über Neustart erhalten, veraltete Suchantworten bei Ortsänderungen verworfen. Eigene Fotos erhalten; bestehende Bilder bei Netzwerkfehlern erhalten. Keine neue Datenbankmigration oder kostenpflichtiger Dienst.
- Prüfung: 44 Unit-Tests (1 übersprungen), 24 Backend-Tests und acht UI-Testausführungen ohne Fehler. UI inklusive Bildauswahl/Speicherung/Neustart sowie Rundgang und Tagesauswahl im Dunkelmodus mit Accessibility-Medium. Ein erster Bildauswahltest musste die Quellenzeile vor der Sichtbarkeitsprüfung ins Sichtfeld scrollen; abschließende Prüfung bestanden. Die Resolver-Integrationstests verwenden kontrollierte API-Antworten.
- Server: place-photo im konfigurierten bestehenden Projekt prag-album erfolgreich aktualisiert. Live-Prüfung: Café Louvre HTTP 200 mit Auswahlversion 3, ohne Bildkandidaten; Karlsbrücke HTTP 500. Direkte lokale Wikimedia-Anfragen meldeten HTTP 429. Die Zuordnung ist durch Negativfälle und Integrationstests geprüft, reale Bildverfügbarkeit bleibt durch die externe API eingeschränkt.
- Tatsächliche Simulator-Aufnahmen und Designsystem nach outputs/album-briefmarke kopiert. Kein erfolgreicher Computer-Audit behauptet.

## 01.10.2026 – Live-Bildsuche repariert
- Reproduziert: Karlsbrücke lud bis zu 100 Dateien plus mehrere Metadaten-/Motivabfragen und verlor bei späterem HTTP 429 alle bereits gefundenen Bilder. Café Louvre wurde durch „Praha 1“ als vermeintliche Hausnummer verworfen. Drei reproduzierende Tests schlugen vor dem Fix fehl.
- Hausnummern am Ende der Straßenadresse erkennen, tschechische Bezirk-/PLZ-Angaben ausnehmen und Doppelnummern 1987/22 korrekt vergleichen. Strenge Ablehnung falscher Hausnummern erhalten.
- Eindeutige Wikidata-Zuordnung beendet Sprachsuche. Hauptfoto zuerst laden; Zusatzdaten optional. Kategorien/Umgebung auf 20 begrenzt, weitere Metadaten auf 24 begrenzt, unnötige P180-Abfragen vermieden. Anfrage-Timeout acht Sekunden, längeres Retry-After nicht durch voreiligen Retry missachten.
- Alternative: Wikipedia-Geosuche (cs/en) mit derselben strengen Namen-/Koordinatenprüfung; Fotos weiterhin über Commons mit Attribution. Falscher benachbarter Ort wird nicht gewählt. Cache je Edge-Prozess: erfolgreiche Ergebnisse eine Stunde, leere Ergebnisse eine Minute, Fehler nicht cachen; parallele identische Anfragen zusammenführen, maximal 128 Einträge.
- Erwartbare Quellenausfälle als HTTP 503 mit Retry-After. App/Speichermodelle/Design unverändert.
- Prüfung: 32 Backend-Tests ohne Fehler, Deno-Typprüfung und gezielter Diff-Check bestanden. Live nach Deployment: Karlsbrücke HTTP 200, vier Fotos, 2,3 Sekunden; Café Louvre HTTP 200, acht Fotos, 1,4 Sekunden. Wikipedia-Rückfall separat mit kontrollierten API-Antworten geprüft.

## 01.10.2026 – Kartenblatt und Orientierungen
- Orte auf Karte und Liste verwenden dieselbe Auswahl; wiederholtes Pin-Tippen löst erneut den Sprung zum Listeneintrag aus. Eine kurzzeitig ausgeblendete ScrollView holt ausstehende Auswahl beim Erscheinen nach. Listentippen fährt die Karte zum Ort; ohne Koordinaten öffnet es die Details statt wirkungslos zu bleiben. Filter und gelöschte Orte räumen veraltete Auswahl/Details auf. Die automatische Kartenrahmung läuft nur beim ersten passenden Inhalt.
- Das Blatt hat verborgen, kompakt, halb und breit als vier Rastpunkte. Ein gemeinsames Papier-/Titel-Element verbindet die geschlossene „N Orte“-Kapsel mit der geöffneten Karte. Die Map erfährt die aktuelle Panelkante schon während des Zugs; horizontale Filterbewegung löst kein vertikales Schließen aus. In Querformat wechselt das Blatt nach links, reserviert Kartenfläche rechts und verfolgt den Finger horizontal.
- „Bewegung reduzieren“ unterdrückt die Auswahlfeder der Stecknadeln. „Liste schließen“ und VoiceOver-Rastpunkte erlauben die Bedienung ohne Ziehen. project.yml und die generierte Info.plist erlauben Portrait, Portrait Upside Down und beide Landscape-Ausrichtungen; die Vollbildpflicht ist entfernt.
- DESIGN.md und Designkatalog dokumentieren Panelzustände und die Zuordnung zum Motion-Muster „Pill → Card“.
- Prüfung: XcodeGen regeneriert; Simulator-Build erfolgreich (xcodebuild ... build), git diff --check ohne Beanstandung. App installiert und gestartet; interaktive Kartenprüfung scheiterte daran, dass Device Hub auf dem gesperrten Mac keine Eingabe annahm. Keine Unit-/UI-Tests in diesem Schritt; reale Orientierung, VoiceOver und Touch-Gesten bleiben offen.
- Zusatzprüfung: generischer iOS-Gerätebuild erfolgreich (ohne Signierung). Xcode erkennt ein echtes iPhone, meldet es aber als nicht verfügbar und verlangt Entsperren sowie Kabel-/WLAN-Verbindung und bei WLAN Entwicklermodus. Deshalb wurde kein Gerät installiert oder verändert.

## 02.10.2026 – Typografie, Querformate und Motion-System
- Große Dynamic-Type-Stufen: Tageskarten rollen horizontal, statt zu schmalen Streifen zu schrumpfen; Ticket-/Ortszeilen umbrechen, und der Ort-Editor setzt Titel sowie Aktionen in den Inhalt. Entscheidungskarten reservieren mehr Platz für lange Titel.
- „Offen“ wird in der Ideen-Hilfe ausdrücklich als dritte Entscheidung benannt. Karten-, Swipe- und Sync-Motion behalten ihre Bedeutung und respektieren „Bewegung reduzieren“.
- DESIGN.md hält die kreative Motion-Zuordnung des Briefs fest: Schreibschlitten, Fächer-/Stapelphysik, Einladungs-Schlitz, Kapsel→Karte, gefüllte Schwellen-Geste und Sync-Insel. Die Muster dienen konkreten Zustandswechseln statt dekorativer Dauerbewegung.
- Prüfung: vollständige iPhone-17-Pro-Simulator-Suite auf iOS 26.5: 45 bestanden, 14 übersprungen, 0 Fehler. Apple Accessibility Audit nach den letzten Korrekturen und Prüfung auf echten Geräten bleiben offen; UI-Audit ist opt-in.

## 02.10.2026 – Karten-Cluster und Release-Prüfung
- Nahe Fotomarken bündeln sich anhand ihrer Bildschirmposition zu antippbaren Stapeln mit Anzahl. Antippen zoomt in den Bereich; eine ausgewählte Marke bleibt als Einzelpin sichtbar und wählt denselben Ort in der Liste aus. Das verhindert überlagerte Pins in der Prager Altstadt, ohne weit auseinanderliegende Orte zusammenzufassen.
- Tagesverbindungen sind auf der Übersicht nun dünn und gestrichelt; die gekoppelte Ortsauswahl hebt nur den relevanten Tag rot hervor. Der Karten-Hinweis für VoiceOver beschreibt jetzt korrekt, dass ein Pin den Ort in der Liste auswählt.
- Die Landscape-Liste rundet nun die innere Kante zur Karte und bleibt außen bündig. Der Cluster-UI-Test verfolgt jetzt dieselbe Orts-ID durch wechselnde Gruppen und prüft deren konkreten Listeneintrag.
- Produkttext und interne Laufzeitnamen verwenden einheitlich Ja/Nein/Offen. „Offen“ blendet eine Karte nur im aktuellen Durchgang aus; nach Neustart erscheint sie wieder unentschieden.
- 3 gezielte Cluster-Unit-Tests und der Offline-Retry-Test bestanden; der komplette aktuelle Unit-Testlauf: 47 bestanden, 1 übersprungen, 0 Fehler. Generischer iOS-Release-Build erfolgreich. Eine direkte Simulatoraufnahme zeigt 13 Orte als zwei gezählte Stapel plus Einzelpins.
- Haupt- und Symbolknöpfe unterdrücken bei „Bewegung reduzieren“ jetzt auch ihre Skalierungsfeder; der aktuelle Release-Build und `git diff --check` bestehen.
- Der fokussierte Cluster-UI-Test besteht auf iPhone 17 Pro / iOS 26.5: Cluster antippen, hineinzoomen, Einzelpin wählen, den Drawer schließen und wieder öffnen; derselbe Ort steht danach weiterhin sichtbar in der Liste. Der Apple-Accessibility-Audit besteht auf diesem Zustand ebenfalls. Für große Bedienungsschrift wechselt der Drawer-Header in eine adaptive Anordnung; Textaktionen haben eine zentrierte Mindestfläche von 44 × 44 pt.
- Die Screen-Tour überspringt Ortsdetail und Ortseditor nicht mehr. Der aktuelle Build besteht die Tour über 14 Screens einschließlich Reise, Ideen, Karte, Ortsdetail/-editor, Unterlagen, Vorschlag und Teilen; alle 14 Standbilder wurden erzeugt. Wiederverwendete Button-, Panel- und Reduced-Motion-Werte liegen jetzt zentral in `Stitch.Motion`; die referenzgebundenen A–F-Choreografien bleiben individuell.

## 02.10.2026 – Erinnerungen nach der Reise
- `TripDates.phase` unterscheidet vor, während und nach der Reise. Nach dem 9.10. ist der letzte Reisetag vorausgewählt und „Erinnerungen ansehen“ erscheint mit der Zahl besuchter Orte und eigener Fotos.
- `TripMemoriesView` zeigt ausschließlich tatsächlich besuchte Orte, nach Reisetag sortiert. Fotos nutzen den vorhandenen `PhotoStack` samt Feder-/Wischverhalten und den bestehenden Vollbild-Viewer; Orte ohne Bild bleiben sichtbar und führen zum Ortsdetail. Der leere Zustand erklärt die Besuchsmarkierung und öffnet die Karte.
- Mobbin geprüft: Placify „Memories“ und 5 Minute Journal „Gallery“ halten Bilder nach Zeit einordenbar und öffnen einzelne Fotos in Vollbild. Das ist in Album auf Tagesgruppen, Ortsstapel und denselben Foto-Viewer übertragen.
- `ALBUM_DEMO_MEMORIES=1` liefert einen reproduzierbaren Debug-Datensatz mit mehreren Tagen, einem Mehrbild-Ort und einem Ort ohne Foto. Dadurch deckt der UI-Test gefüllte und leere Rückblicke, Stapelwechsel offline, Vollbild-Rückkehr sowie den Weg zu Ortsdetails ab.
- Prüfung auf iPhone 17 Pro / iOS 26.5: Datumsgrenzen-Unit-Test, leerer UI-Rückweg zur Karte und gefüllter Galerieablauf bestanden. Der gefüllte Ablauf öffnet nun auch das vordere Stapelfoto über sein benanntes VoiceOver-Ziel und kehrt danach zu den Orten zurück. Der tatsächlich ausgeführte Apple-Accessibility-Audit fand zunächst kleine Foto-Treffflächen, zu wenig Textkontrast auf Fotos und eine nicht skalierende Toolbar-Aktion. Die Fotokarte ist nun ein großes benanntes VoiceOver-Ziel, der Bildverlauf sichert den Kontrast, und „Fertig“ wandert bei Accessibility-Schriftgrößen in eine breite, skalierende Leiste. Der Wiederholungslauf besteht; Hoch- und beide Querformate bleiben bedienbar. Screenshot visuell geprüft; doppelte Ortsüberschrift entfernt. Generischer iOS-Release-Build und `git diff --check` bestehen; iOS-17-Deployment-Target bleibt erhalten.
- Foto-Vollbild nutzt denselben randlosen Geometrierahmen für Bild und Abdunklung; die Schließen-Aktion bleibt per Safe Area geschützt. Fill- und Fit-Layer teilen nun die explizite Viewportgröße, sodass das vollständige 4:3-Foto nach einer Drehung mittig bleibt. Beide Bildlayer ergeben ein einziges VoiceOver-Bildziel.
- Prüfung auf iPhone 17 Pro / iOS 26.5: Galerie-Test einschließlich Portrait, beider Landscape-Ausrichtungen, Mitte/Erreichbarkeit und Rückkehr bestanden. Die XCTest-Aufnahme war während der Drehung veraltet; der direkte Live-Simulator-Screenshot bestätigt das zentrierte, unbeschnittene Bild.

## 02.10.2026 – Motion und große Bedienungsschrift
- Die Abgleich-Insel nutzt nun natürliche Textumbrüche statt Textverkleinerung oder Zeilenbegrenzung; die Capsule wächst mit ihrer Meldung. Die bestehenden Motion-Referenzen für Eingabeschlitten, Foto-Stapel, Einladungs-Schlitz, Kartenblatt, Swipe-Entscheidung und Abgleich-Insel bleiben an die jeweilige Handlung gebunden.
- `testSyncIsland` läuft mit eigenem temporärem Test-Store und hängt den geöffneten Zustand als Screenshot an.
- Prüfung auf iPhone 17 Pro / iOS 26.5: der Insel-Test besteht bei maximaler Accessibility-Schriftgröße (1 bestanden, 0 übersprungen, 0 Fehler); Screenshot visuell geprüft. Der Simulator wurde danach auf die vorherige Schriftgröße zurückgesetzt.
- `testNamePromptStitch` läuft jetzt ohne lokale Screenshot-Variable und hängt den Schreibschlitten-Zustand direkt ans XCTest-Ergebnis; der fokussierte Test besteht und das Bild wurde visuell geprüft.
- Vollständige Simulator-Suite auf iPhone 17 Pro / iOS 26.5: 53 bestanden, 13 optionale bzw. fixtureabhängige Tests übersprungen, 0 Fehler. Vier Motion-Tests benötigen weiterhin vorbereitete Reise-Fixtures; `testSyncIsland` erzeugt seinen eigenen Wegwerf-Store.
- Generischer iOS-Release-Gerätebuild und `git diff --check` bestehen.

## 02.10.2026 – Persistence-Fixture und vollständige aktuelle Prüfung
- `testLetterSlotThrow` nutzt einen reproduzierbaren, leeren Debug-Test-Store. Die App legt ihn nur an, wenn der Store noch nicht existiert; wiedergeöffnete App-Instanzen laden dieselben Daten erneut. Dadurch prüft der Test echte Speicherung statt bereits sichtbare Demo-Karten vorauszusetzen.
- Ursache des alten UI-Fehlschlags: Das Ideenfach zeigt höchstens drei Karten zugleich; zusätzliche Demo-Orte waren gespeichert, aber nicht im sichtbaren Accessibility-Baum. Der Test prüft beide neu angelegten Orte nach erneutem App-Start einzeln.
- Serielle vollständige iPhone-17-Pro-/iOS-26.5-Simulator-Suite: **59 bestanden, 7 übersprungen, 0 fehlgeschlagen**. Alle Motion-UI-Tests und der Persistence-Test bestehen. Die sieben Skips sind optionale externe PDF-/Screenshot-Fixtures sowie Tests, die vorbereitete Orte, Bilder oder einen Reiseplan erwarten.
- Generischer iOS-Release-Build erfolgreich; Designkatalog-JSON und `git diff --check` sind gültig.
- Noch offen: vorbereitete Fixtures für die sieben optionalen Tests, reales PDF-Dokument sowie Validierung der Synchronisierung zwischen zwei physischen Geräten. Ein verbundenes iPhone ist verfügbar; ein zweites Gerät ist nicht nachgewiesen.


## 02.10.2026 – Ortsbild-Auswahl und Backend-Nachweis
- Produktionsfunktion `place-photo` aktiv (Version 5); Live-Aufruf für Café Louvre liefert HTTP 200, Auswahlversion 3 und acht Kandidaten einschließlich verifizierter Commons-Fotos mit Urheber-/Lizenzdaten. Unauthentifizierter Aufruf wird mit HTTP 401 abgewiesen. Beide vorgesehenen Supabase-Migrationen sind remote angewendet.
- 32 Backend-Tests bestanden. Ortswechsel entfernt alte ortsgebundene Bilder und Galerien; eigene Uploads bleiben erhalten. Der fokussierte Unit-Test dazu besteht. Editor und Detailansicht zeigen Lizenz und Quelle.
- Bildauswahl-UI-Test läuft jetzt ohne externe Datei-Fixture oder Skip: manuell gewählter Vorschlag wird gespeichert und nach App-Neustart samt Urheber/Lizenz wieder geladen. Prüfung bestanden; Fixture überschreibt beim Neustart keine gespeicherten Daten mehr. SwiftUI-Link-Assertions verwenden die tatsächlichen Accessibility-Labels.
- Release-Simulator-Build und Diff-Check bestanden. Beim abschließenden Codecheck zusätzlich gefunden: Ein Ortswechsel während laufender Bildsuche konnte die neue Suche verlieren. `PlaceEditor` merkt weitere Anfragen vor und bearbeitet anschließend den aktuellen Ort; veraltete Ergebnisse bleiben ausgeschlossen. Abschließende fokussierte UI-/Unit-Wiederholung: 2 bestanden, 0 fehlgeschlagen, 0 übersprungen. Release-Simulator-Build und Diff-Check nach dem letzten Fix ebenfalls bestanden.
- Echte Hauptbild-URLs aus den Live-Antworten für Karlsbrücke und Café Louvre abgerufen: beide HTTP 200 mit JPEG-Daten (ca. 1,2 bzw. 1,1 MB).
- Live-Test hat einen anonymen Auth-Testnutzer angelegt; Selbstlöschung per Auth-Endpunkt war mit HTTP 405 nicht möglich. Keine anderen Nutzer verändert. Kein Commit in diesem Schritt.


## 02.10.2026 – UI-/UX-Rundgang: Kartenblatt
- Nutzerwunsch: erst Plan, Luna für interaktive Prüfung via @Computer, Sol für Überarbeitung; anschließend erneute Luna-Prüfung. Plan: outputs/map-ux-plan.md im Chat-Arbeitsordner.
- Luna reproduziert im isolierten Simulator-Store `slot-map-ux-luna` (Album Ansicht/iOS 26.5) mit Café Savoy: kurzer Abwärtszug ca. 20 bzw. 66 Bildschirm-Pixel schließt das Blatt komplett zur Ortskapsel. Endzustände belegt; kein FPS-Nachweis durch CUA. QA: outputs/map-ui-audit-luna/QA-LUNA.md im Chat-Arbeitsordner.
- Sol arbeitet im isolierten Worktree `work/map-ux-sol-20261002` des Chat-Arbeitsordners an PlacesDrawer/gekoppelter Kartenansicht. Aktueller Main-Arbeitsstand als Index-Baseline übernommen; kein Commit, Hauptkopie bislang unverändert außer dieser Fortschrittsnotiz.
- Nächste Schritte: Sol-Patch prüfen/übernehmen, Simulator-Build aktualisieren, Luna denselben Ablauf erneut prüfen lassen; verbleibende Befunde durch Sol beheben.

- Fortsetzung: Sol-Fix in Hauptkopie übernommen. Ziel-Rastpunkt nutzt reale Translation plus begrenzten Schwunganteil (20 % des nächsten Abstandes, max. 64 pt); doppelte Grabber-Geste entfernt. Zwei gezielte Regressionstests bestehen; Debug-Build mit vorhandenem Cache erfolgreich und auf Album Ansicht mit isolierter Fixture installiert. Sol-eigener fehlgeschlagener DerivedData-Cache entfernt.
- Nutzer autorisiert nun alle gefundenen UI-/UX-Fehler zu beheben. Luna wiederholt zuerst den Kartenblatt-Befund und prüft danach weitere lokale App-Flows; Sol wird für nächste bestätigte Befunde wiederverwendet. Isolierter Worktree-Index enthält jetzt auch den übernommenen ersten Fix; spätere unstaged Patches enthalten nur nächste Änderungen.

- Phase 2 übernommen: Live-Drag publiziert keine Kartenabdeckung mehr; Grabber ist die einzige Drag-Fläche, Filter bleiben separat. Debug-Build und Luna-Nachtest bestehen: 20/66px halten den Rastpunkt, langer Zug schließt, Querformat-Filter scrollt ohne Drawer-Kollaps. Video des Nutzers offline ausgewertet; Header-Clipping unterhalb collapsed bleibt konkret und wird eng behoben.
- Bilder-Fallback übernommen: Remote-Fehler/Leerresultat/alte Auswahlversion → Apple Look Around → MKMapSnapshotter mit Ortsmarkierung. Herkunft und Ortsbindung werden gespeichert; eigene/manuell gewählte Bilder bleiben geschützt; fehlgeschlagene CDN-Bilder erhalten nur eine beschriftete View-Vorschau, keinen stillen Asset-Ersatz. Zwei Compilerbefunde aus dem vollständigen Build korrigiert (Optional-Typ und explizite Return-Zweige); fokussierte Wiederholungsprüfung läuft. Noch kein Live-UI-Nachweis des letzten Karten-Fallbacks.

- Header-Fix übernommen: sichtbare Ausdehnung bleibt fingergebunden; unter collapsed hält das Layout den vollständigen Kopf und verschiebt Papier/Inhalt gemeinsam aus dem Bildschirm (Portrait unten, Landscape links). Native SwiftUI-DragGesture/Federanimation bleiben bestehen. Debug- und generischer iOS-Release-Build bestehen.
- Fokussierte Regression: 4 Tests bestanden, 0 Fehler/Skips (zwei Rastpunkt-, zwei Fallback-Herkunft/Erhalt-Tests). Luna bestätigt echten gerenderten Apple-Kartensnapshot mit roter Café-Louvre-Marke und Quellencredit nach expliziter Bildwahl/Speichern/Wiederöffnen. Root bestätigt JSON mit generatedSource=mapSnapshot, Ortsbindung und 236188-Byte-JPEG; JPEG visuell geprüft. Echter App-Neustart ohne Demo und Fehlerantwort-Fixture sowie finaler Header-Nachtest laufen noch.
- Zweite Priorität Linkimport: enge Reparatur bestehender Metadaten-Vorfüllung geplant (Titel→Suchquery→Kandidaten, keine automatische Ortszuweisung); Nutzerquery/-bilder und stale Responses schützen. Keine neuen Provider oder Sprachaufnahme.

- Neustart-Fixture bereinigt: Simulator erbte ALBUM_DEMO_MOTION=1 und überschrieb beim Start den sichtbaren Datensatz mit Café Savoy. Gespeichertes Café-Louvre-JSON/JPEG war intakt. Alle DEMO-Flags beim Test-Neustart explizit auf 0 gesetzt. Luna bestätigt danach denselben Ort, roten Marker, Bild und Apple-Quellencredit nach echtem Neustart ohne Reseed.

- Finaler Luna-Gestencheck auf Header-Build bestanden: Portrait 20/66px bleiben am Rastpunkt; langer Zug schließt, Kapsel öffnet. Querformat-Filter verschiebt nicht den Drawer; horizontaler Grabber schließt/vergrößert wie vorgesehen; Portrait wiederhergestellt. CUA bestätigt Endzustände, keine FPS-Messung.
- Link-Vorfüllungsfix übernommen in PlaceEditor/AlbumTests: verfügbare Metadaten füllen unangetastete Suche und starten reale MapKit-Kandidaten; Nutzer bestätigt Ort. Titel/Query/Bilder geschützt; getrennte Such-/Metadatengenerationen samt Query-/Source-Abgleich blocken verspätete Resultate und Fehler. 4 neue Policy-Tests plus bestehender Bildauswahl-/Persistenz-UI-Test bestehen (5/5 ohne Skips). Zusammen 9 gezielte Tests dieses Fix-Batches; endgültiger generischer iOS-Release-Build und Diff-Check bestehen. Luna prüft jetzt einmal den Vorfüllungsablauf mit deterministischer Metadaten-Fixture; tatsächliche TikTok/Instagram-Links noch nicht neu nachgewiesen, kein Beispiel vom Nutzer beantwortet.

- Luna-Linkcheck bestanden: leerer neuer Vorschlag übernimmt Café-Savoy-Titel und Suchquery aus kontrollierten Linkmetadaten; MapKit-Kandidat Café Savoy/Vítězná 5 sichtbar nach Ort-suchen-Aktion; manuell auf Louvre geänderte Query bleibt erhalten, keine stille Ortszuweisung. Testvorschlag abgebrochen. Metadatenprovider war DEBUG-Fixture; echte Social-Link-Metadaten bleiben von Verfügbarkeit/Linkinhalt abhängig. Bilder-/Link-/Demo-Response-Fixtures anschließend aus Simulator-Testumgebung entfernt; neuester Build startet mit demselben gespeicherten Café-Louvre-Teststore auf Karte. Keine Commits/Pushes.

## 02.10.2026 – Echter Google-Kurzlink statt Testmetadaten
- Nutzer-Screenshot zeigt LPErrorDomain-Fehler 2 bei https://share.google/hin4VZELKRpWzVu17; bisheriger Linkimport verlässt sich für Nicht-TikTok-Links allein auf LPMetadataProvider. Voriger Vorfüllungsnachweis nutzte vorbereitete Metadaten und deckte echte Weiterleitungen nicht ab.
- Live urllib-Aufruf: Google-Suche mit kgmid=/g/11b8t6x_p4 und q=Cafe+No.+3. Tatsächlicher Swift-URLSession-Aufruf: HTTP200, consent.google.com/ml mit encoded continue auf denselben Google-Ort. Name steht im Redirectziel und lässt sich ohne HTML-Scraping/Zustimmung extrahieren.
- Sol implementiert engen Redirect-/Ortsnamenresolver plus Regressionen im isolierten Worktree (PlaceEditor/AlbumTests). Anschließend echte URL im Simulator durch Luna prüfen, ohne ALBUM_LINK_PREVIEW_TITLE-Fixture. Physisches iPhone Luke ist verbunden; App dort noch nicht aktualisiert.

- Resolver übernommen (PlaceEditor/AlbumTests); native Redirect-/Consent-Zielquery wird ohne zusätzlichen Zielabruf ausgewertet. Fünf URL-Regressionen plus zwei Vorfüllungs-/Nutzerwert-Tests bestehen (7/7, keine Skips). Literales percent-encoded Plus bleibt erhalten; Google-Dokumente werden nicht irrtümlich als Kartenanbieter blockiert. Live-Ausführung des tatsächlichen Produktionsresolvers per Swift/URLSession liefert für Original-Kurzlink Cafe No. 3.
- Erster echter Simulatorlauf ohne Metadaten-Fixture: Titel/Query automatisch Cafe No.3, aber MapKit liefert falsche Cafés. Native Live-MKLocalSearch-Probe isoliert Ursache: erzwungener Zusatz ` Prag` verschlechtert das Parsing (`Cafe No.3 Prag` → andere Cafés); exakt `Cafe No.3` mit derselben bereits vorhandenen Prag-Region → ausschließlich Cafe No.3, Jakubská3/Prague1. Zusatz entfernt, regionaler Request bleibt. Debug-Build besteht; Luna prüft endgültigen echten Link/Kandidaten erneut. Keine künstlichen Suchvarianten, Hardcodings oder neuen Provider.

- Finaler echter Google-Link-UI-Test durch Luna bestanden: automatischer Titel/Suchquery Cafe No.3, ohne Ort-suchen-Tipp korrekter Kandidat Jakubská3/Prague1 sichtbar; erst Kandidatentipp übernahm Adresse und startete Bildsuche. Vorschlag ohne Speichern abgebrochen. Beleg outputs/map-ui-audit-luna/link-google-final-selected.png im Chat-Arbeitsordner. Finaler generischer iOS-Release-Build besteht. Simulator zum gespeicherten Café-Louvre-Teststore zurückgesetzt; keine Mock-Metadaten/Bildantworten aktiv. Physisches iPhone noch mit bestehendem Build, Aktualisierung über Xcode notwendig. Kein Commit/Push.

- Neuer Nutzerbefund: Abwärtsziehen sieht weiterhin schlecht aus, X-Schließen gut. Sol-Motionpatch integriert: innerer Listenviewport bleibt beim Abwärtsziehen am Ausgangsdetent stabil, Liste wird während Drag nicht aus dem View-Tree entfernt. Debugbuild/echte Bewegungsaufnahme durch Luna noch offen; Endzustandschecks reichen nicht als Bewegungsnachweis.
- Echter TikTok-Link 7614843797150698774 geprüft: oEmbed HTTP200, Produktionsresolver via Swift/URLSession liefert Caption mit 2117 Zeichen, Autor und Thumbnail-URL. Caption enthält mehrere Prag-Orte. Aktuelle SourceMetadataPolicy verwendet vollständige Caption als Titel/MapKitquery; Vorschauabruf funktioniert, einzelne Orte werden nicht strukturiert extrahiert. Native UI-Nachweis noch offen; keine TikTok-Ortserkennung behaupten.

- Drawer-Motionpatch Debugbuild besteht, im Album-Ansicht-Simulator installiert. Zwei gezielte Detent-Regressionen bestehen (2/2, keine Skips). Luna konnte zwei native DeviceHub-Videos speichern, deren Frames aber trotz AX-Zustandswechsel unverändert blieben; damit kein belastbarer In-Flight-Beleg. Sichtprüfung beim Ziehen auf echtem iPhone bleibt offen. TikTok echter UI-Retest läuft.

- Echter TikTok-UI-Test im neuen Build durch Luna abgeschlossen: Autor wird übernommen; vollständige 2117-Zeichen-Caption landet in Titel UND Ortsquery. Ortsuche zeigt „Ortssuche fehlgeschlagen. Bitte erneut versuchen.“; kein Kandidat und kein sichtbares Thumbnail im Editor. Screenshot outputs/map-ui-audit-luna/tiktok-overlong-caption-error.png im Chat-Arbeitsordner. Vorschlag ohne Speichern abgebrochen. Metadatenabruf funktioniert, ortsgenauer Social-Import weiterhin unvollständig; Bilddarstellungsursache nicht allein Caption nachgewiesen. Nutzerauftrag war diesen konkreten Link prüfen; keine neue Multi-Ort-Importoberfläche implementiert.

## Gemeinsame Sammlung — 2026-10-02
- Nutzer bestätigt Umsetzung für alle Reiseteilnehmer: fester Einstieg unter Ideen, Link-/Nachrichtenfeed, Kommentare, Herzen, mehrere manuell ergänzte Orte, Teilen-Menü. SAMMLUNG-PLAN.md enthält vier konkrete Issue-Entwürfe samt Akzeptanz/Prüfung. Linear-Suche Album findet kein Projekt; keine Issues erstellt.
- Supabase prag-album akzrlkbylglwrlbaacjo aktiv; Bestand public.trips/trip_members/places/documents mit RLS, 1 Reise/3 Mitglieder. Noch keine Collection-Tabelle oder Migration angewendet.
- Konfigurierte Feature-Rolle claude:claude-opus-5@xhigh über pstack-Runner im isolierten Worktree gestartet; Login bestanden, API429 Wochenlimit (Rücksetzung 04.10.2026 13:00 Europe/Berlin), keine Codeänderungen. Receipt work/collection-feature-receipt.json im Chat-Arbeitsordner. Kein stiller Modell-Fallback. Nutzer gefragt, ob Sol übernehmen soll; Umsetzung wartet auf Modellentscheidung.

- Nutzer-Modellentscheidung: Sol plant, Luna implementiert. Claude-Blocker damit aufgehoben; kein weiterer Claude-Versuch. Sol konkretisiert SAMMLUNG-PLAN.md, danach Luna als einzelner Implementierer im isolierten Worktree. Modellpräferenz im Projekt-AGENTS.md festgehalten.

- Sol-Plan SAM-1…SAM-5 fertig: getrennte CollectionEntry-Records, collectionSync serverVersion/mutationToken, backend CAS statt blind upsert, kanonische Link-ID + eigenständige Notizen, stabile Teilnehmer-ID, ShareContext tripKey-match und idempotente Queue, PlaceEditor autoSourceEnrichment/onSaved Defaults. Luna /root/luna_collection_build implementiert im isolierten Worktree; Parent prüft/integrates/deployt.
- Backend-QA vorbereitet im Chat-Arbeitsordner work/collection-backend-qa.sql: vollständig zurückgerollte Fixture-Transaktion mit 2 Mitgliedern + Fremdem, Unique/CAS/Unlike/RLS. Entwicklungssignatur vorhanden, aktuelles Main-Profil noch ohne AppGroup; native Signing-Prüfung nach Quellintegration erforderlich.

- Luna erster Sourceblock fertig/Parse+Diffcheck; Parentreview fand OriginalURL-Verlust (TikTokcanonical /video/id stattOriginal), nichtatomare Notiz-/Queuepersistenz, CAS-Konfliktzweig überschreibt in-flight Token/Payload, Detail-Snapshot stale, Queuefehler/Testisolation. Luna korrigiert + ergänzt sinnvolle Sync-/UI-Regressionen; Parent integriert Source erstnachKorrektur.
- Nutzer fragt Cloudfortsetzung und erlaubt ausdrücklich lokalweiter fallsnichtmöglich. Keine Gitremote/zugänglichesAlbumCloudprojekt, daher wiegehabtweiter; kein leererCloudchat erstellt.
- Collection-Migration vomParent übernommen (Server-Zeittrigger INSERT/UPDATE), nachMainkopiert und auf prag-album akzrlkbylglwrlbaacjo als collection_entries erfolgreich angewendet. RLS/CAS/Unique/Unlike-QA in rollback-only Transaktion bestanden: zweiMitglieder können, Fremdernicht, staleVersionüberschreibtnicht; alleFixtures zurückgerollt. KeinEintraginrealeReisegesendet.

- Sammlung: korrigierte Quellen und 14 Unit-/2 UI-Testfälle in Main integriert, Xcode-Projekt neu erzeugt. Echte Build-Prüfung fand Share-Selektoren/fehlende Extension-URL-Hilfe, PostgREST-Int64-Filter und Catch-Shadowing. Erste beiden Blöcke korrigiert; Luna bearbeitet weitere Compilerfehler mit vollständigem Build. Noch keine Sammlung-App-/UI-Test-Erfolge behaupten.
- Native Abnahme wird durch bestehende Luna-UI-Rolle vorbereitet; Start erst nach erfolgreichem Build. Kein Produktivbeitrag gesendet.

## Sammlung - integrierter Stand 02.10.2026
- Luna-Implementierung in Main integriert: Ideen / Sammlung, Link- und Textbeitraege ohne Pflichtort, Kommentare, Herzen, mehrere manuelle Ortsverknuepfungen und Quelldetails. Getrennte CAS-Records, Original-URLs, atomare/idempotente Share-Queue.
- XcodeGen dauerhaft korrigiert: AppGroup in beiden Entitlements und NSExtension-Registrierung deklarativ; generierte Dateien geprueft. Debug-App inkl. Extension und unsigned Release-Geraetecode erfolgreich gebaut. Neue Debug-App auf Album Ansicht installiert.
- XCTest: 14 Collection-Datentests + 6 bestehende Regressionen (Drawer/Google-Import/Bildwahl/Fallback) bestanden, 0 Fehler. Beide Collection-UI-Tests bestanden (Kommentar/Herz/Neustart und Ortsanlage Abbrechen/Speichern). Ergebnisbuendel 17-38-57 und 17-33-53 im bestehenden DerivedData. Vier urspruengliche Testfehler waren ungueltige Trip-Fixtures/veraltete Erwartungen, gezielt korrigiert; keine Produktionsregeln abgeschwaecht.
- Backend-Migration und rollback-only Zwei-Mitglieder/RLS/CAS/Unique/Unlike-Abnahme erfolgreich, keine Nachricht in bestehende Reise gesendet.
- Offen: CUA meldet gesperrten Mac/Unlock fehlgeschlagen; Nutzer um Entsperren gebeten. Native TikTok-/Querformat-/Share-Menue-Pruefung daher noch offen. Signierter Build meldet No Accounts, fehlendes Share-Profil und Main-Profil ohne AppGroup; Apple-Konto muss in Xcode angemeldet werden. Kein physisches Geraet aktualisiert.
- Kein Cloud-Handoff (kein Remote/Album-Cloudprojekt), kein Commit/Push. Kontolimits zu Beginn/Ende geprueft, keine exakte Aufgabenverbrauchsbehauptung.


## iPhone 15 Pro – 03.10.2026
- Gerät `iPhone von Luke (2)` ist verbunden (00008130-001C6C8A3481001C).
- Aktueller Debug-Gerätebuild inklusive AlbumShare kompiliert erfolgreich mit CODE_SIGNING_ALLOWED=NO; Log: /tmp/album-iphone15-compile.log. Noch nicht installierbar ohne Signierung.
- Signierter Build scheitert an Xcode „No Accounts“, fehlender App-Group-Berechtigung im vorhandenen Hauptprofil und fehlendem Profil für de.privatealbum.prague.share. Log: /tmp/album-iphone15-build.log.
- Nutzer um Anmeldung unter Xcode Settings > Accounts gebeten; Projekt in Xcode geöffnet. Danach signierten Build erneut erstellen, mit devicectl auf genau dieses Gerät installieren und de.privatealbum.prague starten. Bestehende App-Daten nicht löschen.

- Nach Xcode-Anmeldung: signierter Debug-Build einschließlich AlbumShare erfolgreich. Über devicectl auf iPhone 15 Pro (00008130-001C6C8A3481001C) installiert und de.privatealbum.prague erfolgreich gestartet. Bestehende App-Daten nicht gelöscht. Physische Bedienung/Haptik noch vom Nutzer zu prüfen.


## Link-Anreicherung – 03.10.2026
- Sol-Plan in LINK-ENRICHMENT-PLAN.md; Luna implementierte Vorschauen/Backfill/Ortsvorschläge, Sol prüfte und korrigierte Kandidatenfilter und ergänzte Tests.
- TikTok oEmbed, Redirect-Auflösung und HTML-OpenGraph-Fallback; Beschreibungen erhalten, Titel gekürzt; fehlende Vorschauen bis zu zwölf Beiträge pro Öffnen/Refresh nachladen. Detail: Vorschau aktualisieren, Mehr anzeigen, Orte erkennen. Bestätigte Apple-Maps-Vorschläge öffnen den vorhandenen Ortseditor, Speichern verknüpft mit Beitrag. Keine Video-/Audioanalyse, keine neuen API-Schlüssel.
- 24 CollectionTests bestanden (/tmp/album-link-tests-3-20261003.xcresult). Vier bestehende Sammlung-UI-Tests bestanden (/tmp/album-link-tests-20261003.xcresult, initiale neue Unit-Tests waren dort noch rot). Neuer Vorschau-/Notiz-/Neustart-UI-Test bestanden (/tmp/album-link-tests-2-20261003.xcresult; dort zwei Tests mit nicht verwendeter Test-Injektion zunächst rot, danach korrigiert und 24 Unit-Tests grün).
- Echter Nutzer-TikTok liefert Beschreibung und JPEG-Vorschau (HTTP 206 bei Range-Abfrage). Standalone-Live-MapKit-Prüfung liefert Altes Rathaus/Astronomische Uhr und St.-Nikolaus-Kirche im Prag-Kontext. Keine Garantie für gesperrte/private oder metadata-arme Posts.
- Signierter Debug-Gerätebuild inklusive Teilen-Erweiterung erfolgreich (/tmp/album-link-iphone-build.log), auf iPhone 15 Pro 00008130-001C6C8A3481001C ohne Datenlöschung installiert.


## Chatbot-Plan – 03.10.2026
- grilling-Interview: private Chats, gemeinsamer Reisekontext, schwebender Button, bedienbare Ergebnisse, Text/Diktieren, bestätigte reversible Aktionen, Recherche/Belege, Standort auf Abruf, private bearbeitbare Vorlieben und Zielbudget10EUR bestätigt.
- Read-only Luna-Inventar abgeschlossen. CHATBOT-PLAN.md enthält Code-Anschlüsse, offene Infrastruktur und acht Issue-Entwürfe; keine Implementierung begonnen. Linear-Suche Album: kein Zielprojekt, keine Issues erstellt.
- Nächster Schritt: konkreten Plan/technische Vorschläge bestätigen sowie Anbieter/API-Zugang und Linear-Zielprojekt vor Umsetzung zuordnen.


## OpenAI-Zugang – 03.10.2026
- Nutzer bestätigte lokalen Speicherort per Chat, nachdem Speicherort-Formular trotz zweimaligem Aufruf nicht angezeigt wurde und sofort decline lieferte. Secure Platform picker hatte Travel Buddy / Personal / Default project gewählt, keine Ablaufzeit.
- Schlüssel über OpenAI Developers verschlüsselt erstellt und mit lokalem Helper als OPENAI_API_KEY in .env.local gespeichert; Datei untracked, Git-ignoriert und Modus0600. Kein Klartext in Tool-Ausgaben oder Chat.
- Authentifizierter GET /v1/models/gpt-6-luna: HTTP200, Modell-ID korrekt. Kein kostenpflichtiger Chat-Test, kein Backend-Secret-Upload, noch kein Chatbot in der App.
- CHATBOT-PLAN.md und START-HERE.md aktualisiert; nächste Arbeit: serverseitige Responses-Anbindung, Quoten und freigegebene Feature-Pakete.


## Assistent Umsetzung – 03.10.2026
- AssistantModels/Actions, privater Chat und Supabase assistant-chat werden integriert. Backend-Migration assistant_usage angewendet, Funktion veröffentlicht; OPENAI_API_KEY ausschließlich als Backend-Secret gespeichert.
- Echter Responses-Test: HTTP429 credit_balance_exhausted. Offener externer Schritt: Nutzer muss OpenAI-Guthaben hinzufügen. Kein echter Chat-Erfolg behauptet.
- Live Backend: ohne Sitzung401, fremde Reise403, Provider-Guthabenfehler503billing_required, doppelte Request-ID409. Eigene temporäre QA-Identität gezielt entfernt, Reise-/Teilnehmerdaten nicht geändert.
- Grenzen: lokaler Snapshot plus Sync vor bestätigtem Planapply; noch kein serverseitiger CAS für bestehende Place-Sync-Schreibvorgänge.
- Nächste Schritte: integrierter Simulatorbuild, Assistant Action/UItests, signierter iPhonebuild installieren.

- Abschlussprüfung: 5 Deno-Backendtests, 5 AssistantActionsTests und 2 AssistantUITests bestanden; Simulator-Testbundle /tmp/album-assistant-tests-20261003.xcresult. Signierter finaler Gerätebuild /tmp/album-assistant-iphone-build.log erfolgreich, auf verbundenem iPhone15Pro ohne Datenlöschung installiert und gestartet. App-Bundle enthält keinen OPENAI_API_KEY. git diff --check sauber.
- Einziger Blocker für echte KI-Antworten: OpenAI Personal/Default project hat kein Guthaben. Kein Guthaben-Kauf durch Agent vorgenommen. Nach Aufladung Chat und Webquellen live nachprüfen.

## Guthaben-Diagnose – 03.10.2026
- Nutzer zeigt 9.58USD API-Guthaben. Browser-Organisation org-XMtJuw0jshN831JbJgkTjTOI, Projektlink proj_lEDlqaTEIvXiKU0iuTbLLvjy.
- OpenAI Developers Connector bleibt auf anderer Organisation org-ufBBAI73cNoVFTTmKiSLwmKM / proj_kgShYo1lNlr7vZ7hzqiTzJLz. Bestehender Schlüssel gehört diesem Ziel, Responses weiterhin429credit_balance_exhausted, Backend503billing_required.
- Ursache: Guthaben und Schlüssel in verschiedenen Organisationen. Nächster Schritt: Connector mit aufgeladenem Konto verbinden, richtigen Zielschlüssel sicher bereitstellen; nicht erneut Guthaben kaufen. Keine neue Credential ohne Bestätigung. Eigene Funded-QA-Identität entfernt, keine Reiseänderung.

## Neuer API-Key aktiviert – 03.10.2026
- Nutzer hat neuen Schlüssel lokal gespeichert; .env.local Rechte0600, Secret sicher nach Supabase übertragen.
- Echter assistant-chat Request HTTP200: Check-in-Frage mit synthetischer Buchung korrekt beantwortet, echte document_id und wörtliches Zitat korrekt geliefert, usage verfügbar. Guthabenblocker behoben.
- Eigene QA-Identität d1417962-5fe8-47de-a52c-08454823594b gezielt entfernt; echte Reise nicht verändert. Kein App-Neubuild nötig, da Key nur Backend. Webrecherche noch nicht live geprüft.

## Web-Recherche repariert – 03.10.2026
- Nutzer meldete Fehler ausschließlich mit Webtoggle. Request fehlte include:web_search_call.action.sources; Extractor erkannte action.sources nicht. Strict source validation wurde zudem als generischer provider_error maskiert.
- Request fordert echte Suchquellen an; Extractor akzeptiert action.sources nur unter echten web_search_call Items, erfundene Messagequellen bleiben gesperrt. Validierungsfehler jetzt gezielte deutsche Meldung und Diagnose ohne Prompt/Secret.
- 7 Deno-Regressionstests +deno check bestanden, assistant-chat erneut veröffentlicht. Echter Backend-Webtest HTTP200: Café Savoy, Adresse/Ortsvorschlag und geprüfte prague.eu-Webquelle. Eigene QA-Identität gezielt entfernt. Kein iPhone-Neubuild nötig. Luna weiterhinlow.


## Native Übertragung des geprüften Prototyps · 19.10.2026 – Simulatorstand abgeschlossen
- Freigegebene Swift-Übertragung integriert: Home → Prag-Reise mit Plan, Ideen, MapKit und Gruppe; Bogen-Menü, bestehende Unterlagen/Assistent/Teilen, Reisekosten und Kamera/Mediathek. Vorlage HTML22e2176; native Basis aa223ce. Umfang und Gerätecheckliste: NATIVE-PORT.md.
- Sol plante und prüfte; Luna implementierte in zwei getrennten Arbeitskopien. Benutzeränderungen in AlbumStore.swift/InboxView.swift per SHA256 unverändert; Expo nicht bearbeitet.
- Xcode-Projekt/Schriften aktualisiert, Simulatorbuild erfolgreich. Unit-Suite AlbumTests.xctest: 151 Tests,4 übersprungen,0 Fehler (147 bestanden), /tmp/album-native-core-qa.log.
- UI-Endprüfung: fünf unveränderte Abläufe bestanden in /tmp/album-native-completion-qa.log (Navigation/Unterlagen, Ausgaben-Neustart, Fotoaktionen, zwei Assistentenabläufe). Nach Fan-Korrektur alle drei betroffenen Tests gemeinsam bestanden: /tmp/album-native-fan-verified.log und .xcresult, TEST SUCCEEDED. Damit acht unterschiedliche UI-Abläufe erfolgreich geprüft; kein einzelner kompletter 8/8-Lauf nach der letzten Fan-Änderung behauptet.
- Sol diagnostizierte AX-Duplikate und Trefferflächen; Luna setzte Semantik direkt auf feste52pt-Buttons und entfernt geschlossene Nodes vollständig. Tippen, AI→Essen mit Fixture, Halten/Ziehen sowie Schließen/Rückkehr bestehen. Menü-Pills bleiben einzeilig; finale Screenshots visuell geprüft.
- Implementierung, Projektdatei und Tests committet; Dokumentation mit diesem Abschluss gesichert. Keine zusätzliche Funktionsausweitung.
- Ansichten im Simulator visuell geprüft; QA-Bilder unter .qa-shots/native-20261019/. MapKit-Kacheln in der Aufnahme nicht nachgewiesen.
- Isolierte Testdaten und Assistenten-Fixtures; kein Schreiben in die echte gemeinsame Reise, kein Backend-Deployment und keine kostenpflichtigen KI-Aufrufe für diese Prüfung.
- Gerätetest offen: bekanntes physisches iPhone unavailable, nur Simulatoren erreichbar. Kameraaufnahme, VoiceOver, Daumenbedienung und Foto-/Ausgabensync mit zwei echten Geräten inklusive Offline-Rückkehr müssen dort geprüft werden.


## Zusätzliche Simulator-/Sync-Abnahme · 19.10.2026
- Nutzer: keine echten Geräte verfügbar, Xcode-Simulator-MCP verwenden. Gekoppeltes iPhone nach Details-Prüfung unavailable; kein Geräte-Deployment. Neu angelegter ungenutzter Geräte-DerivedData-Ordner wieder entfernt.
- Xcode MCP RunSomeTests: 3/3 bestanden (Ausgaben-Neustart, getrennte Fotoaktionen, Fan-Halten/Ziehen). Exaktes Bundle und Grenzen stehen in NATIVE-PORT.md.
- Live Swift Storage-Gate bestanden: eigenes JPEG/PDF, zwei unabhängige Sessions, persistierter Download und Cache-Reparatur. Live Mehrclient-Gate mit neuer Offline-Ledger-Regression bestanden. Belege /tmp/album-live-final-20261019/{storage,ledger}.xcresult.
- Luna ergänzte Ledger-Test und Bild-Teardown. Für PDFs besteht keine allgemeine DELETE-Policy; exakter erster QA-PDF-Pfad mittels kurzlebiger, danach widerrufener Policy über Storage-API bereinigt. Keine Storage-SQL-Löschung. QA-User/Trips/Cleanup-Session entfernt; Baseline wieder 2/5/5/0/0,0 QA-User. Details in QA-BACKEND-CLIENTS.md.
- Live-Realtime-Gate bestanden (15,485s): Callback-Abgleich und Stop-Lifecycle, /tmp/album-live-final-20261019/realtime.xcresult. Dessen eigene Reise/Teilnehmer/Auth-User guardiert bereinigt. Endbaseline bestätigt: 2 Reisen,5 Mitglieder,5 Orte,0 Dokumente,0 Collection-Einträge;0 QA-User,0 QA-Storageobjekte,0 temporäre QA-Policies.
- Alle drei Live-Gates und drei Xcode-MCP-UI-Tests bestanden. Echte Kamera/Haptik und Zwei-Geräte-Abnahme bleiben hardwarebedingt offen; kein Simulatorbeleg dafür behauptet.

- Realtime erzeugt zusätzlich ein synthetisches Test-PDF. Auch dessen exakter Receipt-Pfad wurde über einen kurzlebigen QA-Cleanup-Client und die sofort wieder entfernte Policy bereinigt (Audit-Migrationen `qa_realtime_cleanup_grant_20261019` / `qa_realtime_cleanup_revoke_20261019`). Abschließende unabhängige DB-Prüfung: Baseline 2/5/5/0/0;0 QA-User,0 QA-Objekte,0 temporäre Policies. Lokale Cleanup-Sitzungsdatei entfernt.

## Vergleich HTML-Prototyp ↔ Swift-App · 20.10.2026 – Befund und Umsetzung der Top 5
- Repository `Album`, HEAD `29af4c2`, iPhone-17-Simulator, isolierte Teststores; HTML-Referenz mit `screens/shoot.sh 874`. Bericht: [VERGLEICH-HTML-NATIV.md](VERGLEICH-HTML-NATIV.md); Bilder lokal unter `.qa-shots/vergleich-20261020/` (ignoriert).
- 13 Abweichungen mit Beleg, Top 5: Bogen-Menü inkl. Haptik (1 statt 35 Aufrufe), Ausgaben-Layout/Formular, Tab-Leiste/FAB, ein Akzent (Rot/Rosa), Plan-Kopf. Nach Freigabe umgesetzt in fünf Commits `aeec53f`…`4554789` (Bogen-Menü+Haptik, Ausgaben, Tab-Leiste/FAB, ein Akzent, Plan-Kopf). Bewusste Abweichungen vom Plan-Wortlaut stehen im Bericht.
- Gegenproben ohne Befund: Route-Aktion (bei Koordinaten vorhanden), MapKit-Kacheln heute sichtbar, Halten→Ziehen→Loslassen auf Plan und Karte erfolgreich.
- Ungeprüft: Ausgaben mit Daten, Peek, Sheet-Drag/Rand-Wisch, Zoom, VoiceOver, Dark Mode, fühlbare Haptik am Gerät.
- Die drei uncommitteten Nutzerdateien (Store, Inbox, Expo-Layout) per SHA-256 unverändert bestätigt.
- Prüfung nach Umsetzung: Build je Punkt; 151 Unit-Tests ohne Fehler (4 übersprungen, Live-Gates), `NativePrototypeUITests` 6/6 bestanden. Haptik am Gerät, Dark Mode der neuen Farben und Ausgaben mit Daten per Hand ungeprüft.

## Design, Web-Recherche, Assistenten-Limits · 21.10.2026
- Web-Recherche im Assistenten fest an, Schalter entfernt (`f07ca5c`). Neue Palette **Terrakotta** (`5cbdd10`). 19 Screens und Paletten-Vorschau unter `.qa-shots/screens-20261021/` (ignoriert).
- **Assistenten-Limits Welle 1 live** auf `prag-album` (`b801af2`, Plan: [PLAN-NUTZUNGSLIMITS.md](PLAN-NUTZUNGSLIMITS.md)): Limits und Preise als Tabellen, Not-Aus, Rückbuchung bei Fehlern, Freigabe hängender Reservierungen, Solo-Kontingent ohne geteilte Reise.
- Geprüft: auf separatem Supabase-Testprojekt 13 Verhaltensprüfungen und 6 REST-Angriffe mit öffentlichem Schlüssel (alle abgewiesen); live danach Rechte, Limits, 401 ohne Anmeldung und ein echter Ende-zu-Ende-Aufruf (HTTP 200, Buchung `completed`, Testnutzer gelöscht).
- **Achtung Drift:** Die Live-Function war neuer als das Repo (Kalender-Protokoll v2). Deployt wurde Live-Code + Welle-1-Patch; das Repo ist jetzt auf diesem Stand. Live hat außerdem 12 Migrationen vom 10.–19.10. (Bewertungen, Anreicherung, Gruppen, Ausgaben u. a.), die im Repo fehlen.
- Offen: Testprojekt `prag-album-test-welle1` ist pausiert, bitte im Supabase-Dashboard löschen (Werkzeug kann nicht löschen). Wellen 2–4 (Sign in with Apple, App Attest, Reise-Pass) offen.
- **Repo/Live-Abgleich (21.10.2026):** 12 Live-Migrationen (MD5 12/12 gleich) und die Functions `place-rating`, `place-enrichment`, `place-enrichment-worker` liegen jetzt im Repo. `create-trip`, `join-trip`, `place-photo` waren schon gleich. Offen: `place-enrichment` läuft live mit neuerer `wikimedia_photos.ts`/`place_photo.ts` (regionsabhängige Sprachen); siehe `supabase/live-snapshots/README.md`, vor einem Neu-Deploy entscheiden. Lokale Versionsnamen der zwei älteren Migrationen (`202610020001`, `202610030001`, `202610210001`) weichen von den Live-Versionen ab, Inhalt identisch.

## App-Store-Plan · 21.10.2026
- Nutzer: Ziel ist öffentlicher App Store mit Reise-Pass (Wellen 2 bis 4). Noch kein bezahltes Apple-Developer-Konto; bis dahin alles Kontofreie fertigstellen.
- Plan [PLAN-APPSTORE.md](PLAN-APPSTORE.md), 10 PRs (A1, C1, B1, B2, B3, B4, C2, C3, C4, D1), Ausführung per autopilot-stack, check-plan 0 Probleme. Noch nicht gestartet, wartet auf Go.
- Befund: Mehrreisen-, Ausgaben-Sidecar- und Google-Bewertungs-Client liegen fertig getestet aber uncommittet im Worktree Album-visual-refresh (128 Dateien). Lokaler Branch 46 Commits vor, 4 hinter origin; kein origin/main. Cloud-VMs können kein iOS bauen.

## Go und Start · 21.10.2026 (Cursor)
- Gesichert: visual-refresh als `0f02198` (vorher Secret-Scan ohne Fund) gepusht; Weggewischt als `55baad9` committet (Simulator-Build grün); `design/designsystem-v2` als neuer `origin/main` gepusht; alter Remote-Branch unverändert; `git gc` garbage 0.
- A1 auf Nutzerwunsch geparkt („nimm das was da ist“): lokaler Commit `17ef72b` auf `pr/a1-verify-scripts`, nicht gepusht. Prüfung mit vorhandenem `xcodebuild`-Befehl; Simulator heißt jetzt „iPhone 17“ (kein 17 Pro vorhanden). `verify-backend.sh` dort lief: 7 Functions, 42 Deno-Tests grün.
- B1 läuft im Worktree `/tmp/album-b1` (Branch `pr/b1-flexible-trips` ab `origin/main`): TripDay/TripCalendar, Place.plannedDate, Migration mit Backup, datumsbasierter Planer, Assistent v2, Sync `sync_trip_v2`. UI bleibt main/Terrakotta.
- Risiko: Live-Reise wurde am 16.10. von visual-refresh auf v2 gehoben; main kennt die v2-Felder nicht und kann sie beim Speichern der Reise verlieren. B1 schließt das. Bis dahin main nicht gegen die echte Reise speichern lassen.

## Verbesserungsrunde 1 · 22.10.2026 (Codex)
- Nutzerauftrag: Xcode-Blockade beheben, Ausgaben bearbeiten/löschen, dynamische Reisedaten, Zustimmung und Tagesplanung trennen. Sol plante und prüfte; zwei Luna-Agenten implementierten; Hauptagent integrierte und testete. Weiterhin ein Ordner, nur main.
- Xcode-Ursache: DerivedData unter Documents/Codex enthielt ausgelagerte dataless-Paketdateien. Vollständiger Cache unter ~/Library/Developer/Xcode/DerivedData/Album-cjjfafycoualizgshgnastorleed baut/testet erfolgreich. Kein SDK-/App-Daten-Reset.
- Ausgaben-Korrektur bewahrt Identität und Erstellzeit. Löschen mit Bestätigung und persistierter Löschmarkierung; Ledger ignoriert gelöschte Einträge, LWW-Merge schützt vor alten Einträgen. Ausgleichszahlungen bleiben erhalten.
- Startkarte zeigt Datumsbereich/Jahr und VoiceOver-Daten aus der Reise; leeres Hotel ausgeblendet. Zustimmung plant nicht, ungeplante Zustimmungen bleiben an ihrer Listenposition. Tageswahl ist explizit; Rückkehr zu Ideen bewahrt Stimmen. Planstempel und Merge bei dirty Places erhalten parallele Plan-/Stimmänderungen.
- Final TEST SUCCEEDED: 196 Unit-Tests, davon 4 übersprungen, 0 Fehler; 10 UI-Tests bestanden inklusive neuer Korrektur/Lösch-/Neustart- und Zustimmung/Tagwahl-/Neustart-Abläufe. Resultat: ~/Library/Developer/Xcode/DerivedData/Album-Verbesserungsrunde1-Final.xcresult. Sol-Review ohne offene Befunde, git diff --check sauber.
- Kein Live-Deploy/Push. Geräte-Haptik/Kamera, Zwei-iPhone-Abgleich und Mischbetrieb mit älteren App-Versionen nicht frisch geprüft.


## Globale Ortsbilder · 23.10.2026 (Codex)
- Nutzerauftrag: weltweit fehlende Ortsbilder lösen; zwei Luna für Store/Resolver und Client/UI/Backend, Sol für Plan und abschließende Sicherheitsprüfung, Hauptagent integriert und prüft selbst. Weiterhin ausschließlich lokales main; kein Push, kein Backend-Deploy.
- Region aus Reise, bestätigter Unterkunft bzw. bestätigten Ortskoordinaten; Zielname genügt als Suchkontext. Feste Prag-Fallbacks in den bearbeiteten Such-/Kartenpfaden entfernt. Vor Bildsuche koordinatenlose Ideen konservativ per MapKit auflösen. Unklare/allgemeine Ideen bleiben zur Auswahl/Bearbeitung; Fehler sind wiederholbar.
- Wikimedia-Suche nutzt Englisch + Geräte- + erkannte Region-Sprache (max.3). Kanonische exakte Namen haben Vorrang vor bloßen Aliasnamen anderer Entities. Gleichnamige kanonische Nachbarobjekte bleiben ohne belegte eindeutige Adresse ungeklärt; Kandidaten ohne eigenes Bild werden trotzdem auf Mehrdeutigkeit geprüft. Credits/Lizenzen bleiben erhalten, kein neuer bezahlter Anbieter aktiviert.
- Auswahlversion4: automatische v3-Bilder werden erneut geprüft; erfolgreiche aktuelle leere Antwort entfernt alte automatische Treffer; Netzfehler erhalten das Bild mit Retry. Manuell gewählte Bilder sind geschützt. Abbruch/gelöschter Ort/Reisewechsel/manuelle Änderung verhindern veraltete Übernahme.
- Root-Prüfung: 214 Unit-Tests, 0 Fehler, 4 Live-Gates übersprungen. Aktuelle UI-Suites NativePrototype (9) + Assistant (2) grün; neue globale Auswahl/Retry/Neustart-Prüfung nach Versionsmigration erneut grün. Backend alle51 Shared-Tests und deno check der geänderten Functions grün. Root hat im iPhone18Pro selbst per UI die isolierte Japan-Fixture ergänzt, einen Ort gewählt und einen Fehler wiederholt; Bildnachweis im Chat outputs/globale-ortsbilder.
- Öffentliche echte Abfragen: Tokyo Tower Q183536 und Tour Eiffel/Eiffelturm Q243 jeweils2 verified mit Credits. Rio/Cristo Redentor live durch CommonsHTTP429 begrenzt; die zuvor entdeckte falsche Stationszuordnung ist mit echten Wikidata-Labels/IDs als Regression abgedeckt.
- Prüfgrenze: kompletter Scheme-Lauf startete zusätzlich alte AlbumMotionUITests, deren testBoardingPass noch einen veralteten Reise-Button erwartet. Dieser Lauf wurde abgebrochen; die oben genannten aktuellen Tests wurden separat erfolgreich geprüft. Keine Behauptung, alle historischen Motion-Tests seien grün.
- Veröffentlichung noch offen: Live-Drift der gemeinsamen Module prüfen, dann Backend v4 vor Client v4 ausrollen; siehe UEBERGABE-CODEX.md. Xcode weiterhin mit DerivedData unter Library, nicht Documents.


## Backend-Veröffentlichung globale Ortsbilder · 23.10.2026 (Codex)
- Ausdrückliches Deploy-Go vom Nutzer. Produktivprojekt prag-album (akzrlkbylglwrlbaacjo); Live-Quellen aller drei Funktionen vorher unter dem Codex-Chat work/backend-bildsuche-20261023 gesichert und verglichen.
- Veröffentlicht: place-photo Version9, place-enrichment Version5, place-enrichment-worker Version5. Bildauswahlprotokoll4. Getrennter Code-/Konfigurationsabgleich nach Deployment: alle hochgeladenen Dateien identisch, Status ACTIVE. verify_jwt unverändert (photo true; enrichment/worker false mit bestehender interner Auth-Prüfung).
- Live-Drift erhalten: assistant_validation.ts aus dem jeweiligen alten Live-Bundle wurde unverändert mitgenommen; lokale B1-Änderungen dieser Datei wurden nicht beiläufig veröffentlicht. Entry-Points von enrichment/worker unverändert. Bildmodule place_photo.ts, wikimedia_photos.ts, photo_context.ts und Auswahlversion in place_enrichment.ts gezielt aktualisiert. Keine DB-Schemamigration, kein Anbieter aktiviert, kein GitHub-Push.
- Genaues Deployment-Paket: Deno-Typprüfung aller drei Entry-Points grün;40 relevante Bild-/Cache-/Sprachtests grün. Vorherige vollständige lokale Prüfung51 Shared-Tests bleibt im vorigen Checkpoint.
- Echte authentifizierte Backend-Smokes HTTP200/v4: Tokyo Tower2 Kandidaten, verified Q183536; Eiffelturm2 Kandidaten, verified Q243; Cristo Redentor1 Vorschlag, kein automatisch verifiziertes Bild und keine fälschlich gewählte Bahnstation. Credits/Quellen der verifizierten Fotos vorhanden. Unauthentifizierte Anfragen an alle drei Endpunkte401; ungültige Bildanfrage400. Isolierten anonymen Testnutzer anschließend gezielt gelöscht, keine echte Reise angefasst.
- Der zuvor geöffnete Japan-Simulator bleibt eine isolierte Fixture mit Testbildern; das Backend-Deploy allein schaltet diesen Prozess nicht in echten Netzwerkbetrieb. GitHub bleibt auf bisherigem Stand. Bericht im Codex-Chat outputs/globale-ortsbilder/Backend-Deployment.md.


## Simulator mit echten Bildabfragen · 23.10.2026
- Nutzer-Go für echte Bildauswahl. DEBUG-Opt-in ALBUM_LIVE_IMAGE_QA=1 erlaubt PlaceImageService-Anfragen aus isoliertem ALBUM_TEST_STORE; explizite Testantworten haben weiterhin Vorrang. Standard-Tests bleiben netzfrei. App-Lifecycle-Sync bleibt im isolierten Store abgeschaltet.
- Separate Japan-Testreise mit echten Koordinaten von Tokyo Tower, Sensō-ji und Skytree; keine Fake-Resolver oder Testbilder. Store slot-live-images-20261023 auf iPhone18Pro. Foto-Resolver nutzt Produktivbackend mit Auswahlversion4.
- Build und PlaceImageServiceRegionTests erfolgreich (inkl. Opt-in und Fixture-Vorrang). Root hat über Simulator echte Fotos geladen und den Tokyo-Tower-Editor → Bild wählen geöffnet: zwei echte Wikimedia-Fotos, Credits Akonnchiroll/Syced und Lizenzen CC BY-SA4.0/CC0 sichtbar. Auswahl für Nutzer geöffnet gelassen. Keine echte Reise synchronisiert, kein GitHub-Push.


## Social-Media-Trends als Zukunftsfeature · 23.10.2026
- Nutzerentscheidung: automatische aktuelle Instagram-/TikTok-Trends am Reiseziel für später planen, ausdrücklich nicht Teil oder Voraussetzung der ersten App-Version. Keine Implementierung oder Anbieteraktivierung.
- PLAN-SOCIAL-TRENDS.md hält Ziel, Recherchequellen, technische Richtung und lokale Issue-Entwürfe ST-1 Datenpilot, ST-2 Trendaufbereitung, ST-3 Entdecken-Integration fest. PLAN-APPSTORE.md verweist auf die Zurückstellung. Kein Linear-Issue angelegt, kein Erfassungsjob eingerichtet. Allgemeine Entdecken-Planung (Sehenswürdigkeiten/Interessen/Einstieg unter Ideen) bleibt separat und hinsichtlich Release noch offen.


## Entdecken für Version 1 ausgeplant · 23.10.2026
- Nutzerfestlegungen: Einstieg unter Ideen, nur Sehenswürdigkeiten, gezielt bekannte Highlights, persönliche Interessen pro Reise beim ersten Öffnen (Kultur/Museen, Geschichte, Architektur, Natur/Parks, Aussicht, Kunst), Wikidata + vorhandene Orts-/Bildsuche. Social-Media-Trends bleiben nach V1.
- PLAN-ENTDECKEN-V1.md enthält Ablauf, Daten-/Cache-/Sicherheitsgrenzen, minimale Verträge und vier lokale Issue-Entwürfe E1 persönliche Domain/Übernahme, E2 Daten/Cache, E3 UI, E4 Abnahme/Release. Sol hat read-only geprüft; Root korrigierte den Einstieg ausdrücklich zu Entdecken UNTER Ideen, ohne Tabumbenennung. Persönliche Sidecars, Stadt-QID statt Hotelumkreis, Typprüfung vor Bekanntheit, echte Wikipedia-Sprachartikel statt aller Sitelinks und stabile discovery-q… IDs sind festgehalten.
- Öffentliche read-only WDQS-Probe Prag12km,ca1,2s: Burg/Karlsbrücke/Veitsdom vorhanden, ungefiltert auch Länder/Ereignisse/Metro/Airport. Deshalb Typ-/Besuchbarkeitsfilter verpflichtend und Mehrstadtqualitätsabnahme vor V1. Keine fertige globale Qualität behauptet.
- Linear-Suche Album ohne passendes Projekt; get_agent_context technisch nicht vorhanden. Keine externen Issues angelegt. Nutzer kann später das Zielprojekt für eine Übertragung benennen. Dokumentprüfung statt App-Tests, da ausschließlich Planung geändert. Kein Code, keine Migration, kein Deploy/Push.


## Entdecken V1 implementiert, Live-Abnahme offen · 23.10.2026
- Sol plante und prüfte, zwei Luna-Agenten implementierten; Root integrierte Xcode und führte Tests aus. Lokaler main, keine Branches/Worktrees, kein Push/Deployment/Produktionsmigration.
- Neue DiscoveryModels/Service/Session/View: persönliche Interessen, Stadtauswahl, 25-km-Katalog unter Ideen, Quellen/Bildlizenz, deduplizierte Ideenübernahme/Restore. Privates Sidecar pro Album/Teilnehmer; Sharing kopiert lokalen Zustand, Beitritt nicht.
- Authentifizierte standardmäßig deaktivierte discover-places Function; versionierte Typen/Ranking, gebündelte P18-Metadaten, privater SQL-Cache und Rate-Limits.
- 226 Unit-Tests (4 bestehende Skips), 12 aktuelle UI-Szenarien nach gezielter Nachprüfung und63 Backend-Shared-Tests bestanden. SQL-Rollen/Lease/Fresh-Stale/1hBackoff/ConcurrentRate in temporärer lokaler PostgreSQL geprüft.
- Echte Stadtsuche Prag erfolgreich; echter Katalog am WDQS-Zeitbudget gescheitert, kalter1hBackoff bestätigt. Vier-Städte-Datenqualität ausdrücklich noch nicht abgenommen. Manueller Root-Simulator-Test wegen gesperrtem Mac offen, Entsperren angefragt.
- Details und offene Release-Gates in ENTDECKEN-QA.md; Geo-Top500-Vorauswahl und nur isolateweite Upstream-Grenze sind ausdrücklich dokumentiert. Keine Fixture als Live-Erfolg ausweisen.

- Nachtrag 23.10.2026: Mac entsperrt, Root hat Entdecken im iPhone18Pro selbst mit isolierten Testdaten durchgeklickt. Auswahl, Stadtbestätigung, Übernahme, Dublettenschutz, Details, unveränderte Tagesplanung und Persistenz nach App-Neustart bestanden; leere Auswahl/keine Treffer korrekt. Kein neuer Codefehler gefunden. Echter Vier-Städte-Katalogtest bleibt offen.


## Entdecken: echte Quellen repariert · 23.10.2026
- Sol behebt Quellenlogik, Root integriert SQL/Swift und prüft echte HTTP-Daten. Lokaler main; kein Push, kein Deployment, keine Produktionsmigration.
- P18-File-Namensraum/Redirects/Dateinamenbindung korrigiert; begrenzte CirrusSearch/P31/P279-Abfragen mit öffentlichem Typcache ersetzen langsame transitive Geo-Abfrage. Kunstmuseen auch Kunst; konkrete P576-Orte ausgeschlossen.
- SQL-Cache-TTL auf feste 168/720 Stunden korrigiert (Sommerzeit); Regression UTC/Berlin/New York grün. Swift zeigt laufenden Bildabruf sichtbar an; Build grün. 73 Backend-Tests + Function-Typecheck + diff-check grün.
- Echte Quellenrunde erfolgreich: Paris25/17Bilder, Tokio26/18, SãoPaulo34/19 (vor finalem Kunst-/Abrissfilter). Finaler frischer Prag-Abruf13/9 in12,66s, Cache0,043s; Kunstthema enthält jetzt1Ort. Keine vier finalen Qualitätsabnahmen behaupten.
- QA-Server localhost24181 mit temporärer PostgreSQL65439 läuft weiter. Aktueller Code, echte Quellen, keine Fixture-POIs. Simulator iPhone18Pro hat isolierte Testreise „Prag · Entdecken“ und Live-QA-URL. Manueller Test echter Bilder blockiert durch erneut gesperrten Mac; Nutzer um Entsperren gebeten. Öffentliche Wikimedia-Kontaktangabe ebenfalls angefragt; kein privater Kontakt veröffentlicht.
- Bekannte Release-Gates: 500er Geo-Vorauswahl/Interessenabdeckung, sporadische externe WDQS-Timeouts (Cache/Backoff greifen), vollständige Bild-/Ortsqualität, verteilte Quellenbegrenzung. ENTDECKEN-QA.md enthält Details. Nicht ungefragt produktiv aktivieren.


## Manueller Simulator-Test mit echten Daten · 24.10.2026
Mac entsperrt. Root hat Stadtsuche Prag/Q1085, 13 reale Katalogorte, sichtbar geladenes Foto von St. Martin in der Mauer, Lagekarte sowie Bildnachweis Follerjiri/CC BY-SA4.0 und vorhandene Quellen-/Lizenzlinks selbst geprüft. Ort als Idee übernommen, Rückmeldung erfolgreich, anschließend „Bereits in euren Ideen“ statt erneutem Übernehmen. Ideenliste enthält den Ort; Tagesplan weiterhin leer. Nach Neustart bleibt die Idee gespeichert. Kein vollständiger Motiv-/Lizenztest aller9Fotos, keine globale redaktionelle Freigabe. Simulator bleibt geöffnet; Loopback-Testserver24181 läuft mit echten Quellen und isoliertem Reisespeicher. Auf Nutzerwunsch Testreise von „Prag · Entdecken“ in „Prag“ umbenannt, auch Debug-Seed korrigiert. Homeansicht zeigt „Prag“; Feature bleibt unter Ideen.


## Fünfer-Aktionsmenü: Überlagerungen korrigiert · 25.10.2026
- Nutzerbild zeigt überlappende Kamera-/KI- sowie Ausgaben-/Unterlagenaktionen. Ursache: fünfte Aktion in zu engem bisherigen Fan-Rahmen und unregelmäßige Positionen.
- Sol plante den begrenzten Geometriefix, Luna setzte ihn isoliert auf dem aktuellen WIP-Dateistand um. Hauptfan mit 54pt-Höhenraster, 52pt-Knöpfen und monotoner Kurve; Rahmen 220×272. FAB-Anker, Vierer-Untermenü und Kontextlabel bleiben global an ihrer bisherigen Position, Unterlagen wieder bei Ziehziel(-170,0).
- Nur vier Geometrie-Hunks in Album/Native/AlbumExperienceViews.swift ergänzt. Andere uncommittete Foto-/Ortsänderungen unverändert erhalten; keine pauschale WIP-Sicherung oder Veröffentlichung vorgenommen. Fix liegt gemeinsam mit der laufenden Arbeit im Working Tree.
- Simulator-Build grün. Drei Fan-Ablauftests auf iPhone17/402pt bestanden: Unterlagen tippen/schließen, KI→Essen, Halten/Ziehen→Unterlagen. Zusätzlich Unterlagen-Test auf iPhoneSE/375×667 bestanden. Kein Backend-Abgleich und keine echten Reisedaten für die Prüfung.
- Beide Hauptmenü-Screenshots visuell ohne Pill-/Knopf-Überlagerungen geprüft. Lokale Belege und isolierter Fixpatch unter .qa-shots/fan-spacing-20261025/; Testbundles /tmp/album-fan-spacing-20261025.xcresult und /tmp/album-fan-small-20261025.xcresult.
- Simulator-Build zusätzlich auf dem bestehenden iPhone18Pro aktualisiert, ohne Deinstallation oder Löschen des App-Containers. Kein Start mit veränderten Reise-/QA-Flags erzwungen. Kamera-Hardware und fühlbare Haptik weiterhin nur auf echtem Gerät prüfbar.


## Ortsfotos statt Karten-Thumbnails · 25.10.2026
- Nutzerauftrag: passende Fotos statt Karten bei gespeicherten Orten. Diagnose: Karten kamen teils aus synthetischer Google-Maps-LinkPreview bei image=nil/coordinate=nil, zusätzlich gespeicherte Map-Snapshots.
- Sol plante und prüfte, Luna implementierte in getrennten Snapshots des aktuellen WIP. Nur eigene Foto-Hunks selektiv committed als f3ba02c; vorhandene Trip-Memory-/Ortsvorschlags- und Fan-Arbeit blieb uncommittet erhalten.
- Eindeutige kostenlose Website-Fotostufe zwischen verifiziertem Wikimedia und bisherigen lokalen Fallbacks; Quellen-/Identitätsbindung, Logofilter, Byte-/Größenlimit, Cancel-/Late-result-/Quellenwechsel-Schutz, Own-/Manual-Photo-Schutz. Karten bleiben Ortsquellen, werden aber nicht als Foto gerendert. Details in PLAN-BILDAUSWAHL.md.
- Nach Compile-/Regression-Reparaturen finaler vollständiger Lauf: 246 Tests,4 Skips,0 Fehler (242 bestanden), /tmp/album-photo-full-final-20261025.xcresult. Echte MapKit-/HTTP-Probe Knedlín erfolgreich; Pasta Fresca mit ausdrücklich ergänztem offiziellen Website-Link erfolgreich. Keine Fixture als automatischen Website-Fund ausgewiesen.
- Danach auf ausdrücklichen Bildverbesserungsauftrag zwei bislang bildlose Simulator-Orte gezielt mit den so geprüften Quellenbildern versehen (Knedlín, Pasta Fresca). Originale Google-Maps-Links erhalten, passende MapKit-Koordinaten ergänzt, Bilder ortsgebunden als sourcePreview gespeichert und Änderungen für den normalen Sync markiert. Vorher geschütztes lokales Backup angelegt; keine eigenen/manuell gewählten Bilder ersetzt. Dies ist eine beabsichtigte Bildverbesserung der lokalen Reise, kein Testschreiben in echte Reiseunterlagen.
- Neues App-Bundle auf iPhone18Pro installiert, ohne Containerlöschung. Kein Backend-Deploy, kein Schemaeingriff und kein neuer kostenpflichtiger Dienst für diese Änderung.

- Visuelle Abnahme: identische reale Quellenbilder in isolierter Foto-Prüfung ohne geteilte Zugangsdaten gerendert. Knedlín zeigt das Knödel-Foto, Pasta Fresca die passende Innenansicht. Screenshot und öffentliche Quellen-Receipt: .qa-shots/place-photos-20261025/ideas-source-photos.png und source-receipt.json. Kein Web-/Maps-Thumbnail als Erfolgsbeleg verwendet.


## Automatische Ortsfotos · Umsetzung gestartet 26.10.2026
- Nutzer hat PLAN-AUTOMATISCHE-ORTSFOTOS.md zur Umsetzung freigegeben, Sol zur Prüfung und Luna zur Umsetzung. Ausgangscommit 1ee00bd; bestehende zwei andere Planentwürfe bleiben erhalten.
- Luna-Client arbeitet isoliert in /tmp/album-auto-client-20261026, Luna-Backend in /tmp/album-auto-backend-20261026. Sol prüft Integrationsvertrag und spätere Diffs. Parent ergänzt gezielten UI-Ablauftest.
- Live-Funktionen vorab read-only gesichert unter /tmp/album-auto-live-backup-20261026 (place-photo v9, enrichment/worker v5). Noch kein Deploy und keine Migration. Live-assistant_validation-Drift bei Veröffentlichung erhalten.
- Nächste Schritte: Änderungen integrieren, Swift-/Backend-/SQL-Tests, automatischer Save→Foto-Ablauf mit Fixture und opt-in echten Quellen, dann geprüfte Veröffentlichung der zugehörigen Backendteile. Noch kein Fertig-/Testerfolg behauptet.


## Automatische Ortsfotos · umgesetzt und geprüft 26.10.2026
- Nutzer-Go umgesetzt: Sol prüfte, Luna implementierte in getrennten Worktrees, Root integrierte/testete und veröffentlichte die zugehörigen Backendteile. Keine kostenpflichtige Foto-/Vision-Quelle aktiviert. Details und ehrliche Grenzen in QA-AUTOMATISCHE-ORTSFOTOS.md.
- Persistente per-Store-Queue nach zentralem Speichern, Import und Foreground/Sync; >5 Ideen, Retry/No-match, Unterdrückung nach Bildentfernung, Schutz eigener/gültiger Fotos, späte Antwort-/Identitäts-/Queue-Race-Guards. Automatik ruft ausdrücklich automatic_photo_v1; Ortssuche ist MapKit-POI-basiert und bei Unklarheit bestätigungspflichtig.
- Finale iOS-Abnahme /tmp/album-auto-acceptance-20261026.xcresult: 258 Unit-Tests (253 bestanden,5 absichtlich übersprungen) plus1 echter UI-Ablauf bestanden. Reales Knedlín-Foto von knedlin.cz nach Standortbestätigung automatisch geladen und nach App-Neustart sichtbar; Screenshots visuell geprüft. Separater deterministischer UI-Fixture-Test ebenfalls bestanden. Keine echten Reise-Container gelöscht.
- Finale Backend-Suite86/86 grün. Lokale echte SQL-Regression plus50 parallele Cache-Claims (1 Besitzer),50 Run-Claims (30 erlaubt/20 begrenzt), Semaphore und Rechteprüfung grün; wiederholbares Skript QA/photo-pipeline-sql-qa.py entfernt seine eigene Test-DB.
- Produktivmigration20261026223140/place_photo_pipeline; finale Functions place-photo v13, enrichment v6, worker v6. JWT-Konfiguration und fremde Live-assistant_validation-Änderungen erhalten. Früher MISS-500 wurde im Live-Smoke gefunden, vorübergehend auf gesicherte Photo-Version zurückgestellt und mit echtem Handler-MISS-Test behoben. Später transientes Negativcache-/Public-Domain-Verhalten in Vier-Städte-Test behoben; gezielt nur vorhandenen leeren Q243-Auto-Cache entfernt, verifizierte Quellen erhalten.
- Authentifizierter Tokio-MISS/HIT200 mit Bild200: 1 Suchlauf/4 Quellen-HTTPs, erneuter privater Cache-Hit ohne zusätzlichen Quellenaufruf. Reale Fotos zusätzlich für Paris, São Paulo und Prag belegt (Paris/Prag nach letztem Fix erneut geprüft). Keine lückenlose globale Bildqualität behauptet.
- Alle neu angelegten markierten Foto-QA-Authnutzer samt privaten Cache-/Usage-Zeilen gezielt bereinigt. Schlusskontrolle2 Reisen/5 Mitglieder/5 Orte/0 Dokumente wie vorher,0 Foto-QA-Nutzer/0 private Foto-QA-Cachezeilen. Öffentliche echte Ortsmetadaten verbleiben als legitimer Produktcache. Kein Git-Push.
- Offen vor öffentlicher App-Store-Freigabe: längerer repräsentativer Verbrauchs-/Qualitätspilot, öffentliche Wikimedia-Kontaktangabe, Vorschau-/Bildrechte und stabile Tarifidentität; Zwei-iPhone-Hardwareabnahme sowie iOS18 weiterhin nicht erfolgt. Die separate Reisebibliothek ist nicht Teil dieses Fotoauftrags.


## Nachtauftrag neue Reisen / ohne Dummy-Daten · gestartet 26.10.2026
- Expliziter Nutzerauftrag: autonom über Nacht bis zu selbst testbarer App, mehrere Luna-Agenten, Sol prüft. Akzeptanzmatrix und Ownership in NIGHT-BUILD.md. Bisheriger Starter-Prag-Entwurf wird durch leere Neuinstallation ersetzt; echte Altbestände geschützt.
- Ausgangscommit314863c; zwei fremde unversionierte Planentwürfe unverändert erhalten. Domain-Luna /tmp/album-night-domain-20261026 und UI-Luna /tmp/album-night-ui-20261026 arbeiten isoliert. Root integriert und führt Builds/Tests aus, Sol prüft unabhängig.
- Heartbeat album-ber-nacht-fertigstellen alle30min im aktuellen Chat als Fortsetzung angelegt; bei Erfolg pausieren, keine konkurrierenden Runden. Skills Iterate Until Verified/Diagnosing Bugs statt unpassendem OMC-Session-Debug-Wrapper. Noch keine Bibliotheks-Testabnahme.


### Nacht-Checkpoint 27.10., 00:38
- Reisebibliothek und getrennte Reiseordner implementiert, Hauptsuite277 Unit-Tests/7 Skips ohne Fehler plus5 UI-Flows grün. Echte geschützte Legacy-Kopie mit11 identischen Begleitdateien/30 geschützten Orten und reale automatische Foto-UI bestanden.
- Sol-Code-GO d6a3889 nach lifecycle-/invite-/migration-Korrekturen. Letzte Test-Compilekorrektur0932ff9. Namens-Onboarding-Fehler vor Fix reproduziert; finaler Nachtest noch offen.
- Release-Build läuft; danach finale Suite/visuelle Prüfung und Abschluss. Fortsetzungsdetails: NIGHT-BUILD.md.


## Nachtauftrag abgeschlossen · 27.10.2026
- Mehrere leere eigene Reisen, Create/Cancel/Wechsel/Neustart, verlustgeschützte Legacy-Migration, staged/deduplizierte Einladungen und per-Reise-Lifecycle integriert. Keine produktiven Starterorte, Fake-Hotels/-Termine oder festen PRAHA-Stempel. Tatsächliche bearbeitete/abgestimmte/eigene Daten geschützt.
- Sol-Code-GO d6a3889 und ca57f90. Finale Unit-Suite /tmp/album-night-final-units-20261027.xcresult:285 Tests,278 bestanden/7 absichtlich übersprungen,0 Fehler. Finale Library-UI-Suite /tmp/album-night-ui-final-20261027.xcresult:3/3 grün;3 weitere Native-Kernabläufe im Integrationslauf ebenfalls grün. Finaler Release-Build /tmp/album-night-release-final-20261027.log erfolgreich.
- Echte geschützte Kopie geprüft:11 Begleitdateien bytegleich,30 geschützte Orte erhalten. Originale12 Dateien unverändert. Reale automatische Foto-UI separat bestanden. Test-/Signierungs-/Gerätegrenzen und morgendliche Schritte in QA-REISEBIBLIOTHEK.md; vollständige Abnahmematrix NIGHT-BUILD.md.
- Aktuelles Debug-Bundle auf bestehendem iPhone18Pro-Simulator installiert, ohne Containerlöschung oder Testschreiben in persönliches Album; Xcode Album/iPhone18Pro geöffnet. Benutzer kann mit⌘R starten. Eigene Luna-Worktrees sauber integriert/entfernt. Zwei bestehende fremde Planentwürfe unverändert, kein Push. Nacht-Heartbeat nach erfolgreichem Abschluss pausiert; eigener caffeinate-Prozess beendet.


## Installation iPhone 15 Pro · 27.10.2026
- Auf ausdrücklichen Nutzerauftrag aktuellen main-Stand für echtes iOS Debug signiert gebaut und auf verbundenem iPhone15Pro (iOS27.0.1) installiert. Keine Deinstallation/Containerlöschung. Vorher18 Dateien/8.642.690Bytes aus Application Support in ignorierten geschützten lokalen Backupordner kopiert und SHA256-Manifest erstellt.
- Xcode-MCP-Build hing bei Paketauflösung und lief in300s Timeout; Workspace geschlossen und CLI mit vorhandenen aufgelösten Paketen/-disableAutomaticPackageResolution/-skipPackageUpdates verwendet. Geräte-Build erfolgreich, codesign --verify --deep --strict erfolgreich; Geräte-UDID im Provisioning-Profil enthalten.
- Installation erfolgreich. Erster Start zunächst von iOS wegen fehlender expliziter Entwicklerfreigabe blockiert; Nutzer hat Vertrauen erteilt und bestätigte, dass App öffnet. Erneuter devicectl-Start ebenfalls erfolgreich. Kein umfassender physischer Funktionstest daraus abgeleitet.
- Aktuelles kostenloses Provisioning-Profil läuft am30.10.2026 ab; bei Bedarf erneut mit Xcode signieren/installieren. Build-/Transferlogs /tmp/album-iphone15-{install,transfer}-20261027.log. Keine Backendänderungen.

## Checkpoint 04.11.2026: Paket 8 Bedienhilfe und Aufräumen

- Erledigt: mitwachsende Titel (`a452393`), Audit-Funde auf Reise, Ideen, Karte (`784a7d7`), veraltete UI-Tests (`6684afa`), `PRODUCT.md` (`0bdaa0a`).
- Volltestsuite am Stück, 39 Minuten: 357 grün, 20 übersprungen, 6 rot.
- Rot, Ursache offen: `testCancelDelayedPlaceImageSearch`, `testChoosePlaceImageAndPersistence`, `testGlobalImageResolutionReviewAndRetry`, `testNativeShareCancelSaveAndReactivationAreExactlyOnce`, `testPopulatedTripMemoriesBrowsePhotosAndPlaces` (Kontrast ohne Element).
- Wackelig: `test1_PasteAmountsAndLinkAreAccepted`, im Gesamtlauf rot, einzeln grün.
- Fächerknopf ist auf der Karte ausgeblendet, er verdeckte dort die Pfeile der Ortsliste. Das behebt `testChoosePlaceImageAndPersistence` nicht.
- Offener Fehler: Abgleich-Insel hängt nur am alten `ReiseView` und erscheint nicht.
- `design-gates` prüft Webseiten im Browser und passt nicht auf die SwiftUI-App; Ersatz ist der XCUITest-Audit.

## 05.11.2026: Ganze UI-Suite auf main (`7806c7a`)
- Lauf: 69 Tests, 12 übersprungen, 12 rot, Rest grün. Wiederholung der 12: 6 grün (BoardingPass, Audit Ideen, Audit Karte, PhotoPicker, Fächer-Ziehen, neue Idee mit Foto), also instabil unter paralleler Last; Ursache je Test nicht einzeln belegt.
- Echter App-Fehler: „Erneut versuchen“ in der Ideenliste hat eine winzige Tippfläche. Tipp auf die Textmitte (y 628) öffnet die Ortsdetails, Tipp knapp darunter (y 634) startet die Suche und liefert das Bild. Ungescrollt verdeckt der Fächerknopf den Text teils. Den roten `testGlobalImageResolutionReviewAndRetry` erklärte das nur teilweise, siehe unten.
- Testfehler: `testChoosePlaceImageAndPersistence`, `testCancelDelayedPlaceImageSearch` tippen auf „Bild wählen“, das unter „Änderungen speichern“ liegt; `isHittable` merkt das nicht, der Editor speichert und schließt.
- Echte Kontrastfunde: „Fertig“ im Album-Blatt, „Ort oder Adresse“ im Editor.
- Ungeklärt: `testNativeShareCancelSaveAndReactivationAreExactlyOnce`: Tipp auf Ideen wechselt den Tab nicht, Reise bleibt aktiv.
- Behoben, uncommittet: Status-Knöpfe mit 44 pt Tippfläche im Label (Zeile unter der Karte dadurch etwas höher); Test scrollt „Bild wählen“ über die Speichern-Leiste; veraltete Erwartung „Quelle ansehen“ → „Quelle“; Testdaten `ALBUM_GLOBAL_IMAGE_QA` nur noch einmal setzen, weil `configureQA` mehrfach läuft und den Retry-Zähler zurücksetzte.
- Nachweis: `testChoosePlaceImageAndPersistence`, `testCancelDelayedPlaceImageSearch`, `testGlobalImageResolutionReviewAndRetry`, Editor-Audit grün. Noch rot: Share-Test (ungeklärt), `testPopulatedTripMemoriesBrowsePhotosAndPlaces` (Kontrast „Fertig“, bewusst fürs neue Design offen). Der Kontrastfund im Editor trat im letzten Lauf nicht auf, also instabil. Ganze Suite nicht wiederholt.
- Nebenbefund, nicht behoben: In der Ideenliste scheint beim Scrollen die Kategorie-Leiste über dem angepinnten Kopf durch die Statusleiste.
## Checkpoint 05.11.2026: Bildweg und Dateinamen aus dem Abgleich gehärtet

- Befund: `places`, `documents` und `collection_entries` prüfen serverseitig nur die Mitgliedschaft. Per Test belegt: `documents.filename` überschrieb `album.json`; `UploadedPlaceImage.id` mit `../` schrieb, las, löschte und lud `.jpg`-Dateien außerhalb von `images/` hoch; `file:`-Adressen lasen lokale Bilder.
- Behoben in der App, Daten bleiben unverändert: `UploadedPlaceImage.filename` entschärft Pfadzeichen, `SyncedImageAddress` lässt nur öffentliche Web-Adressen zu, `file:` nur unter DEBUG mit `ALBUM_TEST_STORE`; Sync-Guards für Dokument- und Reisefoto-Dateinamen.
- Prüfung: `AlbumTests` 327 Tests, 8 übersprungen, 0 rot; `testNewIdeaLoadsPhotoAutomaticallyAndKeepsItAfterRelaunch` grün, Fixture-Bild im Screenshot sichtbar.
- Offen: Serverseitig keine Prüfung ergänzt; manipulierte Werte bleiben in der Datenbank und werden nur in der App wirkungslos. Fremde Bildserver sehen weiter die IP. `normalizedSourcePreviewURL` kennt nur private IPv4-Schreibweisen. `Link(destination:)` mit synchronisierten Adressen öffnet weiter beliebige Schemata. Bereits lokal gespeicherte Dokumentnamen werden nicht nachträglich geprüft.
- Nach dem Merge von `claude/new-design-659c29`: `TripLibraryPreview.isSafeForOverview` kann auf `displayImageURL()` plus bundled/uploaded schrumpfen.
## 05.11.2026 – Serverprüfungen für synchronisierte Datei- und Bildwerte
- Migration `20261105140000_synced_file_value_checks.sql`: lehnt unsichere `documents.filename` und `image.uploaded.id` ab, entfernt unsichere Bildadressen beim Schreiben (`image`, `remoteImage`, `gallery`, `thumbnailURL`). Gilt für REST und `sync_trip_v2`.
- Geprüft: `supabase/tests/synced_file_values/run.sh` im leeren Postgres 17, alles grün. In Produktion lesend gezählt: keine Zeile verstößt.
- Mit Freigabe des Nutzers in `prag-album` eingespielt und als Version `20261105140000` eingetragen. Probelauf davor und Prüfung danach: 0 von 43 Orten und 0 von 20 Sammlungseinträgen betroffen, Zeilenzahlen unverändert.
- Nicht `supabase db push` benutzen: Die Migrationshistorie weicht vom Repo ab.
- Offen: `places.sourceURL`, `collection_entries.url`, `canonicalURL` und einteilige Hosts wie `nas` bleiben ungeprüft. Änderungen daran brauchen eine neue Migration.

## 05.11.2026 – Abgerufene Adressen gegen Heimnetz abgesichert
- Befund aus dem Code: `refreshCollectionMetadata` rief `collection_entries.url` und `canonicalURL` beim Öffnen der Sammlung ohne Host-Prüfung ab, und die Vorschau kam über den Abgleich zurück. `places.sourceURL` wurde in `PlaceEditor` und `sourcePreview` abgerufen. Weiterleitungen blieben ungeprüft. „Quelle öffnen“ öffnete jedes Schema.
- App: `SyncedImageAddress` verlangt einen Punkt im Host, sperrt Heimnetz-Endungen und verlangt eine ASCII-Endung. `LinkValidation.strict`, `normalizedSourcePreviewURL` und `OEmbedService.preview` nutzen diese Regel. `PublicRedirectGuard` beendet Weiterleitungen ins Heimnetz.
- Server: Migration `20261105150000_synced_address_checks.sql` entfernt unsichere `sourceURL`, `url` und `canonicalURL` beim Schreiben und lässt Umlaut-Domains wieder zu. Lokal getestet, **noch nicht in Produktion**. Nicht `supabase db push` benutzen.
- Geprüft: `supabase/tests/synced_file_values/run.sh` grün; `AlbumTests` 332 Tests, 8 übersprungen, 0 rot. In Produktion lesend gezählt: 0 von 73 Adressen fallen unter die neuen Sperren.
- UI-Suite: 72 Tests, 12 übersprungen, 9 rot. Dieselben 9 scheitern auch auf `7c5c9f4` ohne diese Änderung: drei Accessibility-Audits, `testPopulatedTripMemoriesBrowsePhotosAndPlaces`, `testCancelDelayedPlaceImageSearch`, `testChoosePlaceImageAndPersistence`, `testDiscoveryInterestCityAdoptionAndRelaunch`, `testGlobalImageResolutionReviewAndRetry`, `testNativeShareCancelSaveAndReactivationAreExactlyOnce`. Ursache nicht untersucht.
- Nachtrag: Unterdomains wie `nas.fritz.box` sowie die Endungen `.nas` und `.ip` sind ebenfalls gesperrt. `AlbumTests` danach 332 Tests, 8 übersprungen, 0 rot; ein Lauf davor brach ohne Fehlermeldung bei `testPlaceCandidatesKeepLandmarksAndRejectBroadCityText` ab, die Wiederholung lief durch.
- Offen: Namen, die auf private IPs zeigen (`192.168.1.1.nip.io`), bräuchten einen Proxy. `LPMetadataProvider` folgt eigenen Weiterleitungen, wenn ein Server ihm anders antwortet als `URLSession`. iOS-Verhalten bei lokalen Adressen nicht auf einem Gerät geprüft. Rohe ausländische Endungen wie `пример.рф` entfernt der Server, die `xn--`-Form bleibt.
- 08.11.2026 Nachtrag: Orts- und Sammlungsbilder laden über `RemoteImageLoader` mit `PublicRedirectGuard`, nicht mehr über `AsyncImage` (`5faf01c`). Mit `main` zusammengeführt; zweite Migration weiterhin nicht in Produktion.

## 11.12.2026 – Redesign „Tageslicht“ geplant und freigegeben
- Interaktiver HTML-Prototyp „Tageslicht“ (Farben folgen der Ortszeit, ziehbarer Sonnenbogen, Wallet, Wurfstapel mit Match, Karte mit sich zeichnender Route, Rückblick-Story) vom Nutzer als Richtung gewählt. Prototyp und 15 Playwright-Screenshots im Antigravity-Scratch, Pfade in `PLAN-REDESIGN-TAGESLICHT.md`.
- Sol hat `PLAN-REDESIGN-TAGESLICHT.md` geschrieben (7 Pakete, 17 bis 27 Arbeitstage). Alle sechs offenen Entscheidungen getroffen; zusätzlich Pflicht: Hell/Dunkel-Knopf mit Automatisch/Hell/Dunkel, Glas auf iOS 17 über Material.
- Parallel läuft Sol für `PLAN-FEATURES-NACH-V1.md` (fehlende Features), noch nicht abgenommen.
- Nächster Schritt: Luna setzt Paket 1 um (Palette, Sonnenbogen, Hell/Dunkel-Knopf). Kein Code bisher geändert.

## 15.12.2026 · Abschlussplan für Album 1.0
- Alexander hat entschieden, zuerst kostenlos im App Store zu veröffentlichen. Reise-Pass später. Codex hat die Entscheidung im Craft-Log festgehalten und den Ablauf nach Sols Reihenfolgeprüfung in [PLAN-RELEASE-V1.md](PLAN-RELEASE-V1.md) gebündelt. Aufgaben als lokale Entwürfe.
- Album-Prag, main 7ffac92, Xcode 27.3 (27C47), Schema Album, Debug für generischen iOS-Simulator ohne Signierung erfolgreich gebaut, mit Warnungen. Kein Testlauf oder Geräteversuch. App-Code unverändert.
- Weiter mit R1, danach R2 parallel zu Tageslicht 1. Vor dem gemeinsamen Abgleich den Stand der November-Migration prüfen.

## 15.12.2026 · R1, R2 und Tageslicht in Arbeit
- [R1](QA-RELEASE-R1.md) auf isoliertem Export von 7ffac92. Debug und Release ohne Gerätesignatur grün, 335 Unit-Tests mit 8 Skips und 0 Fehlern. UI mit aktivierten Audits läuft. Die erste CLI-Option zur Paketablage wurde auf -clonedSourcePackagesDirPath korrigiert.
- [R2](QA-RELEASE-R2.md) von Sol bestätigt ausstehende Servermigration und weitere Abweichungen. Lokale SQL-Tests und simulierte Offlinefälle grün. Ein gekoppeltes iPhone verfügbar, zweites nicht verbunden. Keine Produktionsänderungen.
- T1 bis T3 integriert. Ein Linkerfehler durch zeitgleich geänderte Initialisierer war nach erneuter Kompilierung weg. Zwischenstand .qa-results/current/initial-tests.xcresult mit 360 Tests, 8 übersprungen und 0 Fehlern. T4 bis T6 im dritten Debug-Testbuild integriert, UI-Nachweise laufen. [R4](QA-RELEASE-R4.md) erfasst Datenflüsse und verbleibende Lücken. Weiter mit Abnahme, Nacharbeit und neuem Testlauf nach XcodeGen.

## 15.12.2026 · Tageslicht und Freigabeprüfungen, Zwischenstand

* Codex, Luna, Zeit und Sol haben die native Umsetzung T1 bis T6 integriert. T7 und die Abnahme bleiben offen. Neuer Stand unter `.qa-results/current/`, Schema Album, Simulator Album-Tageslicht. Vierter Testbuild und unsignierter Release-Build für iOS erfolgreich. Fünfter Testbuild mit Zugriffs- und Papierkorbkorrekturen erfolgreich, `fifth-unit.xcresult` mit 395 Tests, 387 bestanden, 8 übersprungen.
* Bestätigt sind Sonnenbogen, Besuchsmarkierung nach Neustart, Darstellung, Wallet und Bordkarte, Abgleichanzeige, Tageswechsel, beide Kartenfälle, leeres Album und Bibliothekswechsel. Das erste Bordkarten-Beispiel sowie der alte Tagesplan hatten keine gültigen Reisedaten. Die QA-Erzeugung schreibt jetzt v2-Kalendertage. Laufende Korrekturen betreffen Wischgeste im Stapel, Tippen im Plusmenü, Galerie, Story, Kontrast und Teilen.
* R3 prüft die eigene Mitgliedschaft und benötigt nach verlorenem Zugriff wieder eine bewusste Einladung. R4 bietet den lokalen Papierkorb mit ausdrücklicher Leerung und lokale Reisehilfe. Sol hat den Nachlauf der Dateilöschung [lokal vorbereitet](supabase/tests/trip_cleanup/README.md). Ausschließlich lokale Tests, kein Deployment und kein Zeitplan. Die zwei neuen Migrationen gegenüber Produktion getrennt behandeln.
* Weiter mit sechstem Build, Tests und [R1](QA-RELEASE-R1.md). Offene Freigaben betreffen Live-Dienste, Kontolöschung bei eigenen Reisen, Geräte und Store. Keine echte Reise löschen oder kostenpflichtige Dienste aktivieren.

## 16.12.2026 · Nachlauf für Tageslicht und gemeinsame Reisen

* R1 ist auf dem ursprünglichen Stand vollständig gelaufen. Von 72 UI-Tests bestanden 55, zwölf wurden übersprungen und fünf schlugen fehl. [Fehler und Testdaten](QA-RELEASE-R1.md). Der separate Nachlauf betrifft elf früher auffällige Fälle.
* Codex, Luna, Zeit und Sol. Der neunte Debug-Testbuild und der unsignierte Release-Build sind grün. In `.qa-results/current/ninth-unit.xcresult` stehen 397 bestandene und acht übersprungene Tests. Der geteilte Inhalt kommt über die echte Simulator-Erweiterung einmal an. Beide Stapelgesten, Galerie, Unterlagen, Rundgang, Tagesvorschau und das Öffnen des lokalen Original-PDF mit Textwechsel sind in den einzelnen Läufen erfolgreich. Die getrennten Läufe ersetzen keine aktuelle Gesamtsuite.
* Die Nachprüfung von Reise und Ideen meldet abgeschnittene Texte. Den Schalter im Ortseditor und die Karte bei sehr großer Schrift im Querformat nach den Korrekturen wiederholen. Die Testdaten erzeugt [QA/run-release-ui.sh](QA/run-release-ui.sh). Echte personalisierte Alben bleiben unberührt.
* R3 bearbeitet erneuten Beitritt in die aktive Reise, Hinweise vor dem Teilen, Sitzungserhalt bei Verbindungsfehlern und ablaufende Links. [R4](QA-RELEASE-R4.md) enthält lokale Nachweise zu Limits und Löschungen. [R5](QA-RELEASE-R5.md) stellte fest, dass XcodeGen die globale Gerätefamilie überschrieb. Die Vorgabe gilt jetzt für jedes Target. Nächster Schritt ist der neue Produktnachweis. Keine Freigabe für Änderungen der Produktionsdaten.

## 16.12.2026 · Kontolöschung und Geräteziel

* Alexander hat die Löschung eigener Gruppenreisen nach Rückfrage für alle bestätigt. Codex hat die Entscheidung im Craft-Log und im [Releaseplan](PLAN-RELEASE-V1.md) vermerkt. Luna hat Vorschau, Bestätigung und Sitzung in der App umgesetzt. Sol hat die Datenbank inklusive paralleler Änderungen getestet. Codex hat die Edge Function und die lokale Behandlung nach Bestätigung ergänzt. [R4](QA-RELEASE-R4.md) dokumentiert die Grenzen bei bereits geteilten Beiträgen und Storage-Eigentum.
* Zeit hat die Übernahme leerer Reisedaten, verspätete Schreibzugriffe und die Bestätigung ausstehender Änderungen korrigiert. Der Beitritt zur erneut geöffneten Reise wird mit lokal ausstehenden Änderungen geprüft. Andere Gruppen bleiben erhalten.
* 13. Build einschließlich Kontolöschung, Xcode 27.3. Debug für Tests und Release ohne Gerätesignatur erfolgreich. App und Share Extension im Release für iPhone gebaut, dSYMs bestätigt. Im zwölften Lauf fehlte der Öffnungsschritt im neuen Test der Bibliothek. Korrigiert. `.qa-results/current/thirteenth-unit.xcresult` mit 427 Tests, 419 bestanden, 8 übersprungen, 0 Fehlern. 23 lokale Deno-Tests zu Konto und Reise bestanden. Die neue Edge Function und die zugehörigen Tests bestehen Typprüfung und Lint.
* Alle fünf Beta-Fälle haben im Lauf `release-ui-84F51BE5-31E0-462E-9E4D-92CAC0DD1728` bestanden. Im selben Lauf waren Reise und Story noch rot. Der Lauf `release-ui-525841A9-C295-423A-A2B7-0F467E8A59C5` ist mit elf Fällen grün, darunter beide Assistentenfälle, alle fünf Sammlungsfälle, Kartenauswahl, große Schrift, Bildkorrektur und Entdecken mit Neustart. Die Bestätigung der Kontolöschung wurde in der Simulatorvorschau abgebrochen. Die Rückkehr zur leeren Bibliothek erwartete anfangs den falschen Knopf.
* Es gibt vier separat zu prüfende lokale Migrationen gegenüber dem gelesenen Produktionsstand. Keine Serveränderungen vorgenommen. [R5](QA-RELEASE-R5.md) und [R6](QA-RELEASE-R6.md) enthalten den lokalen Produktnachweis und erste Store-Texte. Noch keine Verteilung oder Veröffentlichung.

## 16.12.2026 · Lokales iPhone-Archiv und Löschprüfung

* Codex, Luna, Zeit und Sol. Der sechzehnte Testbuild und der Release für iPhone sind gebaut. Das [unsignierte Archiv](QA-RELEASE-R5.md) besteht die neue [Archivprüfung](QA/check-archive.py) mit `--unsigned`. Ohne diese Option weist die Prüfung das Archiv wie erwartet zurück. Signierung und TestFlight stehen aus.
* Sol hat den [Integrationstest](supabase/tests/account_deletion/integration.ts) zweimal erfolgreich auf PostgreSQL 17 ausgeführt. Eine neue Reise macht die Bestätigung ungültig. Eine unterbrochene Dateibereinigung lässt sich fortsetzen. Die fremde Reise einschließlich der Datei bleibt erhalten. Die App informiert bei ausgebliebener Bestätigung über den unklaren Zustand. [Offene Punkte](QA-RELEASE-R4.md) sind insbesondere der Verlust der letzten Serverantwort und Dateien in fremden Reisen.
* Die Reiseansicht ist im Audit von `release-ui-A37A53C3-DEFD-4B3B-BC47-43470372E78E` grün. Der Besuch mit Neustart und Rücknahme sowie Vorschauabbruch und fehlende Sitzung sind in `release-ui-A7FC7AE8-8BD7-44EF-AEFE-3487E15C299E` grün. Für die Karte, die Schrift im Rückblick und die Startzeit der iOS-Fotoauswahl folgen Nachprüfungen. Die aktuellen Tests liegen getrennt vom Ausgangsstand in `.qa-results/current/` und `.qa-results/release-ui-*/`.

## 16.12.2026 · Stand nach dem 21. Testbuild

* Codex mit Luna, Sol und Zeit. [Releaseplan](PLAN-RELEASE-V1.md), [Bedienung und Lesbarkeit](QA-RELEASE-T7.md), [Kontolöschung](QA-RELEASE-R4.md) und [Archiv](QA-RELEASE-R5.md) sind aktualisiert. Der Reise-Pass bleibt für später vorgesehen. Der kostenlose Start im App Store ist noch nicht freigegeben.
* Die Kennzahlen im Rückblick passen sich der Schriftgröße an. In Build 18 fehlte beim Umbau ein Swift-Rückgabewert. Ab Build 19 sind Rückblick und Fotoauswahl mit den gezielten Prüfungen grün. Die Karte hat bei sehr großer Schrift jetzt in beiden Ausrichtungen einen kurzen Kopf mit Menü. Der Durchlauf in Hochformat und beiden Querformaten bis zum Ortseditor besteht, ebenso die Bedienung der Listenhöhen und der Ortsauswahl. Testbilder in `.qa-results/current/map-21-*.png`.
* Testbuild und unsigniertes iPhone-Archiv `.qa-results/current/Album-local-21.xcarchive` erfolgreich. In `twenty-first-unit.xcresult` stehen 420 bestandene und acht übersprungene Tests, kein Fehler. Von 84 UI-Fällen sind im jeweils letzten Prüflauf 80 grün. Vier Fälle melden mit Apple-Audits weiterhin Probleme in der Karte oder der Reiseansicht. Die Bedienungstests für Ideen und Kartenpunkte bestehen separat ohne die optionalen Audits. Die Ergebnisse stammen aus Teilläufen verschiedener Builds. Die vollständige Zuordnung steht in `.qa-results/current/ui-summary.tsv`.
* Als Nächstes die vier Fälle aus [T7](QA-RELEASE-T7.md) mit vollständig sichtbaren Zeilen und VoiceOver klären und den Gesamtlauf im selben Build abschließen. Für [R2 und R3](QA-RELEASE-R2.md) und R4 werden ein isoliertes Supabase-Ziel und zwei Testgeräte benötigt. Keine produktive Kontolöschung, Migration, Verteilung, Veröffentlichung oder kostenpflichtige Aktivierung vorgenommen.

## 18.12.2026 · Designstudie 2027 · Codex mit Luna, Sol und Zeit

* Paare und kleine Freundesgruppen, die gemeinsam planen, sind die Zielgruppe. Richtung offen. Kostenloser Start und bestehendes App-Design bleiben bestehen.
* [Plan und zehn Issue-Entwürfe](PLAN-DESIGN-2027.md), [interaktive Prag-Studie](Design/Album-2027.html) und [Testleitfaden](Design/Album-2027-Testleitfaden.md) erstellt. Keine Änderungen an der nativen App. Zielgruppe in Craft protokolliert.
* 66 Prüfungen der HTML-Studie bei 320, 350, 390 und 728 Pixeln bestanden. Beispieldaten ohne echte Synchronisation. Als Nächstes die Richtungen vergleichen und den Pilot mit acht Reisegruppen durchführen. Noch keine Nutzertests.

## 18.12.2026 · Kombinierter Entwurf · Codex

* [Prag gemeinsam erleben](Design/Album-2027-Prag.html) verbindet Wischkarten, Tagesplan und Rückblick. Alexander möchte bei der Abstimmung keine sichtbaren Antworttasten. Diese Vorgabe steht im [Designplan](PLAN-DESIGN-2027.md). Bisherige Einzelstudie zum Vergleich erhalten.
* Lokale Gestentests mit Touchsimulation, Maus und Tastatur bei 320, 390 und 728 Pixeln. Getrennte Prüfung von Abstimmen, Rücknahme, Einplanen, Besuch und Album. Keine native Änderung. Nächster Schritt ist der Test der Wischrichtungen auf einem iPhone.

## 18.12.2026 · Neue Designstudie mit Opus 5.5 · Codex

* Alexander hat die Gestaltung der kombinierten Prag-Studie verworfen. Wischen ohne Antworttasten bleibt gesetzt. Die alte Studie bleibt als Referenz erhalten.
* Drei öffentliche X-Videos über die Einbettungen und drei iOS-Ansichten in Mobbin visuell geprüft. Direkter X-Aufruf per Websuche war nicht möglich. Die GrokBot-Brücke ist nicht konfiguriert. [Bildauswahl und Referenzen](Design/OpusAssets/README.md) dokumentiert.
* Neuer Entwurf bei Opus 5.5 in Arbeit. Für die Abnahme sind ein lokaler Gestentest und die Darstellung im Chat vorbereitet.
* [Interaktiver Entwurf](Design/Album-Opus.html) von Opus 5.5 abgeschlossen und von Codex überarbeitet. Alexander möchte eine Gestaltung ohne vorab ausgewählte Stadtfotos. Die Illustrationen variieren mit Tageszeit, Ortskennung und vorgegebener Umgebung. Fotos aus dem Entwurfsordner in die lokale Rechercheablage verschoben.
* Headless Chrome mit Touchsimulation bei 320 und 390 Pixeln, Maus bei 728 Pixeln, Pfeiltaste und reduzierte Bewegung bei 320 Pixeln. Nach Korrektur der überdeckten Rücknahme bestehen alle drei Durchläufe. Wischen, Abbruch, Rücknahme, spätere Wiedervorlage, Einplanen, Ankunft und Erinnerung geprüft. Testskript in `.qa-results/opus/check.cjs`. Es ist eine lokale Studie für einen Beispieltag. Keine SwiftUI-Änderung und kein Test auf einem echten iPhone.

## 18.12.2026 · Codex · Designsystem und Interaktion

* [Studio](Design/Album-Studio.html) mit zwölf bedienbaren Ansichten, 15 Stilprofilen, Zeitlupe und reduzierter Bewegung. [Recherche](Design/Album-Stil-und-Bewegung.md) mit Pinterest-Quellen, RGB-Stichproben, Annäherungen für Geometrie und den untersuchten 60fps-, X- und weiteren Motion-Beispielen. [Plan](PLAN-DESIGN-2027.md) aktualisiert.
* Direkte Pin- und X-Seiten lieferten der Websuche keine Vorschau. Die öffentlichen Pinterest-Widgets und X-Einbettungen lieferten Bilder und Clips. Kein GrokBot-Aufruf wegen fehlender Konfiguration.
* Lokaler Test mit Chrome bei 320, 390 und 728 Pixeln einschließlich Touchsimulation, Maus, Pfeiltaste, Gestenabbruch, Uhrzeit, Besuch und Titelbild grün. Testskript unter `.qa-results/research27/qa.cjs`. HTML-Studie mit lokalen Beispieldaten. Für die native Umsetzung stehen Auswahl der Gestaltung, Gerätetests und Tests mit Reisegruppen aus.

## 18.12.2026 · Codex · Reiseauswahl und Tagesplanung

* [Neue interaktive Studie](Design/Album-Reisen.html) und [Designplan](PLAN-DESIGN-2027.md) aktualisiert. Der Screenshot mit Wischkarten und Tageslinie war die gestalterische Referenz. 15 Ansichten mit getrenntem Sitzungsstand für Prag, Porto und Luzern, vier wählbaren Tagen, Rückblick und Notizen. Frühere Studien und native App unverändert.
* Fehler bei der Anzeige des Stadtnamens im Titelbild korrigiert. Der Gestentest wartet auf den Abschluss der Bewegung statt auf eine feste Zeit. Alle 15 Ansichten für drei Städte bei 320, 390 und 728 Pixeln geprüft, dazu Touchsimulation, Maus, Pfeiltaste, Gestenabbruch, Tageswahl, Notizen und Stadtwechsel. Chrome-Test unter `.qa-results/reisen/qa.cjs`. Prüfung auf einem iPhone und mit echten Reisegruppen bleibt offen.

## 18.12.2026 · Codex mit drei Luna-Agenten · 15 Designrichtungen

* [Galerie](Design/Album-15.html) und [Designplan](PLAN-DESIGN-2027.md) ergänzt. 15 verschiedene Entwürfe mit jeweils Idee, Tagesplan und Erinnerung. Direkter Vergleich mit identischem Sitzungsstand, Merkliste, Wischgesten, getrennter Terminwahl und Notizen. Die native App und frühere Prototypen bleiben unverändert.
* Überlappungen bei der Navigation und beim dritten Stopp korrigiert. JavaScript-Syntax und lokale Chrome-Tests bei 320, 390 und 728 Pixeln bestanden. Die Skripte `.qa-results/atelier/qa.cjs` und `.qa-results/atelier/all.cjs` prüfen unter anderem Touchsimulation, Maus, Pfeiltasten, Abbruch, Rücknahme, reduzierte Bewegung und für alle 15 Entwürfe das Einplanen und Bearbeiten von Erinnerungen.
* Noch offen sind die gestalterische Auswahl, Prüfung auf einem iPhone und Tests mit Paaren und kleinen Gruppen. Die Galerie verwendet lokale Beispieldaten und ein zusätzliches Zeitfenster pro Tag.

## 18.12.2026 · Codex mit drei Luna-Agenten · Unterschiedliche Bedienkonzepte

* Alexander empfand die 15 Stilvarianten als zu ähnlich. Die [neue Studie](Design/Album-Interaktionen.html) variiert deshalb den Aufbau und die Art der Auswahl. 15 Entwürfe mit je drei Ansichten, darunter Stadtplan, Gruppenchat, Reisepass, Panorama, Sammlung und Zeitwalze. Die [vorige Studie](Design/Album-15.html) bleibt als Vergleich erhalten.
* Die Graustufenansicht und alle drei Galerien visuell geprüft. Überlappungen bei Kalender, Kassette und Reisepass sowie falschen Wochentag korrigiert. Chrome bei 320, 390 und 728 Pixeln geprüft. Die Skripte `.qa-results/atelier/qa2.cjs`, `all2.cjs` und `navigate.cjs` prüfen Gesten und Rücknahme, Planung, Ankunft, Notizen, reduzierte Bewegung und Erreichbarkeit der sichtbaren Knöpfe. Keine Änderung der nativen App.
* Weiter mit der Auswahl und einem Vergleich auf dem iPhone mit Paaren und kleinen Gruppen. Der [Designplan](PLAN-DESIGN-2027.md) enthält den Testvorschlag.

## 21.12.2026 · Codex · Prager Seiten

* [Interaktives Reisebuch](Design/Album-Prager-Seiten.html) mit zwölf Ansichten aus Stadtplan 01, Serpentine 13 und Marginalien 14 erstellt. [Designplan](PLAN-DESIGN-2027.md) ergänzt. Vorherige Studien und iOS-Code blieben unverändert.
* Der Test mit einer 108 Zeichen langen Notiz zeigte eine Überlappung. Das Tagebuch passt nun die Bildhöhe an und begrenzt den Textbereich. JavaScript und lokale Chrome-Tests bei 320, 390 und 728 Pixeln einschließlich Touchsimulation, Maus, Pfeiltasten, Abbruch, Stimmänderung, Termin, Ankunft und Notizen bestanden. Petřín und Altstadt zusätzlich bei 375 Pixeln mit 16 und 21 Uhr geprüft. Skripte unter `.qa-results/reisebuch/qa.cjs` und `.qa-results/reisebuch/more.cjs`.
* Nächste Prüfung am iPhone mit Paaren und kleinen Gruppen. Den Wechsel von der Ortskarte zum Tagesweg und die Einhandbedienung des Registers beobachten.

## 21.12.2026 · Codex mit Sol und Luna · Reisen

* Alexander hat die beiden Ansichten aus [Album Reisen](Design/Album-Reisen.html) ausgewählt. [Gestaltung](DESIGN.md) und [Designplan](PLAN-DESIGN-2027.md) aktualisiert.
* SwiftUI in ReiseStil, TripLibraryView, NativeIdeasView und TageslichtIdeaDeck mit lokalen Motiven, Wischgesten und VoiceOver-Aktionen. Der erste Build während der Integration fand den noch fehlenden ReiseStil nicht. Der vollständige Testbuild lief durch.
* Der erste Wischtest nach oben scrollte die Seite. Die Karte übernimmt die Bewegung nun früher. Die Entscheidungsschwellen bleiben gleich. Ein weiterer Lauf wurde durch einen App-Wechsel unterbrochen. Der vollständige Ablauf auf dem separaten iPhone 17 Pro lief durch.
* Insgesamt 49 Unit-Tests und fünf verschiedene UI-Tests in gezielten Läufen bestanden. Reise erstellen und wechseln, drei Wischrichtungen, kurze Gegenzüge, Aufschieben mit Neustart, Rückgängig, Auswahl und Zurückholen geprüft. [Reisen](Design/Reisen-iOS/Reisen.png) und [Ideen](Design/Reisen-iOS/Ideen.png) mit isolierten Beispieldaten im iOS-Simulator geprüft. Entscheidung im Craft-Log dokumentiert.
* Weiter mit der Gestaltung der restlichen Ansichten. VoiceOver und Haptik am Gerät bleiben offen.

* iPhone 15 Pro, 21.12.2026, Codex. Signierter Debug-Build mit AlbumShare in `/tmp/AlbumReisen21DD/Build/Products/Debug-iphoneos/Album.app`. Signaturen und Gerätezuordnung beider Profile geprüft. Gültig bis 28.12.2026 um 14:42 Uhr MEZ. Das iPhone war beim Verbindungsversuch gesperrt. Vor dem Update den installierten Stand prüfen und vorhandene Reisedaten sichern.

* 21.12.2026, Codex. Nach Freigabe und Entsperren auf dem iPhone 15 Pro die vorhandene App aktualisiert und gestartet. Vorher 20 Dateien aus Application Support lokal mit SHA-256-Manifest gesichert, in einem zugriffsbeschränkten und von Git ignorierten Ordner unter `.qa-results/reisen-native/`. Nachher laufenden Prozess aus dem neuen App-Bundle und weiterhin vier album.json-Dateien bestätigt. Bedienung am Gerät noch offen.

### 21.12.2026, Codex mit Sol und Luna, Abgleich mit der gewählten Vorlage

* Ursache gefunden. Der bisherige Start öffnete die aktive Reise im alten Tageslayout. Die gewählte Vorlage zeigt die Übersicht und den offenen Ideenstapel aus Design/Album-Reisen.html.
* Umgesetzt in AlbumApp, AlbumExperienceRoot, TripLibraryView, ReiseStil, NativeIdeasView, TageslichtIdeaDeck, TageslichtDock, TodayHero und StudioTag. Der normale Kaltstart zeigt die Übersicht. Nur ein ausstehender Import oder ein direkter Link öffnet eine Reise automatisch. Die ganze Kopfzeile des Stapels öffnet die Übersicht. Die zugeschnittene Illustration fängt keine Berührungen mehr ab.
* Der Testbuild öffnet über „Beispielreisen ansehen“ oder das Startargument `-AlbumBeispielreisen` eine eigene temporäre Bibliothek (Beispielreisen.swift). Die echte Bibliothek bleibt separat. „Beispiele beenden“ verwirft die Testdaten.
* Simulator und signiertes iPhone erfolgreich gebaut. 49 Tests für TripLibrary und IdeaDecision sowie der UI-Test testInboxStack bestanden. Geräteupdate um 15.23 Uhr mit vorheriger lokaler Sicherung. Startargument, laufenden Prozess aus dem neuen Bundle und drei Beispiele im temporären Verzeichnis auf dem Gerät bestätigt. Kein Löschen der App oder der eigenen Reisen.
* Abschließende Korrektur um 15.27 Uhr. Der ganze Umschlag öffnet die Beispiele, die darunterliegende Bibliothek ist für die Bedienungshilfen im Vollbild verborgen. Die beiden UI-Tests testEmptyLibraryOffersExamples und testStudioLaunchAndExampleSwipe sind grün. Sie prüfen den Einstieg mit leerer und gefüllter Bibliothek, Neustart, Auswahl, Wischen, Rückgängig, Tagesplan und Rückkehr. Nachweise in Design/Reisen-iOS/Start.png und Stapel.png.
* Letztes signiertes Update auf dem iPhone 15 Pro installiert. Die Geräteabfrage bestätigt das neue App-Bundle. Die Sicherungen vor beiden Updates sind inhaltlich identisch. Das Entwicklungsprofil läuft am 28.12.2026 um 14.42 Uhr MEZ ab.

* Das zuletzt installierte Update ließ sich bei gesperrtem iPhone nicht per Xcode starten. Das neue Bundle ist bestätigt. Beim manuellen Öffnen in der leeren Übersicht auf die Prag-Karte und dann „Ideen“ tippen.

### 21.12.2026, Codex mit Claude Haiku 5.5, Reisegestaltung in der gesamten App

* Referenz bleibt die bestätigte Reiseübersicht mit „An der Moldau“. Sechs Teilbereiche aus dem Designcheck sind parallel bearbeitet. Es folgen die gemeinsamen Komponenten, Navigation, der Tagesplan und die Prüfung am Simulator.
* Testdaten bleiben getrennt. Arbeitsprotokolle und neue Bildschirmaufnahmen unter .qa-results/reisen-gesamt.ezFlIi. Kein Eingriff in die Installation auf dem persönlichen iPhone.

* Zwischenprüfung. 140 Modultests bestanden. Erste Simulatorrunde mit 24 Aufnahmen abgeschlossen. Sieben von acht zusätzlichen UI-Tests bestanden. Bei der Rückkehr zur laufenden Reise fehlte nach einer Zeitvorschau der aktuelle Halt. Rückkehr korrigiert, erneute Prüfung mit erweitertem Umfang gestartet. Noch offen sind die abschließende Sichtprüfung und der Gerätebuild.

* Zusammengeführt in der nativen App. ReiseStil und Stitch definieren Papier, Schrift, Ortsbilder, Karten und Aktionen. Dazu gehören Übersicht, Profil und Reiseformular, Gruppe und Einladung, Wischstapel, Auswahl, Ortsdetail und Bearbeitung, Tagesplan, Karte, Album, Fotos, Rückblick, Unterlagen, Ausgaben und Reisehilfe. DESIGN.md, PROJECT-MAP.md und die Angaben unter .impeccable sind aktualisiert.
* Orte ohne Foto erscheinen im Album als kompakte Zeilen. Beim nachträglichen Test des Albums mit eigenen Fotos meldete die Kontrastprüfung die Fotoanzahl. Im Querformat war der Fotozähler nicht direkt erreichbar. Verlauf verstärkt, Kopf im Querformat verkleinert und Aktionen daneben angeordnet. Der vollständige Test einschließlich Kontrastprüfung, beider Querformate, Vollbild und Ortsdetail besteht jetzt.
* 141 ausgewählte Modultests bestanden. Über mehrere Durchläufe 13 verschiedene UI-Tests erfolgreich, darunter die erneute Zeitvorschau, Umordnen, Wischen und Rückgängig, Karte zum Stapel und zurück zum Album, Einladung, Abbruch der Kontolöschung sowie Fotostapel. Simulator und signierter Gerätebuild gebaut, Signatur mit codesign geprüft. Der Ordner .qa-results/reisen-gesamt.ezFlIi enthält die Nachweise. Das persönliche iPhone wurde bei dieser Runde nicht aktualisiert. VoiceOver, echte Kamera, Haptik und das gemeinsame Planen auf zwei Geräten bleiben separat zu prüfen.
* Der Profiltest bestätigt die Auswahl „Dunkel“ über einen Neustart und die Rückkehr zu „Automatisch“. Die Beispielreisen verwenden absichtlich immer den hellen Entwurf. Dunkelmodus mit einer separaten Testreise kontrolliert. 22 Originalaufnahmen aus den Simulatoren sind in .qa-results/reisen-gesamt.ezFlIi/Album-iOS.html zusammengefasst.

### 22.12.2026, Codex mit Claude Haiku 5.5, Feinschliff der nativen Ansichten

* Erneute Prüfung nach der Gestaltung vom 21.12. mit schmalem iPhone SE und iPhone 17 Pro. Referenz bleibt „Reisen“ mit dem offenen Ideenstapel. Getrennte Testdaten und Nachweise unter .qa-results/atelier22.SUsXjl. Parallel werden Formulare, Einladung, Sammlung, Orte, Unterlagen, Ausgaben und Reisehilfe geprüft. In Arbeit sind die gemeinsamen Komponenten und Hauptansichten.

* Zwischenstand. Seitenränder und Aktionsflächen in Stitch vereinheitlicht, Ansichten vom Reisebeginn bis zum Rückblick überarbeitet, inklusive Bearbeitung, Einladung, Sammlung, Unterlagen, Ausgaben, Reisehilfe und Konto. Die erste Gegenprobe auf dem SE zeigte eine falsche Anzahl in „Aussortiert“, zu wenig Kontrast beim Albumtitel und konkurrierende Gesten beim Scrollen. Zähler, Verlauf und Erkennung angepasst. Die Tests zum Speichern über einen Neustart und zur Abstimmung auf der Karte bestehen. Probe 5 baut für den Simulator, 141 ausgewählte Modultests bestanden. Nächste Schritte sind die erneuten UI-Prüfungen auf SE und 17 Pro und der signierte Gerätebuild.

* Abschluss am 22.12.2026. Überarbeitet wurden die nativen Reise-, Ideen-, Tages- und Albumansichten samt Formularen, Menüs und Zuständen ohne Inhalte. DESIGN.md hält die Regeln für Texte, Abstände und große Schrift fest. TageslichtIdeaDeck und NativeIdeasView lassen bei langen Karten zuerst scrollen. Erst ein neuer Wisch am Ende verschiebt die Idee. Der nächste Eintrag beginnt wieder oben. Bei fehlendem Foto zeigt LetterSlot das Stadtmotiv. PlaceEditor wechselt beim Einwurf die Ansicht, damit dessen alte Knöpfe auch im Bedienungshilfenbaum verschwinden.
* Geprüft mit getrennten lokalen Testdaten auf iPhone SE (3. Generation) und iPhone 17 Pro im Simulator. Die erste Geste blockierte zunächst den Bildlauf, anschließend fiel der zweite Wisch aus. Die Regression in TripLibraryUITests prüft nun beides bei maximaler Schrift auf beiden Geräten. Die Albumprüfung einschließlich Kontrast und Fotowechsel besteht auf dem SE. Der Einwurftest wartet nach dem Neustart auf den konkreten Kartentitel und besteht mit beiden Ideen.
* 141 ausgewählte Modultests und 14 verschiedene UI-Tests über mehrere Durchläufe bestanden. Die lokale Galerie mit 32 Originalaufnahmen liegt in .qa-results/atelier22.SUsXjl/Album-iOS.html. Prüfprotokolle im selben Ordner, unter anderem stand.log, lesen.log, wischen.log, foto.log, einwurf.log und geraet3.log. Der Debug-Build für iPhone (arm64, de.privatealbum.prague) besteht die strikte Signaturprüfung.
* Keine Installation auf dem persönlichen iPhone. Offen bleiben die manuelle Bedienung mit VoiceOver, echte Kamera, der Abgleich auf zwei Geräten sowie die Gegenprobe auf iOS 17 für das Wischen bei großer Schrift. Die Simulatorläufe sind gezielte Prüfungen, kein vollständiger Durchlauf aller Gerätekombinationen.

## 22.12.2026 · Ideenabschluss und Einhandbedienung · Codex

* `Album/Native/NativeIdeasView.swift` zentriert nach der letzten Idee drei Ortsmotive, Text und Aktionen. Flexibler Raum oberhalb der Aktionen hält die Auswahl im unteren Bereich. Bei wenig Höhe kann der Inhalt scrollen.
* Linke und rechte Hand als Prüfkriterium in `AGENTS.md`, `DESIGN.md` und im Craft-Projektlog festgehalten. Der Simulator-Build ist signiert. Beim ersten UI-Lauf blieb eine schnelle Wischgeste vor dem Abschluss ohne Wirkung. Prüfung mit kontrolliertem Ziehen und großem Text in `.qa-results/ideen-abschluss.CEK03x`.
* Abschluss. `testInboxStack` inklusive schneller Wischgesten, Rücknahme und Liste sowie beide separaten Layouttests auf dem iPhone SE bestanden. In Standardgröße liegen die beiden Aktionen mittig bei 295 × 55 und 295 × 44 pt. Hochformat, Querformat und große Bedienungshilfenschrift vor und nach dem Scrollen visuell geprüft. Keine Installation auf dem persönlichen Gerät.

## 22.12.2026 · Erster Halt im Reise-Tab · Codex

* `TodayHero.swift`, `TodayFocusCard.swift` und `AlbumExperienceViews.swift` ersetzen das zusätzliche Titelbild durch eine kompakte Kopfzeile. Die erste Aktivität liegt vor der Tageswahl. Die Liste setzt bei der folgenden Station an. `TodayPresentation.swift` berücksichtigt beim Einstieg auch einen ersten Halt ohne Uhrzeit.
* Prüfung mit `TodayPresentationTests`, `TageslichtUITests` und isolierten Beispielreisen in `.qa-results/reise-fokus.KPkesj`. Bei Fortsetzung zuerst die Ergebnisprotokolle lesen.
* Abschluss. Die Zeitvorschau lag beim ersten Test teilweise hinter der Tabbar. Im geöffneten Zustand steht sie jetzt vor der wechselnden Aktivität. Fünf Modultests, drei UI-Tests im Hauptprojekt und zwei separate Layouttests auf dem iPhone SE bestanden. Geprüft sind auch die Zeitwahl, der Neustart, der leere Tag, Ortsdetails und große Schrift. Nachweise in `kontrolle.xcresult` und `final.xcresult` im genannten Ordner. Kein Update auf dem persönlichen iPhone.

## 22.12.2026 · Fotoaktion im Album · Codex

* In `Album/Stitch/TripMemoriesView.swift` stehen „Kamera und Fotos“ und bei einem leeren Album „Erstes Foto hinzufügen“ über der Tabbar. Der separate Rückblick behält seine eigenen Bedienelemente. Layoutregel in `DESIGN.md`.
* `AlbumUITests/TripRecapStoryUITests.swift` prüft die Position beim Scrollen, das letzte Foto und das Öffnen des Fotobereichs. Dieser Test bestand. Beim leeren Album erwartete der Test beim Kartenaufruf fälschlich den Tab „Tag“. Die Prüfung berücksichtigt jetzt den Ausgangsbereich Album. Nachweise in `.qa-results/album-kamera.Gvo8xj`.
* Abschluss. Beide Prüfungen im Hauptprojekt und zwei separate Layouttests im Simulator bestanden. Auf dem iPhone SE ist der Button bei normaler Schrift 335 × 55 pt groß und hat 19 pt Abstand zur Trefferfläche der Tabs. Querformat und größere Schrift visuell geprüft. Keine Installation auf dem persönlichen Gerät.

## 22.12.2026 · Rückblick und Fotoaktion · Codex

* `Album/Stitch/TripMemoriesView.swift` fasst die verfügbaren Aktionen im unteren Bereich zusammen. Bei abgeschlossener Reise mit Inhalt steht „Rückblick ansehen“ über „Kamera und Fotos“, im Querformat stehen sie nebeneinander. Regel in `DESIGN.md`.
* `AlbumUITests/TripRecapStoryUITests.swift` prüft das Ende der Galerie, beide Aktionen und größere Schrift. Der erste Lauf maß während der Drehung und ließ den Simulator für die Folgeprüfungen im Querformat. Der Test wartet jetzt auf die Anordnung und setzt die Ausrichtung zurück. Nachweise in `.qa-results/album-rueckblick.nD5Tn1`.
* Abschluss. Alle drei UI-Tests auf dem iPhone SE bestanden. Rückblick und Fotobereich ließen sich nach dem Scrollen öffnen. Die Queraufnahme war zunächst auf Hochformat beschnitten. Die erneute Prüfung mit einer Aufnahme des ganzen Bildschirms zeigt beide Aktionen vollständig. Bei großer Schrift bleibt im Querformat wenig Höhe zum Scrollen.

## 22.12.2026 · Reise erstellen · Codex

* In `Album/Native/TripLibraryView.swift` bleibt die Hauptaktion unten, bei vorhandenen Reisen über der Tabbar. Die Einladung steht oberhalb der Aktion und kann bei wenig Platz mit der Liste scrollen. Die Regel für Hauptaktionen ist in `AGENTS.md`, `DESIGN.md` und Craft festgehalten.
* Beide UI-Tests in `AlbumUITests/TripLibraryUITests.swift` auf dem iPhone SE bestanden. Leere Übersicht, größere Schrift und Rückkehr nach Erstellen einer Reise mit Datum visuell geprüft. Nachweise in `.qa-results/reise-erstellen.XxBYkL`. Keine Installation auf dem persönlichen iPhone.

## 22.12.2026 · Ideenzähler in der Tabbar · Codex

* `Album/Native/TageslichtDock.swift` ordnet das Symbol und die Anzahl offener Ideen gemeinsam an. Der Zähler hat eigenen Platz innerhalb der Auswahlfläche. Die exakte Zahl bleibt für VoiceOver erhalten. Regel in `DESIGN.md`.
* `TageslichtPaletteTests` und `TageslichtUITests` bestanden mit den neuen Prüfungen. Die Aufnahmen zeigen 0, 3, 12 und 99+ im hellen und dunklen Design, im schmalen Dock und mit großer Schrift. Tabwechsel auf dem iPhone SE im Simulator geprüft. Nachweise in `.qa-results/dock-ideen.W5NVkj`. Keine Installation auf dem persönlichen Gerät.

## 22.12.2026 · iPhone 15 Pro · Codex

* Aktueller Debug-Build mit AlbumShare, Signaturen und Geräteprofilen geprüft. Album ohne Deinstallation aktualisiert. Der installierte App-Pfad entspricht dem neuen Bundle. Die zuvor gelisteten Pfade im App-Datenbereich sind weiterhin vorhanden. Die separate Sicherung scheiterte beim Lesen einer Datei im Papierkorb. Beim Startversuch gab es einen Timeout, das iPhone meldete eine aktive Sperre. Nur der Start ist noch zu prüfen. Nachweise unter `.qa-results/iphone-update.UxvpP1`. Entwicklungsprofile gültig bis 28.12.2026 um 14:42 Uhr MEZ.

## 22.12.2026 · Leere Ansichten · Codex

* Design/Leerzustaende.md dokumentiert Vergleich, Befunde und vier Umsetzungspakete. Zwei isolierte UI-Testläufe auf dem iPhone SE bestanden, zehn Aufnahmen unter .qa-results/leercheck.40IGRm/shots. Keine Änderung der App. Offen sind insbesondere die Karteninitialisierung bei Paris, der erste Schritt ohne Datum und die Aktionsposition im Tagesplan.

## 22.12.2026 · Erste Reise · Codex

* AlbumExperienceViews.swift und StudioTag.swift stellen die Aktionen bei offenem Datum unten bereit. In der Reise bleibt die erste Idee vorrangig, im Tagesplan die Datumswahl. Bei Reisen mit Datum ohne Orte entfällt der zusätzliche Aktionsstapel. TripLibraryUITests.testTripDatesCanBeSetAfterCreation erfolgreich auf dem iPhone SE mit Paris, einschließlich Positionsprüfung und Neustart. Aufnahmen unter .qa-results/reise-offen.lNUGfG/paris-shots. Kein Geräteupdate.

## 22.12.2026 · Hochformatkarten · Codex

* TripIntro in ReiseStil.swift für Reise, Ideen, Tag und Album eingebaut. Erste Tests auf dem SE gestartet, Nachweise in .qa-results/reise-hoch.Gx2ZSw. Weitere Sichtprüfung auf dem 15 Pro und bei großer Schrift ausstehend.
* Abschluss. Reise ohne Datum mit Datumszeile in der Karte, mit Datum und ohne Orte nur Tagesleiste. Ideen mit Entdecken und Sammlung, Tag mit Zeitraum, Album mit Karte und Fotoaktion. Breite Motive mit versetztem Ausschnitt und weichem Übergang. Änderungen in AlbumExperienceViews, ReiseStil, NativeIdeasView, StudioTag, TodayHero und TripMemoriesView. Drei Tests auf dem SE sowie drei isolierte Prüfungen auf dem 15 Pro im Simulator bestanden. Hochformat, Querformat und große Schrift im 15 Pro Simulator gesichtet. Nachweise unter .qa-results/reise-hoch.Gx2ZSw/{final,verified}-shots. Kein Geräteupdate. Craft-Log wegen fehlender Anmeldung offen.

## 22.12.2026 · Album in Figma · Codex

* Ziel ist Seite 28:4 der Design-Datei x1WOtEvBBiWYtcK34M09qs. Unter Design/Album-Code-Layers erzeugt export.mjs aus Album-Figma 58 eigenständige Startansichten. check.mjs hat alle 58 jeweils bei 390 × 844 und im Figma-Viewport von 1512 × 982 lokal geprüft.
* Figma erlaubt keine direkte Größenänderung an CODE_INSTANCE. Jeder neue Layer sitzt deshalb mittig in einem beschneidenden 390 × 844 Rahmen. Die ersten vier Importe wurden angenommen. Fortschritt und IDs stehen lokal in screens/imports.json. Vor Fortsetzung mit screens/.figma/entity_refs.json abgleichen, keine vorhandenen Layer duplizieren.
* Abschluss. Figma hat 58 einzelne Importe in 11 Reihen angenommen. 58 eindeutige Layer, Komponenten und Rahmen gegen die lokalen Zuordnungen geprüft. Direktlinks in Design/Album-Code-Layers/README.md. Lokal zusätzlich Navigation, Fotoauswahl, Reiseerstellung, Auswahl, Rückblick und Swipe getestet. Die Figma-Vorschauen waren beim jeweiligen Import noch in Prüfung.

## 24.12.2026 · Übergabe an andere Agenten · Claude

### Wo was liegt

* `main`: die aktuelle App. Einstieg `AlbumExperienceRoot`, Zuordnung in [PROJECT-MAP.md](PROJECT-MAP.md), Gestaltung in [DESIGN.md](DESIGN.md), leere Zustände in [Design/Leerzustaende.md](Design/Leerzustaende.md).
* `design/basis-2026-12-22`, `design/koffer`, `design/weitwinkel`: alternative Designrichtungen, nicht in `main` übernommen.
* `snapshot/*`: Momentaufnahmen der nicht committeten Arbeit aus fünf lokalen Worktrees vom 24.12.2026. Ungeprüfte Zwischenstände, nicht ungesehen mergen.
* Lokal und nicht im Repository: `.qa-results/` (Screenshots, Testprotokolle) und `.env.local`.
* Figma: [Screens als Code Layers](Design/Album-Code-Layers/README.md), 58 Ansichten eines Prototyps mit Beispieldaten, nicht die native App.

### Vorgaben des Nutzers

* Auf Deutsch kommunizieren. Hauptaktionen jedes Screens unten, mit dem Daumen erreichbar. Nichts in der Mitte.
* Auf Kleinigkeiten achten, zum Beispiel darf die Auswahlmarkierung der Tabbar keine Zähler überdecken.
* Zielgruppe vor allem Frauen: cleane, ruhige Ästhetik mit Pinterest als Referenz, ohne feminine Klischees. Motive müssen nach Reisen aussehen.
* Reiseziele sind frei wählbar. Prag ist nur Beispiel. Entwürfe auch mit einem Ziel ohne eigene Fotos prüfen.
* Vor größeren Gestaltungsänderungen erst einen Entwurf zeigen. Zwei Anläufe bei der leeren Reiseansicht wurden verworfen, die Hochformatkarten wurden freigegeben.

### Stand

* In `main` seit dem 22.12.: Hauptaktionen unten in Reise, Ideen, Tag, Album und Reisebibliothek, Ideenzähler im Dock, Hochformatkarten für leere Zustände.
* Zuletzt belegt sind die UI-Tests im Simulator vom 22.12. (siehe oben). Für diesen Push wurde weder gebaut noch getestet, weil Xcode den Zugriff erst freigeben muss.
* Auf dem iPhone 15 Pro des Nutzers liegt ein Stand von vor den Hochformatkarten. Das Entwicklungsprofil läuft am 28.12.2026 um 14:42 Uhr ab.

### Offen, als Nächstes

1. Auftrag vom 24.12.: jeden Screen und jede Interaktion der nativen App als nummerierten Screenshot-Katalog erfassen, damit der Nutzer je Nummer Feedback gibt. Noch keine Datei dafür angelegt.
2. Danach das Feedback umsetzen und die App fertigstellen. Bekannt ist bisher nur: einige Dinge sind „noch nicht clean“.
3. Offene Punkte aus [PLAN-RELEASE-V1.md](PLAN-RELEASE-V1.md) und den QA-RELEASE-Dateien: VoiceOver, echte Kamera, Abgleich auf zwei Geräten, iOS 17, Store.

### Hinweise für den Screenshot-Katalog

* Vorlage für die Screen-Liste: die 58 Einträge in `Design/Album-Code-Layers/README.md`. Gegen die Sheets und Menüs im Swift-Code abgleichen.
* Zustände lassen sich in UI-Tests über Umgebungsvariablen erzeugen (`ALBUM_TEST_STORE`, `ALBUM_DEMO_*`, `ALBUM_TODAY`, Startargument `-AlbumBeispielreisen`), siehe `AlbumApp.swift`, `AlbumStore.swift` und [QA/QA-FIXTURES.md](QA/QA-FIXTURES.md).
* Bilder aus dem Test über einen aus `#filePath` abgeleiteten Pfad nach `.qa-results/` schreiben.
* Neue Testdateien brauchen einen Eintrag im Projekt (`xcodegen` mit `project.yml`), vorher den Diff der `pbxproj` prüfen.
* Am 24.12. waren auf dem Mac nur etwa 5 GB frei. Keine zusätzlichen Simulatoren oder DerivedData-Kopien anlegen.

## 25.12.2026: Design-Paket A und B (Branch claude/project-thread-fu63lv)

**Ziel:** Bedienung und Aufbau nach Designsystem-Recherche überarbeiten; 13 Screens neu (von Luke freigegeben).

**Entscheidungen:** siehe `DESIGN.md`, Abschnitte „Verbindliche Regeln“ und „Aufbau der Screens“.

**Erledigt:** beide Pakete lokal committet. Ganze Testreihe einmal gelaufen (516 bestanden, 18 übersprungen, 28 rot), die 10 neuen Fehlschläge behoben und grün wiederholt. Schnellmenü-Abdunklung danach korrigiert, mit Build und drei Katalogtests geprüft.

**Offen:** 18 schon vor Paket B rote Tests (Accessibility-Audits, Foto-Picker, offene Ideen auf Karte, u. a.). Tests, die nur mit Extra-Umgebungsvariablen laufen, suchen noch entfernte Elemente. Nichts gepusht.

**Nächster Schritt:** Lukes Rückmeldung zu den Screenshots, dann Push auf den Branch, wenn er es möchte.

## 26.12.2026: Tagesleiste und Tagesplanung (Codex)

Die neue Tagesleiste in `Album/Native/TodayHero.swift` markiert das Datum mit einem Kreis und rastet bei ganzen Tagen ein. Parser und Diff geprüft. Die bisherigen AX3-Aufnahmen zeigten links einen angeschnittenen Tag.

In `Album/Native/StudioTag.swift` ist der Planvorschlag auch bei einem Ort erreichbar. `Album/AssistantView.swift` und `Album/Native/AlbumExperienceRoot.swift` öffnen die Planung per Taste oder Text auch in Beispielreisen. `Album/DayPlanPreview.swift` zeigt den lokalen Vorschlag sofort für alle Reisetage. Fehlende Öffnungszeiten werden im Hintergrund geprüft. Der kostenpflichtige Onlinechat bleibt deaktiviert.

Sichtprüfung in `.qa-results/planung-26/` abgeschlossen. Reise und Tag zeigen bei Standardschrift und AX3 alle vier Prager Reisetage vollständig. Planvorschlag und Route bleiben über der Tabbar sichtbar. Bei AX3 ist für die Stoppliste Scrollen nötig. Lange Reisen waren in diesen Aufnahmen nicht enthalten.

Abschlussprüfung mit 445 Unit-Tests, davon 8 übersprungen und 0 fehlgeschlagen. Alle 10 unterschiedlichen UI-Tests bestanden, darunter beide direkten Tipp-Tests. Die App wurde auf dem iPhone ohne Deinstallation aktualisiert. Der Start wurde bestätigt.

## 26.12.2026: Einladen und Teilen

**Erledigt:** Die Einladung nennt Absender, Ziel und Zeitraum und lässt sich als ganze Nachricht einsetzen. Eingeladene sehen eine Karte mit Stadtmotiv und landen bei den Ideen. „Plan teilen“ steht unter dem Zeitstrang im Tag, „Mitreisende abstimmen lassen“ im Abschluss der Ideen, das Rückblick-Video direkt auf der letzten Seite. Die angesagten Orte und die fertigen Reisen sind mit dem neuen Design zusammengeführt.

**Web-Adresse:** `ALBUM_WEB_URL` ist leer. Dann verschickt die App `album://`-Links mit Anleitung und lädt keine Trendliste nach. Die fertigen, nicht veröffentlichten Seiten und die Einrichtung stehen in `web/README.md`. Prüfstand der Seiten: zehn Fälle mit Chromium in Hell, Dunkel und am Rechner, auch mit kaputten und bösartigen Links.

**Offen:** eigene Adresse festlegen, Seiten hochladen, „Associated Domains“ einschalten. Einladung zwischen zwei echten iPhones und Verhalten in Messengern prüfen.

## 26.12.2026: Gestaltung poliert (Branch claude/project-thread-3sbenp)

**Ziel:** Alle Seiten auf den Stand der neuen Richtung bringen, ohne sie neu zu erfinden.

**Entscheidungen:** Keine neue Gestaltungsrichtung, nur Politur nach `DESIGN.md`. 14 weitere Städte haben ein eigenes, selbst gezeichnetes Motiv. Überraschungskarten lassen sich wischen und tippen. Die Buchung als PDF wird auf der Seite Unterlagen fest unten hinzugefügt.

**Runde 1 (Commit 144814f):** Fotos laden verkleinert im Hintergrund, Karten geben beim Drücken nach, Auswahl und Tageskreis gleiten, Abschluss bei Einigkeit neu, Angesagte Orte, Überraschung, Import und Rückblick-Video angeglichen. Geprüft mit 522 grünen Unit-Tests, 8 übersprungenen und 42 grünen Katalog-Tests, alle Bilder angesehen.

**Runde 2 (Commit f88aa95):** Mängel aus diesen Bildern behoben, darunter Wortbruch bei großer Schrift, unscharfer Rückblick, Karten im Ideenfächer und Rand über der leeren Karte. Der Katalog zeigt sieben weitere Tests mit selteneren Seiten und Querformat.

**Runde 2, Prüfstand (Commit 1d1f269):** 532 Unit-Tests grün, 49 Oberflächentests grün, 4 rot. Editor-Audit jetzt grün.

**Runde 3:** Auf der letzten Seite des Rückblicks blätterte „Als Video teilen“ zurück, statt das Video zu öffnen, das ist behoben. Die leere Sammlung hat ihre Aktion fest unten. Das X steht auf jedem Blatt ganz rechts. Drei Ausnahmen im Audit sind im Test mit Messwerten begründet. Für „Ihr seid beide dafür“ gibt es die Testreise `ALBUM_DEMO_AGREE`.

**Offen:** Bewegung, Haptik und Kamera auf einem echten iPhone sowie iOS 17 und 18. Der Katalog läuft nur auf dem neuesten Simulator.

**Dämmerung (26.12.2026):** Das Kartenblatt war kurz um Sonnenaufgang und Sonnenuntergang grau und kaum lesbar, weil der Hintergrund stufenlos und der Text nur zwischen Hell und Dunkel wechselte. Karte, Ideen und Unterlagen nutzen jetzt durchgehend dieselben Farben. `testMapStaysReadableAtDawnAndDusk` prüft beide Zeiten.

**iPhone SE (Commit dc92ada):** 532 Unit-Tests grün, 51 Oberflächentests grün, 1 bekannt rot. Alle Katalogbilder angesehen. Auf der letzten Seite des Rückblicks war „Als Video teilen“ auf dem SE abgeschnitten, die Reihe steht jetzt direkt unter der Karte.

**Hochformat (26.12.2026):** Die App ist vorerst auf Hochformat festgelegt, weil im Querformat auf Reise und Tag kaum Platz für den Inhalt blieb. Auch Vollbildfotos drehen sich nicht mehr mit. Der Code für das seitliche Kartenblatt bleibt erhalten. Zurückdrehen: die drei anderen Ausrichtungen in `Album/Info.plist` und `project.yml` wieder eintragen und die Drehtests aus der Versionsgeschichte holen.

**Interaktionen und Platzierung (26.12.2026):** Tage lassen sich auf Reise und Tag seitlich wischen (ab iOS 18, die Leiste bleibt der sichtbare Weg). Die Reise wächst aus ihrer Karte. Die Hauptaktion der Reise ist der nächste Schritt. Entfallen sind doppelte Wege: Fotos und Reisehilfe auf der Reise, „Ort bearbeiten“ unten im Ort und „Ausblenden“ bei Ideen, das für alle galt. Fotos aus dem Album landen beim gewählten Ort. Haptik und Bewegung sind nur im Simulator geprüft, nicht auf einem echten iPhone.

**Letzte Punkte der Nacharbeit (30.12.2026):** `NACHARBEIT-DESIGN.md` ist Punkt für Punkt abgeglichen. Behoben: Apples Logo und Rechtslink stehen sichtbar über dem Kartenblatt, der Standortknopf ist weiß, die Hauptaktion im Album sitzt so hoch wie auf den anderen Tabs, die Zeitkarte wird in der Dämmerung nicht mehr grau, das Schnellmenü hebt sich im Dunkeln ab. Blatt-Titel stehen bei 20 pt in Tinte, die Leiste und das X mit 16 pt Abstand bleiben Systemvorgabe. Text auf verdeckten Ideenkarten war nicht die Ursache der schwankenden Kontrastprüfungen (ausprobiert und zurückgenommen).

**Kontrastprüfungen auf „Ideen“ (30.12.2026):** Die zwei schwankenden Audits messen den Kontrast jetzt wie bei Karte und Reise in einem eigenen Durchgang, bevor die Prüfung die Schrift vergrößert. Vorher suchte sie Elemente, die beim Vergrößern schon verschwunden waren. Beide sind aus `bekannt-rot.txt` ausgetragen.
