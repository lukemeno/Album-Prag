#!/bin/zsh
set -euo pipefail
export LC_ALL=en_US.UTF-8
here=${0:A:h}
base=${here:h:h}
work=$(mktemp -d /tmp/album-account.XXXXXX)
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
for file in "$base/migrations"/{202609210001,202609220001,202610020001,202610030001,20261010185313,20261016153440,20261016173324,20261016181854,20261016182249,202610210001,202610230001,202610260001,20261105140000,20261105150000,20261215224500,20261216000500,20261216002000}_*.sql; do
  "${pg[@]}" -1 -f "$file"
done
"${pg[@]}" -f "$here/behavior.sql"

cd "$work"
actor=10000000-0000-4000-8000-000000000003
early=10000000-0000-4000-8000-000000000004
function wait_for_sessions() {
  local first_name=$1 second_name=${2:-$1} count=$#
  cat <<SQL
reset role;
do \$\$
begin
  for i in 1..300 loop
    perform pg_stat_clear_snapshot();
    if (select count(*) from pg_stat_activity where application_name in ('$first_name','$second_name') and wait_event_type='Lock')=$count then
      return;
    end if;
    perform pg_sleep(0.02);
  end loop;
  raise exception 'concurrent writers did not block';
end \$\$;
commit;
SQL
}

# A new ownership commits before the pending confirmation acquires the lock.
# The stale, initially empty preview must never delete that new trip.
"${pg[@]}" >/dev/null <<SQL &
begin;
set role service_role;
select public.create_trip_for_user('$early','new-owner');
\! touch created
$(wait_for_sessions confirming)
SQL
first=$!
for i in {1..300}; do [[ -f created ]] && break; sleep 0.02; done
[[ -f created ]]
PGAPPNAME=confirming "${pg[@]}" -c "set role service_role; select public.album_account_confirm('$early','[]','[]')->>'status';" >changed &
check=$!
wait "$first"
wait "$check"
[[ $(<changed) = changed ]]
[[ $("${pg[@]}" -c "select count(*) from public.trips where invite_token_hash='new-owner'") = 1 ]]

# Confirmation wins first. Neither a waiting create nor join may commit.
"${pg[@]}" >ready <<SQL &
begin;
set role service_role;
select public.album_account_confirm('$actor','[]','[]')->>'status';
\! touch confirmed
$(wait_for_sessions creating joining)
SQL
first=$!
for i in {1..300}; do [[ -f confirmed ]] && break; sleep 0.02; done
[[ -f confirmed ]]
PGAPPNAME=creating "${pg[@]}" -c "set role service_role; select public.create_trip_for_user('$actor','late');" >create.log 2>&1 &
creating=$!
PGAPPNAME=joining "${pg[@]}" -c "set role service_role; select public.join_trip_for_user('$actor','guest');" >join.log 2>&1 &
joining=$!
wait "$first"
[[ $(<ready) = ready ]]
if wait "$creating"; then echo 'late create committed'; exit 1; fi
if wait "$joining"; then echo 'late join committed'; exit 1; fi
grep -q ALBUM_ACCOUNT_UNAVAILABLE create.log
grep -q ALBUM_ACCOUNT_UNAVAILABLE join.log
[[ $("${pg[@]}" -c "select count(*) from public.trip_members where user_id='$actor'") = 0 ]]
[[ $("${pg[@]}" -c "select count(*) from public.trips where invite_token_hash='late'") = 0 ]]
echo 'ok: earlier creation invalidates confirmation, later create and join blocked'

if [[ ${1:-} = --integration ]]; then
  client=$(command -v psql)
  deno run --check --cached-only --no-lock --allow-run="$client" "$here/integration.ts" "$work" "$client"
fi
