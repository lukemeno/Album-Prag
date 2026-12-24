# Album – aktueller Einstieg, 20.10.2026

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

## 11.12.2026 – Reisealbum, Gestaltung
- Album iOS, Basis `7ffac92`, Worktree `t3-3662e0d0-2ad2cf49b839c516`. Gemeinsame Farben und Schriften in Stitch, illustrierter Einstieg und Buchrücken in TripLibraryView, Titelbild und Aktionsleiste in AlbumExperienceViews/Root. Keine Datenänderung.
- iPhone 17 Simulator, Schema Album. Erster Build erfolgreich. Erste Aufnahmen während des Kaltstarts schwarz, nach dem Laden Einstieg und Prag geprüft. Aktionsknopf überdeckte den Tagesstreifen; jetzt neben der Tab-Leiste, mit Ausblendverlauf am unteren Rand. Destruktive Knöpfe behalten Rot (`Stitch.destructiveFill`).
- 12.12.2026: Build grün. UI-Tests `testFanOpensExpenseEntryAndCanReturn`, `testHoldAndDragFromFabToExpenseEntry`, `testEmptyLibraryCreateCancelAndSwitchTrips` grün (letzterer erst nach getrenntem Accessibility-Label für „NOCH KEINE REISE“). Einstieg, Bibliothek und Prag im Simulator (hell) geprüft.
- Offen: volle UI-Suite nicht erneut gelaufen; Dunkelmodus nur für Prag geprüft; nicht committet.

## 12.12.2026 – Reisealbum, zweiter Entwurf
- Basis `7ffac92`, gleicher Worktree. Nach Planprüfung und Integration der drei Teilaufgaben ist der zweite Entwurf in Album iOS umgesetzt. `JournalCover.swift`, `TripLibraryView.swift` und `TripLibrary.swift` nutzen interaktive Fotoabzüge, lokale Titelbilder und eine gezeichnete Landschaft bei fehlendem Foto. Keine Änderung am Speicherschema. Neue Dateien auch im Xcode-Projekt registriert.
- `AlbumExperienceRoot.swift`, `AlbumExperienceViews.swift` und Stitch verwenden warme neutrale Flächen, ein wischbares Reisefoto, eine beim Scrollen kompaktere Navigation, eine Tagesauswahl und einen beweglichen Ideenstapel. „Bewegung reduzieren“ im Code berücksichtigt. Auf dem iPhone-17-Simulator mit Beispieldaten Einstieg, Prag, Reisetag und Ideen aufgenommen, Prag und Ideen auch im Dunkelmodus.
- `build-for-testing` erfolgreich. Im ersten Prüflauf 25 Bibliothekstests inklusive `LibraryCoverTests` sowie sechs UI-Tests grün (Reisewechsel, Daten, Karte, Aktionsmenü, Tabs). Die veraltete Kalenderprüfung in `AlbumUITests.swift` schlug fehl. Sie prüft nun den ausgewählten Montag und dessen Bedienungshilfen-Wert „Noch offen“. Wiederholung für den Reisetag sowie Erinnerungen/Karte grün.
- Bei knappem Plattenplatz weiteren UI-Lauf abgebrochen. Anschließend den Wert für reduzierte Bewegung vor der Scrollanimation ausgelesen und `JournalCover.swift` erfolgreich gegen das gebaute Album-Modul typgeprüft. Die gezielte Wiederholung mit dem vorhandenen Test-Build für Tabs, Abbrechen, Anlegen und Wechsel samt Neustart war erfolgreich. Bibliothek mit zwei Reisen ohne Fotos im Dunkelmodus geprüft. Offen bleiben ein kompletter Neubau nach der letzten Typprüfung, die gesamte Testsuite und „Bewegung reduzieren“ auf dem Gerät.

