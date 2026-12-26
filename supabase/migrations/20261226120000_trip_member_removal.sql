-- The person who created a trip can remove a member. The block keeps the same
-- account out, the renewed link stops new accounts that still hold the old one.
create table trip_cleanup_private.trip_blocks (
  trip_id uuid not null references public.trips(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  display_name text not null default '',
  created_at timestamptz not null default now(),
  primary key (trip_id, user_id)
);
alter table trip_cleanup_private.trip_blocks enable row level security;
revoke all on trip_cleanup_private.trip_blocks from public, anon, authenticated, service_role;
create index trip_blocks_by_user on trip_cleanup_private.trip_blocks(user_id);

create function trip_cleanup_private.require_trip_owner(p_trip_id uuid)
returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if not exists (
    select from public.trip_members where trip_id = p_trip_id and user_id = auth.uid() and role = 'owner'
  ) then raise exception 'ALBUM_MEMBERS_DENIED' using errcode = '42501'; end if;
end;
$$;

create function public.trip_group(p_trip_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform trip_cleanup_private.require_trip_owner(p_trip_id);
  return jsonb_build_object(
    'members', (select coalesce(jsonb_agg(jsonb_build_object('user_id', user_id, 'name', display_name)
        order by created_at, user_id), '[]'::jsonb)
      from public.trip_members where trip_id = p_trip_id and role = 'member'),
    'blocked', (select coalesce(jsonb_agg(jsonb_build_object('user_id', user_id, 'name', display_name)
        order by created_at, user_id), '[]'::jsonb)
      from trip_cleanup_private.trip_blocks where trip_id = p_trip_id));
end;
$$;

create function public.remove_trip_member(p_trip_id uuid, p_user_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  current_hash text;
  removed_name text;
begin
  perform trip_cleanup_private.require_trip_owner(p_trip_id);
  -- Same order as join and account deletion: account first, then trip.
  perform 1 from auth.users where id = p_user_id for key share;
  select invite_token_hash into current_hash from public.trips where id = p_trip_id for update;
  -- The trip may have changed hands or vanished while this waited.
  perform trip_cleanup_private.require_trip_owner(p_trip_id);
  delete from public.trip_members
    where trip_id = p_trip_id and user_id = p_user_id and role = 'member'
    returning display_name into removed_name;
  if not found then raise exception 'ALBUM_MEMBER_GONE' using errcode = 'P0002'; end if;
  insert into trip_cleanup_private.trip_blocks (trip_id, user_id, display_name)
    values (p_trip_id, p_user_id, removed_name)
    on conflict (trip_id, user_id) do update set display_name = excluded.display_name, created_at = now();
  return public.renew_trip_invitation(p_trip_id, current_hash);
end;
$$;

-- Lifts the block only. The person still needs a valid link to come back.
create function public.readmit_trip_member(p_trip_id uuid, p_user_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform trip_cleanup_private.require_trip_owner(p_trip_id);
  delete from trip_cleanup_private.trip_blocks where trip_id = p_trip_id and user_id = p_user_id;
end;
$$;

revoke all on function trip_cleanup_private.require_trip_owner(uuid), public.trip_group(uuid),
  public.remove_trip_member(uuid, uuid), public.readmit_trip_member(uuid, uuid)
  from public, anon, authenticated, service_role;
grant execute on function public.trip_group(uuid), public.remove_trip_member(uuid, uuid),
  public.readmit_trip_member(uuid, uuid) to authenticated;

-- A blocked account gets the same answer as for an invalid link.
create or replace function public.join_trip_for_user(target_user_id uuid, token_hash text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare found_trip_id uuid;
begin
  perform trip_cleanup_private.require_active_account(target_user_id);
  select id into found_trip_id from public.trips
    where invite_token_hash = token_hash and invite_expires_at > clock_timestamp()
    for share;
  if found_trip_id is null or exists (
    select from trip_cleanup_private.trip_blocks where trip_id = found_trip_id and user_id = target_user_id
  ) then return null; end if;
  insert into public.trip_members (trip_id, user_id, role)
    values (found_trip_id, target_user_id, 'member')
    on conflict (trip_id, user_id) do nothing;
  return found_trip_id;
end;
$$;
