-- Die App ruft sourceURL, url und canonicalURL für Vorschauen ab. Ein Mitreisender konnte dort Geräte
-- im Heimnetz eintragen, und die Vorschau kam über den Abgleich zu ihm zurück.
--
-- Wie bei den Bildadressen werden unsichere Werte beim Schreiben entfernt, nicht abgelehnt,
-- damit eine Adresse nicht den ganzen Stapel von sync_trip_v2 aufhält.
-- Bestehende Zeilen bleiben unberührt: Die Trigger greifen erst beim nächsten Schreiben.

-- Entspricht SyncedImageAddress in Album/Models.swift.
create or replace function public.album_is_public_web_address(p_value text, p_allow_http boolean default false)
returns boolean
language plpgsql
immutable
set search_path = pg_catalog
as $$
declare
  authority text;
  host text;
  last_label text;
begin
  if p_value is null or p_value ~ '[\u0001- \u007F-\u009F]' then return false; end if;
  authority := substring(p_value from case when p_allow_http then '(?i)^https?://([^/?#]*)' else '(?i)^https://([^/?#]*)' end);
  -- Einfache Hostnamen mit optionalem Port, auch Umlaut-Domains. Schließt Zugangsdaten, %, IPv6 und Backslashes aus.
  if authority is null or authority !~ '^[A-Za-z0-9._¡-\U0010FFFF-]+(:[0-9]+)?$' then return false; end if;
  host := btrim(lower(split_part(authority, ':', 1)), '.');
  -- Ein Host ohne Punkt ist ein Gerät im lokalen Netz.
  if position('.' in host) = 0 then return false; end if;
  last_label := substring(host from '[^.]*$');
  -- Die letzte Stufe muss ASCII sein: Beim Abruf wird `127.0.0.①` zu `127.0.0.1`, `router.ⓛan` zu `router.lan` und `。` zu einem Punkt.
  -- Ausländische Endungen bleiben in der xn---Form erlaubt.
  if last_label !~ '^[a-z0-9_-]+$' or last_label !~ '[a-z]' or last_label ~ '^0x' then return false; end if;
  if last_label in ('localhost', 'local', 'lan', 'home', 'internal', 'intranet', 'corp', 'localdomain', 'arpa', 'nas', 'ip') then return false; end if;
  -- .box ist eine echte Endung, deshalb nur der Router-Name mit Unterdomains wie `nas.fritz.box`. Die Unicode-Prüfung fängt `ⓕritz.box`.
  if host ~ '(^|\.)fritz\.box$' or (last_label = 'box' and host ~ '[^\u0001-\u007F]') then return false; end if;
  return true;
end;
$$;

-- Für Links statt Bilder: http bleibt erlaubt, und ohne Schema ergänzt die App `https://`.
create function public.album_is_public_link(p_value text)
returns boolean
language sql
immutable
set search_path = pg_catalog
as $$
  select case
    when p_value = '' then true
    when p_value ~ '^[A-Za-z][A-Za-z0-9+.-]*://' then public.album_is_public_web_address(p_value, true)
    else public.album_is_public_web_address('https://' || p_value, false)
  end;
$$;

revoke all on function public.album_is_public_link(text) from public, anon;
grant execute on function public.album_is_public_link(text) to authenticated, service_role;

create or replace function public.sanitize_place_images()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
  new.payload := public.album_sanitized_place_payload(new.payload);
  if jsonb_typeof(new.payload) = 'object' and new.payload ? 'sourceURL'
     and not public.album_is_public_link(new.payload ->> 'sourceURL') then
    new.payload := new.payload - 'sourceURL';
  end if;
  return new;
end;
$$;

create or replace function public.sanitize_collection_thumbnail()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
  if jsonb_typeof(new.payload) <> 'object' then return new; end if;
  if new.payload ? 'thumbnailURL' and not public.album_is_public_web_address(new.payload ->> 'thumbnailURL') then
    new.payload := new.payload - 'thumbnailURL';
  end if;
  if new.payload ? 'url' and not public.album_is_public_link(new.payload ->> 'url') then
    new.payload := new.payload - 'url';
  end if;
  if new.payload ? 'canonicalURL' and not public.album_is_public_link(new.payload ->> 'canonicalURL') then
    new.payload := new.payload - 'canonicalURL';
  end if;
  return new;
end;
$$;
