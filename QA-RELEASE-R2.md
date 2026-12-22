# R2 · Gemeinsame Reise

15.12.2026 · Sol · Repository 7ffac92 · **Teilprüfung bestanden, Geräteabnahme offen**

## Produktion lesend verglichen

Supabase CLI 2.84.2, Ziel prag-album über project.yml und Projektliste abgeglichen. Temporäres Arbeitsverzeichnis. Nur Migrationshistorie, Funktionsmetadaten und Funktionsquellen gelesen. Keine Nutzerdaten abgefragt, kein Deployment, keine Produktionsschreibvorgänge.

SQL zum Nachvollziehen mit `supabase db query --linked` im richtigen Projekt

```sql
select version, name from supabase_migrations.schema_migrations order by version;
select proname, position('sourceURL' in prosrc) > 0 as source,
       position('canonicalURL' in prosrc) > 0 as canonical
from pg_proc where pronamespace = 'public'::regnamespace
and proname in ('album_is_public_link','album_is_public_web_address',
                'sanitize_place_images','sanitize_collection_thumbnail');
```

Je 21 Migrationen, davon 15 mit gleicher Version und gleichem Namen. Namen belegen keine inhaltliche Gleichheit.

| Name | Repository | Produktion |
| --- | --- | --- |
| collection_entries | 202610020001 | 20261002122207 |
| assistant_usage | 202610030001 | 20261003152836 |
| assistant_usage_hardening | 202610210001 | 20261021082349 |
| discovery_catalog_cache | 202610230001 | 20261130150732 |
| place_photo_pipeline | 202610260001 | 20261026223140 |
| synced_address_checks | 20261105150000 | fehlt |
| discovery_type_roots | fehlt | 20261130151715 |

`20261105140000_synced_file_value_checks` ist registriert. `album_is_public_link` fehlt. Die drei übrigen abgefragten Funktionen enthalten weder sourceURL noch canonicalURL. Damit fehlen auch im aktiven Funktionscode die entsprechenden Prüfungen aus der zweiten Novembermigration.

## Edge Functions

Über `supabase functions list` und je Funktion `supabase functions download --use-api` in separaten temporären Verzeichnissen jede ausgelieferte TypeScript-Datei byteweise mit dem entsprechenden Repositorypfad verglichen. Lokale Zusatzdateien, Laufzeitkonfiguration, Secrets und Verhalten sind nicht Bestandteil dieses Vergleichs.

| Live-Version | Abweichende Dateien, Hilfsdateien unter _shared |
| --- | --- |
| create-trip 5, join-trip 5, leave-trip 3, delete-trip 3, assistant-chat 7 | keine |
| place-rating 3 | assistant_validation.ts, place_photo.ts |
| place-enrichment 7, place-enrichment-worker 7 | jeweils wikimedia_photos.ts, assistant_validation.ts, place_photo.ts |
| place-photo 16 | wikimedia_photos.ts |
| discover-places 5 | index.ts, wikimedia_photos.ts, discovery_source.ts |
| travel-match 2 | index.ts, travel_match_guest_html.ts und travel_match.ts fehlen lokal |

Kein pauschaler Push. Vor einer Freigabe gleichnamige Migrationen inhaltlich vergleichen, Herkunft der nur produktiven Änderungen klären und betroffene Funktionsbundles einzeln sichern. Adressmigration auf isolierter Kopie mit produktionsgleichem Schema prüfen. Vorherige Funktionsdefinitionen und Rechte sichern, Wiederherstellung auf Kopie proben. Eine Rückkehr zum alten Code stellt beim Schreiben entfernte Feldwerte nicht wieder her. Dafür vorab Datensicherung und Wiederherstellung prüfen.

## Isolierte Vorprüfung

PostgreSQL 17.9, temporäre leere Cluster mit ausschließlich lokalem Unix-Socket, danach entfernt. `zsh supabase/tests/synced_file_values/run.sh` endete mit Exit 0 und ALLES BESTANDEN. Beide Novembermigrationen, Adressfälle und Abbruch bei unsicherer Bestandszeile geprüft.

Zusätzlicher einmaliger SQL-Test über getrennte psql-Sitzungen, Exit 0. Gleiche vier Basismigrationen wie in run.sh, beide Novembermigrationen, 00_stubs.sql und Einrichtung aus 10_behavior_test.sql bis zum Rollenwechsel. A und B als Mitglieder, C ohne Mitgliedschaft, pro Zugriff Rolle authenticated und jeweils eigene request.jwt.claim.sub. Über collection_entries mit id probe und Versionsbedingung nachstellbar.

1. A legt Version 1 an. B liest 1 und Text A.
2. A aktualisiert auf 2. B schreibt mit erwarteter Version 1 und trifft 0 Zeilen. B liest 2 und Text A2, schreibt mit erwarteter Version 2 erfolgreich. A liest 3 und Text B.
3. C sieht 0 Zeilen und aktualisiert 0 Zeilen. Nach Entfernen der Mitgliedschaft von B gilt dasselbe für B. A liest unverändert 3 und Text B.

Das belegt die Zeilenrechte und die Wirkung eines expliziten Versionsfilters bei versetzten Zugriffen. Offen bleiben parallele Transaktionen, Konfliktauflösung der App und die vollständige Supabase-Kette. Keine Xcode-Tests. QA/backend-client-qa.py nutzt standardmäßig Produktion und erzeugt drei Nutzer. AlbumTests/SupabaseSwiftIntegrationTests.swift nutzt die Bundle-Konfiguration. Beide blieben aus. Kein Docker im PATH und keine lokale Supabase-Konfiguration im Repository.

## Noch erforderlich für R2 und R3

