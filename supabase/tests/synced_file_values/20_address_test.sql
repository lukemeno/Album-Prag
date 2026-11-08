\set ON_ERROR_STOP on
set client_min_messages = notice;

-- Läuft nach 10_behavior_test.sql und nutzt dessen Testwerkzeuge und Reise.
set role authenticated;
select set_config('request.jwt.claim.sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', false);

do $test$
declare
  trip constant uuid := '11111111-1111-4111-8111-111111111111';
  value text;
  result jsonb;
  sync_result jsonb;
  good constant text[] := array[
    'https://prague.eu/x', 'http://alchemiae.cz/cs', 'HTTPS://WWW.Example.COM/Seite',
    'https://www.google.com/maps/search/?api=1&query=Cafe+Savoy', 'https://hotel.example:8443/',
    'https://münchen.de/x', 'https://xn--e1afmkfd.xn--p1ai/', 'https://cafe.example./',
    'https://foo.box/', 'https://home.de/', 'https://local.de/', 'https://lan.de/', 'https://fritz.boxen.de/', 'https://nofritz.box/', 'https://fritz.box.de/',
    'prague.eu/x', 'www.prague.eu', ''
  ];
  bad constant text[] := array[
    'http://nas/', 'https://nas/', 'https://nas./x', 'https://NAS/',
    'http://router.lan/', 'https://x.home/', 'https://x.internal/', 'https://x.intranet/', 'https://x.corp/',
    'https://x.localdomain/', 'https://x.home.arpa/', 'https://1.0.168.192.in-addr.arpa/',
    'http://fritz.box/', 'https://FRITZ.BOX./', 'http://speedport.ip/',
    'http://nas.fritz.box/', 'https://www.fritz.box/', 'https://x.ip/', 'https://a.b.FRITZ.box./', 'http://fritz.nas/', 'http://x.fritz.nas/', 'http://router.speedport.ip/', 'https://ⓕritz.nas/',
    'https://router。lan/', 'https://１２７.０.０.１/', 'https://127.0.0.①/', 'https://router.ⓛan/', 'https://ⓕritz.box/', 'https://speedport.ⅰp/',
    'router.lan/admin', 'fritz.box', 'nas', 'localhost:8080/x', '192.168.1.1/admin', 'Schau mal http://nas/',
    'file:///etc/hosts', 'album://join/abc', 'javascript:alert(1)', 'mailto:a@b.de', 'ftp://example.com/x',
    'http://192.168.178.1/', 'http://localhost:8080/', 'http://drucker.local/', 'http://nutzer:pw@example.com/'
  ];
