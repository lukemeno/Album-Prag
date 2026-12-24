#!/bin/zsh
# Startet ein leeres, temporäres Postgres, spielt die Reise-Migration und die Travel-Match-Migration ein und prüft
# das Verhalten. Berührt kein Supabase-Projekt. Aufruf: supabase/tests/travel_match/run.sh
set -euo pipefail
export LC_ALL=en_US.UTF-8

here=${0:A:h}
tests=${here:h}
migrations=${tests:h}/migrations
work=$(mktemp -d /tmp/tm.XXXXXX)
log=${TMPDIR:-/tmp}/travel_match.log
port=54398
pg=(psql -h "$work" -p "$port" -U postgres -v ON_ERROR_STOP=1 -q)

cleanup() { pg_ctl -D "$work/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$work"; }
trap cleanup EXIT

initdb -D "$work/data" -U postgres -A trust -E UTF8 --locale=C >/dev/null
pg_ctl -D "$work/data" -w -l "$work/server.log" -o "-p $port -k $work -c listen_addresses=''" start >/dev/null

migration=("$migrations"/*_travel_match.sql(N))
[[ -n "$migration" ]] || { print "FAILED: Migration fehlt"; exit 1; }

{
  "${pg[@]}" -d postgres -c 'create database behavior'
  "${pg[@]}" -d behavior -f "$tests/synced_file_values/00_stubs.sql"
  "${pg[@]}" -d behavior -f "$migrations/202609210001_shared_album.sql"
  "${pg[@]}" -d behavior -1 -f "$migration[1]"
  "${pg[@]}" -d behavior -f "$here/10_behavior_test.sql" 2>&1 | sed -E 's/^psql:[^ ]* NOTICE:  //'
  # Zweiter Durchlauf der Migration darf nicht stillschweigend doppelt anlegen: sie ist absichtlich nicht idempotent.
  if "${pg[@]}" -d behavior -1 -f "$migration[1]" >/dev/null 2>&1; then print "FAILED: Migration lief zweimal durch"; exit 1; fi
  print "ok: Migration bricht bei erneutem Einspielen ab (kein halber Zustand)"
} 2>&1 | tee "$log"
grep -q "ALLES BESTANDEN" "$log" || { print "FAILED: nicht alles bestanden"; exit 1; }
