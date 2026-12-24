# Die Miniaturen von Album

Die beiden editierbaren Szenen liegen in [Prague.blend](Prague.blend) und [Luggage.blend](Luggage.blend). Beide entstanden mit Blender 5.2. Die rote Straßenbahn und die Brücke sind Teil einer stilisierten Stadtansicht. Das Gepäck ist ein früherer Entwurf.

## Darstellung

[TravelPoster.swift](../../Album/Native/TravelPoster.swift) zeigt in der Reiseansicht das [illustrierte Reiseplakat](Reiseplakate.md). Die Anordnung der Überschrift, der Reisedaten und der Tageswahl stammt aus dem früheren Miniaturentwurf. Die 3D-Modelle sind noch für Reisemuseum und Reisefilm verfügbar.

[TripWorld.swift](../../Album/Native/TripWorld.swift) lädt für [Prag](../../Album/Prague.usdz) und [Lissabon](../../Album/Lisbon.usdz) eigene Modelle. Für weitere Reiseziele baut Album die Szene lokal aus Landschaftsmotiven oder den gespeicherten Orten auf.

## Neubau ab Projektwurzel

Für eine Änderung an der Geometrie in [miniature.py](miniature.py) erzeugen die folgenden Befehle beide Szenen und die USDZ-Dateien in einem temporären Verzeichnis. Sie ersetzen keine Quelldateien im Projekt.

```sh
blender=/Applications/Blender.app/Contents/MacOS/Blender
for model in Prague Luggage; do
  ALBUM_MODEL="$model" "$blender" -b -t 6 -P Design/Prag/miniature.py
  usdchecker "/tmp/atlas3d/$model.usdz"
done
```

[angles.py](angles.py) nimmt die Kamerafahrt auf. Bereits vorhandene Ansichten in `/tmp/atlas3d/views` werden übersprungen. Für einen neuen Durchlauf die bisherigen Bilder zuerst in einen anderen Ordner verschieben. Wer die Blend-Dateien direkt bearbeitet, kann statt der temporären Dateien die Szenen aus diesem Ordner als Eingabe verwenden.

```sh
for model in Prague Luggage; do
  "$blender" -b "/tmp/atlas3d/$model.blend" -t 6 -P Design/Prag/angles.py
done
```

Nach der Sichtprüfung die Blend-Dateien in diesem Ordner aktualisieren. Nur das Prager Modell gehört in `Album/Prague.usdz`. Die vorgerenderten Drehansichten und das Gepäck liegen im [Archiv](Archiv) außerhalb des App-Targets.
