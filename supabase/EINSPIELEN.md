# Fünf Server-Änderungen einspielen

Stand 26.12.2026. Vorbereitet und lokal getestet, **nicht eingespielt**. Es braucht eine ausdrückliche Freigabe.

## Was fehlt live

| Reihenfolge | Migration | Wirkung | Ohne sie |
| --- | --- | --- | --- |
| 1 | `20261105150000_synced_address_checks` | Entfernt unsichere Links beim Schreiben | Nur die App prüft Links |
| 2 | `20261215224500_trip_storage_cleanup` | Löscht Dateien gelöschter Reisen zuverlässig nach | Dateien können übrig bleiben |
| 3 | `20261216000500_trip_invitation` | Einladungslink prüfen und erneuern | Link läuft nach 30 Tagen ab und lässt sich nicht erneuern |
| 4 | `20261216002000_account_deletion` | Konto löschen | „Konto löschen“ meldet, dass es nicht verfügbar ist |
| 5 | `20261226120000_trip_member_removal` | Personen aus einer Reise entfernen und sperren | Die App blendet „Mitglieder“ in der Reisegruppe aus |

Die Reihenfolge ist fest: 4 baut auf 2 und 3 auf, 5 auf 4.

Dazu gehören drei Edge Functions: `delete-trip`, `leave-trip` und `delete-account`. Am 26.12.2026 antwortete `delete-account` live mit 404, die beiden anderen sind in einer Fassung vorhanden, die nicht mit dem Repo verglichen wurde.

## Ablauf

`supabase db push` nicht benutzen. Die Historie in Produktion weicht vom Repo ab (siehe `QA-RELEASE-R2.md`).

1. Datensicherung anlegen. Definitionen und Rechte von `join_trip_for_user`, `sanitize_place_images`, `sanitize_collection_thumbnail` und `album_is_public_web_address` sichern, ebenso die Rechte auf `trips` und den Quelltext der Live-Fassungen von `delete-trip` und `leave-trip`.
2. Prüfen, dass keine der fünf Versionen in `supabase_migrations.schema_migrations` steht.
3. Jede Datei einzeln als eine Transaktion ausführen und danach ihre Version eintragen. Beim ersten Fehler zurückrollen und anhalten.
4. Direkt nach Migration 2 `delete-trip` und `leave-trip` veröffentlichen, nach Migration 4 `delete-account`. Die Einstellung `verify_jwt` der Live-Fassungen beibehalten.
5. Mit einem frischen Testkonto prüfen: Reise anlegen, einladen, beitreten, Link erneuern, Person entfernen und wieder zulassen, verlassen, löschen, Konto löschen. Keine echten Reisen verwenden.

Migration 3 ändert, welche Spalten von `trips` die App direkt schreiben darf. Die aktuelle App schreibt nur erlaubte Spalten; ältere Fassungen wurden nicht geprüft.

## Offen vor Migration 4

Supabase Auth kann ein Konto eventuell nicht löschen, solange ihm Dateien in fremden Reisen gehören. Das ist nur mit einem getrennten Supabase-Projekt zu klären (`supabase/tests/account_deletion/README.md`).

## Lokal nachstellen

`run.sh` in `synced_file_values`, `trip_cleanup`, `trip_invitation`, `account_deletion` und `member_removal` unter `supabase/tests/`. Am 26.12.2026 endeten alle unter PostgreSQL 16 ohne Fehler.

## Zurück

Vor dem Abschluss: Transaktion zurückrollen. Danach gelten die Abschnitte „Rückfall“ in den README-Dateien der Tests. Offene Löschaufträge nicht entfernen.
