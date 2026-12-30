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

1. Adresse festlegen. Drei Wege, siehe unten.
2. `python3 scripts/web_bauen.py https://<adresse> <leerer Ordner> <Angaben.json>` ausführen und den Ordner hochladen. Die Angaben sind Name, Anschrift, Mailadresse und Serverstandort von Supabase. Sie stehen später auf den Seiten, gehören aber nicht ins Repo. Dabei kommt die Liste angesagter Orte als `trends.json` dazu.
3. In `project.yml` und in den Build-Settings `ALBUM_WEB_URL` auf die Adresse setzen, später auch `ALBUM_STORE_URL` und `einstellungen.js`.
4. In Xcode beim Ziel „Album“ unter „Signing & Capabilities“ die Funktion „Associated Domains“ mit `applinks:<adresse>` ergänzen.
5. Auf einem echten iPhone prüfen: Link in Nachrichten und WhatsApp antippen, einmal mit und einmal ohne installierte App.

## Wo die Seiten liegen können

| | Ordner `Album-Prag` auf GitHub Pages | Eigenes öffentliches Repo `lukemeno.github.io` | Cloudflare Pages oder eigene Domain |
|---|---|---|---|
| Adresse | `https://lukemeno.github.io/Album-Prag` | `https://lukemeno.github.io` | `https://<name>.pages.dev` |
| Neues Konto | nein | nein, nur ein neues Repo | ja |
| Datenschutz, Hilfe, Einladungsseite | ja | ja | ja |
| Einladung öffnet direkt die App | nein, erst nach Tippen auf „Einladung öffnen“ | möglich, auf einem iPhone prüfen | ja |
| Repo der App wird privat | Seiten und Stimmzettel gehen offline (GitHub Free) | Seiten bleiben, der Stimmzettel geht offline | Seiten bleiben, der Stimmzettel geht offline |

* Direkt in die App führt ein Link nur, wenn `apple-app-site-association` unter der Domain selbst liegt, nicht in einem Ordner. Dazu kommt Schritt 4, der ein bezahltes Entwicklerkonto braucht.
* GitHub Pages wertet `_headers` nicht aus. Das Skript schreibt die Sicherheitsregel dann in jede Seite.
* In einem öffentlichen Repo bleiben Name und Anschrift auch in der Versionsgeschichte, selbst wenn sie später von der Seite verschwinden.
* Die Adresse steht fest in der App und im App Store. Ein Wechsel braucht ein Update der App.

### In den Ordner auf GitHub Pages legen

Der Stimmzettel für Gäste ist `index.html` auf `gh-pages` und bleibt unverändert. Keine der neuen Dateien heißt so.

```sh
python3 scripts/web_bauen.py https://lukemeno.github.io/Album-Prag /tmp/seiten <Angaben.json>
git worktree add /tmp/pages gh-pages
cp -Rn /tmp/seiten/. /tmp/pages/
git -C /tmp/pages add -A && git -C /tmp/pages diff --cached --stat   # index.html darf hier nicht stehen
```

`cp -n` überschreibt nichts. Beim Aktualisieren die alten Seiten vorher löschen, `index.html` nicht. Danach Commit und Push auf `gh-pages`, nur mit Freigabe.
