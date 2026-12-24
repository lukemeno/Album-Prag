# Reisewelten in Album

Die iPhone-App verwendet dieselben Reisen, Ortsdaten und Erinnerungen wie das Reiseplakat. Die Auswahl unter der Palette bleibt lokal erhalten. In der Reise öffnet „…“ die vier neuen Werkzeuge.

## Miniatur

- Das Ziel, ersatzweise der Reisetitel, bestimmt die Landschaft. Prag und Lissabon laden die beigefügten Blender-Modelle. Paris, Japan, Island, Küsten, Berge und weitere Städte werden als stilisierte Szenen aus SceneKit-Geometrie zusammengesetzt. Für andere Ziele setzt Album bis zu zwölf gespeicherte Orte mit Koordinaten zu einem kleinen Stadtviertel zusammen. Geplante Stopps haben Vorrang. Ein Weg verbindet sie in Tagesreihenfolge. Die Abstände werden an die Insel angepasst, dicht beieinanderliegende Orte auseinandergerückt. Die Gebäude sind frei nach Kategorie gestaltet. Die Häuser im Hintergrund sind Dekoration. Die Wege zeigen die Reihenfolge, keine begehbare Route. Ohne Koordinaten bestimmen Zielname und Hinweise aus aufgenommenen Orten das Motiv.
- Die Tageszeit folgt der Reisezeitzone, dann der Wetterzeitzone und sonst dem Gerät. Eine hinterlegte Flugverbindung fügt ein Flugzeug hinzu. Bis zu sieben Markierungen zeigen vorrangig besuchte Orte und Favoriten. Die Koordinaten beeinflussen ihre Reihenfolge. Die 3D-Ansicht listet auch weitere Orte. Ein Tipp auf eine Markierung oder auf ein Gebäude des eigenen Stadtviertels zeigt die lokalen Erinnerungen und den Weg zum Ortseintrag.
- Alle Szenen lassen sich als Bild teilen. Bei vorhandenen USDZ-Dateien lässt sich auch das Grundmodell exportieren. Das Reisemuseum in der Bibliothek erzeugt aus den lokal verfügbaren Reisen Jahreskarten. Eine Reise zählt im Jahr ihres Beginns, sobald sie angefangen hat.

## Unterwegs

