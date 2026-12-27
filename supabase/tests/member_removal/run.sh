#!/bin/zsh
set -euo pipefail
export LC_ALL=en_US.UTF-8
here=${0:A:h}
base=${here:h:h}
work=$(mktemp -d /tmp/album-member.XXXXXX)
cleanup() {
  pg_ctl -D "$work/data" -m immediate stop >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT
initdb -D "$work/data" -U postgres -A trust -E UTF8 --locale=C >/dev/null
pg_ctl -D "$work/data" -w -l "$work/server.log" -o "-p 54398 -k $work -c listen_addresses='' -c wal_level=logical" start >/dev/null
pg=(psql -X -h "$work" -p 54398 -U postgres -d postgres -v ON_ERROR_STOP=1 -qAt)
"${pg[@]}" -f "$base/tests/synced_file_values/00_stubs.sql" -c 'create schema extensions; create extension pgcrypto schema extensions;'
"${pg[@]}" <<'SQL'
create function storage.filename(name text) returns text language sql immutable as $$
  select regexp_replace(name, '^.*/', '')
$$;
SQL

"${pg[@]}" <<'SQL'
alter table auth.users add column is_anonymous boolean not null default true;
create function auth.role() returns text language sql stable as $$
  select nullif(current_setting('request.jwt.claim.role',true),'')
$$;
SQL
# Use production table definitions only. Skip Vault, pg_net and scheduling.
sed '/^create table place_enrichment_private.worker_config/,$d' "$base/migrations/20261015222452_place_enrichment_jobs.sql" | "${pg[@]}"
for file in "$base/migrations"/{202609210001,202609220001,202610020001,202610030001,20261010185313,20261016153440,20261016173324,20261016181854,20261016182249,202610210001,202610230001,202610260001,20261105140000,20261105150000,20261215224500,20261216000500,20261216002000,20261226120000}_*.sql; do
  "${pg[@]}" -1 -f "$file"
done
"${pg[@]}" -f "$here/behavior.sql"

# A join that waits behind a removal must see the new link and the block.
trip=cccccccc-cccc-4ccc-8ccc-cccccccccccc
owner=10000000-0000-4000-8000-000000000001
member=10000000-0000-4000-8000-000000000002
"${pg[@]}" -c "insert into public.trips(id,invite_token_hash) values('$trip','race');
  insert into public.trip_members(trip_id,user_id,role) values('$trip','$owner','owner'),('$trip','$member','member');"
cd "$work"
"${pg[@]}" >/dev/null <<SQL &
begin;
set role authenticated; set request.jwt.claim.sub='$owner';
select public.remove_trip_member('$trip','$member');
reset role;
\! touch removed
do \$\$
begin
  for i in 1..300 loop
    perform pg_stat_clear_snapshot();
    if exists (select from pg_stat_activity where application_name='joining' and wait_event_type='Lock') then return; end if;
    perform pg_sleep(0.02);
  end loop;
  raise exception 'join did not wait';
end \$\$;
commit;
SQL
first=$!
for i in {1..300}; do [[ -f removed ]] && break; sleep 0.02; done
[[ -f removed ]]
[[ $(PGAPPNAME=joining "${pg[@]}" -c "set role service_role; select public.join_trip_for_user('$member','race') is null;") = t ]]
wait "$first"
[[ $("${pg[@]}" -c "select count(*) from public.trip_members where trip_id='$trip'") = 1 ]]
echo 'ok: concurrent join stays out'
