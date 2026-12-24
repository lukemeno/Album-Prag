# Travel Match

Stand 13.12.2026. Die Migration ist eingespielt und die Edge Function aktiv. [Die Gästeseite](https://lukemeno.github.io/Album-Prag/) liegt auf GitHub Pages. Ohne die persönliche Einladung zeigt sie keine Abstimmungsrunde.

In Album unter „…“ → „Travel Match“ → „Gäste“ mindestens zwei Orte auswählen, die Runde starten und den Link teilen. Jede Person mit dem Link kann mitstimmen. Den Link bei Bedarf unter „Gäste“ widerrufen.

## Was es kann

1. **Matches (nativ, offline):** Aus `Place.approvals` / `Place.passedBy` entstehen die Stufen Match (≥ 2 dafür, kein Nein), Uneinig, Eine Stimme, Abgelehnt, dazu ein konkreter Ortsvorschlag („Alle 3 sind dafür“) mit Knopf „Fest einplanen“. Code: `TravelMatchEngine` in `Album/Native/TravelMatch.swift`.
2. **Gäste-Abstimmung (freiwillig):** Der Besitzer wählt 2–30 Orte, bekommt einen HTTPS-Link und teilt ihn. Gäste stimmen im Browser, ohne App und Konto. Der Besitzer aktualisiert die Ergebnisse und übernimmt Gewinner nach Bestätigung (Ort wird „gesetzt“ und mit seiner Zustimmung versehen; Gäste-Namen landen nie in `approvals`).

## Schutz

| Punkt | Umsetzung |
|---|---|
| Getrennt von der Album-Einladung | eigene Tabellen, eigener Token; `trips.invite_token_hash` wird nie berührt |
| Nur gewählte Orte | Momentaufnahme in `travel_match_candidates` (Titel, Kategorie, Adresse nur wenn der Besitzer es freigibt). Nie `places.payload`, nie Notiz, Foto, Link, Koordinaten, Reise- oder Mitgliedsdaten |
| Token-Umfang | 256 Bit zufällig, serverseitig erzeugt, in der DB nur als SHA-256. Der Link gilt für genau eine Runde und kann nur ansehen und abstimmen |
| Link im Fragment | `https://…/#t=TOKEN`: geht weder an Server-Logs noch als Referrer; Seite setzt `no-referrer` |
| Ablauf / Widerruf | 1 h bis 30 Tage (Datenbank-Check), App bietet 1/3/7 Tage; Widerruf sofort; danach liefert der Gast-Endpunkt nur den Status |
| Doppelte Stimmen | Browser erzeugt einen Zufallsschlüssel (localStorage); gleicher Schlüssel überschreibt statt zu addieren, Wiederholungen sind idempotent. Wer den Speicher leert, zählt als neuer Gast: begrenzt durch `max_voters` (Standard 20, max 100) und Widerruf. Das ist eine bewusste Grenze von Links ohne Konto |
| RLS | RLS an, keine Policy, Rechte für `anon`/`authenticated` entzogen. Zugriff nur über `service_role`-Funktionen aus der Edge Function. Besitzerfunktionen prüfen `owner_id`; fremde Runden verhalten sich wie unbekannte (404) |
| Gäste sehen | nur eigene Stimmen; Ergebnis und Namen nur der Besitzer |
| Missbrauch | Anfragen max. 32 KB, max. 30 Stimmen je Anfrage, max. 10 offene Runden je Besitzer, Texte bereinigt, Seite setzt Inhalte ausschließlich über `textContent` und CSP `default-src 'none'` |

## Hosting

Supabase schreibt auf der Standard-Domain `*.supabase.co/functions/v1` jede `text/html`-Antwort zu `text/plain` um (Doku zu Edge-Function-Limits). Die Funktion `travel-match` liefert die Seite per `GET` daher nur **mit eigener Domain** als HTML. Zwei Wege, beide mit derselben Quelle (`supabase/functions/_shared/travel_match_guest_html.ts`):

- **A. Statische Seite (empfohlen, ohne eigene Domain):** `deno run --allow-write=. supabase/travel-match/build_static.ts https://<projekt>.supabase.co/functions/v1/travel-match supabase/travel-match/dist` und `dist/` auf beliebigen Webspace legen (Cloudflare Pages, Netlify, GitHub Pages …). Die erzeugte `_headers` setzt Sicherheitsheader dort, wo sie unterstützt wird.
- **B. Eigene Supabase-Domain:** die Funktion liefert unter ihrer Adresse die Seite selbst.

Die API-Adresse ist in der erzeugten Seite fest (Meta-Tag und CSP `connect-src`), nie aus der URL lesbar, damit ein manipulierter Link Stimmen nicht an Dritte schicken kann. Die Funktion lässt im Browser standardmäßig den Ursprung `https://lukemeno.github.io` zu. Bei einem Umzug den neuen Ursprung über `TRAVEL_MATCH_ALLOWED_ORIGIN` einstellen und den Link in der App anpassen.

Die aktuelle Veröffentlichung verwendet Weg A. Der Zweig `gh-pages` von `lukemeno/Album-Prag` enthält nur die erzeugte `index.html` und eine leere `.nojekyll`. Nach Änderungen an der Vorlage die statische Seite neu erzeugen, die HTML-Datei dort aktualisieren und die ausgelieferte HTTPS-Antwort mit der lokalen Datei vergleichen. GitHub Pages wertet `_headers` nicht aus. Die Seite setzt ihre CSP und die Referrer-Richtlinie direkt im HTML.

## Einrichtung auf einem weiteren Projekt

1. **Migration einspielen:** `supabase/migrations/20261213100000_travel_match.sql`. **Nicht `supabase db push`** (Migrationshistorie weicht ab, siehe PROGRESS 05.11.). Zuerst lokal prüfen: `supabase/tests/travel_match/run.sh`.
2. **Funktion deployen:** `supabase functions deploy travel-match --no-verify-jwt`. Ohne `--no-verify-jwt` können Gäste nichts aufrufen. Besitzer-Aktionen prüfen das Nutzer-JWT selbst (`owner.*` ohne Anmeldung → 401). Optional Secrets: `TRAVEL_MATCH_PUBLIC_API_URL` (nur für Weg B, Standard `SUPABASE_URL/functions/v1/travel-match`), `TRAVEL_MATCH_ALLOWED_ORIGIN`.
3. **Gäste-Seite veröffentlichen** (Weg A oder B). Die HTTPS-Adresse als Xcode-Build-Setting `TRAVEL_MATCH_GUEST_PAGE_URL` setzen. Das Projekt bindet sie über `project.yml` in `TravelMatchGuestPageURL` ein. Ohne diese Einstellung bleibt das Erstellen von Gastlinks gesperrt.
4. **Aufräumen (optional):** `select public.travel_match_purge('30 days');` als Service-Rolle, z. B. per Cron. Nicht automatisch geplant.

## Schnittstelle für die Miniatur

- `TravelMatchEngine.highlights(store:limit:) -> [TravelMatchHighlight]`: Matches der Mitreisenden plus Gewinner aus dem zuletzt geladenen Gäste-Stand. Rein lokal, keine Netzanfrage.
- `Notification.Name.travelMatchDidChange` (`object` = `store.root`) nach jeder Aktualisierung, Beendigung oder Übernahme.
- `TravelMatchEngine.entries(places:me:)` und `.suggestion(places:me:)` für eigene Darstellungen.

## API (`POST travel-match`, JSON)

Gast, ohne Anmeldung: `guest.view {token, voter_key?}`, `guest.vote {token, voter_key, name?, votes:{placeID: true|false|null}}`.
Besitzer, mit Nutzer-JWT: `owner.create {title, candidates:[{id,title,category?,address?}], expires_in_hours?, max_voters?, show_address?, trip_id?}` → `{session_id, token, expires_at}`, `owner.results {session_id}`, `owner.revoke {session_id}`, `owner.list {trip_id?}`.
Fehler: 400 ungültig, 401 nicht angemeldet, 403 nicht erlaubt, 404 unbekannt, 410 beendet, 413 zu groß, 429 Limit.

## Bekannte Grenzen

- Der Besitzer ist die (anonyme) Supabase-Anmeldung des iPhones. Geht sie verloren, sind Ergebnisse alter Runden nicht mehr abrufbar; dann Link neu erstellen. Der Token liegt nur lokal in `travel-match.json` (Dateischutz „complete“) im Reiseordner.
- Kein Ratenlimit pro IP in der Funktion; begrenzt wird über Gäste-Limit, Anfragegröße und Widerruf. Bei Missbrauch Rate-Limit am Hoster der Seite oder per Supabase-Gateway ergänzen.
- Realtime gibt es nicht; Ergebnisse werden über „Ergebnis aktualisieren“ geholt.
- Swift-Build und -Tests nicht von mir gelaufen (zentral); `TravelMatch.swift` und die Tests sind nur syntaktisch geparst.
