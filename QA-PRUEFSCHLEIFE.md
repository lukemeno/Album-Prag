# Prüfschleife in der Cloud

Jeder Push auf einen Branch `claude/…` baut die App auf einem macOS-Rechner von GitHub, lässt Tests laufen und nimmt Screenshots auf. Ein Mac ist dafür nicht nötig. Solange das Repo öffentlich ist, kosten die Läufe nichts. In einem privaten Repo reicht das freie Kontingent nur für wenige Läufe im Monat.

## Ablauf

1. Den aktuellen Sammelstand in den eigenen Branch holen, ändern, committen, pushen. In der Commit-Nachricht steht, was geprüft wird:

   | Zeile | Was läuft |
   | --- | --- |
   | keine | Build, alle Unit-Tests, Screenshot-Katalog |
   | `Pruefen: bauen` | nur Build und Unit-Tests |
   | `Pruefen: TripLibraryUITests NativePrototypeUITests/testHomeAndTripTabs` | Build, Unit-Tests und diese Oberflächentests |
   | `Pruefen: alles` | alles, in vier Gruppen, je zwei zugleich. Vor dem Zusammenführen und nach großen Umbauten |
   | `Geraet: SE` | zusätzlich zu einer der Zeilen oben: iPhone SE statt iPhone Pro |

2. Ergebnis ansehen: `python3 QA/pruefen.py`. Das zeigt Baufehler, neue rote Tests mit Meldung und legt Kontaktbögen mit allen Screenshots unter `.qa-results/cloud/` ab. Mit `--gegen <Commit>` kommen Vorher-Nachher-Bögen aller geänderten Screens dazu. Zu roten Tests liegen Elementbaum und Video als `rot-…` im Ordner `bilder`.
3. Bilder wirklich ansehen, Fehler beheben, erneut pushen. Fertig ist eine Änderung, wenn der Lauf grün ist und die Bilder stimmen.

## Regeln

* Es laufen höchstens fünf macOS-Jobs gleichzeitig, für alle Branches zusammen. Änderungen bündeln und während der Arbeit nur betroffene Tests wählen. Ein neuer Push bricht den alten Lauf desselben Branches ab. Bei Engpässen findet GitHub manchmal keinen Mac und bricht den wartenden Job nach 15 bis 30 Minuten ab („not acquired by Runner“). Beim Lauf mit mehreren Gruppen bekommen der Build und jede verworfene Gruppe automatisch einen zweiten Versuch (`nachholen`). Fällt auch der aus, die Gruppen einzeln neu pushen, zum Beispiel `Pruefen: reisen rest`. Gruppen sind `album`, `reisen`, `katalog` und `rest`.
* `.github/pruefen/bekannt-rot.txt` nennt Tests, die schon vor der Einrichtung rot waren. Sie laufen mit, färben den Lauf aber nicht rot. Reparierte Tests austragen, neue Fehler nie eintragen.
* Neue Screens bekommen einen Test in `ScreenKatalogUITests`, sonst fehlen sie in den Bildern. Neue Funktionen bekommen einen Test, der sie bedient. Neue Testdateien müssen auch in `Album.xcodeproj` eingetragen sein.
* Protokolle und Artefakte sind öffentlich. Bilder und Meldungen werden deshalb verschlüsselt abgelegt. Den Schlüssel sucht `QA/pruefen.py` unter `PRUEF_SCHLUESSEL`, sonst im gemeinsamen Projektordner. Er gehört nie ins Repo.

## Für den App Store

* Eine Commit-Zeile `Archiv: ja` baut zusätzlich das Release-Archiv ohne Signatur und prüft es mit `QA/check-archive.py`. Vor jeder Einreichung auf dem Endstand ausführen.
* Store-Bilder: `python3 scripts/store_bilder.py <Ergebnisordner>/katalog/store <Ziel>`.

## Nicht abgedeckt

Echte Kamera, Haptik, VoiceOver von Hand, zwei echte Geräte, iOS 17 und 18 sowie die Signierung für den App Store.