## 12.12.2026 – Reiseplakate
- Basis `7ffac92`, Worktree Album-Prag, Schema Album. Entwurf mit zwei eigenen Druckmotiven (Prag und Amalfiküste), Kalender und Fotoauswahl. Claude gestaltet den Ideenstapel, Grok die Bibliothek. Vorhandene Änderungen bleiben erhalten.
- Die drei Arbeiten sind integriert. Der erste Build benötigte eine explizite Rückgabe der Ersatzlandschaft. Der korrigierte Build war erfolgreich. Beim Prüfen mit Beispielreisen wurden Bildplätze ohne Vorschau und ein teilweise verdeckter Knopf an leeren Tagen sichtbar. Die Titelauswahl überspringt reine Seitenlinks. Neben dem Tagesdatum öffnet eine Glühbirne das Formular für eine Idee.

## 12.12.2026 – Fünf Reisestile
- Basis `7ffac92`, Worktree Album-Prag, Schema Album, iPhone 17 mit iOS 27.0 im Simulator. Die Palette der Reiseübersicht öffnet Reiseplakat, Miniatur, Kino, Tagebuch und Fahrplan. Die Stilwahl bleibt lokal gespeichert. Das Datum, die Reise und alle Fachansichten werden geteilt. Implementierung in `AlbumExperienceViews.swift`, `TripStyles.swift`, `TransitTrip.swift`, `CollageTrip.swift`, `JournalCover.swift` und den gemeinsamen Stitch-Komponenten. Claude hat Tagebuch, Fahrplan und Ideenstapel gestaltet, Grok die Bibliothek.
- Zwei eigene Blender-Szenen unter `Design/Prag`. Je 72 Ansichten für die Drehgeste in `Turntables.bundle` und zwei mit `usdchecker` erfolgreich geprüfte USDZ-Dateien. Die Modelle werden lokal geladen.
- `build-for-testing` grün. 25 Bibliothekstests und drei UI-Tests erfolgreich, darunter `testTripStyleSwitchKeepsSelectedDay`, Tagesdokumente sowie Anlegen und Wechsel mit Neustart. Anschließend die leere Tageszeile kompakter gesetzt und erneut erfolgreich gebaut. Die gesamte Suite und ein physisches Gerät sind offen.
- Der zusätzliche Simulator-Durchlauf mit Beispieldaten hat alle fünf Stile, Datumswechsel und beide Entscheidungen im Ideenstapel ausgeführt. Quick Look zeigte im Simulator nur Dateiinfos. Daher rendert die Würfeltaste jetzt das USDZ in SceneKit mit eigener Kamera und Beleuchtung. Bis zum ersten Frame bleibt die gerenderte Miniatur sichtbar. Abschließender Test-Build und separater UI-Durchlauf mit Öffnen, Zoomtaste, Drehen, Zurücksetzen und Schließen waren erfolgreich. Prag wurde visuell geprüft, das Koffermodell per Import und in den gerenderten Ansichten. Der geschnittene Simulatorfilm und der interaktive Vergleich liegen unter `~/Movies/Album-5-Stile`.

## 13.12.2026 – Bedienung von Miniatur und Reiseplakat
- Miniatur als Vorgabe ohne gespeicherte Wahl. Drehung mit unterbrechbarem Ausrollen, gemeinsame Tagesleiste, horizontale Geste über dem Tagesinhalt, native Zoomübergänge ab iOS 18 und abgestimmte Flächen für beide Stile. Betroffen sind TripStyles, AlbumExperienceRoot/Views, JournalCover, Stitch/Chrome, PlaceEditor und TripMapView.
- Erste Build-Vorbereitung scheiterte am unvollständigen Rive-Cache. Rive 6.27.0 unter /tmp/AlbumPoster3662 mit passender SHA-256 wiederhergestellt. Build für Tests bestanden. 26 Tests in LibraryCoverTests und TripLibraryTests bestanden, einschließlich des neuen Tests für den Richtungswechsel. Separater UI-Test auf dem iPhone 17 im Simulator bestanden. Er prüft Tagwechsel durch Wischen in beiden Stilen, öffnet Tagespläne und 3D-Ansicht und zeigt die Ortsdetails im Ideenstapel. Aufnahme unter ~/Movies/Album-Gesten/Album.mp4. Haptik und Geschwindigkeit auf echter Hardware bleiben offen.

