# Album · Wenn noch etwas fehlt

Stand 22.12.2026 · Designprüfung und Vorschlag für die native iPhone-App

## Leitidee

**Nur die fehlende Information erklären, die den nächsten Schritt wirklich verhindert.** Eine Reise ohne Datum ist eine gültige Sammlung. Ein freier Nachmittag kann Absicht sein. Ein Album ohne Fotos kann bereits besuchte Orte enthalten. Im Idealfall verschwindet mit dem ersten echten Eintrag genau ein Hinweis und der Rest der Ansicht bleibt an seinem Platz.

## Was andere Apps machen

Zehn iOS-Ansichten in Mobbin gesichtet, darunter eine gefüllte Vergleichsansicht. Die folgenden Beispiele sind die relevantesten für Album.

| Beobachtung | Übertragung |
| --- | --- |
| [Airbnb](https://mobbin.com/screens/b308bcbd-b29f-4a6f-bcaa-06f7d3b72121?utm_source=codex&utm_medium=ai-assistant&utm_source_platform=mcp) zeigt über den Tabs eine Erklärung mit einer Startaktion. [Expedia](https://mobbin.com/screens/7abc4046-27f5-4b14-a480-3df0ea2ea95b?utm_source=codex&utm_medium=ai-assistant&utm_source_platform=mcp) trennt neue Reise und bestehende Buchung. | Unten „Reise erstellen“ und ein ruhiger zweiter Weg für Eingeladene. Keine konkurrierende Beispielreise. |
| [ClassPass](https://mobbin.com/screens/43ab9ec3-6da6-42cd-9acf-b264346a8d01?utm_source=codex&utm_medium=ai-assistant&utm_source_platform=mcp) lässt den Kalender sichtbar und erklärt die leere Auswahl lokal. | Den gewählten Tag erhalten. Bei einem freien Tag nur den Abschnitt für die Route ersetzen. |
| [Retro](https://mobbin.com/screens/f4058582-92c7-4220-bbfb-fc8657811d54?utm_source=codex&utm_medium=ai-assistant&utm_source_platform=mcp) behält Titelbild und Mitglieder eines geteilten Albums. Erst darunter wird das Fehlen von Fotos erklärt. | Bereits besuchte Orte sind vollwertige Erinnerungen. Der Fotoimport bleibt direkt erreichbar. |
| [Citi Bike](https://mobbin.com/screens/0fef0258-9b2f-4546-81fa-228fee209f73?utm_source=codex&utm_medium=ai-assistant&utm_source_platform=mcp) erklärt die leere Historie ohne zusätzliche Aufgabe. [Instagram](https://mobbin.com/screens/80306b92-d892-42b0-a4cc-502716366b58?utm_source=codex&utm_medium=ai-assistant&utm_source_platform=mcp) erklärt, wodurch gespeicherte Inhalte erscheinen. | Für Papierkorb und aussortierte Ideen genügt ein Satz. Keine Aufforderung, absichtlich etwas zu löschen. |
| [Canva](https://mobbin.com/screens/0993528f-a5a7-48a0-b1f9-8079eb782f9e?utm_source=codex&utm_medium=ai-assistant&utm_source_platform=mcp) beschränkt den Hinweis auf den leeren Ordnerbereich. | Bei leerem Filter, leeren Dokumenten oder einer fehlenden Bildvorschau bleibt der übrige Bildschirm benutzbar. |

[Apple HIG zu Texten in Apps](https://developer.apple.com/design/human-interface-guidelines/writing) empfiehlt bei leeren Ansichten Orientierung und einen sinnvollen nächsten Schritt. Auch ein erledigter Stapel verdient eine eigene Rückmeldung. Für Album folgen daraus drei Größen.

* **Ganze Ansicht** nur beim ersten Start oder wenn die gesamte Aufgabe blockiert ist. Eine ruhige Illustration ohne erfundene Reisedaten, eine kurze Überschrift, höchstens zwei Zeilen Erklärung bei Standardschrift.
* **Ein Abschnitt** bei schon vorhandener Reise. Stadt, Datum, Personen und gespeicherte Inhalte bleiben sichtbar, soweit vorhanden. Höchstens ein hervorgehobener Hinweis je Ansicht.
* **Eine Zeile oder gar nichts** bei optionalen Angaben. Fehlende Preise, Gehzeiten, Bilder oder Beschreibungen erzeugen keine eigenen Karten. Null ist nur als echter Messwert sinnvoll.

## Reihenfolge bei widersprüchlichen Zuständen

1. Reisezustand zuerst klären. Beim Laden ohne lokale Daten kurz neutral bleiben. Bei langem Warten „Reise wird geladen …“. Keine erfundenen Orte oder blinkenden Muster.
2. Sind lokale Daten da, bleiben sie auch bei Netzproblemen sichtbar. Ein Hinweis zur Synchronisierung genügt. Aussagen wie „Gesichert“ erst nach bestätigtem Schreiben.
3. Ohne lesbare Daten bei Fehler oder fehlendem Zugriff die Ursache nennen. „Erneut versuchen“ bei Netzfehler, „Zu den Reisen“ bei entzogenem Zugriff. Niemals zum Neuanlegen auffordern, solange der Bestand unbekannt ist.
4. Bei echtem Bestand erst Filter, fehlende Koordinaten und offene Stimmen prüfen. Zwischen „keine Treffer“, „nichts mehr zu bewerten“ und „noch keine Idee“ unterscheiden.
5. Nur nach bestätigtem Leerstand die Einstiegshilfe zeigen. Beim Löschen des letzten Eintrags im aktuellen Kontext bleiben. Eine Rücknahme bleibt sichtbar, solange sie möglich ist.

## Rundgang und konkrete Änderungen

**Prüfumfang.** Zwei erfolgreiche UI-Testläufe mit getrennten leeren Testkonten im deutschen Debug-Simulator auf dem iPhone SE. Zehn Screenshots von Start, Erstellung, Reise und Tag jeweils mit und ohne Datum, Ideen, Album, Fotoauswahl und Karte. Die weiteren Zustände unten sind aus den SwiftUI-Ansichten abgeleitet. Die Tests prüfen die Navigation. Die visuellen Befunde stammen aus der Sichtprüfung der Screenshots. Geräteberechtigungen, geteilte Live-Reisen, Release und Netzfehler wurden nicht durchgespielt.

### 1 · Einstieg und Reisen

| Fall und Befund | Vorschlag |
| --- | --- |
| Start ohne Reise. Debug zeigt Prag, Release hat schon ein neutrales Seemotiv. „Noch keine Reise“ wiederholt die leere Liste. | „Wohin geht’s?“ und „Sammle Orte für deine erste Reise. Das Datum kann offenbleiben.“ Unten „Reise erstellen“. Beispiele nur im Testbuild. Keine fremde Stadt als scheinbar eigene Reise. |
| Ohne kopierten Link ist „Einsetzen“ grau. | „Einladung öffnen“ erklärt den direkten Weg über den erhaltenen Link und bietet dort das bewusste Einsetzen an. Ungültig, abgelaufen und offline getrennt behandeln, sofern die Antwort das unterscheidet. |
| Neue Reise. „Wohin geht’s?“ zweimal, voreingestellte fünf Tage im Cover, Speichern oben inaktiv. | Sichtbares Feld „Reiseziel“, Beispiel „z. B. Paris“. Vorschau erst mit Ziel. Zeitraum standardmäßig offen als zu testende Variante. Unten „Reise erstellen“ über der Tastatur. Bei fehlendem Ziel am Feld erklären, was fehlt. |
| Reise ohne Datum. Unmittelbar nach „Weiß ich noch nicht“ fragt die App „Wann fahrt ihr?“, dazu drei Aktionen und ein Plus. | „Zeitraum offen ›“ im Kopf. „Was möchtest du in Paris sehen?“ und unten „Idee hinzufügen“, sekundär „Einladen“. Bei unbekanntem Ziel „Was möchtest du sehen?“. Extras über das Menü zugänglich halten. Sobald Inhalte da sind, diese zuerst zeigen. |
| Mit Datum, keine Stopps. „Noch nichts geplant“ über Unterlagen, Einladung und Extras. | Ist die ganze Reise leer, einmal zum Sammeln einladen. Für einen einzelnen freien Tag nur „Heute ist frei“ oder „Dienstag ist frei“. Keine zweite leere Karte für Unterlagen. Bei vorhandenem Stopp steht die nächste Aktivität ganz oben. |
| Keine Mitreisenden, kein eigener Name, leere Profilfelder. | Allein „du“, ab zwei Personen „ihr“. Initialen nur aus echten Namen. Einladung als Option, keine leeren Avatare. Erst beim Teilen erklären, wofür der Name sichtbar wird. |
| Papierkorb leer oder Reise lokal nicht lesbar. | Leeren Papierkorb im Profil ausblenden oder „Hier findest du entfernte Reisen.“ Nicht lesbare Reise in der Liste erhalten und den passenden Wiederherstellungsweg anbieten. |

Code · `Album/Native/TripLibraryView.swift:113`, `Album/TripLibrary.swift:375`, `Album/Native/AlbumExperienceViews.swift:388–477`.

### 2 · Ideen, Sammlung und Suche

| Fall und Befund | Vorschlag |
| --- | --- |
| Zwei Varianten für die erste Idee. Im Simulator steckt die Aktion mitten in der Illustration mit Textkarte. | Ein gemeinsamer Einstieg „Was willst du dir merken?“ mit „Ort hinzufügen“ unten. „Orte entdecken“ sekundär. „Sammlung“ bleibt oben für Links und Notizen. Wischhinweise erst auf einer echten Karte. |
| Nur vertagt, alles angesehen oder alle abgelehnt. | „Für später aufgehoben“ mit „Ideen ansehen“, wenn ausschließlich vertagt. Sonst „Alle Ideen angesehen“ mit „Auswahl öffnen“ und Rücknahme nur nach echter letzter Entscheidung. Kein neuer Einsteigerhinweis nach dem letzten Wisch. |
| Andere haben noch nicht abgestimmt. | „Du hast abgestimmt.“ Nur bei bekannter offener Stimme ergänzen, wer noch fehlt. Keine vermeintliche Einigung. Das Badge zählt nur eigene offene Entscheidungen. |
| Leere Kategorie, leere Ablage oder keine Übereinstimmung. | „Keine Ideen in dieser Kategorie“ mit „Alle anzeigen“. In der Ablage „Hier findest du aussortierte Ideen.“ Bei fehlender Einigung Auswahl erneut öffnen. |
| Sammlung leer, Beitrag ohne Bild, Ort oder Kommentare. | „Hier ist Platz für Links und Notizen.“ mit „Beitrag hinzufügen“. Bei fehlender Vorschau Domain oder Text erhalten. Verknüpfungen erst zeigen, wenn vorhanden. Zum ersten Kommentar reicht das Eingabefeld. |
| Ortssuche und Entdecken. | Vor Eingabe ein echtes Beispiel im Feld. Bei null lokalen Treffern „Auch außerhalb von Paris suchen“. Bei leeren Themenfiltern „Themen ändern“. Fehlende Bildfreigabe getrennt von null Orten behandeln. Bei Ausfall manuelles Anlegen ermöglichen. |

Code · `Album/Native/NativeIdeasView.swift:137,342,400,514`, `Album/CollectionViews.swift`, `Album/PlaceEditor.swift:222,968`, `Album/Native/DiscoveryView.swift:107,159,221`.

### 3 · Tagesplan und Karte

| Fall und Befund | Vorschlag |
| --- | --- |
| Kein Datum. Das Motiv führt zu einer Karte, obwohl noch keine Route existiert. | „Wann geht’s los?“ nur hier im Tagesplan. „Mit einem Zeitraum kannst du Orte auf die Tage verteilen.“ Unten „Zeitraum festlegen“, sekundär „Zu den Ideen“. Illustration ohne irreführendes Vergrößern. |
| Tag ohne Stopps. Auf dem SE ist am unteren Rand zunächst nur ein schwarzer Streifen der Aktion sichtbar. „Ort ergänzen“ öffnet Ideen. | Datumsauswahl erhalten. „Der Tag ist frei“. Eine vollständig sichtbare Aktion über den Tabs. „Ort hinzufügen“ öffnet direkt den Editor mit gewähltem Tag. „Aus Ideen wählen“ öffnet bei verfügbaren Orten die Planung. |
| Keine offenen Karten, aber bereits akzeptierte Orte. Die Reiseansicht prüft für den nächsten Schritt den Eingang. | Zuerst für diesen Tag einplanbare Orte prüfen, dann offene Abstimmungen, zuletzt Neuanlage. Freie Tage nach bewusster Entfernung des letzten Stopps nicht automatisch füllen. |
| Karte ohne Orte. Die Aufnahme für Paris zeigt Norddeutschland. Die Zielsuche arbeitet asynchron. | Bestätigte Zielregion zeigen. Solange sie fehlt, neutraler Platzhalter. Bei Fehlschlag „Paris konnte nicht auf der Karte angezeigt werden“ mit „Erneut versuchen“. Prüfen, ob der falsche Ausschnitt nur beim Laden erscheint. Manuelles Verschieben respektieren. |
| Orte existieren, aber ohne Tag, ohne Position oder durch Filter verborgen. | „Noch keinem Tag zugeordnet“ mit Planung, „Position fehlt“ mit Ortsbearbeitung oder „Keine Orte für diesen Filter“ mit Zurücksetzen. Liste ohne Koordinaten weiter benutzbar. Suche und Filter erst bei sinnvollem Bestand. |

Code · `Album/Native/StudioTag.swift:53,122,175,193`, `Album/TripMapView.swift:461–481`, `Album/PlacesDrawer.swift:340,465,607`.

### 4 · Album und Fotos

| Fall und Befund | Vorschlag |
| --- | --- |
| Keine Fotos und keine besuchten Orte. „Karte öffnen“ führt in eine zweite leere Ansicht. | Stadtmotiv einmal, „Platz für Erinnerungen“ und „Hier erscheinen deine Fotos und besuchten Orte nach Reisetag.“ „Erstes Foto hinzufügen“ unten beibehalten. Karte nur bei darstellbaren Orten. |
| Orte ohne Fotos, Fotos ohne Ort oder Datum. | Besuchte Orte nach Tag zeigen, ohne leere Fotokacheln. Unzugeordnete Bilder unter „Ohne Ort“ oder „Ohne Datum“. Zuordnung nachträglich ermöglichen. Keine erfundenen Zeitpunkte. |
| Erstes Foto. Im zweiten Schritt erscheinen Motiv und zwei mittige Aktionen erneut. | Kurzes Auswahlblatt unten mit „Foto aufnehmen“ und „Aus Mediathek wählen“. Bei Einzelreise „Dein erstes Foto“. Sichtbarkeit vor dem Teilen erklären. Bei fehlender Kamera direkt zur Mediathek. |
| Zugriff verweigert, Import fehlgeschlagen oder Original fehlt. | Nur bei verweigerter Berechtigung „Einstellungen öffnen“. Alternative Quelle erhalten. Fehlgeschlagene Bilder einzeln erneut laden. Bei Abbruch ohne Warnung zurück. |
| Rückblick noch nicht möglich oder letzter Inhalt gelöscht. | Kein grauer Abspielknopf und keine künstliche Mindestanzahl. Vorhandene Abspielbedingung verwenden. Sobald möglich „Rückblick ansehen“ und „Kamera und Fotos“ unten. Beim Löschen des letzten Fotos auf verbliebene Orte zurückfallen. |

Code · `Album/Stitch/TripMemoriesView.swift:83,191,244`, `Album/NativeTravelExtras.swift:427–534`, `Album/Native/TripRecapStory.swift`.

### 5 · Weitere Werkzeuge und Systemzustände

| Bereich | Vorschlag |
| --- | --- |
| Unterlagen und Tagesübersicht | „Noch kein Flug“ und „Noch keine Unterkunft“ durch einen Einstieg „Tickets, Buchungen und PDFs an einem Ort“ mit „Unterlage hinzufügen“ ersetzen. Bei Bahnreisen keine Fluglücke. Im Tagesüberblick nur vorhandene relevante Unterlagen. |
| PDF ohne erkannten Text oder ohne Original | „Keine Angaben erkannt“ mit manueller Eingabe. Original weiter öffnen, sofern vorhanden. Fehlende Datei gesondert kennzeichnen, vorhandene Buchungsdaten behalten. |
| Ausgaben und Ausgleich | „Erste Ausgabe eintragen“ ohne Summen und Aufteilung. Eine Person sieht Kosten ohne Schuldenliste. „Alles ausgeglichen“ nur nach erfassten Ausgaben und bestätigtem Nullsaldo. |
| Reisehilfe, Chat und Vorlieben | Ohne Verlauf eine konkrete Beispielfrage passend zur Reise. Ohne Reiseplan keine Aussagen zu „deiner nächsten Station“. Ohne Vorlieben kurz das Merken erklären. Bei Fehler Eingabe erhalten. |
| Freigabe und Konto | Bei fehlender Anmeldung die betroffene Funktion erklären. Lokale Reise weiter nutzbar lassen. Fehlgeschlagener Beitritt ist keine neue leere Reise. Bei Kontolöschung unbekannte Anzahl eigener Gruppenreisen nie als null darstellen. |
| Fehlende Metadaten | Keine leeren Trennpunkte, Uhrzeiten, Standarddauer oder Sterne ausgeben. Stadtillustration nur als Reisemotiv, kein falsches Ortsfoto. Bei unbekanntem Ziel neutrales Seemotiv. |

Code · `Album/TripDocumentsView.swift:20–43,169`, `Album/Native/TodayWalletView.swift`, `Album/NativeTravelExtras.swift:101`, `Album/AssistantView.swift:42,348`, `Album/SupabaseSync.swift`, `Album/Native/AccountDeletionView.swift`, `Album/Design.swift:60`.

## Umsetzung als vier Arbeitspakete

Entwürfe für Linear, noch nicht angelegt.

1. **P0 · Zustände und erster Schritt.** Laden, Fehler, Bestand und echte Leere trennen. Bibliothek, Erstellung und Reise umstellen. Abnahme mit frischem Speicher, Einladung, bestehender Offline-Reise und „Weiß ich noch nicht“. Nach Speichern ist das Datum optional und nur eine Hauptaktion sichtbar.
2. **P0 · Tag und Karte.** Aufbauend auf 1 den ausgewählten Tag an den Editor übergeben, vorhandene Ideen berücksichtigen und Kartenstart absichern. Test mit null, einem und mehreren Orten, langsamer Zielauflösung und ohne Netz. Kein fremder Kartenausschnitt, keine verdeckte Aktion.
3. **P1 · Ideen und Erinnerungen.** Mit den Zuständen aus 1 die doppelten Einstiege zusammenführen, Sammlung, Fotoauswahl und Rückblick abstimmen. Test vom ersten bis zum letzten Wisch, Rücknahme, erstem Foto, Abbruch, Löschung sowie nur besuchten Orten.
4. **P1 · Nebenansichten und Regression.** Gemeinsame Hinweise in Unterlagen, Ausgaben, Hilfe und Profil nutzen. Fehler und leere Filter bei vorhandenem Bestand prüfen. Nach 2 und 3 alle Übergänge im kleinen und großen Format dokumentieren.

### Gemeinsame Abnahme

* Außenabstand 20 pt und bestehende Schriftstile verwenden. Große Stadtbilder mit Serifentitel für echte Reisen reservieren. Keine Stapel gleichartiger leerer Karten.
* Primäraktion unten mittig mit dem vorhandenen sicheren Abstand über dem Dock oder der Tastatur. Kein zusätzliches Plus für denselben Vorgang. Mindestens 44 pt Trefferfläche. Bei großer Schrift Illustration zuerst verkleinern, Text umbrechen und Inhalt scrollbar halten.
* iPhone SE und großes iPhone, helle und dunkle Darstellung, größte Bedienungshilfenschrift, VoiceOver und reduzierte Bewegung. Auf einem echten Gerät mit links und rechts prüfen. Letzter Eintrag vollständig erreichbar, kein Badge unter der Auswahlfläche.
* Jeweils null → eins → mehrere → null, allein → eingeladen → gemeinsam, offline → verbunden und Filter setzen → lösen. Keine doppelte Erklärung, kein kurz aufblitzender Erststart, kein Sprung zum falschen Tag.
* Kurztest mit Paaren und Freundesgruppen. Ohne Hilfestellung eine Reise ohne Datum anlegen, einen Link merken, einen gewählten Ort einplanen und ein erstes Foto hinzufügen. Beobachten, ob Einladungen und die Option zum Offenlassen gefunden werden.
