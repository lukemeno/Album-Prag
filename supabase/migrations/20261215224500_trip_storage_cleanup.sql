-- Only the lifecycle RPC creates work. Neither trip content nor storage paths
-- are copied into the queue. The row survives cascading trip deletion.
create schema trip_cleanup_private;
revoke all on schema trip_cleanup_private from public, anon, authenticated, service_role;
create table trip_cleanup_private.jobs (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null unique,
  requested_by uuid not null,
  created_at timestamptz not null default now(),
  last_attempt_at timestamptz
);
alter table trip_cleanup_private.jobs enable row level security;
revoke all on trip_cleanup_private.jobs from public, anon, authenticated, service_role;

-- The Edge Function passes only the identity returned by auth.getUser().
create function public.album_trip_lifecycle(p_trip_id uuid, p_user_id uuid, p_action text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  actor_role text;
  job uuid;
begin
  if p_action is null or p_action not in ('delete', 'leave') or p_trip_id is null or p_user_id is null then
    raise exception 'Invalid trip request' using errcode = '22023';
  end if;

  perform 1 from public.trips where id = p_trip_id for update;
  if not found then
    select id into job from trip_cleanup_private.jobs
    where trip_id = p_trip_id and requested_by = p_user_id;
    return jsonb_strip_nulls(jsonb_build_object('status', 'gone', 'job', job));
  end if;

  select role into actor_role from public.trip_members
  where trip_id = p_trip_id and user_id = p_user_id for update;
  if actor_role is null or (p_action = 'delete' and actor_role <> 'owner') then
    return jsonb_build_object('status', 'forbidden');
  end if;
  if p_action = 'leave' and actor_role = 'member' then
    delete from public.trip_members where trip_id = p_trip_id and user_id = p_user_id;
    return jsonb_build_object('status', 'left');
  end if;
  if p_action = 'leave' and exists (
    select 1 from public.trip_members where trip_id = p_trip_id and user_id <> p_user_id
  ) then
    return jsonb_build_object('status', 'owner_required');
  end if;

  insert into trip_cleanup_private.jobs (trip_id, requested_by)
  values (p_trip_id, p_user_id) returning id into job;
  delete from public.trips where id = p_trip_id;
  if not found then raise exception 'Trip deletion failed'; end if;
  if to_regclass('place_photo_private.private_cache') is not null then
    execute 'delete from place_photo_private.private_cache where trip_id = $1' using p_trip_id;
  end if;
  return jsonb_build_object('status', 'deleted', 'job', job);
end;
$$;

-- Re-read the first remaining page after every Storage API call. Only a
-- database-confirmed empty set retires the job, including after a worker crash.
create function public.album_trip_cleanup_batch(p_job_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  target uuid;
  objects jsonb;
begin
  update trip_cleanup_private.jobs set last_attempt_at = clock_timestamp()
  where id = p_job_id returning trip_id into target;
  if not found then return jsonb_build_object('status', 'missing'); end if;
  if exists (select 1 from public.trips where id = target) then
    return jsonb_build_object('status', 'blocked');
  end if;
  select jsonb_agg(to_jsonb(o)) into objects from (
    select bucket_id, name from storage.objects
    where bucket_id in ('trip-files', 'trip-images', 'trip-album')
      and lower(left(name, 37)) = target::text || '/'
    order by bucket_id, name limit 100
  ) o;
  if objects is null then
    delete from trip_cleanup_private.jobs where id = p_job_id;
    return jsonb_build_object('status', 'complete');
  end if;
  return jsonb_build_object('status', 'pending', 'trip', target, 'objects', objects);
end;
$$;

create function public.album_trip_cleanup_pending()
returns table(job_id uuid) language sql security definer set search_path = '' as $$
  select id from trip_cleanup_private.jobs
  order by coalesce(last_attempt_at, created_at), id limit 10;
$$;

revoke all on function public.album_trip_lifecycle(uuid, uuid, text),
  public.album_trip_cleanup_batch(uuid), public.album_trip_cleanup_pending()
  from public, anon, authenticated;
grant execute on function public.album_trip_lifecycle(uuid, uuid, text),
  public.album_trip_cleanup_batch(uuid), public.album_trip_cleanup_pending()
  to service_role;
