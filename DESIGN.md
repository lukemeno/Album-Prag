---
name: Album
description: "Illustrierte Reisen und gemeinsame Ideen für Album"
source: "Album/Native/ReiseStil.swift, Album/Native/TageslichtTheme.swift und Album/Stitch/Stitch.swift"
colors:
  reisen-paper: "#F7F6F4"
  reisen-ink: "#17171D"
  reisen-secondary: "#60606A"
  reisen-link: "#292448"
  paper: "#F7F6F4"
  paper-night: "#050813"
  card: "#FFFFFF"
  card-night: "#111628"
  rule: "#DDDCDA"
  rule-night: "#3C4052"
  ink: "#17171D"
  ink-night: "#F2F2F7"
  ink-soft: "#60606A"
  ink-soft-night: "#B8BBC8"
  selection: "#E9E8E6"
  selection-night: "#343648"
  action: "#292448"
  action-night: "#CCC6FF"
  action-fill: "#17171D"
  action-fill-night: "#3D3A5F"
  on-action: "#FFFFFF"
  on-action-night: "#FFFFFF"
  mat-rose: "#F6C9CF"
  mat-rose-night: "#F6C9CF"
  mat-sky: "#CFE0F5"
  mat-sky-night: "#CFE0F5"
  mat-butter: "#F7E3A6"
  mat-butter-night: "#F7E3A6"
  mat-mint: "#CDEBD9"
  mat-mint-night: "#CDEBD9"
  mat-lilac: "#E3D5F2"
  mat-lilac-night: "#E3D5F2"
typography:
  display: "Inter Bold 34 pt (seitentitel) und 26 pt (titel)"
  place: "Times New Roman 40 pt (ortGross) und 24 pt (ort)"
  body: "Inter 17, 15 und 13 pt (text, neben, klein) mit Dynamic Type"
  code: "SF Pro Medium mit tabellarischen Ziffern"
  button: "Inter Semibold, 17 pt bei Standardgröße"
spacing: [4, 8, 12, 16, 24, 32, 48]
page-margin: 20
rounded:
  stamp: 4
  thumb: 16
  card: 24
  floating: 32
---

# Album · Reisen

Alexander hat am 21.12.2026 die [Reiseübersicht und den offenen Ideenstapel](Design/Album-Reisen.html) als Vorlage bestätigt. Maßgeblich ist sein Screenshot von 15.07 Uhr mit „Reisen“ und „An der Moldau“. Beim normalen Start zeigt Album auch bei nur einer gespeicherten Reise die Übersicht. Die vier Tabs heißen Reise, Ideen, Tag und Album. In der Übersicht öffnen die letzten drei Tabs die zuletzt gewählte Reise im gewünschten Bereich.

Die Reiseübersicht hat 20 pt Seitenrand. Auf dem warmen Papier stehen kräftige Überschriften in Inter mit 36 pt. Die Stadtpanoramen haben ein Seitenverhältnis von 2 zu 1, einen Radius von 26 pt und 14 pt Abstand. Ortsnamen stehen in Times New Roman mit 41 pt. Die Illustrationen für Prag, Porto und Luzern stammen aus der Studie. Paris hat eine eigene Illustration mit Eiffelturm und Seine. Weitere Ziele bekommen vorerst eine neutrale Seelandschaft.

Eine offene Idee füllt eine illustrierte Karte mit Autor, Position im Stapel, Titel, Zitat und Stimmen der Gruppe. Die Richtungsangaben unter der Karte sind Hinweise. Rechts wischen stimmt zu, links lehnt ab, oben legt die Idee für später zurück. VoiceOver bietet dieselben drei Aktionen an der Karte an. Erst nach der letzten Entscheidung erscheint die weiße Abschlusskarte mit „Auswahl öffnen“. Eine aufgeschobene Idee bleibt offen.

## Von der Übersicht bis zum Rückblick

Stand 22.12.2026 · Codex mit Claude Haiku 5.5

Die vier Bereiche teilen [ReiseStil](Album/Native/ReiseStil.swift) und die Farben von [Stitch](Album/Stitch/Stitch.swift). Die Initialen in der Bibliothek öffnen das Profil mit Darstellung, Papierkorb und Konto. In einer Reise führen sie zur Gruppe. Die Ortszeit öffnet bei Bedarf die Vorschau. Die Reiseübersicht bleibt über die Kopfzeile erreichbar.

Im Tab „Reise“ stehen Name und Zeitraum kompakt zwischen Zurück und Reisegruppe. Das einzige große Bild gehört zur Aktivität. Heute steht der nächste unbesuchte Ort oben, an anderen Tagen der erste Halt, auch ohne feste Uhrzeit. Darunter folgen die Tageswahl und der weitere Plan. Zeigt die Karte den ersten Ort, setzt „Danach“ mit dem zweiten fort. Beim Öffnen der Zeitvorschau rückt der Regler vor die Aktivität, damit er beim Wechsel des Ortes unter dem Finger bleibt.

Ein Ortsfoto hat Vorrang. Fehlt es, zeigt derselbe Ort in der Liste, im Plan und im Detail sein Stadtmotiv. Offene Kartenpunkte führen in den Wischstapel. Wer abstimmt, kann die letzte Stimme dort zurücknehmen. Eine Zustimmung ist keine Terminvergabe. Zurück von der Karte führt zum aufrufenden Bereich.