## 13.12.2026 – Reisewelten
- TripWorld, TripStyles, TripConditions, AlbumLive, Shared/TripActivity, projektweite WeatherKit-Konfiguration und Lissabon-Modell im ersten Test-Build geprüft. TripMuseum, Travel Match und Reisefilm sind angelegt. Gastdienst und WeatherKit noch nicht produktiv aktiviert.
- Navigation, Live-Aktivität, Wettervorschläge, 3D-Ansicht und Reisebibliothek sind verbunden. Claude entwickelte Travel Match und TripFilm. Grok entwickelte AdventureView und MagicImport. Die App-Gruppe nimmt Bilder an. Die App wartet mit der Übernahme eines Screenshots bis zur Bestätigung. Siehe REISEWELTEN.md und TRAVEL-MATCH.md für Funktionen und Aktivierung.
- Behoben wurden unter anderem die verdeckte Miniatur im Film, Gastgewinner ohne gespeicherten Ort, fehlende Argumentnamen, Zugriff auf den Store außerhalb des Main Actors sowie die Erkennung einzelner zusammengesetzter Ortsnamen. Zwei fehlerhafte Testvoraussetzungen zur Reihenfolge und zum Menü wurden berichtigt.
- XcodeGen, Build für Tests und Xcode-Tests am iPhone 17 mit iOS 27.0 erfolgreich. 391 Unit-Tests, davon 383 bestanden und acht opt-in-Prüfungen übersprungen (Live-Dienste, echte PDF und geschützte Altdaten). Vier UI-Tests bestanden. Separater Durchlauf mit acht isolierten Reisebeispielen einschließlich Jahreskarte und Wechsel nach Lissabon bestanden. Deno 14 Tests und temporäre PostgreSQL-Prüfungen für Travel Match erfolgreich.
- Ausgabe in ~/Movies/Album-Reisewelten mit Album.html, Prag.mp4, zwei lokalen Store-Entwürfen und einer statisch generierten Gastseite. Kein Deployment, keine Store-Veröffentlichung. Offene Schritte sind der Betrieb der Gästeseite und der Funktion, die WeatherKit-Freischaltung sowie die Prüfung auf physischer Hardware.

