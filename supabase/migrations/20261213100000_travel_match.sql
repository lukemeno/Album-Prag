-- Travel Match: private Gäste-Abstimmung über einen ablaufenden, widerrufbaren Link.
--
-- Getrennt von der Album-Einladung (`trips.invite_token_hash`): Der Link gilt für genau eine Abstimmungsrunde,
-- zeigt nur die vom Besitzer gewählten Orte (als Momentaufnahme, nie `places.payload`) und erlaubt nur Stimmen.
-- Gäste haben kein Konto. Sie sprechen nie mit PostgREST, sondern nur mit der Edge Function `travel-match`
-- (Service-Rolle). Alle Tabellen sind deshalb für anon/authenticated gesperrt (RLS an, keine Policy, keine Rechte).
--
-- Fehlercodes der Funktionen (die Edge Function bildet sie auf HTTP ab):
--   42501 nicht erlaubt | 22023 ungültige Eingabe | 54000 Limit erreicht | 55000 Runde beendet | P0002 unbekannt

create table public.travel_match_sessions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  trip_id uuid references public.trips(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 80),
  -- Nur der SHA-256 des Links; der Klartext existiert einmal beim Erzeugen und danach nur auf dem iPhone des Besitzers.
  token_hash text not null unique check (token_hash ~ '^[0-9a-f]{64}$'),
  show_address boolean not null default false,
  max_voters integer not null default 20 check (max_voters between 1 and 100),
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  check (expires_at > created_at and expires_at <= created_at + interval '30 days')
);
create index travel_match_sessions_owner_idx on public.travel_match_sessions (owner_id, created_at desc);
create index travel_match_sessions_trip_idx on public.travel_match_sessions (trip_id) where trip_id is not null;

create table public.travel_match_candidates (
  session_id uuid not null references public.travel_match_sessions(id) on delete cascade,
  place_id text not null check (char_length(place_id) between 1 and 200),
  title text not null check (char_length(title) between 1 and 120),
  category text not null default '' check (char_length(category) <= 40),
  address text not null default '' check (char_length(address) <= 160),
  position integer not null check (position between 0 and 99),
  primary key (session_id, place_id)
);

create table public.travel_match_voters (
  session_id uuid not null references public.travel_match_sessions(id) on delete cascade,
  -- SHA-256 des zufälligen Schlüssels, den der Browser des Gasts speichert. Gleicher Schlüssel = gleiche Person.
  voter_hash text not null check (voter_hash ~ '^[0-9a-f]{64}$'),
  display_name text not null default '' check (char_length(display_name) <= 30),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (session_id, voter_hash)
);

create table public.travel_match_votes (
  session_id uuid not null,
  voter_hash text not null,
  place_id text not null,
  decision boolean not null,
  updated_at timestamptz not null default now(),
  primary key (session_id, voter_hash, place_id),
  foreign key (session_id, voter_hash) references public.travel_match_voters(session_id, voter_hash) on delete cascade,
  foreign key (session_id, place_id) references public.travel_match_candidates(session_id, place_id) on delete cascade
);

alter table public.travel_match_sessions enable row level security;
alter table public.travel_match_candidates enable row level security;
alter table public.travel_match_voters enable row level security;
alter table public.travel_match_votes enable row level security;
-- Bewusst keine Policy: ohne sie sieht niemand außer der Service-Rolle (die RLS umgeht) etwas. Die Rechte
-- entziehen wir zusätzlich, weil Supabase neue Tabellen standardmäßig für anon/authenticated freigibt.
revoke all on public.travel_match_sessions, public.travel_match_candidates,
  public.travel_match_voters, public.travel_match_votes from public, anon, authenticated;
grant select, insert, update, delete on public.travel_match_sessions, public.travel_match_candidates,
  public.travel_match_voters, public.travel_match_votes to service_role;

create or replace function public.travel_match_clean(p_text text, p_max integer)
returns text language sql immutable set search_path = public as $$
  select left(btrim(regexp_replace(coalesce(p_text, ''), '[[:cntrl:][:space:]]+', ' ', 'g')), p_max)
$$;

