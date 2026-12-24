# R5 · Release für Geräte und TestFlight

Stand 15.12.2026 · Codex · Lokale Vorprüfung des neunten Release-Builds. **R5 bleibt offen.**

## Wiederholung am 16.12.2026

Codex hat den unsignierten Release für iOS nach der Korrektur neu gebaut. `.qa-results/current/release-sixteenth.log` schließt mit `BUILD SUCCEEDED`. Die in `project.yml` vorgesehene Gerätefamilie ist nun direkt in den Target-Einstellungen hinterlegt. `plutil` liefert bei App und Erweiterung jeweils `UIDeviceFamily = [1]` für iPhone. Die drei Datenschutzmanifeste bestehen `plutil -lint`. `dwarfdump` bestätigt jeweils identische UUIDs für Programm und dSYM.

| Produkt | UUID für arm64 |
| --- | --- |
| Album | `2391072E-6868-37E5-8DD9-D258F4E60825` |
| AlbumShare | `B10A5DC9-5460-315D-B669-7593CD4E3417` |

### Unsignierte Xcode-Archive

Der aktuelle Stand mit den Korrekturen am Rückblick und an der Kartenliste liegt unter `.qa-results/current/Album-local-21.xcarchive`. Der Archivlauf `archive-twenty-first.log` und `python3 QA/check-archive.py --unsigned .qa-results/current/Album-local-21.xcarchive` sind erfolgreich. App und Share Extension verwenden Version 1.0, Build 1, iPhone, ab iOS 17.0. Beide dSYMs stimmen überein. Album hat die UUID `77F44DA5-745F-3B4E-AC33-3197EDC164DF`, AlbumShare die UUID `39D0AA3E-A18B-36A5-AD2F-60F2E6832294`. Die drei Manifeste sind lesbar.

Der Vorlauf mit `.qa-results/current/Album-local-16.xcarchive` hat die [Archivprüfung](QA/check-archive.py) einschließlich Schriftdateien, App-Ressourcen und Nutzungstexten ebenfalls bestanden.

Der Kontrolllauf ohne `--unsigned` lehnt das Archiv wegen fehlender Signatur ab. Für das spätere signierte Archiv die Prüfung ohne diese Option ausführen. Die Freigabe erfordert zusätzlich gültige Profile, die Prüfung der App Group auf dem Gerät, inhaltlich geprüfte Datenschutzangaben und die Geräteabnahme. Das lokale Archiv ist nicht für TestFlight verwendbar.

## Historischer Befund am neunten Build

`.qa-results/current/release-ninth.log`, Zeilen 2 und 284, belegt einen erfolgreichen Gerätebuild mit `CODE_SIGNING_ALLOWED=NO`. Geprüft wurde `Album.app` unter `.qa-results/current/release-dd/Build/Products/Release-iphoneos/`. Beide Programme sind laut `codesign -dv` unsigniert. Profile und Release-Archiv fehlen in diesem Lauf.

| Produkt | Bundle-ID | Version und Ziel | UUID von Programm und passendem dSYM |
| --- | --- | --- | --- |
| Album.app | `de.privatealbum.prague` | 1.0 (1), arm64, ab iOS 17.0 | `82526DD6-3331-3657-A55C-909D7A849228` |
| PlugIns/AlbumShare.appex | `de.privatealbum.prague.share` | 1.0 (1), arm64, ab iOS 17.0 | `B10A5DC9-5460-315D-B669-7593CD4E3417` |

* **Gerätefamilie erneut prüfen.** Beide gebauten Info.plist enthalten `UIDeviceFamily = [1, 2]`. Die Release-Targets überschreiben in `Album.xcodeproj/project.pbxproj` (Zeilen 980 und 997) die iPhone-Vorgabe `1` aus `project.yml` (Zeile 9). Nach Korrektur neu bauen und in beiden Produkten `[1]` nachweisen.
* **Teilen.** Beide Entitlements-Dateien und `Shared/ShareInbox.swift` (Zeile 40) nennen `group.de.privatealbum.prague`. Der Name ist in beiden Binärdateien enthalten. Die Erweiterung ist für Text und eine Webadresse registriert. Gemeinsamen Container und signierte Berechtigungen am Archiv und Gerät prüfen.
* **Ressourcen.** AppIcon, `Assets.car`, `tram-bell.riv` und alle fünf in `UIAppFonts` genannten Schriftdateien sind vorhanden. Die App registriert `album` für Einladungen und PDF als Dokumenttyp.
* **Datenschutz.** Drei Manifeste bestehen `plutil -lint`. Album erklärt UserDefaults (`CA92.1`), RiveRuntime Systemstartzeit (`35F9.1`), Swift Crypto keine API-Kategorie. Alle drei Listen erhobener Daten sind leer. Album und Swift Crypto verneinen Tracking. Die Erweiterung enthält kein eigenes Manifest. Die App enthält Zwecktexte für Kamera und Standort. Inhalt einschließlich optionaler Onlinefunktionen mit [R4](QA-RELEASE-R4.md) und den Store-Angaben abgleichen.

## Manuelle Abnahme laut [Releaseplan](PLAN-RELEASE-V1.md)

1. T7, R3 und R4 abschließen. Nach Funktionsabschluss Mitgliedschaft prüfen und etwaige Kosten separat freigeben lassen. App und Erweiterung signieren, Release-Archiv samt App Group und Gerätefamilien prüfen.
2. Auf einem frischen fremden iPhone und einem zweiten Gerät eine leere Reise erstellen, einladen, Ideen teilen, abstimmen, planen, Karte und Unterlagen öffnen, Ausgaben teilen und Fotos ansehen. Netzverlust, Neustart und Abgleich nach Wiederverbindung prüfen. Die zweite Reise muss unverändert bleiben.
3. Kamera, verweigerten Fotozugriff, Haptik, VoiceOver, große Schrift, reduzierte Bewegung und beide Erscheinungsbilder prüfen. Mindestversion und aktuelle iOS-Version abdecken oder die Spanne ausdrücklich neu festlegen.
4. Erst mit Freigabe über TestFlight an drei bis fünf Personen verteilen. Zwei selbstständig absolvierte gemeinsame Testreisen belegen. Abstürze, Datenverlust, unberechtigten Zugriff, blockierte Kernabläufe und ungeklärte Testfehler vor R6 ausräumen und betroffene Abläufe erneut prüfen.