## 13.12.2026 – Betrieb und persönliche iPhone-Version
- Nur die Migration 20261213100000 in einer Transaktion gegen das Album-Projekt geprüft und eingespielt. Vier Tabellen mit RLS, kein direkter Lesezugriff für anonyme Clients. Edge Function travel-match ausgerollt. GitHub Pages im vorhandenen öffentlichen Album-Repository aktiviert, gh-pages enthält nur index.html und .nojekyll. HTTPS-Antwort identisch mit der generierten Seite. Endpunkt, GitHub-URL und CORS in Projekt und Funktion verdrahtet. Isolierter produktiver Test mit zwei Gaststimmen, Änderung, Adressausblendung, Ergebnis, Widerruf und Bereinigung erfolgreich.
- Xcode hat die Bereitstellung mit WeatherKit auf dem persönlichen Apple-Team abgelehnt. Debug nutzt ein eigenes signiertes Profil und den optionalen Wetterdienst Open-Meteo. Release behält die WeatherKit-Berechtigung. Erste WLAN-Verbindung zum iPhone 15 Pro wurde vom Gerät zurückgesetzt. Nächste Schritte sind die integrierten Tests, Ton und Geometrie, finaler Build und erneute Geräteprüfung.
- Der App-Client hat die echte Vorhersage für Prag und die komplette Abstimmung einschließlich Widerruf auf dem Simulator geprüft. Der einzige mit eigener Testkennung angelegte anonyme Benutzer wurde danach entfernt. Weitere Prüfung mit einem simulierten Verbindungsabbruch ergänzt, 15 Deno-Tests bestanden. Falls das lokale Sichern der Einladung misslingt, versucht die App vor dem Teilen den Widerruf.
- Grok hat die Projektion, die Gebäude und acht Randfalltests für gespeicherte Orte geliefert. Bei unbekannten Städten haben Koordinaten jetzt Vorrang vor Stichworten wie Hafen. Die Gebäude sind antippbar. Die hintere Dächerreihe ist dekorativ. Claude hat lokale Musik, Originalton, Mischung, stummen Export, Vorschau und Audiotests geliefert. Ein Testfilm mit 35 Fotos und fünf Videos brachte eine schwarze Fläche durch Drehung um einen negativen Bildursprung ans Licht. Der Renderer korrigiert die Transformation und öffnet Videodecoder erst bei Bedarf. Der erneute Export in 1080 × 1920 mit AAC prüfte die korrekten Farbhälften aller fünf Clips und die Dauer beider Spuren. Der Prag-Film liegt mit Stereoton in ~/Movies/Album-Reisewelten/Prag-mit-Ton.mp4.
- Xcode-Testlauf mit 415 Unit-Tests, 405 bestanden und 10 Opt-ins übersprungen (davon zwei live separat bestanden). Beim UI-Test auf dem iPhone 17 ließen sich die Live-Aktivität starten und beenden, der Import und die Film- und Museum-Navigation öffnen. Der Wetter-Schalter, die Tageswahl bei Regen und die alte Share-QA brauchten Nacharbeit. Bei überlappenden Builds war die Xcode-Datenbank kurz belegt, sequenzieller Wiederholungsbuild erfolgreich.
- Das iPhone 15 Pro ist wieder erreichbar, Installation als Update gelungen. Automatischer Start bisher durch iOS mit Hinweis auf Entwicklervertrauen, Signatur oder Berechtigungen abgelehnt. codesign, Zertifikatszuordnung, Geräte-ID und Berechtigungen gegen alle drei Profile geprüft. Nutzer auf die Bestätigung am Gerät hingewiesen.
- Abschlussprüfung auf iPhone 17 / iOS 27 im Simulator. Die Wetterzustimmung wird an einer Stelle verwaltet. Einschalten, Temperaturanzeige und Ausschalten funktionieren. Die Tagesauswahl steht auf dem Reiseplakat auch bei Regen vor dem Hinweis. 36 gezielte Unit-Tests erneut bestanden. Alle sieben ausgewählten UI-Tests bestanden in zwei Durchläufen, einschließlich Stilwechsel sowie Abbruch, Speichern und genau einem Eintrag nach Neustart über das iOS-Teilen-Menü. 15 Deno-Tests, SQL-Prüfungen und git diff --check erfolgreich.
- Abschließender iOS-Debug-Build signiert. Profil, Zertifikate, Berechtigungen und entpackte IPA für App und beide Erweiterungen verifiziert. iPhone 15 Pro aktualisiert, iOS lehnt den Start weiterhin ab. Das persönliche Profil läuft am 20.12.2026 ab. Die lokale Ausgabe in ~/Movies/Album-Reisewelten enthält Album.ipa, Prag-mit-Ton.mp4 und Welten/world-Hamburg-Route.png. Release mit WeatherKit ohne Signatur gebaut. Kein Store-Upload. Offen bleiben Freigabe und Prüfung am realen iPhone sowie die WeatherKit-Berechtigung für ein unterstütztes Apple-Team.

