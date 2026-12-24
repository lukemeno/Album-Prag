-- Swift's TripRow writes all three columns. RLS still filters the target rows.
revoke update on public.trips from public, anon, authenticated;
revoke update (invite_token_hash, invite_expires_at) on public.trips from public, anon, authenticated;
grant update (id, payload, updated_at) on public.trips to authenticated;

create function public.trip_invitation_status(p_trip_id uuid)
returns jsonb language plpgsql stable security invoker set search_path = '' as $$
declare result jsonb;
begin
  select jsonb_build_object('trip_id', t.id, 'role', m.role,
    'invite_token_hash', t.invite_token_hash, 'invite_expires_at', t.invite_expires_at)
    into result
    from public.trips t join public.trip_members m on m.trip_id = t.id
    where t.id = p_trip_id and m.user_id = auth.uid();
  if not found then
    raise exception 'ALBUM_INVITATION_DENIED' using errcode = '42501';
  end if;
  return result;
end;
$$;

create function public.renew_trip_invitation(p_trip_id uuid, p_expected_hash text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  current_hash text;
  token text;
  crypto_schema regnamespace;
begin
  select t.invite_token_hash into current_hash
    from public.trips t join public.trip_members m on m.trip_id = t.id
    where t.id = p_trip_id and m.user_id = auth.uid() and m.role = 'owner'
    for update of t, m;
  if not found then
    raise exception 'ALBUM_INVITATION_DENIED' using errcode = '42501';
  end if;
  if current_hash is distinct from p_expected_hash then
    raise exception 'ALBUM_INVITATION_CHANGED' using errcode = 'P0001';
  end if;

  -- pgcrypto may be installed in extensions (Supabase) or public (local).
  select extnamespace into strict crypto_schema from pg_catalog.pg_extension where extname = 'pgcrypto';
  execute format('select encode(%s.gen_random_bytes(32), ''base64'')', crypto_schema) into token;
  token := translate(token, '+/=', '-_');
  update public.trips
    set invite_token_hash = encode(sha256(convert_to(token, 'UTF8')), 'hex'),
        invite_expires_at = clock_timestamp() + interval '720 hours'
    where id = p_trip_id;
  return jsonb_build_object('trip_id', p_trip_id, 'invite_token', token);
end;
$$;

revoke all on function public.trip_invitation_status(uuid), public.renew_trip_invitation(uuid, text)
  from public, anon, authenticated, service_role;
grant execute on function public.trip_invitation_status(uuid), public.renew_trip_invitation(uuid, text)
  to authenticated;

-- Hold the row through membership insertion. If renewal wins the lock,
-- PostgreSQL rechecks the old hash before admitting the waiting join.
create or replace function public.join_trip_for_user(target_user_id uuid, token_hash text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare found_trip_id uuid;
begin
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
