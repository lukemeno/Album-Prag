# Personen aus einer Reise entfernen

26.12.2026 · Lokaler Stand der [Migration](../../migrations/20261226120000_trip_member_removal.sql). Kein Deployment und keine Produktivdaten.

## Vertrag mit der App

Alle drei RPCs sind für `authenticated` freigegeben und nur für die Person nutzbar, die die Reise erstellt hat. Alle anderen erhalten SQLSTATE `42501` (`ALBUM_MEMBERS_DENIED`).

1. `trip_group(p_trip_id)` liefert `members` und `blocked`, jeweils mit `user_id` und `name`. Der Name kann leer sein, bis das Gerät der Person nach dem Update einmal abgeglichen hat.
2. `remove_trip_member(p_trip_id, p_user_id)` beendet die Mitgliedschaft, sperrt das Konto für diese Reise und erneuert den Einladungslink. Antwort: `trip_id` und `invite_token`. Ist die Person nicht mehr dabei, folgt `P0002` (`ALBUM_MEMBER_GONE`), und der Link bleibt gültig.
3. `readmit_trip_member(p_trip_id, p_user_id)` hebt nur die Sperre auf. Zum Beitreten braucht die Person den aktuellen Link.

Ein gesperrtes Konto erhält beim Beitritt dieselbe Antwort wie bei einem ungültigen Link.

## Grenzen

* Beiträge und Fotos der entfernten Person bleiben in der Reise. Was bereits auf ihrem iPhone liegt, bleibt dort.
* Konten sind anonym. Wer die App neu installiert und den neuen Link bekommt, kann mit einem neuen Konto beitreten.

## Reproduktion und Rückfall

`supabase/tests/member_removal/run.sh` benötigt zsh und PostgreSQL mit pgcrypto. Geprüft am 26.12.2026 unter PostgreSQL 16 mit einer Kopie des Skripts für bash: Rechte, Linkwechsel, Sperre, Wiederzulassung und ein gleichzeitiger Beitritt.

Zurücknehmen: `join_trip_for_user` in der Fassung aus `20261216002000_account_deletion` wiederherstellen, dann die drei RPCs, `trip_cleanup_private.require_trip_owner` und `trip_cleanup_private.trip_blocks` entfernen. Danach können gesperrte Personen mit einem gültigen Link wieder beitreten.