Der Tagesplan öffnet den gewählten Tag. Datum und Reihenfolge lassen sich dort ändern. Im Album steht das erste eigene Foto oder die Stadtillustration auf dem Umschlag. Der Rückblick verwendet die vorhandenen Reiseinhalte.

Im Album steht „Rückblick ansehen“ fest über der Tabbar, neue Fotos kommen über das Plus daneben. Bei sehr großer Schrift dürfen die sichtbaren Beschriftungen kürzer sein. Im leeren Album ist „Erstes Foto hinzufügen“ die feste Aktion. Der letzte Eintrag lässt sich vollständig über die Aktionen scrollen.

Im Tab „Ideen“ bilden Symbol und Zahl eine zentrierte Gruppe mit Abstand zum Rand der Auswahlmarkierung. Bei null offenen Ideen steht das Symbol allein. Ab 100 zeigt der Zähler „99+“, für VoiceOver bleibt die genaue Anzahl erhalten. Auch im schmalen Dock neben dem Plus und bei großer Schrift dürfen sich Symbol, Zähler und Auswahlrand nicht überdecken.

[Entwurf und Zustandsbilder](Design/README.md) · [Umsetzungsplan](PLAN-REDESIGN-TAGESLICHT.md) · [Maschinenlesbare Rollen](.impeccable/design.json) · [Gestaltungsauftrag](.impeccable/surfaces/album.md)

## Ortszeit und Darstellung

[TripCalendar](Album/TripCalendar.swift) verwendet die gespeicherte Reisezone, ersatzweise die aufgelöste Zielzone und zuletzt die Gerätezone. [TripClock und TodaySelection](Album/Native/TodayPresentation.swift) trennen den tatsächlichen Zeitpunkt von der gewählten Vorschau. „Jetzt“ führt zurück. Ist kein Datum festgelegt, zeigt der Kopf „Reisedaten noch offen“.

[TripSolarTimes](Album/Native/TripSolarTimes.swift) legt lokalen Sonnenaufgang und Sonnenuntergang auf die Referenzzeiten 07:36 und 19:12. Dazwischen und bis zu beiden Tagesgrenzen wird die Zeit jeweils linear umgerechnet. Bei fehlenden Sonnenwerten gelten die festen Referenzstunden. Polartag verwendet 13 Uhr, Polarnacht Mitternacht.

**Automatisch** folgt im aktiven Album der Ortszeit und ohne aktive Reise dem System. Das Systemfarbschema wechselt ab einem Dunkelfaktor von 0,64 zu Dunkel und bis einschließlich 0,54 zu Hell. Dazwischen bleibt die letzte Wahl bestehen, beim ersten Aufruf entscheidet 0,59. **Hell** und **Dunkel** setzen den Flächenfaktor auf 0 oder 1. Himmel, Sonne und Akzent bleiben zeitabhängig. Das Menü „Darstellung“ speichert die Wahl pro Gerät in `tageslicht.appearance`. Vorschauen verändern weder die Systemdarstellung noch die gespeicherten Reisedaten.

Die drei Beispielreisen im Testbuild verwenden immer die helle Darstellung der bestätigten Vorlage. Zum Prüfen des Dunkelmodus in einer eigenen Reise unter „Profil“ die Darstellung „Dunkel“ wählen.

## Zeitabhängige Farbwerte

Die Tabelle entspricht `TageslichtPalette.sky` in [TageslichtTheme.swift](Album/Native/TageslichtTheme.swift). Alle Werte sind sRGB. Die Referenzzeiten bezeichnen Positionen im Farbverlauf, die tatsächlichen Ortszeiten variieren. Zwischen zwei Punkten mischt die App die Farbkanäle und den Dunkelfaktor mit `k² × (3 − 2k)`. Nach 23 Uhr schließt der folgende Morgen den Verlauf über Mitternacht.

| Referenz | Himmel oben | Himmel unten | Sonne oder Mond | Rand | Akzent | Dunkelfaktor |
| --- | --- | --- | --- | --- | --- | --- |
| 05:00 | #0B1030 | #2B2260 | #FFB38A | #FF7A59 | #8FA2FF | 1 |
| 06:36 | #3E3F7F | #F2A38C | #FFC69A | #FF7A59 | #FF6F4A | 0,55 |
| 07:36 | #86AEE8 | #FFD5BC | #FFD9A8 | #FF9B5C | #FF6A45 | 0,12 |
| 09:00 | #5EA8FF | #E3F1FF | #FFF1B8 | #FFC94A | #2F5BFF | 0 |
| 13:00 | #3F8FFF | #D4EBFF | #FFF6CC | #FFD34D | #2456FF | 0 |
| 16:30 | #6AA2EA | #FFE3BD | #FFE2A0 | #FFB347 | #2F5BFF | 0 |
| 18:12 | #EE8A5F | #FFD08A | #FFC477 | #FF7A3D | #FF5A36 | 0,08 |
| 19:12 | #5A4A98 | #F08668 | #FF9F7A | #FF5F6D | #FF5E57 | 0,45 |
| 20:24 | #1C2965 | #5B4F9E | #DFE5FF | #AAB6E8 | #8EA2FF | 0,88 |
| 23:00 | #050A1C | #17133A | #DFE5FF | #AAB6E8 | #9AA8FF | 1 |

