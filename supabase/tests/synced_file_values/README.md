# Tests für synchronisierte Datei- und Bildwerte

Prüft die Migrationen `*_synced_file_value_checks.sql` und `*_synced_address_checks.sql` in einem leeren, temporären Postgres 17.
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

## Adressen für Seitenabrufe (`*_synced_address_checks.sql`, Prüfungen in `20_address_test.sql`)

Vor dieser Migration aufgeschrieben.

12. Ein einteiliger Host erreicht ein Gerät im Heimnetz (`http://nas/`, auch `nas.`).
13. Eine Heimnetz-Endung kommt durch (`.lan`, `.home`, `.internal`, `.intranet`, `.corp`, `.localdomain`, `.arpa`, `.nas`, `.ip`, `fritz.box`), auch in Großbuchstaben oder als Unterdomain wie `nas.fritz.box`.
14. Die Endung ist mit Unicode getarnt und wird erst beim Abruf umgewandelt (`router。lan`, `127.0.0.①`, `router.ⓛan`, `ⓕritz.box`).
15. `sourceURL`, `url` oder `canonicalURL` bleiben offen, weil nur Bildadressen geprüft werden, auf einem der Wege REST, `update` oder `sync_trip_v2`.
16. Ein Wert ohne Schema umgeht die Prüfung, obwohl die App `https://` ergänzt (`router.lan/admin`, `Schau mal http://nas/`).
17. Ein anderes Schema bleibt als Link erhalten (`album://join/x`, `javascript:`, `file:`).
18. Eine echte Adresse geht verloren: `http`-Seite, Umlaut-Domain, Adresse ohne Schema, leerer Wert, oder eine Domain, die nur ähnlich heißt (`foo.box`, `home.de`, `local.de`, `fritz.boxen.de`).
19. Das Entfernen trifft zu viel: Die jeweils andere Adresse, Titel oder unbekannte JSON-Felder fallen mit weg.
20. Eine unsichere Adresse hält den Stapel in `sync_trip_v2` auf (wie Punkt 8).