- Das heutige Programm, lokal vorhandene PDFs, Treffpunkte und die Miniatur funktionieren offline. Die Gehzeit ist eine Schätzung aus der Luftlinie. Die Standortabfrage startet auf ausdrücklichen Wunsch. Die Umgebungssuche braucht Apple Karten und eine Verbindung.
- Im Reiseordner unter „Wetter am Reiseziel“ gilt die Entscheidung für alle Reisen. Das Wetter ist anfangs ausgeschaltet. „Wetter einschalten“ aktiviert die Vorhersage, „Ausschalten“ beendet die Abfragen. Die persönliche Debug-Version fragt nach eigener Zustimmung Apple nach dem Ziel und [Open-Meteo](https://open-meteo.com/en/terms) mit auf zwei Dezimalstellen gerundeten Zielkoordinaten nach dem Wetter. Falls Apple den Ort nicht findet, erhält Open-Meteo den Zielnamen für die Ortssuche. Dieser Zugang ist für nicht kommerzielle Nutzung vorgesehen. Die Release-Version verwendet Apple WeatherKit und fragt unabhängig von der Debug-Version nach Zustimmung. Die Wetterabfrage nutzt keinen Gerätestandort. Bei fehlender Verbindung bleiben Plan und Miniatur verfügbar. Vorschläge zu Regen, Schließzeiten und Abflug ändern den Tagesplan erst nach Übernahme.
- Die Live-Aktivität startet nach Bestätigung. Sie kann Reisetitel, Stopp, Gehzeit und Treffpunkt zeigen. Das Öffnen von Reiseunterlagen führt zurück in die App. Nach einer Stunde ohne Aktualisierung markiert die Anzeige ihren Inhalt als veraltet. Es gibt keine Hintergrundortung und keinen Push-Dienst.

## Ideen und Rückblick

- „Ideen erkennen“ nimmt Text, Links und Screenshots an. Vision erkennt Schrift lokal. Für die Ortssuche werden Namenskandidaten an die vorhandene Ortssuche übergeben. Anbieter können die Vorschau von Social-Media-Links einschränken. Dann helfen eine Bildunterschrift oder ein Screenshot. Ein Video wird über einen Link nicht heruntergeladen oder analysiert.
- „Travel Match“ sortiert vorhandene Stimmen lokal. Unter „Gäste“ lassen sich Einladungen über den [eingerichteten Abstimmungsdienst](TRAVEL-MATCH.md) erstellen und widerrufen. Ergebnisse werden manuell aktualisiert. Eine Empfehlung wird erst auf Wunsch übernommen.
- „Reisefilm“ exportiert die ausgewählten Fotos und Videos chronologisch als Hochkant-MP4 mit 30 Bildern pro Sekunde. Unter „Gestaltung“ → „Ton“ kannst du die lokal erzeugte Musik vorhören oder den Film stumm exportieren. Bei Videos mit Ton stehen zusätzlich „Originalton“ und „Beides“ zur Verfügung. Beim Mischen wird die Musik unter dem Originalton automatisch leiser. Maximal 40 Clips, davon bis zu fünf Videos mit je sechs Sekunden. Das iPhone rendert im Vordergrund. Vor dem Schließen über das Teilen-Menü sichern. Miniatur, Route und Bildunterschriften lassen sich abwählen.

## Prüfung vor der Veröffentlichung

| Bereich | Prüfschritt | Erfolgskriterium |
|---|---|---|
| Apple | WeatherKit für die App-ID freischalten, Profil und Widget-Erweiterung signieren | Auf einem iPhone Temperatur und Quellenhinweis, Live-Aktivität mit Deep Link, Reisewechsel und Widerruf prüfen |
| Teilen | App-Gruppe beider Targets auf dem Gerät prüfen | Ein aus Fotos geteiltes Bild landet nur im richtigen Album und erst nach Auswahl in den Ideen |
| Gäste | Einladung auf dem Gerät teilen und im Browser öffnen | Mit zwei Browsern abstimmen, widerrufen und Gewinner übernehmen |
| Medien | Hochkantvideo mit Drehmetadaten und 40 Clips bei 1080p prüfen | Ausrichtung, Abbruch, Speicherverbrauch und Teilen auf echter Hardware prüfen |
| Store | Zwei Varianten auf derselben Geräteklasse mit identischen Texten vergleichen | A beginnt mit Miniatur und Museum, B mit Gruppenentscheidungen und Unterwegsmodus. Als Hauptwert die Installationen je Produktseitenaufruf auswerten. Vor Veröffentlichung aktuelle Größen und Metadaten in App Store Connect prüfen. |

Für Änderungen an Targets, Berechtigungen und Plist-Werten ist `project.yml` maßgeblich. Anschließend `xcodegen generate` und das Schema `Album` bauen.


## Langtest für die Videoausgabe

Der optionale Simulator-Test `TripWorldTests/testFullHDExportAtClipLimitWithRotatedVideo` braucht eine lokale Videodatei. Diese Befehle erzeugen ein zweifarbiges Testsignal mit 733 Hz und drehen es nur über die Metadaten.

```sh
dir=$(mktemp -d)
ffmpeg -v error -f lavfi -i "color=0xE44C35:size=1280x720:rate=30:duration=2.8" -f lavfi -i "sine=frequency=733:duration=2.8:sample_rate=48000" -vf "drawbox=x=640:y=0:w=640:h=720:color=0x1589C9:t=fill" -c:v libx264 -pix_fmt yuv420p -c:a aac -b:a 128k "$dir/horizontal.mp4"
ffmpeg -v error -display_rotation:v:0 90 -i "$dir/horizontal.mp4" -codec copy "$dir/portrait.mp4"
printf '%s\n' "$dir/portrait.mp4"
```

Den ausgegebenen absoluten Pfad als `ALBUM_PORTRAIT_VIDEO_QA` im Testprozess setzen. Der Test exportiert 35 Fotos und fünf Videoclips als 1080 × 1920 mit gemischtem Ton und prüft bei jedem Clip oben Blau und unten Rot. Das Ergebnis liegt als MP4 im Testbericht.
