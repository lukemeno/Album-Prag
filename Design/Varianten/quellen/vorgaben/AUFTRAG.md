# Auftrag: eine von acht Gestaltungsrichtungen für die Reise-App „Album“

Du gestaltest und baust **einen bedienbaren HTML-Prototyp** (iPhone-Hochformat) für **eine** Richtung. Sieben andere bauen parallel andere Richtungen. Der Nutzer legt am Ende alle nebeneinander und wählt. Er hat hohe Ansprüche: „so schön und modern, wie es nur geht“, „mega ausgefallen und super schön“, „cozy und sweet“. Frühere Runden fielen durch, weil alles gleich aufgebaut war und nur Farbe und Motiv wechselten, und zuletzt, weil die Bildwelt nicht nach Reisen aussah. **Deine Richtung muss in der ersten Sekunde nach Reisen aussehen, und ihr Aufbau muss aus ihrer Idee kommen.**

## Was die App tut
Private Reise-App für eine Person bis kleine Gruppe (hier: Du, Mila, Jonas). Keine Planungssoftware, kein Buchungsportal. Eine Reise ist **ein Objekt in drei Zuständen**, nicht drei Listen:
1. **Vorher:** Links aus TikTok, Instagram oder dem Web einwerfen, gemeinsam entscheiden, Tage füllen.
2. **Unterwegs:** einhändig, in der Sonne, schlechtes Netz. In einer Sekunde sehen: Was ist jetzt dran, wo ist es, wo ist mein Ticket?
3. **Danach:** schön erinnern, eigene Fotos, durchblättern.

## Diese fünf Momente müssen im Prototyp funktionieren
1. **Sammeln und Entscheiden:** offene Orte (`tag:-1`) ansehen. Wischgesten: **rechts = dabei, links = nicht, oben = später**. Die Geste folgt dem Finger, zeigt beim Ziehen, was passieren wird, und hat eine Rückgängig-Möglichkeit. Keine sichtbaren Ja/Nein-Knopfpaare (der Nutzer mag sie nicht), aber Pfeiltasten müssen dasselbe tun.
2. **Einwerfen:** ein deutlich erreichbarer Knopf wirft einen Link ein, `NEU` („Kampa“) kommt mit einer schönen, zur Idee passenden Bewegung dazu.
3. **Heute unterwegs:** Samstag, 14:05. Vorbei: Savoy, Petřín. Als Nächstes: Kloster Strahov, 14:30, mit Ticket. Das Nächste ist unübersehbar, das Ticket mit einem Tipp offen (zeig ein schlichtes, gut lesbares Ticket mit Platzhalter-Code, deutlich als Beispiel).
4. **Tage und Orte:** alle drei Tage ansehen, einen Ort öffnen und lesen (Name, Zeit, Unterzeile, wer ihn gebracht hat, wer dafür ist).
5. **Erinnern:** die Reise danach, mit Fotos und den Sätzen aus `wort`.

Dazu ein kleiner Blick auf die anderen Reisen (`ANDERE`), wenn er sich natürlich ergibt. Alles muss **ein zusammenhängender Raum** sein: Übergänge verwandeln, was schon da ist, statt Seiten zu tauschen. Eine normale Tab-Leiste mit vier getrennten Seiten ist nur erlaubt, wenn deine Richtung sie ausdrücklich vorsieht.

## Gestaltung
- Deine Richtung (Idee, Aufbau, Material, Farbe, Schrift) steht in deinem persönlichen Auftrag. Halte dich an sie und **übertreibe ihre beste Eigenschaft**. Ein einziger starker Einfall, sehr gut ausgearbeitet, schlägt fünf halbe.
- Handwerk vor Menge: Licht aus einer Richtung, saubere Schatten, echte Tiefenstaffelung, fein abgestimmte Farben, großzügige Schrift. Illustrationen brauchen Detail und Komposition. Wenn etwas nach Clipart, Platzhalter oder Kinderzeichnung aussieht, überarbeite oder streiche es.
- Lesbarkeit unterwegs: Fließtext mindestens 15px, nichts unter 13px, Kontrast mindestens 4,5:1 (große Schrift 3:1), Tippflächen mindestens 44×44px, Wichtiges in der unteren Bildschirmhälfte erreichbar.
- Bewegung: Federn statt linearer Übergänge, unterbrechbar, Schwung aus der Geste übernehmen. Bei `prefers-reduced-motion` Überblendungen ohne Bewegung.
- Vermeide das übliche KI-Aussehen: cremefarbener Grund mit Serifen und Terrakotta, lila-blaue Verläufe, gleichförmige abgerundete Kästen in Reihe, Emoji als Symbole, Versalien-Minilabels über jeder Überschrift, Glasflächen ohne Grund, Statistik-Kacheln, Punkt-Trenner-Ketten.
- Texte: Deutsch mit echten Umlauten, kurz und natürlich, wie Freunde reden. Keine Werbesprache, keine Gedankenstriche, keine Erklärtexte über das Design. Beschriftungen sagen, was passiert.
- Schon verbraucht, nicht wieder aufwärmen: Perlen, Kreuzstich, Briefmarken, Poststempel, Scrapbook, Stadtsilhouetten im Sonnenuntergang, Reiseplakate, Fallblatt, Fahrkarten als Grundform, U-Bahn-Netz, Reisepass, Sternbilder, Vinyl, Kassette, Pixel-Art, Schweizer Plakat, Herbarium, Papiertheater.