create or replace function public.travel_match_status(p_revoked_at timestamptz, p_expires_at timestamptz)
returns text language sql stable set search_path = public as $$
  select case when p_revoked_at is not null then 'revoked' when p_expires_at <= now() then 'expired' else 'open' end
$$;

-- Besitzer: neue Runde. `p_candidates` = [{id,title,category?,address?}], 2 bis 30 Orte, vom Besitzer gewählt.
create or replace function public.travel_match_create(
  p_owner uuid, p_trip uuid, p_title text, p_token_hash text, p_expires_at timestamptz,
  p_max_voters integer, p_show_address boolean, p_candidates jsonb
) returns uuid language plpgsql security definer set search_path = public as $$
declare
  new_id uuid;
  item jsonb;
  slot integer := 0;
  clean_title text := public.travel_match_clean(p_title, 80);
begin
  if p_owner is null then raise exception using errcode = '42501', message = 'owner required'; end if;
  if p_trip is not null and not exists (select 1 from public.trip_members where trip_id = p_trip and user_id = p_owner) then
    raise exception using errcode = '42501', message = 'trip membership required';
  end if;
  if clean_title = '' or p_token_hash is null or p_token_hash !~ '^[0-9a-f]{64}$'
     or p_expires_at is null or p_expires_at < now() + interval '1 minute' or p_expires_at > now() + interval '30 days'
     or p_max_voters is null or p_max_voters not between 1 and 100
     or p_candidates is null or jsonb_typeof(p_candidates) <> 'array'
     or jsonb_array_length(p_candidates) not between 2 and 30 then
    raise exception using errcode = '22023', message = 'invalid session';
  end if;
  if (select count(*) from public.travel_match_sessions
      where owner_id = p_owner and revoked_at is null and expires_at > now()) >= 10 then
    raise exception using errcode = '54000', message = 'too many open sessions';
  end if;
  if (select count(distinct value ->> 'id') from jsonb_array_elements(p_candidates)) <> jsonb_array_length(p_candidates) then
    raise exception using errcode = '22023', message = 'duplicate place';
  end if;

  insert into public.travel_match_sessions(owner_id, trip_id, title, token_hash, show_address, max_voters, expires_at)
  values (p_owner, p_trip, clean_title, p_token_hash, coalesce(p_show_address, false), p_max_voters, p_expires_at)
  returning id into new_id;

  for item in select value from jsonb_array_elements(p_candidates) loop
    if jsonb_typeof(item) <> 'object' or jsonb_typeof(item -> 'id') <> 'string'
       or public.travel_match_clean(item ->> 'id', 200) = '' or public.travel_match_clean(item ->> 'title', 120) = '' then
      raise exception using errcode = '22023', message = 'invalid place';
    end if;
    insert into public.travel_match_candidates(session_id, place_id, title, category, address, position)
    values (new_id, left(item ->> 'id', 200), public.travel_match_clean(item ->> 'title', 120),
            public.travel_match_clean(item ->> 'category', 40),
            case when coalesce(p_show_address, false) then public.travel_match_clean(item ->> 'address', 160) else '' end,
            slot);
    slot := slot + 1;
  end loop;
  return new_id;
end;
$$;

