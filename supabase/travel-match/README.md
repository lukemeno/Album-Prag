# Travel Match: statische Gäste-Seite

Erzeugt die Abstimmungsseite für Gäste als Datei für beliebigen Webspace. Hintergrund und Aktivierung: `TRAVEL-MATCH.md` im Repo-Wurzelordner.

```
deno run --allow-write=. supabase/travel-match/build_static.ts https://<projekt>.supabase.co/functions/v1/travel-match supabase/travel-match/dist
```

Erwartet die https-Adresse der Funktion `travel-match` (oder `http://localhost:54321/…` zum Ausprobieren). Schreibt `dist/index.html` und `dist/_headers`. Die Adresse wird fest in Seite und CSP eingebaut. Link-Format für Gäste: `https://<host>/<pfad>/#t=<token>`.

Tests: `cd supabase/functions && deno test --no-check _shared/travel_match_test.ts _shared/travel_match_guest_html_test.ts` und `supabase/tests/travel_match/run.sh`.
