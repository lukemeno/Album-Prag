#!/bin/zsh
set -euo pipefail
export LC_ALL=en_US.UTF-8
here=${0:A:h}
base=${here:h:h}

deno test --cached-only --no-lock "$base/functions/_shared/trip_lifecycle_test.ts"
work=$(mktemp -d /tmp/album-cleanup.XXXXXX)
cleanup() {
  pg_ctl -D "$work/data" -m immediate stop >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT
initdb -D "$work/data" -U postgres -A trust -E UTF8 --locale=C >/dev/null
pg_ctl -D "$work/data" -w -l "$work/server.log" -o "-p 54398 -k $work -c listen_addresses='' -c wal_level=logical" start >/dev/null
psql -X -h "$work" -p 54398 -U postgres -d postgres -v ON_ERROR_STOP=1 -q -1 \
  -f "$base/tests/synced_file_values/00_stubs.sql" \
  -f "$base/migrations/202609210001_shared_album.sql" \
  -f "$base/migrations/20261215224500_trip_storage_cleanup.sql" \
  -f "$here/behavior.sql"
# A fresh session must see the pending job after the deletion commits.
psql -X -h "$work" -p 54398 -U postgres -d postgres -v ON_ERROR_STOP=1 -q <<'SQL'
set role service_role;
do $$
declare job uuid;
begin
  select job_id into strict job from public.album_trip_cleanup_pending();
  if public.album_trip_cleanup_batch(job)->>'status' is distinct from 'pending' then
    raise exception 'unfinished cleanup not recoverable across sessions';
  end if;
  raise notice 'ok: committed job remains visible to a new service session';
end $$;
reset role;
-- Simulate reusing the ID in the isolated database. Old jobs may not affect it.
insert into public.trips(id,invite_token_hash) values ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','replacement');
set role service_role;
do $$
declare job uuid;
begin
  select job_id into strict job from public.album_trip_cleanup_pending();
  if public.album_trip_cleanup_batch(job)->>'status' is distinct from 'blocked' then
    raise exception 'active trip must block cleanup';
  end if;
  raise notice 'ok: active trip protected';
end $$;
SQL
