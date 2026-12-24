# R4 · Dateibereinigung nach dem Löschen einer Reise

Stand 15.12.2026 · Sol · Lokaler Entwurf ohne Deployment oder Zeitplan.

## Lokale Prüfung

Im Projektstamm mit Deno 2, Zsh und PostgreSQL 17 im PATH ausführen.

```sh
zsh supabase/tests/trip_cleanup/run.sh
```

Der Lauf verwendet Deno ohne Netz, ein neues PostgreSQL-Verzeichnis, ausschließlich einen Unix-Socket, die Rollen- und Storage-Stubs aus `synced_file_values` und synthetische Reisen. Beim Beenden entfernt er nur den eigenen temporären Cluster. Die Deno-Tests verwenden einen nachgebildeten Storage-Client. Die SQL-Tests ändern ausschließlich Stub-Datensätze, um Antworten der Storage-API zu simulieren.

Geprüft werden unter anderem Rollengrenzen, ein Rollback nach Einreihen des Auftrags, Austritt eines Mitglieds, Löschung durch den Eigentümer, erneuter Aufruf mit fremder Identität, Teilfehler, gemischte Großschreibung, über 500 Dateien, Prüfung der Restmenge und ein Sitzungswechsel. Ein wieder belegter Reisebezeichner blockiert den Nachlauf. Offen bleiben echte Storage-API, Authentifizierung über HTTP, eingebundene SDK-Version, laufende Uploads, parallele Aufrufe und die produktiven Datenbankrechte. Die Tests ersetzen keine Abnahme im isolierten Supabase-Projekt.

## Vertrag und Ablauf

`delete-trip` und `leave-trip` erhalten wie bisher nur `trip_id`. Die Identität stammt aus `auth.getUser()`. Nur die Serverrolle darf die drei neuen RPCs ausführen. Die Auftragsliste liegt in einem privaten Schema mit RLS. Ein Auftrag enthält seine ID, Reise-ID, Auftraggeber und Zeitstempel. Nach bestätigter Leerung wird die Zeile entfernt. Ein Auftrag hängt weder am gelöschten Reisedatensatz noch am Fortbestand einer App-Sitzung.

| HTTP 200 | Bedeutung |
| --- | --- |
| `{"status":"left"}` | Nur die Mitgliedschaft wurde entfernt. |
| `{"status":"deleted","storageCleanup":"complete"}` | Reise gelöscht und keine zugehörigen Storage-Einträge mehr gefunden. |
| `{"status":"deleted","storageCleanup":"incomplete"}` | Reise gelöscht. Auftrag zur Bereinigung bleibt bei Fehler oder ausgeschöpfter Seitengrenze offen. |
| `{"status":"gone","storageCleanup":"incomplete"}` | Bei einem erneuten Aufruf konnte der bisherige Auftraggeber den Nachlauf noch nicht abschließen. |
| `{"status":"gone","storageCleanup":"complete"}` | Der bisherige Auftraggeber hat den offenen Nachlauf abgeschlossen. |
| `{"status":"gone"}` | Reise fehlt. Es gibt keinen für diese Identität sichtbaren offenen Auftrag. Keine Aussage über die Dateilöschung. |

Die Edge Function gibt Auftrags-ID, Dateipfade und interne Fehlerdetails nie an die App zurück. Ungültige Reise-ID ergibt 400, fehlende Anmeldung 401, unzulässige Aktion 403 und Austritt eines Eigentümers mit weiteren Mitgliedern 409. Bei fehlender Migration oder Fehler der ersten RPC scheitert der Vorgang ohne direkten Löschversuch durch die Funktion. Nach Verbindungsabbruch kann der Status unklar bleiben. Dieselbe Aktion mit derselben Identität wiederholen.

Die Datenbank sperrt die Reise, prüft die Rolle und legt den Auftrag in derselben Transaktion wie die Löschung an. Der Nachlauf liest bis zu 100 Namen aus `storage.objects` je Seite unter dem kanonischen UUID-Ordner der Reise, unabhängig von Großschreibung, nur in `trip-files`, `trip-images` und `trip-album`. Die Storage-API entfernt die Objekte. Ein Durchgang verarbeitet bis zu fünf Seiten. Erst ein neuer Datenbankabruf ohne Restdateien bestätigt den Abschluss. Der Nachweis erfasst den jeweiligen Metadatenstand. Anbieter-Backups, verspätete Uploads, lokale Kopien und vor Einführung verwaiste Dateien sind separat zu prüfen.

## Einführung und Nachlauf

1. Im isolierten Ziel die Migrationshistorie, Rollenrechte, die drei Buckets und die aktuellen Bundles von `delete-trip` und `leave-trip` abgleichen und sichern. Datenfluss und Rückfall erst mit Wegwerfreisen prüfen. Kein pauschales `db push`.
2. Nach gesonderter Freigabe ausschließlich [20261215224500_trip_storage_cleanup.sql](../../migrations/20261215224500_trip_storage_cleanup.sql) als Transaktion anwenden. Vor dem Funktionswechsel prüfen, dass die beiden Clientrollen keinen Zugriff auf die RPCs haben und die Serverrolle über die Funktion alle passenden Storage-Einträge sieht. Die Skripte und Berechtigungen müssen zum Zielprojekt passen.
3. Beide Edge Functions mit [trip_lifecycle.ts](../../functions/_shared/trip_lifecycle.ts) gemeinsam umstellen. Den Zeitraum mit alten Funktionen von Löschanfragen freihalten. Bei Storage-Ausfall die Antwort `incomplete` und die offene Auftragszeile prüfen. Nach Wiederherstellung denselben Aufruf wiederholen. Auch einen abgebrochenen Erstaufruf sowie ein anderes Mitglied und unveränderte fremde Dateien testen.
4. Für den manuellen Nachlauf in einer vertrauenswürdigen serverseitigen Wartungsumgebung mit bereits autorisiertem Supabase-Admin-Client `admin` den folgenden Export aufrufen. Keine Schlüssel in App, Skript oder Protokoll ablegen. Es wird kein öffentlicher Endpunkt und kein Hintergrundjob installiert.

```ts
import { retryTripCleanups } from "../../functions/_shared/trip_lifecycle.ts";
const { complete, incomplete } = await retryTripCleanups(admin);
console.log({ complete, incomplete });
```

Pro Aufruf werden höchstens zehn der am längsten nicht versuchten Aufträge bearbeitet. Nach erfolgreicher Bereinigung bis zum leeren Ergebnis wiederholen. Bei wiederholten Fehlern Rollen, Bucket-Verfügbarkeit und blockierte IDs prüfen. Parallel arbeitende Aufrufer können dieselben Dateinamen erneut sehen. Bei unklarem Status zählt der verbleibende Auftrag. Die Betreiber müssen vor Freigabe Zuständigkeit und Häufigkeit des Nachlaufs festlegen, da die App nach einer Löschung eventuell keine Reise-ID mehr hält.

## Rückfall

Neue Löschanfragen zunächst pausieren. Offene Aufträge erhalten, Anzahl und Alter prüfen, über den geprüften Nachlauf abschließen und die drei Buckets kontrollieren. Bei einer fehlerhaften RPC die Warteschlange stehen lassen und die RPC gezielt korrigieren. Die frühere Funktionsversion kann keine Aufträge anlegen. Beim Zurückwechseln beide Funktionen gemeinsam zurücksetzen und Löschen bis zur Wiederherstellung der Absicherung deaktiviert lassen. Schema und Auftragsdaten bleiben erhalten. Ein Code-Rückfall stellt bereits gelöschte Reisen und Dateien nicht wieder her.