Die Flächen wechseln bei einem Dunkelfaktor über 0,53 zur hellen Schrift. Für dunkle Schrift bleibt der Mischwert höchstens 0,45, für helle mindestens 0,69. Dadurch bleiben Text und Konturen auch in der Dämmerung lesbar. Die Rollen `ink`, `secondaryInk`, `link`, `success`, `warning`, `outline` und `selection` werden gegen die Flächen berechnet. Auf `accent` steht `actionText`. Im Sonnenbogen dient Material mit 90 Prozent Kartenfarbe als Hintergrund. Bei erhöhter Kontraststufe oder reduzierter Transparenz ist die Tönung deckend.

## Feste Farben und Kontrastmatrix

Die festen Werte aus [Stitch.swift](Album/Stitch/Stitch.swift) gelten unter anderem in Formularen und Systemblättern. Die Angaben im Dateikopf und in der JSON-Datei bilden diese Paare ab. Die Zahlen sind aus den deckenden sRGB-Werten berechnete Kontrastverhältnisse. Schrägstriche trennen Seite und Karte.

| Rolle | Hell | Dunkel | Hell auf Seite / Karte | Dunkel auf Seite / Karte |
| --- | --- | --- | --- | --- |
| Seite | #F7F6F4 | #050813 |  |  |
| Karte | #FFFFFF | #111628 |  |  |
| Text | #17171D | #F2F2F7 | 16,52 / 17,85 | 17,91 / 16,10 |
| Sekundärtext | #60606A | #B8BBC8 | 5,75 / 6,22 | 10,45 / 9,39 |
| Textaktion | #292448 | #CCC6FF | 13,50 / 14,58 | 12,46 / 11,19 |
| Dekorative Linie | #DDDCDA | #3C4052 | 1,27 / 1,37 | 1,95 / 1,75 |
| Auswahlfläche | #E9E8E6 | #343648 |  |  |

Hauptaktionen nutzen die invertierten Rollen für Tinte und Papier. Für weiße Schrift auf der festen Aktionsfläche ergeben sich 17,85 zu 1 auf #17171D und 10,67 zu 1 auf #3D3A5F. Die feine Linie dient nur zur Gliederung. Schrift, Häkchen und Auswahlzustand unterscheiden aktive Elemente.

| Dynamische Prüfung | Hintergrund | Sollwert |
| --- | --- | --- |
| Text, Sekundärtext, Link, Erfolg und Warnung | Seite, Karte, getönte Karte über Schwarz und Weiß | mindestens 4,5 zu 1 |
| Bedeutende Kontur und Auswahl | dieselben vier Flächen | mindestens 3 zu 1 |
| Aktionsschrift | Tagesakzent | mindestens 4,5 zu 1 |
| Text auf Fotos und Himmel | tatsächlich gerenderter Verlauf einschließlich Abdunklung | 4,5 zu 1 für normalen Text, 3 zu 1 für große Schrift |

[TageslichtPaletteTests](AlbumTests/TageslichtPaletteTests.swift) enthält für die ersten drei Zeilen alle 1.440 Minuten in drei Darstellungen. Fotos, Statusleiste und Systemmaterial brauchen eine separate Sichtprüfung und einen UI-Audit.

## Verbindliche Regeln

Stand 25.12.2026. Diese Regeln gelten für jeden neuen oder geänderten Screen. Grundlage sind Apples Human Interface Guidelines, ergänzt um die Abstandsregeln von Material Design 3. Bei Widerspruch gilt Apple, weil Album eine iPhone-App ist. Fluent, Carbon, Atlassian und Ant Design richten sich vor allem an Büro- und Verwaltungssoftware und werden hier nicht verwendet.