## 13.12.2026 · Reisevorschlag und Tagesplan
- Referenzen aus Mobbin, Wanderlog, Apple und X gesichtet. Tagesplan, DayPlanPreview, Assistent und Entdecken überarbeitet. Gemeinsame Bausteine für Tageswahl, Bildabzüge, Routendarstellung und Karte in Album/Native/ItineraryKit.swift. Der Hauptscreen bleibt erhalten.
- Simulator-Build für Tests erfolgreich. Nächster Schritt ist die Prüfung von Abbruch, Übernahme, Umplanung, Lesbarkeit und Darstellung mit echten App-Komponenten im isolierten Testalbum.
- Simulatorfeedback umgesetzt. Der Einstieg „Entdecken“ lag im Ideenstapel teilweise hinter dem Dock und steht jetzt zusammen mit Import und Matches oben. Tages- und Entwurfsansicht waren im UI-Test gleichzeitig erreichbar, daher wird die darunterliegende Ansicht bei offenen Blättern aus dem Bedienungshilfenbaum ausgeblendet. In „Unterwegs“ zeigt der Umplanungsvorschlag den nächsten Halt. Quellen und Gestaltungsentscheidungen in REISEPLAN-DESIGN.md.
- Die erste Runde mit Assistent, Kartenauswahl, Abbruch, Übernahme und Neustart bestand. Nach Verlegung des Einstiegs bestanden auch Entdecken mit Neustart, Schnellfrage und Import mit Unterwegsmodus. Anschließend den Zeitstreifen auf der Karte verkleinert und den Entwurf sofort lokal verfügbar gemacht. Später eintreffende Öffnungszeiten aktualisieren nur passende Zeitpläne ohne Ortswechsel. 408 Unit-Tests erfolgreich, 11 optionale Tests übersprungen. Signierte Debug-IPA für das registrierte iPhone 15 Pro erzeugt und verifiziert. Laufende Abschlussprüfung mit Simulatoraufzeichnung.
- Abschlussprüfung auf iPhone 17 mit iOS 27 im Simulator. Alle acht unterschiedlichen UI-Szenarien in den gezielten Läufen bestanden, davon fünf im letzten Durchlauf zusammen mit der Unit-Suite. Geprüft sind auch ein leerer Tag mit erster Idee, die gespeicherte Verschiebung nach Neustart und der Chatverlauf. Signatur und Profile der entpackten App und beider Erweiterungen geprüft. Unter ~/Movies/Album-Reiseplan liegen Album.ipa, der 25 Sekunden lange Zusammenschnitt der Simulatoraufnahme Reisevorschlag.mp4 und die Testbilder. Kein Geräteupdate oder Store-Upload in diesem Schritt. git diff --check erfolgreich.

## 13.12.2026 · Miniatur im Stil des Reiseplakats
- Referenzbilder und aktuelle SwiftUI-Pfade abgeglichen. Der Aufbau der Miniatur mit mittigem Titel, Datum, Motiv, Tageswahl, Tagesinhalt und Mitreisenden wird für beide Motive verwendet. Reisestil, gewählter Tag und persönliche Daten bleiben erhalten. Nächste Schritte sind die gemeinsame Darstellung, der Abgleich der Folgeansichten und die Simulatorprüfung.
- Gemeinsamer Aufbau für Miniatur und Reiseplakat in TripStyles.swift, AlbumExperienceViews.swift und JournalCover.swift. Die aktive Reise lässt sich direkt zwischen 3D und Druckmotiv wechseln. Eigener Tag- und Nachthimmel, eine Sonne bzw. ein Mond, Drehung und unveränderte Vollansicht. Tagesplan, Assistent und Entdecken verwenden die Druckfarben und Schriften. Die Systemzeit im Modell folgt der Reiseuhr.
- Simulator-Build erfolgreich. Die Prüfung von Routenvorschlag, Karte, Änderung, Abbruch und Übernahme nach Neustart bestand. Weitere Prüfungen zu Stilauswahl, Tageswahl und Gerätepaket laufen.
- Abschlussprüfung im iPhone-17-Simulator. Alle drei UI-Tests bestanden. Neuer Test prüft Wechsel zwischen Miniatur, Reiseplakat, Titelfoto und zurück, konstante Höhe des Reiseplan-Einstiegs (Toleranz 2 pt), Wochentag und Übernahme in die Tagesansicht. Auch der bestehende Wechsel durch alle fünf Stile und die Bearbeitung einer Route bis zum Neustart sind grün. Originalaufnahmen und geprüfte, signierte Debug-IPA liegen in ~/Movies/Album-Plakat. Profile bis 20.12.2026 gültig. Kein Installieren auf einem physischen Gerät. git diff --check erfolgreich.