## Material (Ordner `KIT`, Pfad steht im persönlichen Auftrag)
- `daten.js`: Beispielreise (`REISE`, `ORTE`, `NEU`, `ANDERE`). Zuerst lesen. Texte nicht ändern. Keine Fakten erfinden (Preise, Bewertungen, Gehminuten, Wetter). Entfernungen darfst du aus den Koordinaten als Luftlinie rechnen und so nennen.
- `photos/*.jpg`: karlsbruecke, lokal, petrin, strahov, burg, letna, vysehrad (gehören zu den Orten), dazu dachblick, bruecke_nacht, moldau_abend (allgemein Prag). Sieh dir die an, die du nutzt. Andere Orte haben **kein** Foto: zeig sie mit den eigenen Mitteln deiner Richtung, nie mit einem falschen Foto.
- `geo/prag.json`: echte Karte (Felder: `ausschnitt`, `fluss`, `inseln`, `parks`, `strassen.{gross,mittel,klein,fuss}`), Punkte als [lon,lat]. Bei Verwendung klein „© OpenStreetMap“ zeigen. `geo/welt.json`, `geo/europa.json`: Landflächen als Ringe [lon,lat].
- `fonts/*.woff2`: deine Schriften stehen im persönlichen Auftrag. Nur diese verwenden.
- `bau.py`: `python3 KIT/bau.py quelle.html index.html` ersetzt `@@DATEN@@` (in ein `<script>` setzen), `@@GEO:prag@@`, `@@FONT:Name@@` (in `src:url(…)`), `@@FOTO:strahov:640@@` (Breite) oder `@@FOTO:strahov:320q@@` (quadratisch). Das Ergebnis ist eine eigenständige Datei.
- `shot.mjs`: Aufnahmen und Prüfungen mit **echten Fingereingaben** in Chrome: `node KIT/shot.mjs index.html aufnahmen '[{"wait":1200},{"shot":"start"},{"drag":[200,500,340,500]},{"wait":700},{"shot":"b"},{"pruef":"js-ausdruck","name":"…"}]'`. Kopf der Datei lesen. Optionen `--breite=360`, `--nogl`, `--ruhig`. Mehrere Aufrufe parallel starten statt nacheinander.
- `bogen.py`: setzt Aufnahmen nebeneinander, damit du mit einem Blick mehrere prüfst.

## Technik
- Eine Datei, kein Framework, keine Bibliothek, nichts aus dem Netz. SVG, Canvas 2D, CSS (auch 3D) nach Wahl. WebGL nur, wenn deine Richtung es wirklich braucht, und dann **mit vollständigem, gut aussehendem Ersatz**, wenn `getContext('webgl')` null liefert (Prüfung mit `--nogl`).
- Fertige `index.html` unter 480 KB. Also höchstens so viele Fotos und so groß wie nötig.
- Die Seite selbst hat **keinen Hintergrund** auf `html`/`body`. Darin genau ein Element: `<div id="app">`, `width:min(390px,100%)`, `height:800px`, mittig, `border-radius:44px`, `overflow:hidden`, `position:relative`. Kein gemalter iPhone-Rahmen, keine Statusleiste, kein Text außerhalb. Muss bei 360 und 390px Breite sauber aussehen. Kein `vh`.
- `touch-action` so setzen, dass Gesten im Prototyp funktionieren. Pointer Events, mit Maus und Finger bedienbar. Echte `<button>` mit Namen, sichtbarer Tastaturfokus.
- Der Prototyp startet im Moment „Unterwegs“ oder „Sammeln“, je nachdem, was deine Richtung am stärksten zeigt. Der erste Bildschirm ist das Schaufenster und muss sofort vollständig und schön dastehen, auch 300 ms nach dem Laden.
- Animationsschleifen anhalten, wenn nichts mehr passiert. Ruhige Dauerbewegung (Wasser, Wolken) mit höchstens 30 Bildern pro Sekunde und pausiert, wenn die Seite nicht sichtbar ist.
- Nichts installieren, nichts herunterladen, nichts committen. Schreib nur in deinen eigenen Ordner.

## Vorgehen
1. Auftrag, `daten.js` und den Kopf von `shot.mjs` lesen. In wenigen Sätzen festlegen: Wie sehen die fünf Momente aus, und wie verwandelt sich einer in den nächsten?
2. Den **ersten Bildschirm** bauen, aufnehmen, ansehen, verbessern, bis er wirklich gut ist. Erst dann den Rest.
3. Alle fünf Momente bauen. Aufnahmen mit dem Read-Werkzeug wirklich ansehen und ehrlich beurteilen: Würde das auf einer Design-Seite gezeigt? Was sieht billig aus? Überlappt etwas, ist etwas abgeschnitten, schwer lesbar oder leer? Mindestens **drei** ernsthafte Überarbeitungsrunden nach dem ersten vollständigen Stand.
4. Abschlussprüfung mit `shot.mjs`: rechts, links, oben, Rückgängig, Pfeiltaste, Einwerfen, Tageswechsel, Ort öffnen und schließen, Ticket öffnen und schließen, Erinnern. Dazu 360px Breite und `--ruhig`. Keine JS-Fehler.

## Abgabe
In deinem Ordner: `quelle.html`, `index.html` und genau fünf Endaufnahmen `final/1.png` bis `final/5.png` (Start, Entscheiden mitten in der Geste, Unterwegs, Ort oder Tage, Erinnern).
Deine Schlussnachricht, höchstens 200 Wörter: die Idee in einem Satz, wie sich die Momente ineinander verwandeln, was geprüft ist mit Ergebnis, was noch schwach ist. Ehrlich, ohne Eigenlob.
