# Album · zwei Kollektionen mit je zehn nativen Studien

In Xcode AlbumGalerie.xcodeproj öffnen, das Schema AlbumGalerie und einen iPhone-Simulator wählen. Über die Weltkugel wechselst du zwischen Prag und der Amalfiküste oder suchst mit Apple Karten nach einer Stadt oder Region. Die Suche verwendet nahe Sehenswürdigkeiten als Beispielhalte und zeigt eine Karte des Ziels. Alle Studien verwenden den gewählten Ortsnamen, die passenden Halte und deren Kartenpositionen.

Der Kalender zeigt einen Beispielzeitraum vom 4. bis 9. Oktober. Die Galerie hat eine eigene Bundle-ID und einen separaten Zustand. Beim Verlassen einer Studie wird deren Zustand verworfen. Die Kartenlinie verbindet die drei Halte direkt.

Oben links geht es zur Galerie. Über den Schalter oben wechselst du zwischen beiden Kollektionen.

## Edition II

Die Galerie startet mit diesen zehn Varianten. Oben rechts öffnest du die Karte zum ausgewählten Halt. Die Illustrationen stammen aus den vorhandenen Stadtmotiven. Bei gesuchten Zielen übernimmt Apple Karten den Bildbereich.

| Studie | Ausprobieren |
| --- | --- |
| Abendrot | Über das Panorama zum nächsten Tag wischen und einen Halt als besucht markieren. |
| Grand Hôtel | Das Bogenfenster zur Seite schieben. Der goldene Schlüssel wandert zum neuen Datum. |
| Kontaktbogen | Den Filmstreifen nach links ziehen, um den nächsten Halt einzurasten. |
| Herbarium | Über den Blütenkranz wischen oder einen Halt wählen, um das Aquarell näher zu sehen. |
| Vinyl | Die Platte nach links streichen. Jeder Halt ist ein Titel, jede Seite von A bis F ein Tag. |
| Fächer | Über die Falten streichen und auf dem gewünschten Datum loslassen. |
| Luftpost | Die Briefmarke zur Seite ziehen und besuchte Orte auf der Karte darunter abhaken. |
| Meridian | Ein Symbol antippen. Die Nadel zeigt die Richtung vom ersten Halt, die Anzeige die Luftlinie. |
| Prisma | Über die drei Bildausschnitte streichen. Der gewählte Ausschnitt öffnet sich. |
| Blaue Stunde | Den Regler vom Sonnenlicht in die Nacht ziehen. Die drei Lichtstimmungen wählen die Halte des Tages. |

## Originale

Das Foto oben rechts öffnet die Originalvorlage mit einer kurzen Anleitung.

| Studie | Ausprobieren |
| --- | --- |
| 01 Fahrkarten | Den Abschnitt rechts der Lochung nach rechts ziehen. Ein Tipp auf den Besuchsstempel macht das rückgängig. |
| 02 Nachtzug | Die nächste Ziffer der Fallblattanzeige nach unten ziehen. |
| 03 Riso-Atlas | Das Farbband über die Halte ziehen und auf den Versatz im Druck achten. |
| 04 Papiertheater | Das zweite Billett nach links ziehen. Der Bühnenaufsteller für den zweiten Halt fährt hoch. |
| 05 Scrapbook | Den Abzug auf die 6 ziehen. Ein Tipp löst ihn wieder. |
| 06 Aquarell | Den Farbtropfen von der ersten zur zweiten Zeile führen. |
| 07 Lichtwechsel | Die Linse entlang des Sonnenbogens ziehen und Licht und Haltestelle vergleichen. |
| 08 Liniennetz | Den weißen Kern bis zur Kurve ziehen und loslassen. |
| 09 Reisepass | An der rechten Papierecke nach links blättern. Links beginnt der Rückweg. |
| 10 Sternenkarte | Den Messingring über die Skala ziehen. Weiter unten liegt die Sternroute. |

## Bildmaterial

`Art` enthält die zehn Gemini-Entwürfe. `Scenes` enthält die Prager Stadtansichten. Für Papiertheater liegen in `Scenes/Gemini/04` vier generative Ebenen mit rekonstruiertem Hintergrund. Der Brückenturm gehört zur Brücke. Skyline, Brücke und Vordergrund verschieben sich beim Wechsel des Halts unterschiedlich weit.

`Tools/Plates.swift` übernimmt vorhandene Gemini-Ebenen aus `Scenes/Gemini/<Motivnummer>`. Für die übrigen Motive erzeugt das Skript vier angenäherte Masken mit Überstand aus der jeweiligen Stadtansicht. Die zwölf ausgeschnittenen Details stammen aus den Entwürfen. Die Amalfiküste verwendet ein eigenes Motiv.

## Reproduktion

Mit XcodeGen, installiertem iOS-Simulator und Swift läuft der lokale Test über `SIMULATOR_ID=<UDID> Tools/check.zsh`. Er erzeugt die Ebenen und Vorschaubilder, kontrolliert die Deckung, schreibt das Xcode-Projekt und startet die Simulatorprüfungen. Diese decken den Tageswechsel und die Kartenroute der Originale mit beiden Beispielreisen und der Edition II in Prag ab. Für ausgewählte Spezialgesten gibt es separate Tests.