## 13.12.2026 · Eine Reiseansicht für alle Alben
- Die drehbare 3D-Miniatur im Reiseplakatstil ist die einzige Reiseansicht. Die Stilauswahl, der Motivwechsel im Reisekopf und die separaten Varianten sind aus dem App-Target entfernt. Bestehende Stilwerte werden ignoriert. Fotos, Bibliothek, Vollbild und Tageswahl bleiben erhalten.
- MiniatureTrip.swift, AlbumExperienceViews.swift, AlbumExperienceRoot.swift und die angebundenen Ansichten vereinfacht, Projekt neu generiert. NativePrototypeUITests prüft nun den Einstieg mit einem alten Stilwert, Vollbild und die Tageswahl. Nächster Schritt ist die Abnahme von Simulator und Gerätepaket.
- Die nicht mehr verwendete Gepäckszene und ihre 72 Ansichten (2,9 MB) liegen jetzt unter Design/Prag/Archiv. Die für die Miniatur benötigten Modelle für Prag und Lissabon sowie die 72 Prager Ansichten sind im signierten Paket enthalten.
- Abnahme auf iPhone 17 im Simulator mit iOS 27. Alle 14 Unit-Tests und beide UI-Tests bestanden. Der alte Wert „transit“ startet die Miniatur ohne Stilknöpfe. Drehung, Vollbild, Tagesauswahl sowie Routenvorschlag bis zum Neustart geprüft. Neue Aufnahmen in ~/Movies/Album-Plakat.
- Gerätebuild erfolgreich. Die neue Debug-IPA in ~/Movies/Album-Plakat/Album.ipa wurde entpackt und auf Signaturen, Berechtigungen, Profile und entfernte Varianten geprüft. Gültig bis 20.12.2026. Keine Installation auf dem physischen iPhone.

## 13.12.2026 · Korrektur der Reiseansicht
- Maßgeblich sind die Anordnung der früheren Miniatur und die Illustration des Reiseplakats. In TravelPoster.swift stehen Titel und Reisedaten mittig über dem Reiseplan. Die Reiseansicht hat keine drehbare Szene, keinen Würfel und keine Modellsteuerung mehr. Die Drehansichten sind in Design/Prag/Archiv. Film und Museum bleiben eigenständige Funktionen.
- JournalCover.swift erkennt Ortsnamen mit Länderzusätzen. ItineraryKit.swift verwendet bei fehlenden Fotos das Plakat. Die UI-Tests für die frühere Miniatur wurden umgestellt. Als Nächstes folgen die Sichtprüfung beider Layoutgrößen und der signierte Build.
- Die Textur des Plakathimmels reicht nun hinter Titel und Zeitraum. Der Bildausschnitt orientiert sich am unteren Papierrand. Im Simulator wurden Prag vor und während der Reise und die Amalfiküste mit längerem Titel geprüft. Der erste kompakte Ausschnitt legte den Zeitraum über die Skyline, die korrigierte Fassung hält die Schrift frei.
- Alle 14 Unit- und 2 UI-Tests bestanden. Die UI-Prüfung umfasst die Position von Titel, Datum und Reiseplan, den roten Straßenbahnstreifen im Screenshot, die Abwesenheit früherer Bedienelemente, die Tageswahl und die Einstiege in Travel Match, Film und Museum.
- Gerätebuild erfolgreich. Die geprüfte neue IPA liegt unter ~/Movies/Album-Plakat/Album-Reiseplakat.ipa. Signaturen der App und beider Erweiterungen geprüft, gültig bis 20.12.2026. Keine Installation auf dem physischen Gerät. Die Bilder Reiseplakat.png, Unterwegs.png und Amalfikueste.png zeigen den aktuellen Stand. Die früheren Dateien Album.ipa und Miniatur.png zeigen den vorherigen Entwurf.

