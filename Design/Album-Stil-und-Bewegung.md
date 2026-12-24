# Album · 15 Designsysteme und Bewegung im Detail

18.12.2026 · [Interaktive Studie](Album-Studio.html) · [Bestehende App](../DESIGN.md)

## 1. Was sich aus Konzeptbildern ableiten lässt

Die 15 Konzepte stammen aus den öffentlichen Pinterest-Sammlungen [Arounda](https://www.pinterest.com/arounda_agency/mobile/) und Timoas Sammlungen für [Inhalte](https://www.pinterest.com/timoa/mobile-ui-contents/), [Listen](https://www.pinterest.com/timoa/mobile-ui-list/), [Dashboards](https://www.pinterest.com/timoa/mobile-ui-dashboards/) und [Onboarding](https://www.pinterest.com/timoa/mobile-ui-onboarding/). Das Ziel ist eine Bibliothek von Gestaltungsregeln. In Album wurden weder Screenshots noch fremde Komponenten eingebettet.

**Genauigkeit.** Pro Motiv wurde das veröffentlichte Pinterest-Bild in der 564er Variante untersucht. Die vier HEX-Werte je Reihe sind im Bild tatsächlich vorkommende RGB-Werte. Die Vorauswahl basiert auf Farbhäufigkeit, Farbabstand und bei kleinen Akzenten zusätzlich auf Sättigung. Auswahl und Zuordnung sind visuell geprüft. JPEG, Hintergründe und fotografische Bestandteile können die Werte gegenüber einer Quelldatei verändern. Die [Stilvorlage von Arounda](https://www.pinterest.com/pin/627196685652663974/) nennt Gilroy Regular und Medium ausdrücklich. Bei den übrigen Referenzen ist die Schriftklasse eine visuelle Einordnung.

**Leseschlüssel.** Die Größen sind gerundete Vorschläge für eine Übertragung auf 390 pt Breite. Aus den Proportionen eines sichtbaren Screens abgeleitet und für lesbare Sekundärtexte angepasst. Erst Titel und Text, dann Außenabstand, Abstand benachbarter Elemente und typischer Radius. Es sind keine aus Figma ausgelesenen Originalwerte. Die Geometrie in der schrägen Task-Ansicht und der kleinen Windkraft-Präsentation ist besonders unsicher.

| Quelle | Schriftbild | Titel/Text | Rand/Lücke/Radius | Farbmuster in HEX | Übertragbare Regel |
|---|---|---|---|---|---|
| [Windkraft · Arounda](https://www.pinterest.com/pin/627196685652650010/) | Gilroy Regular und Medium | 24/14 | 20/12/18 | `#17171F` `#BDD4FD` `#C12D69` `#F56AA1` | Sehr leichte Messwerte neben stabilem Fließtext. |
| [Ladestation · Arounda](https://www.pinterest.com/pin/627196685651340813/) | Grotesk, schmal und normal | 28/14 | 20/12/20 | `#FFFFFF` `#261616` `#FF8764` `#E84F41` | Heller Grund, eine warme Aktion. |
| [Mental Health · Arounda](https://www.pinterest.com/pin/627196685650294386/) | Serif und geometrische Sans | 32/14 | 20/12/16 | `#F3F7FF` `#191919` `#E7FCA1` `#5527CF` | Wechsel zwischen ruhigem Titel und sachlicher Navigation. |
| [Event Explorer](https://www.pinterest.com/pin/31103053662952009/) | Kräftige Grotesk, linksbündig | 32/14 | 24/12/16 | `#FFFFFF` `#000000` `#CE4163` `#FEAA90` | Die große Frage führt, die Metadaten bleiben leise. |
| [Event Ticket](https://www.pinterest.com/pin/31103053657098564/) | Schmale Sans, kleine Versalien | 22/14 | 24/16/4 | `#E9EEF4` `#38464F` `#87DCA3` `#1DA8AB` | Dunkle Außenkante und sehr kleine Radien für Belege. |
| [Barcelona Chair](https://www.pinterest.com/pin/31103053657098469/) | Breite Serif, feiner Nebentext | 34/14 | 28/16/20 | `#F2F2F2` `#333333` `#E04D22` `#555054` | Mittiger Objekttitel und viel Raum um eine einzige Aktion. |
| [SangSurya · Faris](https://www.pinterest.com/pin/31103053674547578/) | Geometrische Sans, halbfette Zahlen | 36/14 | 20/12/16 | `#FFFFFF` `#12110D` `#F5DB4A` `#E4E5E7` | Schwarz auf Gelb nur für den wichtigen Wert. |
| [Weather · Lakshman Sharma](https://www.pinterest.com/pin/31103053665537896/) | Leichte Sans, große Ziffern | 56/14 | 28/20/12 | `#FFFFFF` `#000000` `#5887B5` `#F9DF10` | Weißraum trennt Messwerte besser als zusätzliche Rahmen. |
| [Task · Goutham](https://www.pinterest.com/pin/31103053664077828/) | Fette Ziffern, kompakter Text | 48/14 | 24/12/8 | `#F7FAFF` `#222328` `#F56467` `#BFC6CE` | Schmale feste Zahlenspalte, flexible Beschriftung. |
| [Homeco · Sajon](https://www.pinterest.com/pin/31103053674545396/) | Verdichtete Überschrift, neutrale Sans | 26/14 | 16/8/16 | `#FFFFFF` `#1B211D` `#2D332F` `#B0CCE1` | Dichte Übersicht, große Detailfläche und klare Filterauswahl. |
| [MetaMatch](https://www.pinterest.com/pin/31103053674545187/) | Fette runde Sans, farbiges Schlüsselwort | 34/15 | 20/12/24 | `#FFFFFF` `#232323` `#FDC862` `#8AEED4` | Farbige Personenmarker und ein zusammenhängender Titel. |
| [City Walk](https://www.pinterest.com/pin/31103053674545184/) | Kräftige Sans, zentriert | 22/14 | 28/16/24 | `#FFFEFA` `#4A6C1F` `#F57C2D` `#D3E9DD` | Zusammenhängende Horizontlinie über mehrere Zustände. |
| [Sleep Sounds](https://www.pinterest.com/pin/31103053674545179/) | Freundliche Sans, gemischte Gewichte | 30/14 | 24/12/16 | `#FFFFFF` `#135758` `#F8B31A` `#C2E0D6` | Warmgelber Fokus auf Petrol, ruhiger Bildabschluss. |
| [GameCoin](https://www.pinterest.com/pin/31103053674545177/) | Hohe schmale Versalien, leichte Einleitung | 42/14 | 32/16/24 | `#FFFFFF` `#40095A` `#0E7E34` `#5A0074` | Die Akzentfarbe markiert ein Kapitel, die Typo bleibt stabil. |
| [Manarola](https://www.pinterest.com/pin/31103053654360244/) | Feine weite Sans, schmale Zahlen | 32/14 | 32/12/10 | `#2E2037` `#FFF9FF` `#A74D57` `#A78B88` | Helle Beschriftung auf dunkler Fläche, dezente räumliche Tiefe. |

## 2. Wie wir Bewegung in Album einsetzen

Ich habe die öffentlichen Clips von 60fps, die X-Einbettungen und zwei Demonstrationen von Emil Kowalski als Bildfolgen untersucht. Die 60fps-Videos umfassen auch den Gerätehintergrund. Für einige Übergänge habe ich die Änderungen im mittleren Bildbereich nach Abtastung mit 30 Bildern pro Sekunde verglichen. Schwelle waren 16 Prozent der jeweils größten mittleren Helligkeitsänderung. Kurze Lücken von höchstens zwei Messpunkten habe ich zusammengefasst. Das liefert ungefähre Zeitfenster für sichtbare Bewegung. Fingerbewegung, Filmschnitt und Überblendung können darin enthalten sein. Weder native Animationsdauer noch Federparameter noch Bildrate der getesteten Original-App sind damit belegt.

| Beispiel | Beobachtung | Konsequenz für Album |
|---|---|---|
| [Blinkit · Karte vergrößern](https://60fps.design/shots/blinkit-map-expand) | Kleine Karte wird Hauptansicht. Deutliche Bewegung bei 1,00 bis 1,43 s und 2,87 bis 3,27 s. | Gleiche Markierungen und Reihenfolge in beiden Kartengrößen. 420 ms für den Größenwechsel. |
| [Longevity · Kartenstapel](https://60fps.design/shots/longevity-deck-swipe-cards-down-stack-interaction) | Eine andere Karte wird sichtbar, während die aktuelle weicht. Deutliche Bewegung um 1,53 bis 2,10 s. | Die nächste Idee wächst von 96 auf 100 Prozent. Die Hand bestimmt den Fortschritt. Der letzte Auslauf braucht 200 ms. |
| [Avec · Wischgeste](https://60fps.design/shots/avec-how-to-card-left-right-swipe-interaction) | Die Fläche selbst wechselt bei der ersten Richtungswahl den Farbzustand. Mehrere Bewegungsfenster um 0,26 s. | Die Bedeutung erscheint als Wort und Farbe während des Ziehens. Bis zum Loslassen bleibt sie korrigierbar. |
| [Family · Navigation](https://60fps.design/shots/family-fluid-tab-switch-text-morph-interaction) | Kleine lokale Umschaltungen, erste starke Bildänderung um 0,83 bis 0,97 s. | Hintergrund der ausgewählten Registerkarte verschieben. Namen bleiben lesbar an einem festen Ort. |
| [Emil Kowalski · Drawer](https://emilkowal.ski/ui/building-a-drawer-component) | In den Beispielen ändern Ziehgeschwindigkeit und Hintergrundbewegung das Raumgefühl. In der Hintergrunddemo ca. 0,43 bis 0,83 s für den ersten Wechsel. | Das Planungsblatt folgt mit 55 ms Abstand. In der nativen Fassung zwischen Scrollen im Blatt und Schließen unterscheiden. Im Prototyp öffnet es als Detailansicht mit Zurückfunktion. |
| [Rauno Freiberg · Invisible Details](https://rauno.me/craft/interaction-design) | Die visuelle Rückmeldung muss zur tatsächlichen Auslöseschwelle passen. | Unterhalb der Schwelle zurückfedern. Ein Systemabbruch verwirft die Geste selbst dann, wenn die Karte schon weit gezogen wurde. |
| [Animations.dev · Vocabulary](https://animations.dev/vocabulary) | Gemeinsame Begriffe für Bewegungsverläufe. | Für jede Aktion Start, Ende, Dauer und Unterbrechung getrennt beschreiben. |
| [BThree Agency auf X](https://x.com/BThreeAgency/status/2107861347086270614) | Vom Globus zur lokalen Karte bleibt der Bezug zum Ort erhalten. | Im Übergang vom Tagesplan zur Karte bleiben Halte und Nummern gleich. Keine obligatorische Einführungssequenz. |
| [CreativeDima auf X](https://x.com/CreativeDima/status/2132862939912696198) | Wechselnde Farbflächen machen unterschiedliche Widgetzustände unterscheidbar. | Ein kreisförmiger Wechsel eignet sich für die bewusste Auswahl eines neuen Titelbilds. Er bleibt auf die Vorschau begrenzt. |
| [@vishlbhardwaj auf X](https://x.com/vishlbhardwaj/status/2108218452683137060) | Blättern zwischen CD-Seiten mit fester räumlicher Ordnung. | Vor und zurück durch Momente. Die räumliche Metapher ist für einen schnellen Planwechsel zu aufwendig. |
| [UT Codex auf X](https://x.com/UT_Codex/status/2126870023927111892) | Mehrere kleine Zustandsänderungen laufen nebeneinander und lassen sich vergleichen. | Tempo umschaltbar, gezielt eine Aktion isoliert betrachten. Kein dauerhaft animiertes Bedienfeld. |
| [Ramin Nasibov auf X](https://x.com/RaminNasibov/status/2119945327595716717) | Die Aussicht ändert sich mit der gewählten Uhrzeit. | Uhrzeit direkt mit Lichtstimmung und Sonnenposition verbinden. Im Entwurf handelt es sich um illustrative Farben ohne astronomische Berechnung. |

## 3. Gemeinsames System der zwölf Ansichten

Ein wiedererkennbares Motiv verbindet Ideen, Tag und Erinnerung. Der Ort behält seine Silhouette. Bei der Zeitwahl verändern sich Licht und Sonnenposition gemeinsam. Das Motiv ist eine Illustration mit Beispieldaten. Es enthält keine Fotos und wird nicht automatisch aus echten Stadtplänen erzeugt.

### Typografie, Farbe und Geometrie

| Rolle | Festlegung der Studie | Einsatz |
|---|---|---|
| Navigation und Listen | Inter 14 bis 17, Gewichte 500 bis 650 | Bedienung, erklärender Text, Ortslisten |
| Seitentitel | Inter 39, Gewicht 690, engere Laufweite | Eine dominante Überschrift pro Ansicht |
| Ort oder Moment | Instrument Serif 39 bis 51, Reisetitel 82 | Nur Ortsnamen und große Cover, niemals kleine Infotexte |
| Ziffern | Inter mit tabellarischen Ziffern, 15 bis 30 | Uhrzeit, Saldo und Geldbeträge |
| Flächen und Text | `#FAF9F7`, `#FFFFFF`, `#221E33`, `#696578` | Ruhiger Hintergrund, lesbare Funktionsbereiche |
| Auswahl | `#5639D2` auf `#EAE5FF` | Aktiver Bereich, nächste Station, Schieberegler |
| Status | `#CDECDA` mit Haken, warme Flächen für Ausgaben | Farben nur zusammen mit Text, Zahl oder Zeichen |
| Räume | 20 Rand, 12 Lücke, 8 kleine Trennung, 24 Abschnitt | Basis der Demo sind 360 logische Pixel, die Galerie skaliert ganze Ansichten |
| Rundungen | 15 kleine Bilder, 24 größere Flächen, 29 Motiv, 32 Blatt | Form folgt der Größe und Interaktion |

Im Vorgänger `Album-Opus.html` ergab eine einfache Zählung im CSS nach den Variablendefinitionen 95 Verwendungen von Variablen und 469 direkte Farb-, Pixel- oder Zeitangaben. Das ist eine Inventur der Fundstellen, keine Abdeckungsquote. Pixelwerte für Illustrationen und reine Geometrie sind darin enthalten. Für die Studie sind die Hauptrollen zentral definiert. Bei einer nativen Umsetzung zuerst Akzent, Abstand, Status und Dauer an die bestehenden SwiftUI-Definitionen anbinden. SVG-Geometrie und interne Illustrationstöne getrennt halten.

### Verhalten

| Aktion | Start und Ziel | Zeit im Normalmodus |
|---|---|---|
| Drücken | Auf 96,5 Prozent reduzieren, dann lösen | 160 ms |
| Wischen | Position direkt aus der Handbewegung, Einblendung bis 88 logische Pixel | Direkte Steuerung, 200 ms Auslauf oder 225 ms zurück |
| Einplanen | Idee weicht, Ortsmotiv erscheint mit angehobener Zeitwahl | 210 ms für die Ansicht, 330 ms für das Blatt nach 55 ms, 420 ms für das Motiv |
| Tag wechseln | Reihen nacheinander um 9 Pixel anheben | 200 ms je Reihe, 35 ms Versatz |
| Karte | Ausschnitt zur großen Ansicht ausdehnen | 420 ms |
| Gruppenmitglieder | Kleine Staffelung der drei Figuren | 290 ms, je 48 ms Versatz |
| Titel und Momente | Kreisausschnitt wächst innerhalb der Bildfläche | 400 ms |
| Zeitwahl | Farbe und Sonne direkt am Regler | Keine Verzögerung |

Für Positionswechsel verwendet die Studie `cubic-bezier(.22,.78,.2,1)`. Zeitlupe verlängert den zeitgesteuerten Teil um Faktor 2,5. Der Finger bleibt direkt mit der Wischgeste verbunden. „Reduziert“ überspringt dekorative Übergänge. Eine systemweite Einstellung für reduzierte Bewegung hat Vorrang. Die angegebenen Werte sind Entwurfsentscheidungen.

## 4. Prüfrunde

1. **Reise, Ideen, Tagesplan**. Dieselbe Gruppe sieht eine Übersicht, drei Vorschläge und vier wählbare Tage. Einen Vorschlag diagonal ziehen und loslassen. Es darf keine Stimme entstehen. Anschließend aufschieben und zurücknehmen.
2. **Gruppe, Reisekasse, Auswahl**. Namen antippen, Beträge pro Kopf aufklappen, einen Vorschlag aus der Liste öffnen. Die Kasse verwendet feste Beispielbeträge.
3. **Einplanen, Stadtplan, Ort**. Nach rechts wischen. Es darf noch kein Halt entstanden sein. Zeit ändern, für Samstag einplanen, auf der Karte wiederfinden und als besucht markieren.
4. **Rückblick, Moment, Titelbild**. Den neu besuchten Ort im Album öffnen und das Cover wechseln. Auf der Reiseübersicht muss das neue Motiv erscheinen.
5. Mit Zeitlupe und reduzierter Bewegung wiederholen. Auf echtem iPhone zusätzlich VoiceOver, Dynamic Type, einhändige Bedienung und Bildrate prüfen. Das HTML-Modell ersetzt diese Abnahme nicht. Alle Änderungen bleiben im Arbeitsspeicher der Demo.
