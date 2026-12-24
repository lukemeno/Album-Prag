insert into auth.users(id) select ('10000000-0000-4000-8000-00000000000'||i)::uuid from generate_series(1,4) as i;
insert into public.trips(id,invite_token_hash,invite_expires_at)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',repeat('a',64),now()-interval '1 day');
insert into public.trip_members(trip_id,user_id,role,display_name)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','10000000-0000-4000-8000-000000000001','owner','A'),
       ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','10000000-0000-4000-8000-000000000002','member','B');

set role authenticated;
do $$
declare
  trip uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  owner_id uuid := '10000000-0000-4000-8000-000000000001';
  member_id uuid := '10000000-0000-4000-8000-000000000002';
  outsider uuid := '10000000-0000-4000-8000-000000000003';
  actor uuid;
  info jsonb;
  renewed jsonb;
  before_row public.trips;
  after_row public.trips;
begin
  if has_function_privilege('anon','public.renew_trip_invitation(uuid,text)','execute')
     or has_function_privilege('anon','public.trip_invitation_status(uuid)','execute')
     or has_function_privilege('authenticated','public.join_trip_for_user(uuid,text)','execute')
     or not has_function_privilege('service_role','public.join_trip_for_user(uuid,text)','execute')
  then raise exception 'unexpected execute grants'; end if;

  foreach actor in array array[null::uuid, outsider, member_id, owner_id] loop
    perform set_config('request.jwt.claim.sub',coalesce(actor::text,''),true);
    if actor is null or actor = outsider then
      begin
        perform public.trip_invitation_status(trip);
        raise exception 'status disclosed';
      exception when insufficient_privilege then null;
      end;
    else
      info := public.trip_invitation_status(trip);
      if info is distinct from jsonb_build_object('trip_id',trip,'role',case when actor=owner_id then 'owner' else 'member' end,
          'invite_token_hash',repeat('a',64),'invite_expires_at',(select invite_expires_at from public.trips where id=trip))
      then raise exception 'status mismatch'; end if;
      begin
        update public.trips set invite_token_hash='direct' where id=trip;
        raise exception 'direct hash write';
      exception when insufficient_privilege then null;
      end;
      begin
        update public.trips set invite_expires_at=now() where id=trip;
        raise exception 'direct expiry write';
      exception when insufficient_privilege then null;
      end;
      update public.trips set id=trip, payload=jsonb_build_object('title',actor), updated_at=clock_timestamp() where id=trip;
      if (select payload->>'title' from public.trips where id=trip) is distinct from actor::text then raise exception 'TripRow'; end if;
    end if;
    if actor is distinct from owner_id then
      begin
        perform public.renew_trip_invitation(trip,repeat('a',64));
        raise exception 'unauthorized renewal';
      exception when insufficient_privilege then null;
      end;
    end if;
  end loop;

  foreach actor in array array[owner_id,member_id] loop
    perform set_config('request.jwt.claim.sub',actor::text,true);
    perform public.sync_trip_v2(trip,jsonb_build_object('planningSchemaVersion',2,'title',actor),
      (select updated_at from public.trips where id=trip));
    if (select payload->>'title' from public.trips where id=trip) is distinct from actor::text then raise exception 'sync v2'; end if;
  end loop;

  perform set_config('request.jwt.claim.sub',owner_id::text,true);
  select * into strict before_row from public.trips where id=trip;
  renewed := public.renew_trip_invitation(trip,repeat('a',64));
  select * into strict after_row from public.trips where id=trip;
  if renewed->>'trip_id' is distinct from trip::text or coalesce(renewed->>'invite_token','') !~ '^[A-Za-z0-9_-]{43}$'
    or after_row.invite_token_hash is distinct from encode(sha256(convert_to(renewed->>'invite_token','UTF8')),'hex')
    or after_row.invite_expires_at not between now()+interval '720 hours' and clock_timestamp()+interval '720 hours'
    or before_row.payload is distinct from after_row.payload or before_row.updated_at is distinct from after_row.updated_at
    or (select array_agg(display_name order by user_id) from public.trip_members where trip_id=trip) is distinct from array['A','B']
  then raise exception 'renewal contract or retained data'; end if;
  begin
    perform public.renew_trip_invitation(trip,null);
    raise exception 'null hash accepted';
  exception when sqlstate 'P0001' then
    if sqlerrm <> 'ALBUM_INVITATION_CHANGED' then raise; end if;
  end;
  raise notice 'ok: status, owner, expired link, hash, expiry, grants, TripRow and v2 sync';
end $$;
reset role;
