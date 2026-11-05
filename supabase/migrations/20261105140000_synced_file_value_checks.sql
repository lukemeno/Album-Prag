-- Mitreisende schreiben Dateinamen, Bild-IDs und Bildadressen, die andere Geräte später öffnen.
-- Bisher prüfte der Server nur die Mitgliedschaft, ältere App-Versionen blieben also angreifbar.
--
-- Dateinamen und Bild-IDs erzeugt die App nie unsicher: Verstöße werden abgelehnt.
-- Adressen können aus normalen Webseiten stammen (http-Vorschaubilder). Eine Ablehnung würde den ganzen
-- Stapel von sync_trip_v2 aufhalten, deshalb werden unsichere Adressen beim Schreiben entfernt.
-- Die Regeln liegen an den Tabellen und gelten damit für REST und sync_trip_v2 zugleich.

-- Entspricht SyncedImageAddress in Album/Models.swift.
create function public.album_is_public_web_address(p_value text, p_allow_http boolean default false)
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
  -- Nur einfache Hostnamen mit optionalem Port: schließt Zugangsdaten, %, IPv6 und Backslashes aus.
  if authority is null or authority !~ '^[A-Za-z0-9._-]+(:[0-9]+)?$' then return false; end if;
  host := btrim(lower(split_part(authority, ':', 1)), '.');
  if host = '' or host = 'localhost' or host like '%.localhost' or host like '%.local' then return false; end if;
  -- IP-Adressen fallen komplett heraus, auch 2130706433 oder 0x7f.1: Eine echte Domain endet auf Buchstaben.
  last_label := substring(host from '[^.]*$');
  return last_label ~ '[a-z]' and last_label !~ '^0x';
end;
$$;

-- Der Dateiname wird zum Pfad im Reiseordner. Die Bindung an die ID verhindert zusätzlich,
-- dass ein Eintrag das PDF eines anderen Dokuments überschreibt.
create function public.album_is_safe_document_filename(p_id text, p_filename text)
returns boolean
language sql
immutable
set search_path = pg_catalog
as $$
  select p_filename = p_id || '.pdf'
    and p_filename !~ '[\u0001-\u001F\u007F-\u009F/\\]'
    and p_filename !~ '^\.';
$$;

-- Entspricht UploadedPlaceImage.hasSafeID in Album/Models.swift, zusätzlich mit Längengrenze.
create function public.album_is_safe_uploaded_image_id(p_id jsonb)
returns boolean
language sql
immutable
set search_path = pg_catalog
as $$
  select p_id is null or (
    jsonb_typeof(p_id) = 'string'
    and length(p_id #>> '{}') between 1 and 128
    and (p_id #>> '{}') !~ '[\u0001-\u001F\u007F-\u009F/\\%]'
  );
$$;

create function public.album_sanitized_place_payload(p_payload jsonb)
returns jsonb
language plpgsql
immutable
set search_path = pg_catalog
as $$
declare
  result jsonb := p_payload;
begin
  if jsonb_typeof(result) <> 'object' then return result; end if;

  -- Die App liest remoteImage noch als Bild, wenn image fehlt.
  if result ? 'remoteImage' and not public.album_is_public_web_address(result ->> 'remoteImage') then
    result := result - 'remoteImage';
  end if;

  if jsonb_typeof(result -> 'image') = 'object' then
    if result -> 'image' ? 'external'
       and not public.album_is_public_web_address(result #>> '{image,external,_0,imageURL}') then
      result := result - 'image';
    elsif result -> 'image' ? 'linkPreview' then
      -- Die Seite ruft die App für ein Ersatzbild selbst ab, deshalb gilt die Regel auch für sie.
      if not public.album_is_public_web_address(result #>> '{image,linkPreview,pageURL}', true) then
        result := result - 'image';
      elsif result #> '{image,linkPreview}' ? 'thumbnailURL'
         and not public.album_is_public_web_address(result #>> '{image,linkPreview,thumbnailURL}') then
        result := result #- '{image,linkPreview,thumbnailURL}';
      end if;
    end if;
  end if;

  if jsonb_typeof(result -> 'gallery') = 'array' then
    result := jsonb_set(result, '{gallery}', coalesce((
      select jsonb_agg(item.value order by item.position)
      from jsonb_array_elements(result -> 'gallery') with ordinality as item(value, position)
      where public.album_is_public_web_address(item.value ->> 'imageURL')
    ), '[]'::jsonb));
  end if;

  return result;
end;
$$;

create function public.sanitize_place_images()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
  new.payload := public.album_sanitized_place_payload(new.payload);
  return new;
end;
$$;

create function public.sanitize_collection_thumbnail()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
  if new.payload ? 'thumbnailURL' and not public.album_is_public_web_address(new.payload ->> 'thumbnailURL') then
    new.payload := new.payload - 'thumbnailURL';
  end if;
  return new;
end;
$$;

-- CHECK-Regeln brauchen das Ausführungsrecht der schreibenden Rolle. Die Funktionen rechnen nur auf ihren Argumenten.
revoke all on function public.album_is_public_web_address(text, boolean) from public, anon;
revoke all on function public.album_is_safe_document_filename(text, text) from public, anon;
revoke all on function public.album_is_safe_uploaded_image_id(jsonb) from public, anon;
revoke all on function public.album_sanitized_place_payload(jsonb) from public, anon;
revoke all on function public.sanitize_place_images() from public, anon, authenticated;
revoke all on function public.sanitize_collection_thumbnail() from public, anon, authenticated;
grant execute on function public.album_is_public_web_address(text, boolean) to authenticated, service_role;
grant execute on function public.album_is_safe_document_filename(text, text) to authenticated, service_role;
grant execute on function public.album_is_safe_uploaded_image_id(jsonb) to authenticated, service_role;
grant execute on function public.album_sanitized_place_payload(jsonb) to authenticated, service_role;

create trigger places_sanitize_images
before insert or update on public.places
for each row execute function public.sanitize_place_images();

create trigger collection_entries_sanitize_thumbnail
before insert or update on public.collection_entries
for each row execute function public.sanitize_collection_thumbnail();

-- Ohne NOT VALID: Eine schon vorhandene unsichere Zeile bricht die Migration als Ganzes ab, statt still zu bleiben.
alter table public.documents
  add constraint documents_filename_safe
  check (public.album_is_safe_document_filename(id, filename));

alter table public.places
  add constraint places_uploaded_image_id_safe
  check (public.album_is_safe_uploaded_image_id(payload #> '{image,uploaded,_0,id}'));