## 14.12.2026 · Native Galerie für mehrere Reiseziele

- Die separate SwiftUI-Galerie unter Design/Prag/Galerie verwendet Prag, die Amalfiküste oder über Apple Karten gefundene Ziele. Alle zehn Varianten haben für beide Beispielreisen den Tageswechsel und die Kartenroute bestanden.
- Die zehn nachgereichten Gemini-Stadtansichten sind in Scenes. Der lokale Generator maskiert vier Ebenen je Motiv. Die Deckungsprüfung war für alle zehn Motive erfolgreich. Verdeckte Bildteile bleiben offen. Das aktive geschäftliche Chrome-Profil leitete den verlinkten Gemini-Chat auf die Startseite um.
- Fahrkarten, Datumsring, Papiertheater, Reisepass und die vier Druckgesten verwenden vorübergehenden Gestenzustand. Der angeheftete Scrapbook-Abzug behält beim Tageswechsel denselben Ort. Kartenmarkierungen nennen ihre Orte in den Bedienungshilfen.
- Alle zehn Spezialgesten im Simulator geprüft. Die Sonnenlinse reagierte anfangs nicht auf Ziehen. Mit einer ortsfesten Grifffläche bestätigte der Nachtest den Wechsel von 9 auf 18 Uhr und zurück. Simulator und unsignierter Gerätebuild gebaut. Aktualisierte Archive liegen unter ~/Movies/Album-Moodboard/Nativ/Mehrere-Reiseziele.

## 14.12.2026 · Gemini-Ebenen für Papiertheater

- Die vier gelieferten Originale sind unter Design/Prag/Galerie/Scenes/Gemini/04 abgelegt. Drei PNGs mit Alphakanal und ein deckender Hintergrund, jeweils 2.000 × 1.500. Die Galerie verwendet daraus vier Ebenen in 1.280 × 960. Die übrigen neun Motivsätze sind bytegleich zum vorherigen Export.
- Der Brückenturm liegt in Skyline und Brücke. Beide behalten vorerst dieselbe Verschiebung. Für unabhängig bewegliche Ebenen muss nur die Skyline hinter dem Turm rekonstruiert werden. Die Deckungsprüfung war für alle zehn Motive erfolgreich.
- Die korrigierte Skyline enthält rekonstruierte Fassaden und einen Alphakanal. Der Turm liegt nur noch auf der Brücke. Papiertheater verwendet getrennte Verschiebungen für Skyline, Brücke und Vordergrund. Sichtvergleich im Ruhezustand und bei getrenntem Ebenenversatz um 30 Pixel ohne doppelte Turmkontur.

## 14.12.2026 · Galerie Edition II

- Die separate Galerie erhält eine zweite Kollektion mit zehn nativen Entwürfen aus den vorhandenen Stadtmotiven. Auswahl und Kartenansicht in Sources/Gallery.swift, neue Entwürfe in Edition.swift, PrintEdition.swift, Objects.swift und Spectrum.swift.
- Die Entwürfe verwenden den gewählten Ort und dieselben sechs Beispieltage. Die Galerie startet mit Edition II. Originale bleibt über den Schalter erreichbar. Nativ.md beschreibt die Gesten.
- Nach dem ersten Test wurden die Bilder direkt aus dem App-Bundle geladen, die Vorschaubilder von den Eingaben getrennt und überlappende Tippflächen am Fächer korrigiert. Alle zehn Varianten bestanden den UI-Test für Tageswahl, Haltauswahl und Karte in Prag. Der unsignierte iOS-Build war erfolgreich.
- Sichtprüfung der zehn Simulatoraufnahmen abgeschlossen. Der separate Amalfiküsten-Test lief nach einem Zeitlimit im Einzeltest erfolgreich durch, einschließlich Filmstreifen, Karte mit Amalfi und Wechsel zu Originale. Geprüfte ZIP-Dateien liegen unter ~/Movies/Album-Moodboard/Nativ/Edition-II.
