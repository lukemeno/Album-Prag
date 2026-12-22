# Album · Design und Referenzen

Stand 21.12.2026 · Codex mit Sol und Luna · Alexander hat [Reisen](Album-Reisen.html) ausgewählt. [DESIGN.md](../DESIGN.md) beschreibt die Gestaltung. [ReiseStil.swift](../Album/Native/ReiseStil.swift) enthält Farben, Typografie, Motive und die primäre Aktion. Der [bisherige Plan](../PLAN-REDESIGN-TAGESLICHT.md) dokumentiert die übrigen Ansichten.

Die bestätigten Ansichten sind der [Start mit drei Reisen](Reisen-iOS/Start.png) und die [offene Ideenkarte „An der Moldau“](Reisen-iOS/Stapel.png). Beide Screenshots stammen aus dem iOS-Simulator. Nach der letzten Stimme erscheint der [Abschluss der Ideen](Reisen-iOS/Ideen.png).

Im Debug-Build öffnet „Beispielreisen ansehen“ die drei Reisen aus der Vorlage. Unten „Ideen“ antippen und die Karte nach rechts, links oder oben wischen. Oben auf den Reisenamen tippen und in der Übersicht „Beispiele beenden“ wählen. Die temporären Reisen werden getrennt von den eigenen Daten gespeichert.

## Referenzen

Der [interaktive HTML-Entwurf](/Users/alexandergorny/.t3/userdata/providers/antigravity/ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32/antigravity-acp/brain/7509258d-17c0-4762-91ab-6084ad0a19ea/scratch/album-tageslicht.src.html) und die [15 Zustandsbilder](/Users/alexandergorny/.t3/userdata/providers/antigravity/ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32/antigravity-acp/brain/7509258d-17c0-4762-91ab-6084ad0a19ea/scratch/shots) befinden sich lokal außerhalb des Repositorys. Diese Verweise setzen den ursprünglichen Arbeitsordner voraus. Die Bilder zeigen die Gestaltung im Browser. Texte, Buchungsdaten und Fotos aus dem Entwurf dienen dort als Beispiele.

| Bilder | Gegenstand | Einstieg in den Swift-Code |
| --- | --- | --- |
| 01 bis 03 | Morgen, Abend, Nacht | [Palette](../Album/Native/TageslichtTheme.swift), [Sonnenzeiten](../Album/Native/TripSolarTimes.swift), [Heute](../Album/Native/TodayHero.swift), [Bogen](../Album/Native/TodaySunArc.swift) |
| 04 und 05 | Besuch und Unterlagen | [Fokuskarte](../Album/Native/TodayFocusCard.swift), [Schieber](../Album/Stitch/VisitedTrack.swift), [Wallet](../Album/Native/TodayWalletView.swift) |
| 06 und 07 | Insel und Schnellaktionen | [Insel](../Album/Native/TageslichtIsland.swift), [Dock](../Album/Native/TageslichtDock.swift), [Menü](../Album/Native/NativeArcFAB.swift) |
| 08 und 09 | Kartenwurf und Match | [Ideen](../Album/Native/NativeIdeasView.swift), [Stapel](../Album/Native/TageslichtIdeaDeck.swift) |
| 10 und 11 | Tageskarte und Ortsblatt | [MapKit](../Album/TripMapView.swift), [Tagesroute](../Album/Native/MapDayCarousel.swift) |
| 12 bis 15 | Rückblickseiten 1, 2, 4 und 5 | [Story und Schlusskarte](../Album/Native/TripRecapStory.swift). Die dritte Seite mit dem Höhepunkt ist im HTML zu sehen. |

Die App startet in [AlbumExperienceRoot](../Album/Native/AlbumExperienceRoot.swift). [AlbumExperienceViews](../Album/Native/AlbumExperienceViews.swift) verbindet die vier Bereiche. [Stitch](../Album/Stitch/Stitch.swift) liefert feste Farben und gemeinsame Bedienelemente. Die [Interaktionsübersicht](INTERAKTIONEN.md) dokumentiert Abläufe, das [Asset-Verzeichnis](assets.json) hält Bildquellen fest.

## Nachweise

Die [Palettentests](../AlbumTests/TageslichtPaletteTests.swift), [Sonnenzeitentests](../AlbumTests/TripSolarTimesTests.swift), [Vorschautests](../AlbumTests/TodayPresentationTests.swift), [Wallet-Tests](../AlbumTests/TodayWalletTests.swift), [Entscheidungstests](../AlbumTests/IdeaDecisionTests.swift), [Routentests](../AlbumTests/MapDayRouteTests.swift) und [Rückblicktests](../AlbumTests/TripRecapStoryTests.swift) beschreiben die automatisierbaren Erwartungen. Den jeweiligen Laufstand im [Projektfortschritt](../PROGRESS.md) prüfen. Für eine native Freigabe Screenshots und Audits dem konkreten Build, Gerät und Testzustand zuordnen.

## Historische Referenzen

Auf Kreuzstich und Briefmarke folgte der im Oktober 2026 dokumentierte weiß-grüne Port. Die folgenden Originalnotizen beschreiben die frühere Figma-Gestaltung. Angaben zu Motiven, Schriften und Farben beziehen sich auf diesen Entwurfsstand.

Figma-Datei: BvFJ4PzwQXAxhPlrEw73rB

- Home: 6:7 – großes Karlsbrücken-Foto, Reiseangaben auf dem Bild, Boardingpass, Inbox-Teaser.
- Inbox: 6:62 – bildfüllender Stapel, links zurücklegen, rechts frankieren.
- App-Logo: 23:6 – originale Zwei-Türme-Skulptur.
- Originalfotos/Logo/Tab-Icons sind im Asset-Katalog eingebunden, nicht durch fremde Motive ersetzt.
- Fraunces, Instrument Serif, IBM Plex Sans/Mono sind als Fonts eingebunden, inklusive OFL-Lizenzen.
- Papier #F4EFE4, dunkles Papier #E8DFD0, Tinte #1C1915, Rot #B64532, Gold #C4A574.

Die native Umsetzung nutzt echte Statusleiste, Safe Areas, Schriftvergrößerung und Scrollbereiche. Weiße Figma-Untergründe innerhalb der Papierfläche wurden vereinheitlicht. Der Verlauf dunkelt den unteren Bildrand für lesbaren Text ab. Home/Inbox bleiben große Fotoansichten; Briefmarken werden nur gezielt für MapKit-Pins eingesetzt.

Entwurfs-Flugzeiten und erfundene Zähler werden nicht als Buchungsdaten dargestellt. Die drei Startideen sind in ihren Notizen als Designbeispiele markiert und haben keine erfundenen Social-Links oder Koordinaten. MapKit-Koordinaten werden erst nach Auswahl eines echten Suchtreffers gespeichert.
