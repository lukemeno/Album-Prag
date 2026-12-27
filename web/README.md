# Webseiten für Einladungen und geteilte Orte

Noch nicht veröffentlicht. Ohne diese Seiten verschickt die App `album://`-Links mit einer kurzen Anleitung. Viele Messenger machen solche Links nicht antippbar, und ohne installierte App führen sie nirgendwohin. Mit den Seiten wird daraus ein normaler Link mit Vorschaubild.

| Datei | Zweck |
|---|---|
| `join.html` | Einladung: wer einlädt, wohin, „Einladung öffnen“ |
| `orte.html` | Geteilte Orte ansehen und in die App übernehmen |
| `datenschutz.html` | Datenschutzerklärung, Pflicht für den App Store. Vor dem Veröffentlichen mit dem echten Betrieb abgleichen |
| `hilfe.html` | Hilfe, Kontakt und Melden, Adresse für das Feld „Support-URL“ |
| `lesen.js` | Liest und prüft den Link, gleiche Regeln wie in der App |
| `einstellungen.js` | App-Store-Adresse, sobald es sie gibt |
| `.well-known/apple-app-site-association` | Lässt iOS die Links direkt in der App öffnen |
| `_headers` | Sicherheitsregeln und Dateitypen (Format von Cloudflare Pages und Netlify) |

Einladungscode, Namen und Orte stehen nur im Teil hinter `#`. Den schickt der Browser nie an den Server. Die Seiten laden nichts von anderen Adressen und speichern nichts.

## Einrichten

1. Adresse festlegen, etwa eine eigene Domain oder die kostenlose Adresse eines Anbieters für statische Seiten. Er muss `_headers` verstehen und `join` auf `join.html` abbilden. GitHub Pages kann `_headers` nicht und ist bei privatem Repo nur mit bezahltem Konto verfügbar.
2. `python3 scripts/web_bauen.py https://<adresse> <leerer Ordner> <Angaben.json>` ausführen und den Ordner hochladen. Die Angaben sind Name, Anschrift, Mailadresse und Serverstandort von Supabase. Sie stehen später auf den Seiten, gehören aber nicht ins Repo. Dabei kommt die Liste angesagter Orte als `trends.json` dazu.
3. In `project.yml` und in den Build-Settings `ALBUM_WEB_URL` auf die Adresse setzen, später auch `ALBUM_STORE_URL` und `einstellungen.js`.
4. In Xcode beim Ziel „Album“ unter „Signing & Capabilities“ die Funktion „Associated Domains“ mit `applinks:<adresse>` ergänzen.
5. Auf einem echten iPhone prüfen: Link in Nachrichten und WhatsApp antippen, einmal mit und einmal ohne installierte App.

Soll das Repo privat werden, muss auch der Stimmzettel für Gäste umziehen. Er liegt bisher auf dem Branch `gh-pages`.
