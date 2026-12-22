# Album: verbindliche Projektzuordnung

Stand: 20.10.2026. Nach Abgleich beider Repositories ist die bestehende, funktionsfähige SwiftUI-App die Entwicklungsbasis. Das separate W0-Gerüst bleibt erhalten und wird nicht parallel zur Hauptapp ausgebaut.

## Hauptprojekt: hier weiterarbeiten

- Arbeitsordner: dieses Repository Album-Prag.
- Xcode-Projekt: [Album.xcodeproj](Album.xcodeproj), Schema **Album**.
- App-Einstieg: `Album/AlbumApp.swift` → `AlbumExperienceRoot`.
- Enthält Home, Tagesplan, Ideen, MapKit, Gruppe, Unterlagen, Reisekosten, Erinnerungen, Assistent und Bogen-Menü sowie die bestehende lokale Speicherung und Supabase-Anbindung.
- Am 21.12.2026 wurde [Reisen](Design/Album-Reisen.html) als Gestaltung gewählt. [DESIGN.md](DESIGN.md) beschreibt den aktuellen Stand. [ReiseStil](Album/Native/ReiseStil.swift) und [Stitch](Album/Stitch/Stitch.swift) enthalten die gemeinsamen Farben, Schriften, Ortsbilder und Bedienelemente. Der Einstieg führt zur Reiseübersicht, das Dock zu Reise, Ideen, Tag und Album.
- Ziel ist die kostenlose Veröffentlichung im App Store. Der [Abschlussplan](PLAN-RELEASE-V1.md) und die jüngsten Einträge in [PROGRESS.md](PROGRESS.md) halten Reihenfolge und Fortschritt fest. Der Reise-Pass folgt später.
- Prüfstand: [NATIVE-PORT.md](NATIVE-PORT.md), [QA-BACKEND-CLIENTS.md](QA-BACKEND-CLIENTS.md), letzte Checkpoints in [PROGRESS.md](PROGRESS.md). Vor dieser Zuordnung letzter Commit: `c026212`.
- Die dokumentierten Simulator- und Live-Sync-Ergebnisse gelten für diese App. Echte Kamera, fühlbare Haptik, VoiceOver auf dem Gerät und der gemeinsame Ablauf auf zwei physischen iPhones bleiben separat abzunehmen. iOS 18 ist damit nicht als Laufzeit geprüft behauptet.

## Referenzprojekt: Gestaltung und W0-Experiment

- Ordner: `/Users/alexandergorny/.t3/scratch/2026-10-17-baue-in-https-www-figma-6e7fdb27`
- `album-app.html` dokumentiert den früheren Port; dessen Web-Backlog ist kein Nachweis fehlender nativer Funktionen.
- Separates Xcode-Projekt: `/Users/alexandergorny/.t3/scratch/2026-10-17-baue-in-https-www-figma-6e7fdb27/ios/Album/Album.xcodeproj`.
- W0-Stand `aa40422`: eigenständiges SwiftUI-Gerüst mit Platzhaltern, Toasts, Theme und Navigationshülle. Keine Fortsetzung der geprüften Hauptapp, keine zusätzliche Produktions-App.
- Die W0-Liste „noch nicht gebaut“ gilt nur für dieses Gerüst. Dessen Rand-Wisch-/Toast-/HUD-Befunde dürfen nicht ohne Reproduktion der Hauptapp zugeordnet werden.

## Regeln für die nächste Arbeit

1. Vor einer iOS-Änderung Arbeitsordner und Xcode-Projekt prüfen; standardmäßig das Hauptprojekt verwenden.
2. Neue Funktionen und Fehlerkorrekturen einmal in der Hauptapp umsetzen. W0 nicht automatisch weiterbauen.
3. Nützliche W0-Details nur nach gezieltem Vergleich übernehmen; vorhandene Datenmodelle, Backend-Anbindung und gespeicherte Alben erhalten. Keine pauschale Zusammenführung der beiden Codebasen.
4. Prüfungen immer mit Repository, Commit, Gerät/Simulator und tatsächlichem Ergebnis dokumentieren. Historische Aussagen nicht als aktuelle Vollabnahme lesen.
5. Vorhandene uncommittete Nutzerarbeit in Store, Inbox, Expo und Designordnern erhalten. Diese Zuordnung ändert nur Dokumentation und weder App-Daten noch Quellcode.
