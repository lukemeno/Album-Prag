-- Only synthetic fixtures in the empty, isolated cluster created by run.sh.
create function pg_temp.check_result(ok boolean, label text) returns void language plpgsql as $$
begin
  if ok is distinct from true then raise exception 'FAILED: %', label; end if;
end $$;

insert into auth.users(id) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'), ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
insert into public.trips(id, invite_token_hash) values
 ('abcdefab-1234-1234-1234-abcdefabcdef', 'one'),
 ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee', 'two');
insert into public.trip_members(trip_id,user_id,role)
select t.id, u.id, case when u.id::text like 'a%' then 'owner' else 'member' end
from public.trips t cross join auth.users u;
insert into storage.objects(bucket_id,name) values
 ('trip-files','ABCDEFAB-1234-1234-1234-ABCDEFABCDEF/ticket.pdf'),
 ('trip-images','abcdefab-1234-1234-1234-abcdefabcdef/location/one.jpg'),
 ('trip-album','aBcdefab-1234-1234-1234-abcdefabcdef/author/photo.jpg'),
 ('other','abcdefab-1234-1234-1234-abcdefabcdef/keep.jpg'),
 ('trip-files','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee/keep.pdf'),
 ('trip-files','abcdefab-1234-1234-1234-abcdefabcdef-other/keep.pdf');

do $$
declare r text;
begin
  foreach r in array array['anon','authenticated'] loop
    perform pg_temp.check_result(not has_function_privilege(r, 'public.album_trip_lifecycle(uuid,uuid,text)', 'execute'), 'lifecycle denied');
    perform pg_temp.check_result(not has_function_privilege(r, 'public.album_trip_cleanup_batch(uuid)', 'execute'), 'batch denied');
    perform pg_temp.check_result(not has_function_privilege(r, 'public.album_trip_cleanup_pending()', 'execute'), 'queue denied');
    perform pg_temp.check_result(not has_schema_privilege(r, 'trip_cleanup_private','usage'), 'schema denied');
    perform pg_temp.check_result(not has_table_privilege(r, 'trip_cleanup_private.jobs','select,insert,update,delete'), 'jobs denied');
  end loop;
  raise notice 'ok: queue and RPCs private';
end $$;

set role authenticated;
do $$ begin
  perform public.album_trip_lifecycle('abcdefab-1234-1234-1234-abcdefabcdef', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'delete');
  raise exception 'unexpected access';
exception when insufficient_privilege then null;
end $$;
reset role;

-- Simulate a database error after enqueueing. Neither half may commit.
create function pg_temp.stop_delete() returns trigger language plpgsql as $$
begin raise exception 'test failure' using errcode = 'P0011'; end $$;
create trigger stop_delete before delete on public.trips for each row execute function pg_temp.stop_delete();
set role service_role;
do $$ begin
  perform public.album_trip_lifecycle('abcdefab-1234-1234-1234-abcdefabcdef','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','delete');
  raise exception 'expected failure';
exception when sqlstate 'P0011' then null;
end $$;
reset role;
drop trigger stop_delete on public.trips;
select pg_temp.check_result((select count(*)=2 from public.trips) and not exists(select from trip_cleanup_private.jobs), 'rollback');

set role service_role;
do $$
declare
  trip constant uuid := 'abcdefab-1234-1234-1234-abcdefabcdef';
  owner_id constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  guest constant uuid := 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
  stranger constant uuid := 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
  result jsonb;
  job uuid;
begin
  perform pg_temp.check_result(public.album_trip_lifecycle(trip,stranger,'delete')->>'status'='forbidden','stranger');
  perform pg_temp.check_result(public.album_trip_lifecycle(trip,guest,'delete')->>'status'='forbidden','member delete');
  perform pg_temp.check_result(public.album_trip_lifecycle(trip,owner_id,'leave')->>'status'='owner_required','owner stays');
  perform pg_temp.check_result(public.album_trip_lifecycle(trip,guest,'leave')->>'status'='left','member leaves');
  perform pg_temp.check_result(not exists(select from public.album_trip_cleanup_pending()),'no cleanup on leave');
  result := public.album_trip_lifecycle(trip,owner_id,'leave');
  job := (result->>'job')::uuid;
  perform pg_temp.check_result(result->>'status'='deleted' and job is not null,'last owner');
  perform pg_temp.check_result(public.album_trip_lifecycle(trip,guest,'delete')='{"status":"gone"}'::jsonb,'former member cannot retry');
  perform pg_temp.check_result(public.album_trip_lifecycle(trip,stranger,'leave')='{"status":"gone"}'::jsonb,'stranger cannot retry');
  perform pg_temp.check_result(public.album_trip_lifecycle(trip,owner_id,'delete')=jsonb_build_object('status','gone','job',job),'owner resumes same job');
  perform pg_temp.check_result((select count(*)=1 from public.album_trip_cleanup_pending() where job_id=job),'durable queue');
  result := public.album_trip_cleanup_batch(job);
  perform pg_temp.check_result(result->>'status'='pending' and jsonb_array_length(result->'objects')=3,'three exact prefixes');
  perform pg_temp.check_result(public.album_trip_cleanup_batch(job)=result,'retry without storage progress');
  raise notice 'ok: rollback, owner, member, stranger, retry and exact bucket/path selection';
end $$;
reset role;
select pg_temp.check_result((select count(*)=1 from public.trips) and (select count(*)=2 from public.trip_members), 'other trip preserved');

-- Simulate the external Storage API in this stub only. Production code never
-- changes storage.objects directly.
delete from storage.objects where name like '%ticket.pdf';
set role service_role;
select pg_temp.check_result(jsonb_array_length(public.album_trip_cleanup_batch(job_id)->'objects')=2,'partial cleanup')
from public.album_trip_cleanup_pending();
reset role;
delete from storage.objects where name not like '%keep.%';
set role service_role;
do $$
declare job uuid;
begin
  select job_id into strict job from public.album_trip_cleanup_pending();
  perform pg_temp.check_result(public.album_trip_cleanup_batch(job)='{"status":"complete"}'::jsonb,'verified empty');
  perform pg_temp.check_result(public.album_trip_cleanup_batch(job)='{"status":"missing"}'::jsonb,'no stale retry');
  perform pg_temp.check_result(not exists(select from public.album_trip_cleanup_pending()),'job retired');
  perform pg_temp.check_result(public.album_trip_lifecycle('abcdefab-1234-1234-1234-abcdefabcdef','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','delete')='{"status":"gone"}'::jsonb,'repeat after completion');
  perform pg_temp.check_result(public.album_trip_lifecycle('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','delete')->>'status'='deleted','owner delete');
  raise notice 'ok: partial cleanup, verified completion, idempotent retry, owner delete';
end $$;
reset role;
select pg_temp.check_result((select count(*)=3 from storage.objects),'unrelated files remain');