begin
  ---------------------------------------------------------------- places.sourceURL (12–18)
  foreach value in array good loop
    result := t.write_place('s-good', jsonb_build_object('sourceURL', value));
    perform t.ok(result ->> 'sourceURL' = value, 'sourceURL bleibt: ' || value);
  end loop;
  foreach value in array bad loop
    result := t.write_place('s-bad', jsonb_build_object('sourceURL', value));
    perform t.ok(not result ? 'sourceURL' and result ->> 'title' = 'Ort' and result ->> 'zukunftsFeld' = 'bleibt', 'sourceURL entfernt, Rest bleibt: ' || value);
  end loop;
  update public.places set payload = payload || '{"sourceURL":"http://nas/"}' where trip_id = trip and id = 's-good' returning payload into result;
  perform t.ok(not result ? 'sourceURL', 'sourceURL entfernt beim update');
  result := t.write_place('s-none', '{}'::jsonb);
  perform t.ok(not result ? 'sourceURL', 'Ort ohne sourceURL unverändert');

  ---------------------------------------------------------------- neue Host-Regel gilt auch für Bildadressen (12–14)
  foreach value in array array['https://nas/a.jpg', 'https://router.lan/a.jpg', 'https://fritz.box/a.jpg', 'https://router。lan/a.jpg'] loop
    result := t.write_place('i-bad', jsonb_build_object('image', jsonb_build_object('external', jsonb_build_object('_0', t.external(value)))));
    perform t.ok(not result ? 'image', 'Bild entfernt: ' || value);
  end loop;
  result := t.write_place('i-bad', '{"image":{"linkPreview":{"pageURL":"http://nas/"}}}'::jsonb);
  perform t.ok(not result ? 'image', 'linkPreview entfernt wegen Seite http://nas/');
  result := t.write_place('i-good', jsonb_build_object('image', jsonb_build_object('external', jsonb_build_object('_0', t.external('https://münchen.de/a.jpg')))));
  perform t.ok(result #>> '{image,external,_0,imageURL}' = 'https://münchen.de/a.jpg', 'Bild auf Umlaut-Domain bleibt');

  ---------------------------------------------------------------- collection_entries (15, 18, 19)
  foreach value in array good loop
    insert into public.collection_entries (trip_id, id, payload)
    values (trip, 'c-good-' || md5(value), jsonb_build_object('kind', 'post', 'url', value, 'canonicalURL', value))
    returning payload into result;
    perform t.ok(result ->> 'url' = value and result ->> 'canonicalURL' = value, 'Sammlung: url bleibt: ' || value);
  end loop;
  foreach value in array bad loop
    insert into public.collection_entries (trip_id, id, payload)
    values (trip, 'c-bad-' || md5(value), jsonb_build_object('kind', 'post', 'url', value, 'canonicalURL', value, 'displayTitle', 'Titel', 'neu', 1))
    returning payload into result;
    perform t.ok(not result ? 'url' and not result ? 'canonicalURL' and result ->> 'displayTitle' = 'Titel' and result ->> 'neu' = '1', 'Sammlung: entfernt, Rest bleibt: ' || value);
  end loop;
  insert into public.collection_entries (trip_id, id, payload)
  values (trip, 'c-half', '{"kind":"post","url":"Schau mal prague.eu","canonicalURL":"https://prague.eu/"}') returning payload into result;
  perform t.ok(not result ? 'url' and result ->> 'canonicalURL' = 'https://prague.eu/', 'Sammlung: nur die unsichere der beiden Adressen fällt weg');
  update public.collection_entries set payload = payload || '{"canonicalURL":"http://nas/"}', version = version + 1
    where trip_id = trip and id = 'c-half' returning payload into result;
  perform t.ok(not result ? 'canonicalURL', 'Sammlung: canonicalURL entfernt beim update');
  insert into public.collection_entries (trip_id, id, payload)
  values (trip, 'c-thumb', '{"kind":"post","url":"https://a.example/","thumbnailURL":"https://nas/a.jpg"}') returning payload into result;
  perform t.ok(not result ? 'thumbnailURL' and result ->> 'url' = 'https://a.example/', 'Sammlung: Vorschaubild auf nas entfernt, url bleibt');
  insert into public.collection_entries (trip_id, id, payload)
  values (trip, 'c-text', '{"kind":"comment","text":"Hallo"}') returning payload into result;
  perform t.ok(result = '{"kind":"comment","text":"Hallo"}'::jsonb, 'Sammlung: Kommentar unverändert');

  ---------------------------------------------------------------- sync_trip_v2 (15, 20)
  sync_result := public.sync_trip_v2(trip, null, null, jsonb_build_array(
    jsonb_build_object('id', 'y-bad', 'payload', t.place('y-bad', '{"sourceURL":"http://nas/"}'::jsonb)),
    jsonb_build_object('id', 'y-good', 'payload', t.place('y-good', '{"sourceURL":"http://alchemiae.cz/cs"}'::jsonb))
  ));
  perform t.ok((sync_result -> 'place_updated_at') ?& array['y-bad', 'y-good'], 'Stapel mit unsicherer sourceURL läuft vollständig durch');
  perform t.ok(not (select payload from public.places where id = 'y-bad') ? 'sourceURL', 'sync_trip_v2: unsichere sourceURL entfernt');
  perform t.ok((select payload ->> 'sourceURL' from public.places where id = 'y-good') = 'http://alchemiae.cz/cs', 'sync_trip_v2: gültige sourceURL unverändert');
end
$test$;

reset role;
select 'ALLE ADRESS-PRÜFUNGEN BESTANDEN' as ergebnis;
