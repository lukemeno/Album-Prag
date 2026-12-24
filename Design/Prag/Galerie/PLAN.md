# Album Testgalerie · lokale Issue-Entwürfe
1. Originale vergleichen. Alle zehn Gemini-Motive als Referenzen sichern und je eine Szene verlinken. Abnahme per Sichtprüfung mit den Browserbildern.
2. Kulissen und Bedienelemente trennen. Aufbauend auf 1 für jede Szene eigene Geste, Tageswahl, Routenansicht und barrierearme Alternative. Prüfen mit sechs Tagen und reduzierter Bewegung.
3. Galerie isolieren. Eigene Bundle-ID ohne AlbumStore. Simulatorbuild, zehn Aufrufe und Interaktionstest. Keine Änderung der installierten App.

Stand: 10 Originale gesichert. Browser-Serie für Kulissen angefordert. Direkte API 401. Nächster Schritt: SwiftUI und Build.

Priorität geändert. Zuerst 10 Motion-Sheets anhand der angehängten Originale. SwiftUI-Entwurf pausiert, Hero noch offen. Die drei Bereiche Papier, Licht und Grafik bearbeiten getrennte JSON-Dateien.

10 interaktive Design-Sheets fertig. In Sheets mit python3 make.py reproduzierbar. Ausgabe unter ~/Movies/Album-Moodboard/Studien/Album.html. Je drei Bildzustände und Start/Pause in beiden Hälften getestet. Originale in Art. Die zweite Hintergrundserie ist nicht integriert. SwiftUI bis zur Auswahl pausiert.

Zweite Fassung 14.12. Unter Sheets/Atelier erzeugt python3 edition.py die eigenständige Datei ~/Movies/Album-Moodboard/Atelier/Prag.html und zwei Vorschauen. check.py zeigt drei Phasen, interactions.py erzeugt Tests für html_preview. 10 Gestentests bei 390 px bestanden, mit kontrollierter Animationszeit. Originalbilder mit gezeichneten Ebenen. Keine native Umsetzung.

Native Galerie gestartet. Eigenständiges XcodeGen-Projekt, Sources/Gallery.swift und Artwork.swift. Drei Szenengruppen werden parallel implementiert. Gemini in Chrome erneut öffnen, Layer prüfen, dann Simulator und Signatur.
14.12. Nur noch T3-Code-Browser für Gemini. SwiftUI-Szenen integriert, State und Scrollbereiche korrigiert. Build und Ebenen in Arbeit.
Simulatorbuild erfolgreich mit 40 lokal maskierten Kulissen und 12 Detailbildern aus den Originalen. Google fordert Bestätigung im T3-Browser. Xcode meldet No Accounts und kein Profil für de.album.prag.galerie. Testlauf in Arbeit.
14.12. Zwei erfolgreiche Durchläufe auf Album Design, letzter Lauf mit Ortsprüfung aller zehn Karten nach Tageswechsel. Unsignierter Release-Build und Simulatorbuild erfolgreich. Ausgabe unter ~/Movies/Album-Moodboard/Nativ. Spezialgesten manuell offen. Google-Identitätsbestätigung im T3-Browser und eigenes Signierprofil fehlen weiterhin.
