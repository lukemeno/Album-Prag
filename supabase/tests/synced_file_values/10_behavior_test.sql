\set ON_ERROR_STOP on
set client_min_messages = notice;

-- Testwerkzeuge laufen als Superuser angelegt, aber die Schreibvorgänge als Rolle authenticated.
create schema t;
grant usage on schema t to authenticated;

create function t.ok(cond boolean, msg text) returns void language plpgsql as $$
begin
  if cond is distinct from true then raise exception 'FAILED: %', msg; end if;
  raise notice 'ok: %', msg;
end $$;

create function t.rejected(stmt text, msg text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when check_violation then
    raise notice 'ok: abgelehnt: %', msg;
    return;
  end;
  raise exception 'FAILED: nicht abgelehnt: %', msg;
end $$;

-- Eine Zeile in der echten Form, die die App für Orte schreibt.
create function t.place(p_id text, p_extra jsonb) returns jsonb language sql immutable as $$
  select jsonb_build_object('id', p_id, 'title', 'Ort', 'planningSchemaVersion', 2, 'zukunftsFeld', 'bleibt') || p_extra
$$;

create function t.external(p_url text) returns jsonb language sql immutable as $$
  select jsonb_build_object('imageURL', p_url, 'sourceURL', 'https://quelle.example/seite', 'credit', 'Quelle', 'provider', 'wikimedia')
$$;

create function t.write_place(p_id text, p_extra jsonb) returns jsonb language plpgsql as $$
declare result jsonb;
begin
  insert into public.places (trip_id, id, payload, updated_at)
  values ('11111111-1111-4111-8111-111111111111', p_id, t.place(p_id, p_extra), now())
  on conflict (trip_id, id) do update set payload = excluded.payload, updated_at = excluded.updated_at
  returning payload into result;
  return result;
end $$;

grant execute on all functions in schema t to authenticated;

insert into auth.users (id) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
insert into public.trips (id, payload, invite_token_hash)
values ('11111111-1111-4111-8111-111111111111', '{"planningSchemaVersion":"2"}', 'hash');
insert into public.trip_members (trip_id, user_id, role)
values ('11111111-1111-4111-8111-111111111111', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'member');

-- Ab hier wie eine angemeldete Person in der App (Fehlerfall 10).
set role authenticated;
select set_config('request.jwt.claim.sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', false);

do $test$
declare
  trip constant uuid := '11111111-1111-4111-8111-111111111111';
  bad text;
  good text;
  result jsonb;
  sync_result jsonb;
  doc_sql constant text := $sql$insert into public.documents (trip_id, id, name, filename, storage_path, updated_at)
    values ('11111111-1111-4111-8111-111111111111', %L, 'Dokument', %L, 'pfad.pdf', now())$sql$;
begin
  ---------------------------------------------------------------- documents.filename (1, 2, 3, 7)
  execute format(doc_sql, 'B2C4F0A1-6C3E-4C7D-9E11-0123456789AB', 'B2C4F0A1-6C3E-4C7D-9E11-0123456789AB.pdf');
  perform t.ok(true, 'Dokument mit <UUID>.pdf bleibt erlaubt');
  execute format(doc_sql, 'hotel-urbancrème', 'hotel-urbancrème.pdf');
  perform t.ok(true, 'Hotel-Dokument mit Umlaut-ID bleibt erlaubt');

  perform t.rejected(format(doc_sql, 'd1', '../album.json'), 'Dateiname mit ../ und ohne PDF');
  perform t.rejected(format(doc_sql, 'd2', '../d2.pdf'), 'Dateiname mit ../');
  perform t.rejected(format(doc_sql, 'a/b', 'a/b.pdf'), 'ID und Dateiname mit /');
  perform t.rejected(format(doc_sql, 'a\b', 'a\b.pdf'), 'ID und Dateiname mit \');
  perform t.rejected(format(doc_sql, '.versteckt', '.versteckt.pdf'), 'Dateiname mit Punkt am Anfang');
  perform t.rejected(format(doc_sql, E'a\nb', E'a\nb.pdf'), 'Dateiname mit Zeilenumbruch');
  perform t.rejected(format(doc_sql, E'a\u0085b', E'a\u0085b.pdf'), 'Dateiname mit C1-Steuerzeichen');
  perform t.rejected(format(doc_sql, 'd3', 'd3.txt'), 'Dateiname ohne PDF');
  perform t.rejected(format(doc_sql, 'd4', 'hotel-urbancrème.pdf'), 'Dateiname eines anderen Dokuments');
  perform t.rejected($sql$update public.documents set filename = '../album.json' where id = 'hotel-urbancrème'$sql$, 'update auf unsicheren Dateinamen');

  ---------------------------------------------------------------- image.uploaded.id (4, 6, 7)
  result := t.write_place('p-upload', jsonb_build_object('image', jsonb_build_object('uploaded', jsonb_build_object('_0',
    jsonb_build_object('id', 'B2C4F0A1-6C3E-4C7D-9E11-0123456789AB', 'pixelWidth', 10, 'pixelHeight', 10,
      'storagePath', '11111111-1111-4111-8111-111111111111/p-upload/x.jpg')))));
  perform t.ok(result #>> '{image,uploaded,_0,id}' = 'B2C4F0A1-6C3E-4C7D-9E11-0123456789AB', 'Bild-ID als UUID bleibt erlaubt');

  foreach bad in array array['../../album', 'a/b', 'a\b', 'a%2fb', E'a\nb', '', repeat('x', 129)] loop
    perform t.rejected(format($sql$select t.write_place('p-bad', %L::jsonb)$sql$,
      jsonb_build_object('image', jsonb_build_object('uploaded', jsonb_build_object('_0', jsonb_build_object('id', bad))))),
      'Bild-ID ' || left(bad, 20));
  end loop;
  perform t.rejected($sql$select t.write_place('p-bad', '{"image":{"uploaded":{"_0":{"id":7}}}}'::jsonb)$sql$, 'Bild-ID als Zahl');
  perform t.rejected(format($sql$select public.sync_trip_v2(%L, null, null, %L::jsonb)$sql$, trip,
    jsonb_build_array(jsonb_build_object('id', 'p-bad', 'payload', t.place('p-bad',
      '{"image":{"uploaded":{"_0":{"id":"../../album"}}}}'::jsonb)))), 'unsichere Bild-ID über sync_trip_v2');

  ---------------------------------------------------------------- Adressen: bleiben erlaubt (7)
  foreach good in array array[
    'https://thumb.wikimedia.org/a/500px-b.jpg',
    'https://p16-common-sign.tiktokcdn-eu.com/x.jpeg?x-expires=1&sig=a%2Fb',
    'HTTPS://CDN.SANITY.IO/bild.png',
    'https://static.tildacdn.net:443/bild.jpg',
    'https://cafe.example./bild.jpg'
  ] loop
    result := t.write_place('p-good', jsonb_build_object('image', jsonb_build_object('external', jsonb_build_object('_0', t.external(good)))));
    perform t.ok(result #>> '{image,external,_0,imageURL}' = good, 'erlaubt: ' || good);
  end loop;

  ---------------------------------------------------------------- Adressen: werden entfernt (5, 6)
  foreach bad in array array[
    'file:///var/mobile/album.json', 'http://example.com/a.jpg', 'ftp://example.com/a.jpg', '/images/a.jpg', 'a.jpg', '',
    'https://', 'https:///a.jpg', 'https:/example.com/a.jpg', 'https://127.0.0.1/a.jpg', 'https://2130706433/a.jpg',
    'https://0x7f.1/a.jpg', 'https://0x7f000001/a.jpg', 'https://1.0x7f/a.jpg', 'https://0177.0.0.1/a.jpg',
    'https://[::1]/a.jpg', 'https://localhost/a.jpg', 'https://LOCALHOST:8080/a.jpg', 'https://foo.localhost/a.jpg',
    'https://drucker.local/a.jpg', 'https://drucker.local./a.jpg', 'https://nutzer:pw@example.com/a.jpg',
    'https://example.com@127.0.0.1/a.jpg', 'https://exa%6dple.com/a.jpg', 'https://exam ple.com/a.jpg',
    E'https://example.com/a\n.jpg', 'https://example.com\@127.0.0.1/a.jpg', 'https://.../a.jpg'
  ] loop
    result := t.write_place('p-addr', jsonb_build_object('image', jsonb_build_object('external', jsonb_build_object('_0', t.external(bad)))));
    perform t.ok(not result ? 'image' and result ->> 'zukunftsFeld' = 'bleibt', 'external entfernt: ' || bad);
  end loop;

  -- Update nach Insert: Der BEFORE-UPDATE-Weg greift genauso.
  update public.places set payload = payload || jsonb_build_object('image', jsonb_build_object('external', jsonb_build_object('_0', t.external('file:///x'))))
    where trip_id = trip and id = 'p-addr' returning payload into result;
  perform t.ok(not result ? 'image', 'external entfernt beim update');

  result := t.write_place('p-legacy', '{"remoteImage":"file:///x.jpg","imageCredit":"Quelle"}'::jsonb);
  perform t.ok(not result ? 'remoteImage' and result ->> 'imageCredit' = 'Quelle', 'Altfeld remoteImage entfernt');
  result := t.write_place('p-legacy-ok', '{"remoteImage":"https://example.com/a.jpg"}'::jsonb);
  perform t.ok(result ->> 'remoteImage' = 'https://example.com/a.jpg', 'gültiges Altfeld remoteImage bleibt');

  -- linkPreview: nur das Vorschaubild leeren, das Bild selbst bleibt (9).
  result := t.write_place('p-link', '{"image":{"linkPreview":{"pageURL":"http://example.com/seite","thumbnailURL":"http://example.com/a.jpg","credit":"Quelle"}}}'::jsonb);
  perform t.ok(result #>> '{image,linkPreview,pageURL}' = 'http://example.com/seite'
    and result #>> '{image,linkPreview,credit}' = 'Quelle'
    and not (result #> '{image,linkPreview}') ? 'thumbnailURL', 'linkPreview: http-Vorschaubild geleert, Seite bleibt');
  result := t.write_place('p-link', '{"image":{"linkPreview":{"pageURL":"https://example.com/seite","thumbnailURL":"https://example.com/a.jpg"}}}'::jsonb);
  perform t.ok(result #>> '{image,linkPreview,thumbnailURL}' = 'https://example.com/a.jpg', 'linkPreview: gültiges Vorschaubild bleibt');
  result := t.write_place('p-link', '{"image":{"linkPreview":{"pageURL":"https://example.com/seite"}}}'::jsonb);
  perform t.ok(result #>> '{image,linkPreview,pageURL}' = 'https://example.com/seite', 'linkPreview ohne Vorschaubild bleibt');
  foreach bad in array array['http://192.168.178.1/admin', 'file:///x', 'ftp://example.com', 'maps://x'] loop
    result := t.write_place('p-link', jsonb_build_object('image', jsonb_build_object('linkPreview', jsonb_build_object('pageURL', bad))));
    perform t.ok(not result ? 'image', 'linkPreview entfernt wegen Seite: ' || bad);
  end loop;

  result := t.write_place('p-bundled', '{"image":{"bundled":{"name":"imgPhotoLetna"}}}'::jsonb);
  perform t.ok(result #>> '{image,bundled,name}' = 'imgPhotoLetna', 'bundled bleibt unverändert');

  -- Galerie: nur der unsichere Eintrag fällt weg, die Reihenfolge bleibt (9).
  result := t.write_place('p-gallery', jsonb_build_object('gallery', jsonb_build_array(
    t.external('https://a.example/1.jpg'), t.external('file:///x.jpg'), t.external('https://a.example/3.jpg'), '{"credit":"ohne Adresse"}'::jsonb)));
  perform t.ok(jsonb_array_length(result -> 'gallery') = 2
    and result #>> '{gallery,0,imageURL}' = 'https://a.example/1.jpg'
    and result #>> '{gallery,1,imageURL}' = 'https://a.example/3.jpg', 'Galerie: nur unsichere Einträge entfernt');

  ---------------------------------------------------------------- sync_trip_v2 (6, 8, 9)
  sync_result := public.sync_trip_v2(trip, null, null, jsonb_build_array(
    jsonb_build_object('id', 'p-sync-bad', 'payload', t.place('p-sync-bad', jsonb_build_object('image', jsonb_build_object('external', jsonb_build_object('_0', t.external('file:///x.jpg')))))),
    jsonb_build_object('id', 'p-sync-good', 'payload', t.place('p-sync-good', jsonb_build_object('image', jsonb_build_object('external', jsonb_build_object('_0', t.external('https://a.example/1.jpg')))))),
    jsonb_build_object('id', 'p-sync-thumb', 'payload', t.place('p-sync-thumb', '{"image":{"linkPreview":{"pageURL":"https://a.example/s","thumbnailURL":"http://a.example/1.jpg"}}}'::jsonb))
  ));
  perform t.ok((sync_result -> 'place_updated_at') ?& array['p-sync-bad', 'p-sync-good', 'p-sync-thumb'], 'Stapel mit unsicheren Adressen läuft vollständig durch');
  perform t.ok(not (select payload from public.places where id = 'p-sync-bad') ? 'image', 'sync_trip_v2: unsicheres Bild entfernt');
  perform t.ok((select payload #>> '{image,external,_0,imageURL}' from public.places where id = 'p-sync-good') = 'https://a.example/1.jpg', 'sync_trip_v2: gültiger Ort unverändert');
  perform t.ok(not (select payload #> '{image,linkPreview}' from public.places where id = 'p-sync-thumb') ? 'thumbnailURL', 'sync_trip_v2: http-Vorschaubild geleert');

  -- Der Zweig "on conflict": Ein altes gültiges Bild darf nicht durch den Merge zurückkommen.
  sync_result := public.sync_trip_v2(trip, null, null, jsonb_build_array(jsonb_build_object(
    'id', 'p-sync-good', 'expected_updated_at', (select updated_at from public.places where id = 'p-sync-good'),
    'payload', t.place('p-sync-good', jsonb_build_object('image', jsonb_build_object('external', jsonb_build_object('_0', t.external('https://127.0.0.1/x.jpg'))))))));
  perform t.ok(not (select payload from public.places where id = 'p-sync-good') ? 'image', 'sync_trip_v2: Update entfernt unsicheres Bild ohne alten Wert');

  ---------------------------------------------------------------- collection_entries (5, 7, 9)
  insert into public.collection_entries (trip_id, id, payload) values (trip, 'c-good', '{"id":"c-good","kind":"post","thumbnailURL":"https://a.example/1.jpg","caption":"bleibt"}') returning payload into result;
  perform t.ok(result ->> 'thumbnailURL' = 'https://a.example/1.jpg', 'Sammlung: gültiges Vorschaubild bleibt');
  insert into public.collection_entries (trip_id, id, payload) values (trip, 'c-bad', '{"id":"c-bad","kind":"post","thumbnailURL":"file:///x.jpg","caption":"bleibt"}') returning payload into result;
  perform t.ok(not result ? 'thumbnailURL' and result ->> 'caption' = 'bleibt', 'Sammlung: unsicheres Vorschaubild entfernt, Rest bleibt');
  update public.collection_entries set payload = payload || '{"thumbnailURL":"http://a.example/1.jpg"}', version = version + 1 where trip_id = trip and id = 'c-good' returning payload into result;
  perform t.ok(not result ? 'thumbnailURL' and result ->> 'caption' = 'bleibt', 'Sammlung: http-Vorschaubild beim update entfernt');
  insert into public.collection_entries (trip_id, id, payload) values (trip, 'c-none', '{"id":"c-none","kind":"comment","text":"Hallo"}') returning payload into result;
  perform t.ok(result = '{"id":"c-none","kind":"comment","text":"Hallo"}'::jsonb, 'Sammlung: Eintrag ohne Vorschaubild unverändert');
end
$test$;

reset role;
select 'ALLE PRÜFUNGEN BESTANDEN' as ergebnis;
