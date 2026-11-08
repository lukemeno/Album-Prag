#!/bin/zsh
# Startet ein leeres, temporäres Postgres und räumt es danach wieder weg. Berührt kein Supabase-Projekt.
set -euo pipefail
# Ohne gültiges LC_ALL bricht Postgres auf macOS mit "postmaster became multithreaded" ab.
export LC_ALL=en_US.UTF-8

here=${0:A:h}
migrations=${here:h:h}/migrations
# Kurzer Pfad, weil Postgres-Sockets nur rund 100 Zeichen lang sein dürfen.
work=$(mktemp -d /tmp/sfv.XXXXXX)
log=${TMPDIR:-/tmp}/synced_file_values.log
port=54399
pg=(psql -h "$work" -p "$port" -U postgres -v ON_ERROR_STOP=1 -q)

cleanup() { pg_ctl -D "$work/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$work"; }
trap cleanup EXIT

initdb -D "$work/data" -U postgres -A trust -E UTF8 --locale=C >/dev/null
pg_ctl -D "$work/data" -w -l "$work/server.log" -o "-p $port -k $work -c listen_addresses=''" start >/dev/null

apply_base() {
  "${pg[@]}" -d "$1" -f "$here/00_stubs.sql"
  for name in 202609210001_shared_album 202610020001_collection_entries \
              20261016153440_flexible_trip_calendar 20261016173324_trip_groups_votes; do
    "${pg[@]}" -d "$1" -f "$migrations/$name.sql"
  done
}

new_migration=("$migrations"/*_synced_file_value_checks.sql(N))
address_migration=("$migrations"/*_synced_address_checks.sql(N))

{
  print "== Verhalten"
  "${pg[@]}" -d postgres -c 'create database behavior' -c 'create database dirty'
  apply_base behavior
  for file in $new_migration $address_migration; do "${pg[@]}" -d behavior -1 -f "$file"; done
  "${pg[@]}" -d behavior -f "$here/10_behavior_test.sql" 2>&1 | sed -E 's/^psql:[^ ]* NOTICE:  //'
  print "== Adressen für Seitenabrufe"
  "${pg[@]}" -d behavior -f "$here/20_address_test.sql" 2>&1 | sed -E 's/^psql:[^ ]* NOTICE:  //'

  print "== Migration mit vorhandener unsicherer Zeile"
  apply_base dirty
  "${pg[@]}" -d dirty <<'SQL'
insert into public.trips (id, payload, invite_token_hash) values ('11111111-1111-4111-8111-111111111111', '{}', 'h');
insert into public.documents (trip_id, id, name, filename, storage_path, updated_at)
values ('11111111-1111-4111-8111-111111111111', 'x', 'x', '../album.json', 'p', now());
SQL
  [[ -n "$new_migration" ]] || { print "FAILED: Migration fehlt"; exit 1; }
  if "${pg[@]}" -d dirty -1 -f "$new_migration[1]" >/dev/null 2>&1; then
    print "FAILED: Migration lief trotz unsicherer Zeile durch"; exit 1
  fi
  left=$("${pg[@]}" -d dirty -At -c "select count(*) from pg_proc where proname like 'album_%'")
  [[ "$left" == 0 ]] || { print "FAILED: Migration hat $left Funktionen hinterlassen"; exit 1; }
  print "ok: Migration bricht vollständig ab und hinterlässt nichts"
  print "ALLES BESTANDEN"
} 2>&1 | tee "$log"