| Thema | Regel für Album | Quelle |
| --- | --- | --- |
| Reihenfolge | Das Wichtigste steht oben. Weniger Wichtiges liegt in Menüs, Details oder weiter unten. | [Layout](https://developer.apple.com/design/human-interface-guidelines/layout) |
| Abstand | Nur Werte aus `Stitch.Space`: 4, 8, 12, 16, 24, 32, 48. Dazu 20 pt Seitenrand, 2 pt innerhalb eines Textpaars und 14 pt in der Reiseübersicht. | Album |
| Gruppen | Was zusammengehört, steht enger zusammen als das, was getrennt ist. Gleiche Elemente haben gleiche Abstände, Bildgrößen und Kanten. | [Material 3, Spacing](https://m3.material.io/foundations/layout/grids-spacing/spacing) |
| Knöpfe | Mindestens 44 × 44 pt Trefferfläche. Eine Hauptaktion je Screen, unterschieden durch Stil und nicht durch Größe. Löschen ist nie die Hauptaktion. | [Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons) |
| Gesten | Eine eigene Geste ist nie der einzige Weg. Abstimmen geht per Wischen und im Menü der Karte. | [Gestures](https://developer.apple.com/design/human-interface-guidelines/gestures) |
| Tabbar | Tabs führen nur zu Bereichen und bleiben immer sichtbar und bedienbar. Ein leerer Bereich erklärt, was fehlt. Ausnahme: die bildschirmfüllende Karte, sie führt mit „Zurück“ zurück. | [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars) |
| Blätter | Immer nur ein Blatt zugleich. Herunterwischen schließt. Bei ungesicherten Änderungen fragt die App vorher nach. | [Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets) |
| Rückmeldung | Sie steht nah an dem, was sich geändert hat, und verdeckt weder Titel noch Bedienung. Warnungen gibt es nur vor unerwartetem Verlust. | [Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback) |
| Lesbarkeit | Text bis 17 pt braucht 4,5 zu 1 Kontrast, in Hell und Dunkel. Nichts unter 11 pt. Text wächst mit der Systemschrift auf mindestens 200 Prozent und beachtet „Fetter Text“. | [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility), [Typography](https://developer.apple.com/design/human-interface-guidelines/typography) |

Zwei bewusste Abweichungen von Apple: Speichern steht als breiter Knopf unten statt oben rechts, weil Hauptaktionen in Album unten liegen. Blätter tragen den Titel links und das Schließen rechts.

## Aufbau der Screens

Stand 25.12.2026. Alexander hat die 13 überarbeiteten Screens freigegeben. Sie gelten vor älteren Beschreibungen in diesem Dokument.

| Entscheidung | Regel |
| --- | --- |
| Kopf | Reise, Ideen, Tag und Album teilen `TabHeader`: Zurück, Titel mit Unterzeile, rechts die Gruppe oder eine Textaktion. |
| Hauptaktion | Genau eine je Screen, fest unten. Sie ist immer der nächste sinnvolle Schritt. Auf der Reise: Zeitraum festlegen, offene Ideen abstimmen, auf Tage verteilen, unterwegs „Route“, nach dem letzten Halt Fotos, nach der Reise Rückblick. |
| Platz | Jede Aktion steht je Screen nur einmal. Zeilen zeigen den echten Stand, zum Beispiel „Du bekommst 12,50 €“, statt nur zu erklären, was dahinter liegt. |
| Bewegung | Zeigt, woher etwas kommt und wohin es geht: Der neue Tag kommt aus seiner Kalenderrichtung, die Reise wächst aus ihrer Karte. Mit „Bewegung reduzieren“ nur Überblenden. |
| Haptik | Immer über `Haptik`: Auswahl leise, Ablegen deutlich, Stempel schwer, Gespeichertes als Erfolg. Direkt am Auslöser, nie beim Laden. |
| Plus | Auf allen vier Tabs. Auf der Reise öffnet es eine Spalte über dem Knopf statt eines Fächers, die häufigste Aktion am nächsten zum Daumen. Die Karte hat kein Plus und keine Leiste. |
| Tag | Tagesleiste über der Karte, darunter der Zeitstrang. „Ordnen“ macht aus demselben Screen die Liste mit Ziehgriffen. Einen eigenen Screen „Tag bearbeiten“ gibt es nicht. |
| Besucht | Ein Tippen auf „Besucht“ im Ort, statt Schieben. Rückgängig und die Uhrzeit stehen darunter, die Uhrzeit bleibt auf dem iPhone. |
| Karte | Ein Blatt mit zwei Höhen und der Liste des gewählten Tages. Kein Karussell, kein ganz geschlossenes Blatt. Eine Zeile öffnet die Ortsdetails. |
| Ausgaben | Zuerst der eigene Stand, dann die Liste. Die ganze Zeile öffnet Bearbeiten und Löschen. |
| Nach der Reise | Erst die eigenen Bilder, dann Fotos ergänzen, Tage, Ausgaben und Unterlagen als ruhige Zeilen. |

## Schrift, Abstände und Bedienung

Acht Stile aus `AlbumSchrift` in [Stitch.swift](Album/Stitch/Stitch.swift), verwendet über `.schrift(…)`:

| Stil | Schrift und Ausgangsgröße in pt | Verwendung |
| --- | --- | --- |
| `seitentitel` | Inter 34 fett | Titel eines Bereichs |
| `titel` | Inter 26 fett | Titel eines Blatts |
| `abschnitt` | Inter 20 halbfett | Abschnitt |
| `text` | Inter 17, halbfett für Zeilentitel und Knöpfe | Inhalt und Steuerung |
| `neben` | Inter 15 | Nebentext |
| `klein` | Inter 13 | Zeit, Kategorie, Hinweis |
| `ortGross` | Times New Roman 40 | Ort auf einer Bühne |
| `ort` | Times New Roman 24 | Ort in Karte und Zeile |

Times New Roman steht nur für Orte, Reiseziele und Titel leerer Zustände. Eigene Größen behalten Rückblick, Bordkarte, Dock und der Schriftzug „Album“.

Dynamic Type skaliert über native Textstile und `Font.custom` mit Bezug auf einen Textstil. Bei wenig Platz wechseln Zeilen in eine vertikale Anordnung. Flächenbuttons verwenden zentrierte, mehrzeilige Schrift mit 16 pt seitlich, 12 pt vertikal und mindestens 55 pt Höhe. Symbolknöpfe und Textaktionen brauchen mindestens 44 × 44 pt Trefferfläche.

Die Hauptaktionen eines Screens bleiben beim Scrollen unten mittig erreichbar, direkt über der Tabbar oder dem sicheren unteren Bildschirmrand. Das gilt auch bei kurzen Listen und im leeren Zustand. In der Reiseübersicht stehen „Reise erstellen“ und später „Neue Reise“ an dieser Position. Aktionen zu einzelnen Einträgen bleiben beim jeweiligen Inhalt. Breite Trefferflächen helfen bei der Bedienung mit links und rechts. Flächen und Schrift nehmen ihre Farben immer aus `Stitch` oder `ReiseStil`. Die stufenlose `tageslichtPalette` ist nur für den Himmel sowie Sonne und Akzent im Sonnenbogen da, auch dessen Karte und Text sind fest. Gemischt wird Text in der Dämmerung unlesbar. Die App läuft vorerst nur im Hochformat. Alle Angaben zum Querformat in dieser Datei gelten erst, wenn es wieder freigegeben ist. Bei großer Schrift prüfen, ob der letzte Eintrag vollständig über die Aktionen gescrollt werden kann.

Grundlage sind Apples Empfehlungen zu [Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons) und [adaptivem Layout](https://developer.apple.com/design/human-interface-guidelines/layout). Die Platzierung unten ist eine Entscheidung für Album, inspiriert vom [Praxisbeispiel Sky Guide](https://developer.apple.com/videos/play/meet-with-apple/208/?time=3940).

Die gemeinsame Skala `Stitch.Space` umfasst 4, 8, 12, 16, 24, 32 und 48 pt. Die Stadtpanoramen der Reiseübersicht behalten den Abstand von 14 pt aus der Vorlage. Seitenrand 20 pt, regulärer Innenrand 16 pt. Kleine Vorschauen haben 16 pt Radius, Standardkarten 24, Wallet 26, große Tageslichtkarten 30 und schwebende Flächen 32. Die älteren Schlüsselnamen `stamp` und `thumb` entsprechen `photo` und `small`.

Bei großer Schrift stehen die drei Ideenansichten untereinander. Die Kategorien öffnen sich dann in einem Menü. Der Zähler bezieht sich auf den gewählten Filter, auch bei „Aussortiert“. Im Querformat mit normaler Schrift stehen Kopf und Ideenkarte nebeneinander. Solange unten noch Text verborgen ist, dient ein Wisch nach oben dem Weiterlesen. Die Richtungsangaben unter der Karte bleiben reine Hinweise.

Eingabefelder haben einen bleibenden Namen. Ein Beispiel im leeren Feld soll erklären, was man eintragen kann. „Idee speichern“ und „Änderungen speichern“ benennen die jeweilige Aktion auch für VoiceOver. Der Titel „Neue Ausgabe“ steht in einer eigenen Zeile unter den Aktionen des Blatts.

## Komponenten und Zustände

| Bereich | Verhalten | Bei reduzierter Bewegung |
| --- | --- | --- |
| [Heute](Album/Native/TodayHero.swift) und [Sonnenbogen](Album/Native/TodaySunArc.swift) | Ziel, Tag, Zeit und nächster offener Halt. Ein Tipp auf die Uhr blendet den Bogen ein. Er läuft von 06:00 bis 23:00. Einrasten innerhalb von zehn Minuten, Lösen jenseits von 14 Minuten. Außerhalb des Bogens bleibt die Uhrzeit korrekt. | Direkte Zeitauswahl im Menü und über Bedienelemente. Darstellungswechsel sofort statt Farbwechsel über 0,35 s. |
| [Fokuskarte](Album/Native/TodayFocusCard.swift) und [Besucht](Album/Stitch/VisitedTrack.swift) | Ein Tippen auf „Besucht“ im Ort. Stempel und nächster Halt folgen auf erfolgreiche Speicherung. Bei Fehler bleibt der Halt erreichbar. | Stempel ohne Partikel. |
| [Unterlagen](Album/Native/TodayWalletView.swift) | Eine Karte mit bis zu zwei Stapelkanten. Geöffnet stehen passende Flüge, Unterkunft und Original-PDFs im Scrollfluss. Leere Reise bietet „Unterlagen hinzufügen“. | Sofort auf- und zuklappen. |
| [Dock](Album/Native/TageslichtDock.swift), [Schnellmenü](Album/Native/SchnellMenue.swift) und [Insel](Album/Native/TageslichtIsland.swift) | Reise, Ideen, Tag, Album. Das Dock belegt den unteren sicheren Bereich. Das Menü bündelt Aktionen: antippen oder halten, ziehen und loslassen. Die Insel zeigt Hinweise innerhalb der App, Bestätigungen haben Vorrang vor Sync-Meldungen. | Menü ohne Feder, unmittelbare Auswahl und Hinweise. |
| [Ideen](Album/Native/TageslichtIdeaDeck.swift) | Nur die vordere Karte ist bedienbar. Nach rechts, links oder oben wischen. VoiceOver bietet die drei Aktionen direkt an der Karte an. Rückgängig bleibt als Taste erreichbar. Später gilt für diese Runde. Bei gemeinsamer Zustimmung kann das Match eine Tageswahl anbieten. | Statische Anzeige der letzten Entscheidung ohne Wurf. |
| [Karte](Album/TripMapView.swift) und [Ortsliste](Album/PlacesDrawer.swift) | Auswahl von Ort, Karte und Liste zusammenhalten. Fehlende Koordinaten unterbrechen die Linie. Gehzeit bleibt eine Schätzung. | Route direkt zeigen und Kamerafahrten auslassen. |
| [Album und Rückblick](Album/Native/TripRecapStory.swift) | Ohne Orte oder Fotos entfällt die Story. Titel, Zahlen und Schlusskarte werden bei passender Datenlage durch Höhepunkt und Verbindungen ergänzt. Die Schlusskarte ist eine lokale Vorschau. | Manuell blättern, ebenso bei VoiceOver, ab XX Large und bei kompakter Höhe. |

**Gemeinsame Bausteine, zuerst diese verwenden:**

* `KartenDruck` für jede tippbare Karte mit Bild: Sie gibt beim Drücken leicht nach.
* `LokalesFoto` und `LokaleFotoflaeche` für eigene Fotos. Sie öffnen das Bild verkleinert im Hintergrund. `UIImage(contentsOfFile:)` gehört nicht in eine Ansicht, die scrollt.
* `StudioArtwork(portrait: true)` für hohe Flächen, `ReiseMotiv` für breite. Ein breites Motiv nicht auf Bildschirmhöhe vergrößern, es wird unscharf.
* `StudioCity` ordnet ein Reiseziel seinem Motiv zu. Die Vorlagen der 14 Städte liegen in `Design/Stadtmotive`, `motive.py` und `rendern.js` erzeugen die Bilder neu. Ziele ohne Motiv zeigen eine neutrale Landschaft.
* Fehlt ein Foto, ist die Fläche `ReiseStil.auswahl`, damit sie sich vom Hintergrund abhebt.

Bei fehlenden Daten bleiben Hinzufügen und Rückweg erreichbar. Originale, lokale Fotos und Quellenhinweise haben Vorrang vor Beispielwerten. Bildauswahl, Import, Speichern und Abbrechen müssen bei großer Schrift und eingeblendeter Tastatur erreichbar bleiben. Für jeden Ablauf auch Rückkehr, Offline-Zustand, Schreibfehler und Neustart prüfen.

## Nachweise und Grenzen

[Prüfplan](PLAN-REDESIGN-TAGESLICHT.md) und [Projektfortschritt](PROGRESS.md) trennen Sollzustand und Laufnachweis. Die Referenzbilder stammen aus dem Browser. Für die native Abnahme gehören kleine Geräte, Querformat, maximale Schriftgröße, reduzierte Bewegung, erhöhter Kontrast und Nacht in die Vergleichsreihe. VoiceOver, Kamera, spürbare Haptik und der gemeinsame Ablauf auf zwei iPhones brauchen eigene Gerätenachweise.

## Historische Gestaltungsrichtungen

Auf Kreuzstich und Briefmarke folgte der weiß-grüne Port mit Inter und Lora. Die folgenden Originalnotizen vom 02.10.2026 dokumentieren frühere Quellen, Entscheidungen und damalige Prüfungen.

<details>
<summary>Archiv · Briefmarke, Figma und Bewegungsreferenzen vom 02.10.2026</summary>

### Album · Briefmarke

Historische Quelle war Figma „Album Foundations“ (BvFJ4PzwQXAxhPlrEw73rB) mit Pastellrändern je Kategorie.

Stand: 02.10.2026, Claude-Design in den Hauptstand integriert. Code: `Album/Stitch/Stitch.swift` (der Namensraum heißt aus Verträglichkeit weiter `Stitch`).

### Idee

Die Reise ist ein Briefmarkenalbum: ruhiges Papier, dunkle Tinte, Poststempel-Rot nur für Aktionen. Jeder Ort ist eine Marke mit gezähntem Rand und einem Pastellrand, der seine Kategorie verrät. „Ja“ zu einer Idee heißt frankieren: Ein Poststempel landet auf dem Foto.

Verworfen (aus der Kritik vom 30.09.): Leinenmuster, Kreuzstich-Skyline und -Symbole, 3D-Glocke, Heftstiche, gedrehte Polaroids, mehrere Bildwelten gleichzeitig.

### Farben

| Rolle | Swift | Hell | Dunkel | Regel |
|---|---|---|---|---|
| Seitengrund | `paper` | #F4EFE4 | #1A1714 | überall flach, kein Muster |
| Vertieft | `paperDeep` | #E8DFD0 | #2A2520 | Ticketabschnitt, Platzhalter, schmale Tage |
| Markenweiß | `card` | #FBF8F2 | #25211D | Karten, Marken, Felder |
| Kontur | `rule` | #DDD3C2 | #3E3831 | 1 pt um flache Karten |
| Text | `ink` | #1C1915 | #F2EDE3 | |
| Nebentext | `inkSoft` | #686159 | #B5ACA0 | mindestens 4,6:1 auf Vertieft, 5,3:1 auf Papier |
| Aktion | `red` / `redFill` | #B64532 | #EC8672 / #A63D2C | nur Aktionen und „heute“; 4,7:1 auf Papier, Weiß darauf 5,2:1 |
| Zweite Tinte | `teal` | #3D5C5A | #8DB3AF | besucht, zweite Tagesroute |
| Zierde | `gold` | #C4A574 | #D6BA8A | nie Schrift |

Pastellränder (`Stitch.Mat`) nur als Markenrand, nie für Schrift: Essen & Trinken Rosé, Sehenswert Himmel, Aussicht Butter, Unterkunft Flieder, Shopping Minze, sonst `paperDeep`.

### Schrift

- **Fraunces SemiBold** (`Face.display`, `Face.title`): „Prag“, Abschnittsüberschriften, Bildschirmtitel, Uhrzeiten auf Tickets.
- **Instrument Serif** (`Face.place`): jeder Ortsname.
- **SF Pro**: alles Lesbare und Bedienbare.
- **SF Mono** (`Face.ticket`, `Face.code`): Flugnummern, Strecken, Buchungscodes.
- Alle Stile wachsen mit Dynamic Type (`relativeTo:`). Keine Dachzeilen über Überschriften; die Kategorie steht unter dem Namen.
- Bei Bedienungshilfen wird der Tagesstreifen zu horizontal scrollbaren Tageskarten; Tickettexte umbrechen ohne Kürzung. Die Ideenmarke reserviert mehr Platz für Titel und Quelle.
- Im Editor wandert die Überschrift in den Inhalt und „Abbrechen“/„Speichern“ in zentrierte Flächenknöpfe am unteren Rand. Dekorative Poststempel bleiben feste Illustrationen und sind für VoiceOver ausgeblendet.
- Schriftdateien liegen in `Album/Fonts` mit OFL-Lizenz, registriert über `UIAppFonts` in `project.yml`.

### Bausteine

| Baustein | Wofür |
|---|---|
| `StampFrame` + `StampShape` | Foto als Briefmarke: gezähntes Markenweiß, Pastellrand, Bild |
| `TicketShape` / `TicketRow` / `FlightTicket` | Flug und Hotel als Ticket mit Abschnitt; Flug wächst zur Bordkarte |
| `Postmark` | runder Poststempel: Frankieren, Besucht, leere Zustände, Teilen |
| `PerforationLine` | gepunktete Trennung in Tickets |
| `StitchButton` | Pille 52 hoch; primär Poststempel, sekundär Markenweiß mit Kontur |
| `HeaderIconButton` | runder Symbolknopf 44 |
| `TextActionButton` | leise Textaktion („Tage planen“, „Alle“, „Offen“), mittig und mit mindestens 44 × 44 pt Trefferfläche |
| `SectionTitle` | Fraunces-Überschrift mit optionaler Zahl oder Aktion rechts |
| `PlacesDrawer` | Papierblatt mit vier Rastpunkten; unten in Hochformat, links im Querformat; gemeinsame Pin-/Listenauswahl |

### Bedienung (jeder Knopf hat einen Grund)

- **Toolbar überall:** nur „Idee einwerfen“ (+). Das frühere „Mehr“-Menü ist aufgelöst.
- **Reise:** Kopf mit Personen-Knopf (Teilen), Tagesstreifen 4.–9.10. (gewählter Tag breit mit Foto), Plan des Tages, während der Reise „Als Nächstes“ mit Route, Unterlagen als Tickets („Alle“ öffnet die Unterlagen), Hinweis nur wenn Ideen warten. Nach dem 9.10. öffnet „Erinnerungen ansehen“ die besuchten Orte chronologisch; ihre Fotos verwenden denselben Foto-Stapel und Vollbild-Übergang wie das Ortsdetail. Ohne markierte Besuche führt der leere Zustand direkt zur Karte.
- **Ideen:** Nein / Ja, „Offen“ als Textaktion und als Wischen nach oben, Rückgängig. Abgelehnte holt ein Link im leeren Zustand zurück.
- **Karte:** Briefmarken als Pins, leise gestrichelte Tagesverbindungen und eine rote Hervorhebung für den ausgewählten Tag; „Tage planen“ und „Ordnen“ sind beschriftet statt nur Symbol. Das Ortsblatt hat verborgen, kompakt, halb und breit als vier Rastpunkte: in Hochformat von unten, in Querformat seitlich links. Die kompakte Seitenansicht lässt Filter und Planung weg. Ein Pin markiert seinen Listeneintrag; die Liste übernimmt dessen Auswahl und Kartenausschnitt. Ein verborgener Drawer kehrt als „N Orte“-Kapsel zurück.
- **Ortsdetail:** Route, Besucht (Wisch-Spur), Quelle. Zurücklegen und Löschen nur im Editor.
- **Blätter:** links „Schließen“ (×), rechts die Aktion („Bearbeiten“ / „Speichern“).
- **Teilen:** ein Knopf („Einladung erstellen“ → „Einladung senden“). Abgleich automatisch und per Herunterziehen.
- **Einladen:** Die Einladung nennt Absender, Ziel und Zeitraum und erklärt, was zu tun ist. Eingeladene sehen eine Karte mit dem Stadtmotiv und landen danach bei den Ideen. Nach dem Abstimmen bietet der Abschluss an, Mitreisende abstimmen zu lassen.

### Bewegung

Die kreativen Referenzen liefern Bewegungsmechanik, kein fremdes Branding:

| Referenz | Umsetzung in Album |
|---|---|
| [Raffiki – Schreibmaschinen-Schlitten](https://x.com/raffiki_art/status/2105045064988959021) | Der rote Schlitten folgt der Eingabe im Namensfeld mit leicht unregelmäßiger Feder (`AlbumRoot.swift`). |
| [Finno – Fotokarten](https://x.com/FinnoTaylor/status/2104731442928615929) | `PhotoStack` fächert Fotos auf, führt die oberste Karte am Finger und reiht sie hinten ein; Tippen öffnet das Foto aus derselben Stelle. |
| [Roc – Schlitz und Neudruck](https://x.com/roczhang9673/status/2103123371865276587) | `LetterSlot` schluckt die Einladung erst nach der Zugschwelle; Erfolg druckt die Rückmeldung aus, ein Fehler federt zurück. |
| [60fps – Pill → Card](https://60fps.design) | Ortskapsel und Kartenblatt teilen Form und Titel; die Liste folgt dem Finger unten im Hochformat und links im Querformat. |
| [60fps – Swipe-to-commit](https://60fps.design) | Die Ideenmarke neigt sich mit der Ziehgeschwindigkeit; Ja/Nein füllen den Wischfortschritt, „Offen“ bleibt als eigene klare Aktion erhalten. |
| [60fps – Compact ↔ Expanded Island](https://60fps.design) | `SyncIsland` wächst bei einer neuen gemeinsamen Änderung, blendet den Text nach der Hülle ein und klappt per Tipp oder Zeit wieder zu. |
| [Mobbin – Placify: Memories](https://mobbin.com/flows/2ee14141-fead-4e13-82fb-d00181c7e433) und [5 Minute Journal: Gallery](https://mobbin.com/flows/30c4fa29-41f2-475a-a776-cb27c3296981) | Rückblicke bleiben nach Tagen eingeordnet; ein Foto öffnet aus seiner Position groß und kehrt zur Galerie zurück. Album verbindet das mit dem vorhandenen Fotostapel pro Ort. |

Das sind konkrete Zustandswechsel, keine Dauerdekoration. Bei „Bewegung reduzieren“ wird die Bewegung ersetzt oder weggelassen; Stecknadeln federn bei Auswahl dann nicht.

Wiederverwendete Werte liegen in `Stitch.Motion`: `press` (kurze Druckfeder), `panel` (Feder für Blatt und gemeinsame Hülle), `decisionReturn` (Karte zurück in die Hand) und `reducedFade` (200-ms-Überblendung). A–F behalten ihre eigenen Schwellen und Schrittfolgen, weil sie jeweils eine andere Handlung erklären. Unter „Bewegung reduzieren“ wird die Swipe-Auswahl zur unmittelbaren Zustandsänderung; Foto-/Panelwechsel dürfen kurz überblenden.

### Prüfung

UI-Test `testScreenTour` (mit `TEST_RUNNER_ALBUM_PLAN_STORE=plan-demo`, `TEST_RUNNER_ALBUM_SHOT_DIR`) fährt alle Bildschirme über die neuen Knöpfe ab.

Die vollständige Apple-Accessibility-Prüfung der Reise-, Editor-, Ideen- und Kartenansicht ist mit `ALBUM_RUN_ACCESSIBILITY_AUDITS=1` zuschaltbar. Sie bleibt aus der normalen Suite heraus, weil Xcode die Simulator-Prüfung deutlich verlangsamt und nach einem abgebrochenen Audit eine mehrminütige Gerätediagnose starten kann. System-Misattributionen und konkret vermessene Kontrast-Fehlalarme sind im UI-Test eng begrenzt dokumentiert.

### Button-Typografie

Nutzerpräferenz: zentrierte Beschriftungen, ruhige Schriftgrößen und ausreichend Luft. Flächige Buttons verwenden Subheadline Semibold (15 Punkte Standard), 16 Punkte seitlichen und 12 Punkte vertikalen Innenabstand, mindestens 52 Punkte Höhe. Mehrzeiliger Text ist zentriert und darf den Button vergrößern. Textaktionen haben ebenfalls mittige Beschriftung und eine Mindesttrefferfläche von 44 × 44 Punkten. Dynamic Type bleibt aktiv. Die Besucht-Spur wächst mit der Schriftgröße und kürzt ihren Text nicht.


### Bildauswahl

„Bild wählen“ öffnet ein natives Blatt mit den gemeinsamen Papierfarben, Kartenradien und Abstandstokens. Jede Karte zeigt Foto, zentrierten Subheadline-Titel, optional den Hinweis „Ortszuordnung bitte prüfen“, Urheber und Quelle. Karten verwenden 16 Punkte Innenabstand, die Liste 24 Punkte Abstand; die Quellenaktion hat mindestens 44 Punkte Höhe. „Straßenansicht“ verwendet den gemeinsamen Buttonstil. Die Auswahl wird explizit gespeichert und nach Neustart erhalten.


### UX-Leitlinie des Nutzers

Vollständige zusammenhängende Abläufe entwerfen und prüfen: Auswahl, sichtbarer Inhalt, Navigation und Rückweg bleiben konsistent. Für Karte und Liste gilt: Ein ausgewählter Pin zeigt den zugehörigen Eintrag; die Liste kann vollständig geschlossen und per Geste bewegt werden, damit die Karte frei nutzbar ist. Auswahl und Kontext bleiben beim Wiederöffnen und bei der Rückkehr aus Details erhalten. Einfach, ästhetisch und durchdacht; vertraute Apple-Interaktionen, unmittelbares Feedback, unterbrechbare Bewegungen und Systemkomponenten bevorzugen. Alle Orientierungen, Dynamic Type und reduzierte Bewegung berücksichtigen. Gestaltungsmarke und UI-Verhalten gemeinsam beurteilen.

</details>
