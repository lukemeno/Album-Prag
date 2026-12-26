insert into auth.users(id) select ('10000000-0000-4000-8000-00000000000'||i)::uuid from generate_series(1,4) as i;
insert into public.trips(id,invite_token_hash) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','old'), ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','other');
insert into public.trip_members(trip_id,user_id,role,display_name) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','10000000-0000-4000-8000-000000000001','owner','A'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','10000000-0000-4000-8000-000000000002','member','B'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','10000000-0000-4000-8000-000000000003','member','C'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','10000000-0000-4000-8000-000000000002','owner','B');

do $$
declare
  trip uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  owner_id uuid := '10000000-0000-4000-8000-000000000001';
  removed uuid := '10000000-0000-4000-8000-000000000002';
  stays uuid := '10000000-0000-4000-8000-000000000003';
  outsider uuid := '10000000-0000-4000-8000-000000000004';
  actor uuid;
  answer jsonb;
  digest text;
begin
  if has_function_privilege('anon','public.trip_group(uuid)','execute')
    or has_function_privilege('anon','public.remove_trip_member(uuid,uuid)','execute')
    or has_function_privilege('anon','public.readmit_trip_member(uuid,uuid)','execute')
    or has_function_privilege('authenticated','public.join_trip_for_user(uuid,text)','execute')
    or not has_function_privilege('service_role','public.join_trip_for_user(uuid,text)','execute')
    or has_table_privilege('authenticated','trip_cleanup_private.trip_blocks','select')
  then raise exception 'unexpected grants'; end if;

  set local role authenticated;
  -- Nobody but the owner of this very trip may list, remove or readmit.
  foreach actor in array array[null::uuid, outsider, stays, removed] loop
    perform set_config('request.jwt.claim.sub',coalesce(actor::text,''),true);
    begin perform public.trip_group(trip); raise exception 'listed';
    exception when insufficient_privilege then null; end;
    begin perform public.remove_trip_member(trip,stays); raise exception 'removed';
    exception when insufficient_privilege then null; end;
    begin perform public.readmit_trip_member(trip,stays); raise exception 'readmitted';
    exception when insufficient_privilege then null; end;
  end loop;

  perform set_config('request.jwt.claim.sub',owner_id::text,true);
  foreach actor in array array[owner_id, outsider] loop
    begin perform public.remove_trip_member(trip,actor); raise exception 'wrong target';
    exception when no_data_found then null; end;
  end loop;
  answer := public.remove_trip_member(trip,removed);
  digest := encode(sha256(convert_to(answer->>'invite_token','UTF8')),'hex');
  if (select invite_token_hash from public.trips where id=trip) is distinct from digest then raise exception 'link kept'; end if;
  if public.trip_group(trip) is distinct from jsonb_build_object(
    'members',jsonb_build_array(jsonb_build_object('user_id',stays,'name','C')),
    'blocked',jsonb_build_array(jsonb_build_object('user_id',removed,'name','B')))
  then raise exception 'group: %', public.trip_group(trip); end if;

  -- The removed account reads and writes nothing here, its own trip is untouched.
  perform set_config('request.jwt.claim.sub',removed::text,true);
  if exists (select from public.trips where id=trip) or exists (select from public.trip_members where trip_id=trip)
    or not exists (select from public.trips where id='bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb')
  then raise exception 'access after removal'; end if;
  begin
    insert into public.places(trip_id,id,payload,updated_at) values(trip,'x','{}',now());
    raise exception 'write after removal';
  exception when insufficient_privilege then null; end;

  set local role service_role;
  if public.join_trip_for_user(removed,'old') is not null or public.join_trip_for_user(outsider,'old') is not null
    or public.join_trip_for_user(removed,digest) is not null
    or public.join_trip_for_user(outsider,digest) is distinct from trip
    or public.join_trip_for_user(stays,digest) is distinct from trip
  then raise exception 'join rules'; end if;

  set local role authenticated;
  perform set_config('request.jwt.claim.sub',owner_id::text,true);
  perform public.readmit_trip_member(trip,removed);
  if public.trip_group(trip)->'blocked' <> '[]'::jsonb then raise exception 'still blocked'; end if;
  set local role service_role;
  if public.join_trip_for_user(removed,digest) is distinct from trip then raise exception 'cannot return'; end if;
  reset role;

  -- Deleting the trip or the account leaves no block behind.
  perform set_config('request.jwt.claim.sub',owner_id::text,true);
  perform public.remove_trip_member(trip,outsider);
  delete from auth.users where id=outsider;
  if exists (select from trip_cleanup_private.trip_blocks) then raise exception 'orphaned block'; end if;
  perform public.remove_trip_member(trip,stays);
  delete from public.trips where id=trip;
  if exists (select from trip_cleanup_private.trip_blocks) then raise exception 'orphaned trip block'; end if;
  raise notice 'ok: only the owner removes, link rotates, block holds, readmission works, no leftovers';
end $$;
