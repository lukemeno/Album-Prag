-- A committed confirmation survives Edge/Storage failures until Auth removes
-- the identity. Neither link tokens nor the preview's titles are persisted.
create table trip_cleanup_private.account_deletions (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table trip_cleanup_private.account_deletions enable row level security;
revoke all on trip_cleanup_private.account_deletions from public, anon, authenticated, service_role;
create index trip_cleanup_requested_by on trip_cleanup_private.jobs(requested_by);
create index trip_members_by_user on public.trip_members(user_id,trip_id);

-- Protect the retry identity even if Auth deletion is attempted too soon.
create function trip_cleanup_private.check_account_jobs()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if exists (select from trip_cleanup_private.jobs where requested_by=old.user_id) then
    raise exception 'ALBUM_ACCOUNT_CLEANUP_PENDING' using errcode = '23503';
  end if;
  return old;
end;
$$;
create trigger account_requires_completed_jobs before delete on trip_cleanup_private.account_deletions
  for each row execute function trip_cleanup_private.check_account_jobs();

-- The app validates both author and photo path against owner_id. Keep that
-- historic identifier while retaining a real FK for every active author.
alter table public.trip_feature_entries
  add column author_retired boolean not null default false,
  add column active_author_id uuid generated always as
    (case when not author_retired then owner_id end) stored references auth.users(id),
  drop constraint trip_feature_entries_owner_id_fkey;
create index trip_features_active_author on public.trip_feature_entries(active_author_id);

-- These two per-user photo tables previously lacked a deletion cascade.
-- Pre-existing orphan rows require separate inventory, not blanket deletion.
alter table place_photo_private.endpoint_calls
  add constraint endpoint_account_fk foreign key (user_id) references auth.users(id) on delete cascade not valid;
alter table place_photo_private.private_cache
  add constraint cache_account_fk foreign key (user_id) references auth.users(id) on delete cascade not valid;
create index private_cache_by_user on place_photo_private.private_cache(user_id);

create function trip_cleanup_private.require_active_account(actor uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  -- Paired with FOR UPDATE in confirm. A waiting create/join must recheck
  -- the committed marker before the membership can be inserted.
  perform 1 from auth.users where id = actor for key share;
  if not found or exists (select from trip_cleanup_private.account_deletions where user_id = actor) then
    raise exception 'ALBUM_ACCOUNT_UNAVAILABLE' using errcode = '42501';
  end if;
end;
$$;

-- Acquire the auth.users lock before public.trips so concurrent join and
-- account confirmation always lock rows in the same order (no AB-BA deadlock).
create or replace function public.join_trip_for_user(target_user_id uuid, token_hash text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare found_trip_id uuid;
begin
  perform trip_cleanup_private.require_active_account(target_user_id);
  select id into found_trip_id from public.trips
    where invite_token_hash = token_hash and invite_expires_at > clock_timestamp()
    for share;
  if found_trip_id is null then return null; end if;
  insert into public.trip_members (trip_id, user_id, role)
    values (found_trip_id, target_user_id, 'member')
    on conflict (trip_id, user_id) do nothing;
  return found_trip_id;
end;
$$;

create function trip_cleanup_private.check_trip_account()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform trip_cleanup_private.require_active_account(new.user_id);
  return new;
end;
$$;
create trigger trip_members_active_account before insert or update of user_id,role,trip_id
  on public.trip_members for each row execute function trip_cleanup_private.check_trip_account();

create function trip_cleanup_private.check_feature_author()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and (old.author_retired or old.owner_id <> new.owner_id) then
    raise exception 'ALBUM_AUTHOR_LOCKED' using errcode = '42501';
  end if;
  if new.author_retired then
    if tg_op <> 'UPDATE' or not exists (
      select from trip_cleanup_private.account_deletions where user_id = new.owner_id
    ) then raise exception 'ALBUM_AUTHOR_LOCKED' using errcode = '42501'; end if;
  else
    perform trip_cleanup_private.require_active_account(new.owner_id);
  end if;
  return new;
end;
$$;
create trigger trip_features_active_author before insert or update
  on public.trip_feature_entries for each row execute function trip_cleanup_private.check_feature_author();

-- Only the Edge Function supplies the authenticated identity. Job IDs stay
-- between the Edge Function and these RPCs.
create function public.album_account_preview(p_user_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare jobs jsonb;
begin
  if not exists (select from auth.users where id=p_user_id and is_anonymous is true) then
    raise exception 'ALBUM_ACCOUNT_UNAVAILABLE' using errcode = '42501';
  end if;
  if exists (select from trip_cleanup_private.account_deletions where user_id=p_user_id) then
    -- A permanently failing batch must not starve newer jobs.
    select coalesce(jsonb_agg(j.id order by j.last_attempt_at nulls first,j.created_at,j.id),'[]'::jsonb) into jobs
      from trip_cleanup_private.jobs j where j.requested_by=p_user_id;
    return jsonb_build_object('status',case when jobs='[]'::jsonb then 'ready' else 'pending' end,'jobs',jobs);
  end if;
  return (
    select jsonb_build_object('status','preview',
      'owned',coalesce(jsonb_agg(entry order by id) filter (where role='owner'),'[]'::jsonb),
      'joined',coalesce(jsonb_agg(entry order by id) filter (where role='member'),'[]'::jsonb))
    from (
      select t.id, m.role, jsonb_build_object('trip_id',t.id,'title',
        case when btrim(t.payload->>'title') <> '' then t.payload->>'title'
             when btrim(t.payload->>'destination') <> '' then t.payload->>'destination'
             else 'Reise' end) as entry
      from public.trip_members m join public.trips t on t.id=m.trip_id
      where m.user_id=p_user_id
    ) current_memberships
  );
end;
$$;

create function public.album_account_confirm(p_user_id uuid, p_owned jsonb, p_joined jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare snapshot jsonb;
begin
  perform 1 from auth.users where id=p_user_id and is_anonymous is true for update;
  if not found then raise exception 'ALBUM_ACCOUNT_UNAVAILABLE' using errcode = '42501'; end if;
  if exists (select from trip_cleanup_private.account_deletions where user_id=p_user_id) then
    return public.album_account_preview(p_user_id);
  end if;

  perform 1 from public.trips t join public.trip_members m on m.trip_id=t.id
    where m.user_id=p_user_id order by t.id for update of t,m;
  snapshot := public.album_account_preview(p_user_id);
  if snapshot->'owned' is distinct from p_owned or snapshot->'joined' is distinct from p_joined then
    return jsonb_build_object('status','changed');
  end if;

  insert into trip_cleanup_private.account_deletions(user_id) values(p_user_id);
  insert into trip_cleanup_private.jobs(trip_id,requested_by)
    select trip_id,p_user_id from public.trip_members where user_id=p_user_id and role='owner';
  delete from place_photo_private.private_cache c using public.trip_members m
    where c.trip_id=m.trip_id and m.user_id=p_user_id and m.role='owner';
  delete from public.trips t using public.trip_members m
    where m.trip_id=t.id and m.user_id=p_user_id and m.role='owner';
  delete from public.trip_members where user_id=p_user_id;
  update public.trip_feature_entries set author_retired=true where active_author_id=p_user_id;

  -- Retain shared cache entries without an attribution to the departing actor.
  update place_photo_private.private_cache set user_id=null where user_id=p_user_id and trip_id is not null;
  return public.album_account_preview(p_user_id);
end;
$$;

revoke all on function trip_cleanup_private.check_account_jobs(), trip_cleanup_private.require_active_account(uuid),
  trip_cleanup_private.check_trip_account(), trip_cleanup_private.check_feature_author(),
  public.album_account_preview(uuid), public.album_account_confirm(uuid,jsonb,jsonb)
  from public, anon, authenticated, service_role;
grant execute on function public.album_account_preview(uuid),
  public.album_account_confirm(uuid,jsonb,jsonb) to service_role;
