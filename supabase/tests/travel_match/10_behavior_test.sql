\set ON_ERROR_STOP on
set client_min_messages = notice;

create schema t;
grant usage on schema t to authenticated, anon;

create function t.ok(cond boolean, msg text) returns void language plpgsql as $$
begin
  if cond is distinct from true then raise exception 'FAILED: %', msg; end if;
  raise notice 'ok: %', msg;
end $$;

-- Führt ein Statement aus und verlangt genau diesen SQLSTATE.
create function t.fails(stmt text, code text, msg text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when others then
    if sqlstate = code then raise notice 'ok: abgelehnt (%): %', code, msg; return; end if;
    raise exception 'FAILED: % statt % bei: %', sqlstate, code, msg;
  end;
  raise exception 'FAILED: nicht abgelehnt: %', msg;
end $$;

create function t.h(p text) returns text language sql immutable as $$ select encode(sha256(convert_to(p, 'UTF8')), 'hex') $$;

insert into auth.users(id) values ('a0000000-0000-4000-8000-000000000001'), ('b0000000-0000-4000-8000-000000000002');
insert into public.trips(id, payload, invite_token_hash) values ('11111111-1111-4111-8111-111111111111', '{}', 'geheim-einladung');
insert into public.trip_members(trip_id, user_id, role) values ('11111111-1111-4111-8111-111111111111', 'a0000000-0000-4000-8000-000000000001', 'owner');
insert into public.places(trip_id, id, payload, updated_at)
values ('11111111-1111-4111-8111-111111111111', 'p-hotel', '{"title":"Hotel","address":"Geheimgasse 1","note":"privat"}', now());

\echo == Besitzer legt Runde an
select set_config('t.s', public.travel_match_create(
  'a0000000-0000-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111', E'  Abend\u0007 in Prag ', t.h('tok-1'),
  now() + interval '2 days', 2, false,
  '[{"id":"p1","title":"Café Slavia","category":"Café","address":"Smetanovo 2"},
    {"id":"p2","title":"Karlsbrücke","category":"Sehenswürdigkeit","note":"darf nie erscheinen","image":"https://x.example/a.jpg"}]'::jsonb)::text, false);
select t.ok(char_length(title) between 1 and 80 and title = 'Abend in Prag', 'Titel wird von Steuerzeichen und Rand bereinigt')
  from public.travel_match_sessions where id = current_setting('t.s')::uuid;
select t.ok((select count(*) from public.travel_match_candidates where session_id = current_setting('t.s')::uuid) = 2, 'zwei gewählte Orte gespeichert');
select t.ok((select address from public.travel_match_candidates where place_id = 'p1') = '', 'Adresse bleibt ohne Freigabe leer');

\echo == Gast sieht nur die gewählten Orte
select t.ok(public.travel_match_guest_view(t.h('falsch')) is null, 'unbekannter Link liefert nichts');
select t.ok(jsonb_array_length(public.travel_match_guest_view(t.h('tok-1')) -> 'candidates') = 2, 'Gast sieht zwei Orte');
select t.ok(public.travel_match_guest_view(t.h('tok-1'))::text !~ '(Geheimgasse|privat|11111111|geheim-einladung|darf nie|x.example|owner|a0000000)', 'Gast-Ansicht verrät weder Reise, Einladung, Notiz, Bild noch Besitzer');
select t.ok(not (public.travel_match_guest_view(t.h('tok-1')) -> 'candidates' -> 0 ? 'note'), 'keine Notiz-Spalte in der Ansicht');

\echo == Stimmen und Doppelte
select public.travel_match_guest_vote(t.h('tok-1'), t.h('anna'), 'Anna', '{"p1": true, "p2": false}');
select public.travel_match_guest_vote(t.h('tok-1'), t.h('anna'), 'Anna', '{"p1": true, "p2": false}');
select t.ok((select count(*) from public.travel_match_votes) = 2 and (select count(*) from public.travel_match_voters) = 1,
            'zweimal gleich abgeschickt zählt nicht doppelt');
select public.travel_match_guest_vote(t.h('tok-1'), t.h('anna'), 'Anna', '{"p2": true}');
select t.ok((select decision from public.travel_match_votes where place_id = 'p2') is true, 'neue Stimme überschreibt die alte');
select public.travel_match_guest_vote(t.h('tok-1'), t.h('anna'), 'Anna', '{"p2": null}');
select t.ok((select count(*) from public.travel_match_votes where place_id = 'p2') = 0, 'null nimmt die Stimme zurück');
select t.ok(public.travel_match_guest_view(t.h('tok-1'), t.h('anna')) -> 'my_votes' = '{"p1": true}'::jsonb, 'Gast sieht nur die eigenen Stimmen');
select t.ok(public.travel_match_guest_view(t.h('tok-1'), t.h('ben')) -> 'my_votes' = '{}'::jsonb, 'anderer Gast sieht keine fremden Stimmen');
select t.fails($$select public.travel_match_guest_vote(t.h('tok-1'), t.h('anna'), 'A', '{"fremd": true}')$$, '22023', 'Ort außerhalb der Runde');
select t.fails($$select public.travel_match_guest_vote(t.h('tok-1'), t.h('anna'), 'A', '{"p1": "ja"}')$$, '22023', 'Stimme ist kein Boolean');
select t.fails($$select public.travel_match_guest_vote(t.h('tok-1'), 'kein-hash', 'A', '{"p1": true}')$$, '22023', 'ungültiger Schlüssel');
select t.fails($$select public.travel_match_guest_vote(t.h('nope'), t.h('ben'), 'B', '{"p1": true}')$$, 'P0002', 'unbekannter Link beim Stimmen');
select t.ok((select count(*) from public.travel_match_votes where place_id = 'fremd') = 0, 'abgelehnte Stimme hinterlässt nichts');

\echo == Limit für Gäste
select public.travel_match_guest_vote(t.h('tok-1'), t.h('ben'), E'Ben\n', '{"p1": false}');
select t.fails($$select public.travel_match_guest_vote(t.h('tok-1'), t.h('carl'), 'Carl', '{"p1": true}')$$, '54000', 'dritter Gast bei Limit 2');
select public.travel_match_guest_vote(t.h('tok-1'), t.h('ben'), 'Ben', '{"p1": true}');
select t.ok((select (public.travel_match_guest_view(t.h('tok-1'), t.h('carl')) ->> 'can_vote')::boolean) = false, 'Fremder sieht can_vote=false');
select t.ok((select (public.travel_match_guest_view(t.h('tok-1'), t.h('ben')) ->> 'can_vote')::boolean) = true, 'bekannter Gast darf weiter ändern');

\echo == Besitzer-Ergebnis
select t.ok((public.travel_match_owner_results('a0000000-0000-4000-8000-000000000001', current_setting('t.s')::uuid) -> 'candidates' -> 0 ->> 'yes')::int = 2, 'Ja-Stimmen gezählt');
select t.ok(public.travel_match_owner_results('a0000000-0000-4000-8000-000000000001', current_setting('t.s')::uuid) -> 'candidates' -> 0 -> 'yes_names' = '["Anna", "Ben"]'::jsonb, 'Namen zugeordnet');
select t.fails(format($$select public.travel_match_owner_results('b0000000-0000-4000-8000-000000000002', %L)$$, current_setting('t.s')), 'P0002', 'fremder Besitzer sieht Ergebnis nicht');
select t.fails(format($$select public.travel_match_owner_revoke('b0000000-0000-4000-8000-000000000002', %L)$$, current_setting('t.s')), 'P0002', 'fremder Besitzer kann nicht widerrufen');
select t.ok(jsonb_array_length(public.travel_match_owner_list('b0000000-0000-4000-8000-000000000002')) = 0, 'Liste zeigt nur eigene Runden');
select t.ok(jsonb_array_length(public.travel_match_owner_list('a0000000-0000-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111')) = 1, 'Liste nach Reise gefiltert');

\echo == Eingaben beim Anlegen
select t.fails($$select public.travel_match_create('b0000000-0000-4000-8000-000000000002', '11111111-1111-4111-8111-111111111111', 'x', t.h('t2'), now() + interval '1 day', 5, false, '[{"id":"a","title":"A"},{"id":"b","title":"B"}]')$$, '42501', 'Nicht-Mitglied der Reise');
select t.fails($$select public.travel_match_create('a0000000-0000-4000-8000-000000000001', null, 'x', t.h('t3'), now() + interval '31 days', 5, false, '[{"id":"a","title":"A"},{"id":"b","title":"B"}]')$$, '22023', 'Ablauf über 30 Tage');
select t.fails($$select public.travel_match_create('a0000000-0000-4000-8000-000000000001', null, 'x', t.h('t3'), now() - interval '1 day', 5, false, '[{"id":"a","title":"A"},{"id":"b","title":"B"}]')$$, '22023', 'Ablauf in der Vergangenheit');
select t.fails($$select public.travel_match_create('a0000000-0000-4000-8000-000000000001', null, 'x', t.h('t3'), now() + interval '1 day', 5, false, '[{"id":"a","title":"A"}]')$$, '22023', 'nur ein Ort');
select t.fails($$select public.travel_match_create('a0000000-0000-4000-8000-000000000001', null, 'x', t.h('t3'), now() + interval '1 day', 5, false, '[{"id":"a","title":"A"},{"id":"a","title":"B"}]')$$, '22023', 'doppelter Ort');
select t.fails($$select public.travel_match_create('a0000000-0000-4000-8000-000000000001', null, 'x', 'klartext-token', now() + interval '1 day', 5, false, '[{"id":"a","title":"A"},{"id":"b","title":"B"}]')$$, '22023', 'Token muss ein Hash sein');
select t.fails($$select public.travel_match_create('a0000000-0000-4000-8000-000000000001', null, 'x', t.h('t3'), now() + interval '1 day', 5, false, '[{"id":"a","title":""},{"id":"b","title":"B"}]')$$, '22023', 'Ort ohne Titel');
select t.ok((select count(*) from public.travel_match_sessions) = 1, 'abgelehnte Runden hinterlassen nichts');
select public.travel_match_create('a0000000-0000-4000-8000-000000000001', null, 'Mit Adresse', t.h('tok-addr'), now() + interval '1 day', 5, true,
  '[{"id":"a","title":"A","address":"Straße 1"},{"id":"b","title":"B"}]');
select t.ok(public.travel_match_guest_view(t.h('tok-addr')) -> 'candidates' -> 0 ->> 'address' = 'Straße 1', 'Adresse erscheint nur mit Freigabe');

\echo == Ablauf und Widerruf
update public.travel_match_sessions set expires_at = now() - interval '1 second', created_at = now() - interval '1 day' where token_hash = t.h('tok-addr');
select t.ok(public.travel_match_guest_view(t.h('tok-addr')) = '{"status":"expired","title":"Mit Adresse"}'::jsonb, 'abgelaufen: nur Status, keine Orte');
select t.fails($$select public.travel_match_guest_vote(t.h('tok-addr'), t.h('anna'), 'A', '{"a": true}')$$, '55000', 'abgelaufen: Stimme abgelehnt');
select public.travel_match_owner_revoke('a0000000-0000-4000-8000-000000000001', current_setting('t.s')::uuid);
select t.ok(public.travel_match_guest_view(t.h('tok-1')) ->> 'status' = 'revoked' and not (public.travel_match_guest_view(t.h('tok-1')) ? 'candidates'), 'widerrufen: nur Status');
select t.fails($$select public.travel_match_guest_vote(t.h('tok-1'), t.h('anna'), 'A', '{"p1": true}')$$, '55000', 'widerrufen: Stimme abgelehnt');
select t.ok(public.travel_match_owner_results('a0000000-0000-4000-8000-000000000001', current_setting('t.s')::uuid) ->> 'status' = 'revoked', 'Besitzer sieht Ergebnis auch nach Widerruf');

\echo == Zugriffsregeln
set role anon;
select t.fails($$select count(*) from public.travel_match_sessions$$, '42501', 'anon: Sitzungen gesperrt');
select t.fails($$select count(*) from public.travel_match_votes$$, '42501', 'anon: Stimmen gesperrt');
select t.fails($$select public.travel_match_guest_view('x')$$, '42501', 'anon: kein direkter RPC-Zugriff');
reset role;
set role authenticated;
select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-000000000001', false);
select t.fails($$select count(*) from public.travel_match_sessions$$, '42501', 'authenticated: Sitzungen gesperrt');
select t.fails($$insert into public.travel_match_votes values (gen_random_uuid(), 'x', 'y', true, now())$$, '42501', 'authenticated: Stimmen nicht schreibbar');
select t.fails($$select public.travel_match_owner_results('a0000000-0000-4000-8000-000000000001', gen_random_uuid())$$, '42501', 'authenticated: Besitzer-RPC nicht direkt aufrufbar');
reset role;
select t.ok(not has_table_privilege('anon', 'public.travel_match_sessions', 'select') and not has_table_privilege('authenticated', 'public.travel_match_voters', 'insert'), 'Tabellenrechte entzogen');
select t.ok((select bool_and(relrowsecurity) from pg_class where relname like 'travel_match_%' and relkind = 'r'), 'RLS auf allen Tabellen an');
select t.ok(has_function_privilege('service_role', 'public.travel_match_create(uuid,uuid,text,text,timestamptz,integer,boolean,jsonb)', 'execute'), 'Service-Rolle darf RPCs');

\echo == Aufräumen und Kaskade
select t.ok(public.travel_match_purge(interval '0 seconds') >= 1, 'Aufräumen entfernt beendete Runden');
select t.ok((select count(*) from public.travel_match_candidates where session_id = current_setting('t.s')::uuid) = 0, 'Orte und Stimmen verschwinden mit der Runde');
select public.travel_match_create('a0000000-0000-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111', 'Reise', t.h('tok-trip'), now() + interval '1 day', 5, false, '[{"id":"a","title":"A"},{"id":"b","title":"B"}]');
delete from public.trips where id = '11111111-1111-4111-8111-111111111111';
select t.ok((select count(*) from public.travel_match_sessions where token_hash = t.h('tok-trip')) = 0, 'Reise löschen löscht ihre Runden');
select 'ALLES BESTANDEN';
