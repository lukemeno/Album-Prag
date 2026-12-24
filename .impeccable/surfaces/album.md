---
version: 1
slug: "album"
primary_target: "Album"
related_targets: []
---

# Album · Reisen

Aktive Richtung seit 21.12.2026 · Codex mit Sol und Luna

Album begleitet Reisende beim Planen, am Ziel und nach der Rückkehr. Die Oberfläche bleibt auch mit einer leeren Reise oder ohne Verbindung verständlich. Grundlage sind [Reisen](../../Design/Album-Reisen.html) und [DESIGN.md](../../DESIGN.md). In der Reiseübersicht stehen Ortsname und Datum auf dem Panorama. Der Ideenstapel endet mit einer weißen Karte, über die man die Auswahl öffnen oder die letzte Stimme zurücknehmen kann.

## Erste Ansicht

Die Bibliothek öffnet mit breiten Reiseillustrationen und dem Zeitraum. Das Profil ist über die Initialen zugänglich. Im Reisedetail stehen der gewählte Tag und der nächste Halt oder die offenen Ideen im Vordergrund. Ein Tipp auf die Uhr öffnet die Zeitvorschau.

## Bedienung

* **Reise** zeigt Fokuskarte, Zeitstrahl und auffächerbare Unterlagen. Der Besuch lässt sich ziehen oder direkt bestätigen. Ein Speicherfehler lässt den Stopp offen.
* **Ideen** hält Stapel, Liste und Sammlung erreichbar. Rechts wischen stimmt zu, links lehnt ab, oben verschiebt die Entscheidung für diese Runde. VoiceOver bietet alle drei Aktionen an der Karte. Eine Zustimmung und die Tagesplanung sind getrennte Schritte.
* **Tag** verbindet Tagesroute, Ortsauswahl und Detailblatt. Ein offener Ideenpunkt auf der Karte öffnet die Wischkarte. Rückkehr und Schließen bewahren den Kontext. Bei fehlenden Koordinaten bleibt eine Lücke.
* **Album** zeigt vorhandene Erinnerungen. Der Rückblick nutzt belegte Inhalte und bietet manuelles Blättern.
* Das Dock bleibt im sicheren Bereich. Das Aktionsmenü hat eine kompakte Alternative. Die Insel meldet innerhalb der App, was sich geändert hat.

## Darstellung und Prüfung

Die [Palette](../../Album/Native/TageslichtTheme.swift) folgt im Automatikmodus der Ortszeit. Hell oder Dunkel fixiert die Flächen. Die vier Bereiche verwenden [ReiseStil](../../Album/Native/ReiseStil.swift) mit Inter für Überschriften, Times New Roman für Ortsnamen und nativen Textstilen für Systemelemente. Fotos erhalten eine lesbare Abdunklung. Große Schrift darf die Anordnung ändern. Trefferflächen brauchen mindestens 44 × 44 pt. Bei reduzierter Bewegung bleiben Bestätigung und Rückweg unmittelbar sichtbar.

Für jede Ansicht den Normalfall, fehlende Daten, Ladefehler und Rückkehr prüfen. Dazu gehören Hoch- und Querformat, große Schrift, VoiceOver und die Darstellung im Abendlicht. Verbindlich für konkrete Laufnachweise ist der [Projektfortschritt](../../PROGRESS.md).

## Herkunft

Kreuzstich, das Briefmarkenalbum vom 30.09.2026 und der weiß-grüne Port mit Inter und Lora sind frühere Richtungen. Die damalige Briefmarkenentscheidung bezog sich auf [Olabodes Stamp- und Scrapbook-Referenz](https://x.com/Olabodedesigns/status/2103181651631075827), Karten, Pins und Monatsstreifen sowie Figma „Album Foundations“ (BvFJ4PzwQXAxhPlrEw73rB). Der historische Auswahlstand mit dem Seed `f6126a77` bevorzugte Briefmarke gegenüber Tensegrity, Tauchgang, PC-98 und Telop. Die feste Benennung der damaligen Pastellpalette geht auf PC-98 zurück. Weitere Quellen stehen im Archiv von [DESIGN.md](../../DESIGN.md).