* Isolierte Supabase-Umgebung mit Auth, Storage, Realtime, Funktionsbundles und nachvollziehbarem Schema bereitstellen. Testziel beider Clients explizit prüfen, eigene Testidentitäten und bereinigbare Wegwerfreise verwenden. Keine persönlichen Reisen.
* Zwei iPhones, ersatzweise zwei Simulatoren zur Vorprüfung. Einladung zweimal öffnen, Idee und Ausgabe offline erfassen, App schließen, Netz wiederherstellen, PDF und Foto auf beiden Seiten prüfen, Reise wechseln und zurückkehren. Pro Gerät Build, OS, IDs der synthetischen Einträge, Versionen, Anzahl und Dateiprüfsummen vorher und nachher festhalten. Keine Duplikate, Verluste oder fremden Inhalte. Hardwarefall separat offenhalten.
* R3 ergänzt abgelaufene Einladung, konkurrierende Offline-Änderungen, Entzug der Mitgliedschaft mit ausstehenden Änderungen, Austritt, Löschung und verspätete Antworten nach Reisewechsel. Sichtbare Konfliktmeldung, Wiederbeitritt, lokale und geteilte Daten sowie Wiederherstellung nach Gerätewechsel prüfen. Danach R2 wiederholen und nur die zugehörigen Testdaten bereinigen.

## R3 · Lokaler Nachweis am 15.12.2026

Codex, Luna und Sol · Arbeitskopie auf 7ffac92 · Simulator Album-Tageslicht · iPhone 17 Pro mit iOS 27.0 · Xcode 27.3. Das Ergebnis in `.qa-results/current/seventh-unit.xcresult` enthält 403 Tests, davon 395 bestanden und 8 übersprungen.

| Fall | Prüfung | Ergebnis |
| --- | --- | --- |
| Unterbrechung unterwegs | `TwoClientOfflineTests`, zwei getrennte Stores, gemeinsamer Testtransport und Neustart | Idee und beide Ausgaben bleiben erhalten. Wiederholter Abgleich dupliziert sie nicht. |
| Wechsel des Albums | `TwoClientOfflineTests`, Antwort beim Wechsel verzögern | Kein Eintrag im anderen Album und kein erneuter Start des alten Realtime-Abos. |
| Mitgliedschaft verloren | `InvitationAccessTests`, falsche Reise, falscher Nutzer, Widerruf, keine Sitzung | Kein stiller Beitritt. Gespeicherte Einladung und lokale Änderungen bleiben erhalten. Der alte Link wird nach erkanntem Zugriffsverlust nicht zum Teilen angeboten. |
| Beitritt | `InvitationAccessTests` und `TripLibraryTests` | Fehler unterscheiden ungültige Einladungen und Netzverlust. Wiederholte erfolgreiche Einladung öffnet nur eine lokale Kopie. |
| Austritt und Löschung | `TripLibraryTests` | Ein Serverfehler lässt die Reise intakt. Nach erfolgreichem Serveraustritt und lokalem Fehler verhindert eine Markierung versehentliches Wiederöffnen. Ein fehlender Beleg für die Dateilöschung löst einen Hinweis aus. |
| Weitergabe | UI-Prüfung in `.qa-results/current/fifth-ui.xcresult` | Die Hinweise vor dem Erstellen der Einladung sind sichtbar. Die echte Share Extension im Simulator erzeugt beim Abbrechen 0, beim Speichern und nach erneutem Start genau 1 Sammlungseintrag. |

Die beiden Stores teilen sich einen Testtransport im Prozess. Es gab keinen vollständigen Abgleich zweier Simulatoren oder Geräte über Supabase. Echte Dateiübertragung, parallele Konflikte und Wiederherstellung auf einem neuen Gerät bleiben offen. Die [neue lokale Migration für die Bereinigung](supabase/tests/trip_cleanup/README.md) entstand nach dem obigen Vergleich mit Produktion.

## 16.12.2026 · Sitzung und Einladungslink

* Luna hat für Abgleich, Bildersuche, Entdecken und Assistenz die anonyme Erstanmeldung vereinheitlicht. Ein bloßer Lesebedarf wie die Anzeige einer Galerie darf keine neue Identität anlegen. Ein verlorener Zugang bleibt nach Neustart sichtbar. Ein bewusster erneuter Beitritt aktualisiert das bestehende Album samt neuem Link. Der temporäre Download ersetzt keine lokalen Bearbeitungen.
* Zeit hat Hinweise zu den geteilten Daten und zum Gerätewechsel bei Absender und Empfänger ergänzt. Ein Beitritt mit einer neuen Identität überträgt keine Eigentümerrechte.
* Die [Servermigration zur Erneuerung](supabase/tests/trip_invitation/README.md) ergänzt die Funktionen für Status und Erneuerung eines Links. Sie wurde isoliert mit PostgreSQL 17.9 zweimal geprüft, einschließlich nebeneinander laufender Anfragen. Nur der Eigentümer kann den Link nach Bestätigung ersetzen. Der alte Link verfällt sofort, die übrigen Mitgliedschaften bleiben bestehen. Mit altem Backend prüft die App den vorhandenen Link nur lesend. Bei einem Konflikt oder unklarem Ergebnis wird kein zweiter Schreibversuch ausgelöst.
* Getrennt behandeln und vor dem Einsatz in einer Testumgebung prüfen. Neben der November-Migration für Adressen fehlen auf dem zuletzt gelesenen Produktionsstand die beiden seitdem lokal erstellten Migrationen für Dateibereinigung und Einladungen. Die [Kontolöschung](supabase/tests/account_deletion/README.md) kommt als vierte Migration hinzu und setzt die Bereinigungsaufträge voraus. Keine der Änderungen wurde hier ausgerollt.
