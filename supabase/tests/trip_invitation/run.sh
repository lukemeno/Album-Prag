#!/bin/zsh
set -euo pipefail
export LC_ALL=en_US.UTF-8
here=${0:A:h}
base=${here:h:h}
work=$(mktemp -d /tmp/album-invite.XXXXXX)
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
for file in "$base/migrations"/{202609210001,202609220001,202610020001,20261016153440,20261016173324,20261016181854,20261016182249,20261105140000,20261105150000,20261215224500,20261216000500}_*.sql; do
  "${pg[@]}" -1 -f "$file"
done
"${pg[@]}" -f "$here/behavior.sql"

# Capture the same prior state for two renewals and one old-link join.
cd "$work"
trip=aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa
previous=$("${pg[@]}" -c "select invite_token_hash from public.trips where id='$trip'")
owner="set role authenticated; set request.jwt.claim.sub='10000000-0000-4000-8000-000000000001';"
"${pg[@]}" >winner <<SQL &
begin;
$owner
select public.renew_trip_invitation('$trip','$previous')->>'invite_token';
reset role;
\! touch locked
do \$\$
begin
  for i in 1..250 loop
    perform pg_stat_clear_snapshot();
    if (select count(*) from pg_stat_activity where application_name in ('second','joining') and wait_event_type='Lock')=2 then
      return;
    end if;
    perform pg_sleep(0.02);
  end loop;
  raise exception 'concurrent requests did not block';
end \$\$;
commit;
SQL
first=$!
for i in {1..250}; do [[ -f locked ]] && break; sleep 0.02; done
[[ -f locked ]]
PGAPPNAME=second "${pg[@]}" >second.out 2>second.err -c "$owner select public.renew_trip_invitation('$trip','$previous');" &
second=$!
PGAPPNAME=joining "${pg[@]}" >joined -c "set role service_role; select public.join_trip_for_user('10000000-0000-4000-8000-000000000003','$previous') is null;" &
joining=$!
wait "$first"
wait "$joining"
if wait "$second"; then echo 'Unexpected second renewal'; exit 1; fi
grep -q ALBUM_INVITATION_CHANGED second.err
[[ $(<joined) = t ]]
digest=$(printf '%s' "$(<winner)" | shasum -a 256 | cut -d' ' -f1)
[[ $digest != "$previous" ]]
[[ $("${pg[@]}" -c "set role service_role; select public.join_trip_for_user('10000000-0000-4000-8000-000000000003','$previous') is null;") = t ]]
[[ $("${pg[@]}" -c "select count(*) from public.trip_members where trip_id='$trip'") = 2 ]]
[[ $("${pg[@]}" -c "set role service_role; select public.join_trip_for_user('10000000-0000-4000-8000-000000000004','$digest');") = "$trip" ]]
echo 'ok: concurrent renewal rejected, old link rejected during and after rotation, new link accepted'