-- Gast: Runde ansehen. Unbekannter Link = NULL. Geschlossene Runden liefern nur den Status, keine Orte.
create or replace function public.travel_match_guest_view(p_token_hash text, p_voter_hash text default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  s public.travel_match_sessions;
  state text;
  voter_known boolean;
  voter_count integer;
begin
  select * into s from public.travel_match_sessions where token_hash = p_token_hash;
  if not found then return null; end if;
  state := public.travel_match_status(s.revoked_at, s.expires_at);
  if state <> 'open' then return jsonb_build_object('status', state, 'title', s.title); end if;
  select exists (select 1 from public.travel_match_voters where session_id = s.id and voter_hash = p_voter_hash)
    into voter_known;
  select count(*) into voter_count from public.travel_match_voters where session_id = s.id;
  return jsonb_build_object(
    'status', 'open',
    'title', s.title,
    'expires_at', s.expires_at,
    'can_vote', voter_known or voter_count < s.max_voters,
    'my_name', coalesce((select display_name from public.travel_match_voters
                         where session_id = s.id and voter_hash = p_voter_hash), ''),
    'my_votes', coalesce((select jsonb_object_agg(place_id, decision) from public.travel_match_votes
                          where session_id = s.id and voter_hash = p_voter_hash), '{}'::jsonb),
    'candidates', coalesce((select jsonb_agg(jsonb_build_object('id', place_id, 'title', title,
                                                                 'category', category, 'address', address)
                                             order by position)
                            from public.travel_match_candidates where session_id = s.id), '[]'::jsonb)
  );
end;
$$;

-- Gast: Stimmen speichern. `p_votes` = {place_id: true|false|null}; null nimmt die Stimme zurück.
-- Wiederholte Aufrufe mit demselben Schlüssel überschreiben nur, sie zählen nie doppelt.
create or replace function public.travel_match_guest_vote(
  p_token_hash text, p_voter_hash text, p_name text, p_votes jsonb
) returns jsonb language plpgsql security definer set search_path = public as $$
declare
  s public.travel_match_sessions;
  entry record;
  already boolean;
begin
  if p_voter_hash is null or p_voter_hash !~ '^[0-9a-f]{64}$'
     or p_votes is null or jsonb_typeof(p_votes) <> 'object' or (select count(*) from jsonb_object_keys(p_votes)) > 30 then
    raise exception using errcode = '22023', message = 'invalid vote';
  end if;
  -- Sperrt die Runde, damit zwei gleichzeitige neue Gäste das Limit nicht gemeinsam überschreiten.
  select * into s from public.travel_match_sessions where token_hash = p_token_hash for update;
  if not found then raise exception using errcode = 'P0002', message = 'unknown link'; end if;
  if public.travel_match_status(s.revoked_at, s.expires_at) <> 'open' then
    raise exception using errcode = '55000', message = 'session closed';
  end if;
  for entry in select key, value from jsonb_each(p_votes) loop
    if jsonb_typeof(entry.value) not in ('boolean', 'null')
       or not exists (select 1 from public.travel_match_candidates where session_id = s.id and place_id = entry.key) then
      raise exception using errcode = '22023', message = 'invalid vote';
    end if;
  end loop;

  select exists (select 1 from public.travel_match_voters where session_id = s.id and voter_hash = p_voter_hash) into already;
  if not already and (select count(*) from public.travel_match_voters where session_id = s.id) >= s.max_voters then
    raise exception using errcode = '54000', message = 'session full';
  end if;
  insert into public.travel_match_voters(session_id, voter_hash, display_name)
  values (s.id, p_voter_hash, public.travel_match_clean(p_name, 30))
  on conflict (session_id, voter_hash) do update
    set display_name = excluded.display_name, updated_at = now();

  for entry in select key, value from jsonb_each(p_votes) loop
    if jsonb_typeof(entry.value) = 'null' then
      delete from public.travel_match_votes
        where session_id = s.id and voter_hash = p_voter_hash and place_id = entry.key;
    else
      insert into public.travel_match_votes(session_id, voter_hash, place_id, decision)
      values (s.id, p_voter_hash, entry.key, (entry.value)::text::boolean)
      on conflict (session_id, voter_hash, place_id) do update
        set decision = excluded.decision, updated_at = now();
    end if;
  end loop;
  return jsonb_build_object('status', 'open', 'my_votes', coalesce(
    (select jsonb_object_agg(place_id, decision) from public.travel_match_votes
     where session_id = s.id and voter_hash = p_voter_hash), '{}'::jsonb));
end;
$$;

-- Besitzer: Ergebnis. Fremde Runden verhalten sich wie unbekannte (P0002), damit keine IDs abgetastet werden.
create or replace function public.travel_match_owner_results(p_owner uuid, p_session uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare s public.travel_match_sessions;
begin
  select * into s from public.travel_match_sessions where id = p_session and owner_id = p_owner;
  if not found then raise exception using errcode = 'P0002', message = 'unknown session'; end if;
  return jsonb_build_object(
    'session_id', s.id, 'title', s.title,
    'status', public.travel_match_status(s.revoked_at, s.expires_at),
    'expires_at', s.expires_at, 'max_voters', s.max_voters, 'show_address', s.show_address,
    'voter_count', (select count(*) from public.travel_match_voters where session_id = s.id),
    'candidates', coalesce((
      select jsonb_agg(jsonb_build_object(
        'place_id', c.place_id, 'title', c.title,
        'yes', (select count(*) from public.travel_match_votes v where v.session_id = c.session_id and v.place_id = c.place_id and v.decision),
        'no', (select count(*) from public.travel_match_votes v where v.session_id = c.session_id and v.place_id = c.place_id and not v.decision),
        'yes_names', coalesce((select jsonb_agg(case when w.display_name = '' then 'Gast' else w.display_name end order by w.created_at)
                               from public.travel_match_votes v join public.travel_match_voters w using (session_id, voter_hash)
                               where v.session_id = c.session_id and v.place_id = c.place_id and v.decision), '[]'::jsonb),
        'no_names', coalesce((select jsonb_agg(case when w.display_name = '' then 'Gast' else w.display_name end order by w.created_at)
                              from public.travel_match_votes v join public.travel_match_voters w using (session_id, voter_hash)
                              where v.session_id = c.session_id and v.place_id = c.place_id and not v.decision), '[]'::jsonb)
      ) order by c.position)
      from public.travel_match_candidates c where c.session_id = s.id), '[]'::jsonb));
end;
$$;

create or replace function public.travel_match_owner_revoke(p_owner uuid, p_session uuid)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  update public.travel_match_sessions set revoked_at = coalesce(revoked_at, now())
  where id = p_session and owner_id = p_owner;
  if not found then raise exception using errcode = 'P0002', message = 'unknown session'; end if;
  return true;
end;
$$;

create or replace function public.travel_match_owner_list(p_owner uuid, p_trip uuid default null)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(item_json order by created_at desc), '[]'::jsonb) from (
    select s.created_at, jsonb_build_object(
      'session_id', s.id, 'title', s.title, 'trip_id', s.trip_id,
      'status', public.travel_match_status(s.revoked_at, s.expires_at), 'expires_at', s.expires_at,
      'voter_count', (select count(*) from public.travel_match_voters where session_id = s.id),
      'candidate_count', (select count(*) from public.travel_match_candidates where session_id = s.id)) as item_json
    from public.travel_match_sessions s
    where s.owner_id = p_owner and (p_trip is null or s.trip_id = p_trip)
    order by s.created_at desc limit 20) latest
$$;

-- Aufräumen beendeter Runden. Wird nicht automatisch geplant (siehe TRAVEL-MATCH.md).
create or replace function public.travel_match_purge(p_older_than interval default interval '30 days')
returns integer language plpgsql security definer set search_path = public as $$
declare removed integer;
begin
  delete from public.travel_match_sessions where least(coalesce(revoked_at, expires_at), expires_at) < now() - p_older_than;
  get diagnostics removed = row_count;
  return removed;
end;
$$;

revoke all on function public.travel_match_clean(text, integer),
  public.travel_match_status(timestamptz, timestamptz),
  public.travel_match_create(uuid, uuid, text, text, timestamptz, integer, boolean, jsonb),
  public.travel_match_guest_view(text, text),
  public.travel_match_guest_vote(text, text, text, jsonb),
  public.travel_match_owner_results(uuid, uuid),
  public.travel_match_owner_revoke(uuid, uuid),
  public.travel_match_owner_list(uuid, uuid),
  public.travel_match_purge(interval) from public, anon, authenticated;
grant execute on function public.travel_match_clean(text, integer),
  public.travel_match_status(timestamptz, timestamptz),
  public.travel_match_create(uuid, uuid, text, text, timestamptz, integer, boolean, jsonb),
  public.travel_match_guest_view(text, text),
  public.travel_match_guest_vote(text, text, text, jsonb),
  public.travel_match_owner_results(uuid, uuid),
  public.travel_match_owner_revoke(uuid, uuid),
  public.travel_match_owner_list(uuid, uuid),
  public.travel_match_purge(interval) to service_role;
