# Tests für synchronisierte Datei- und Bildwerte

Prüft die Migration `*_synced_file_value_checks.sql` in einem leeren, temporären Postgres 17.
Kein Docker, kein Supabase-Projekt, keine echten Daten. Stubs ersetzen `auth`, `storage` und die Rollen.

```bash
supabase/tests/synced_file_values/run.sh
```

Das Skript schreibt das Log nach `$TMPDIR/synced_file_values.log` und endet mit einem Fehlercode, wenn eine Prüfung scheitert.

## Wie die Regeln scheitern können

Vor der Migration aufgeschrieben. Jeder Punkt hat eine Prüfung in `10_behavior_test.sql` oder in `run.sh`.

1. Ein Dokument schreibt seine Datei außerhalb des Reiseordners (`../album.json`, `a/b.pdf`, `a\b.pdf`).
2. Ein Dokument überschreibt das PDF eines anderen Dokuments (`filename` passt nicht zur `id`).
3. Ein Dateiname enthält Steuerzeichen, beginnt mit einem Punkt oder ist kein PDF.
4. `image.uploaded.id` verlässt den Bildordner oder ist kein Text.
5. Eine Bildadresse erreicht lokale Dateien, IP-Adressen oder das Heimnetz, auch in versteckter Schreibweise (`2130706433`, `0x7f.1`, Zugangsdaten, `%`, IPv6, `.local`).
6. Ein Weg bleibt offen: REST-Schreibvorgang, `sync_trip_v2`, `update` nach `insert`, Altfeld `remoteImage`.
7. Eine gültige echte Zeile wird abgelehnt oder verändert.
8. Eine unsichere Adresse hält den ganzen Stapel in `sync_trip_v2` auf.
9. Das Bereinigen löscht zu viel: andere Galerie-Einträge, unbekannte JSON-Felder, das `linkPreview`-Bild beim Leeren des Vorschaubilds.
10. Die Prüfungen laufen nur als Superuser, aber nicht als Rolle `authenticated`, weil Rechte an den Funktionen fehlen.
11. Eine schon vorhandene unsichere Zeile lässt die Migration halb angewendet zurück.
