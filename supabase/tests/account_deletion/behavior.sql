insert into auth.users(id) select ('10000000-0000-4000-8000-00000000000'||i)::uuid from generate_series(1,5) as i;

do $$
declare
  actor uuid := '10000000-0000-4000-8000-000000000001';
  other uuid := '10000000-0000-4000-8000-000000000002';
  own uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  joined uuid := 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
  old_job uuid := gen_random_uuid();
  snap jsonb;
  result jsonb;
  saved jsonb;
  job uuid;
  feature uuid := gen_random_uuid();
begin
  if has_function_privilege('authenticated','public.album_account_preview(uuid)','execute')
    or has_function_privilege('anon','public.album_account_preview(uuid)','execute')
    or has_function_privilege('authenticated','public.album_account_confirm(uuid,jsonb,jsonb)','execute')
    or has_function_privilege('anon','public.album_account_confirm(uuid,jsonb,jsonb)','execute')
    or has_table_privilege('authenticated','trip_cleanup_private.account_deletions','select')
  then raise exception 'account operations exposed'; end if;
  begin
    perform public.album_account_confirm(gen_random_uuid(),'[]','[]');
    raise exception 'unknown identity';
  exception when insufficient_privilege then null;
  end;

  update auth.users set is_anonymous=false where id=actor;
  begin
    perform public.album_account_confirm(actor,'[]','[]');
    raise exception 'non-anonymous account accepted';
  exception when insufficient_privilege then null;
  end;
  update auth.users set is_anonymous=true where id=actor;
  insert into public.trips(id,payload,invite_token_hash)
    values (own,'{"title":"Meine Reise"}','own'),(joined,'{"destination":"Gast"}','guest');
  insert into public.trip_members(trip_id,user_id,role) values
    (own,actor,'owner'),(own,other,'member'),(joined,actor,'member'),(joined,other,'owner');
  insert into public.trip_feature_entries(trip_id,id,kind,payload,owner_id,mutation_token)
    values (joined,feature,'photo','{"kept":true}',actor,gen_random_uuid()),
           (joined,gen_random_uuid(),'expense','{"foreign":true}',other,gen_random_uuid()),
           (own,gen_random_uuid(),'photo','{}',other,gen_random_uuid());
  select to_jsonb(e) into strict saved from public.trip_feature_entries e where trip_id=joined and owner_id=other;
  insert into public.place_member_votes(trip_id,place_id,user_id,decision,mutation_id)
    values (joined,'x',actor,true,gen_random_uuid()),(joined,'x',other,true,gen_random_uuid());
  insert into storage.objects(bucket_id,name) values
    ('trip-files',own||'/file'),('trip-images',own||'/image'),('trip-album',own||'/photo'),
    ('trip-album',joined||'/'||actor||'/keep.jpg');
  insert into trip_cleanup_private.jobs(id,trip_id,requested_by)
    values (old_job,gen_random_uuid(),actor),(gen_random_uuid(),gen_random_uuid(),other);

  insert into public.assistant_usage_user_monthly(user_id,month_start) values(actor,current_date);
  insert into public.assistant_usage_requests(request_id,user_id,month_start,reserved_usd,status)
    values(gen_random_uuid(),actor,current_date,0.05,'completed');
  insert into public.place_rating_usage_requests(request_id,user_id,month_start) values(gen_random_uuid(),actor,current_date);
  insert into discovery_private.rate_limits(user_id,action,window_start,request_count) values(actor,'catalog',now(),1);
  insert into place_enrichment_private.jobs(user_id,request_key,snapshot) values(actor,repeat('a',64),'{}');
  insert into place_enrichment_private.google_usage_calls(job_id,lease_token,user_id)
    select job_id,gen_random_uuid(),actor from place_enrichment_private.jobs;
  insert into place_photo_private.endpoint_calls(user_id) values(actor),(other);
  insert into place_photo_private.private_cache(scope_key,user_id,trip_id,place_id)
    values ('user:'||actor,actor,null,'1'),('trip:'||joined,actor,joined,'2'),('trip:'||own,other,own,'3');
  insert into place_photo_private.resolution_runs(resolution_id,user_id) values(gen_random_uuid(),actor);
  insert into place_photo_private.upstream_calls(resolution_id,sequence,provider)
    select resolution_id,1,'wikimedia' from place_photo_private.resolution_runs;

  set local role service_role;
  snap := public.album_account_preview(actor);
  if snap is distinct from jsonb_build_object('status','preview',
    'owned',jsonb_build_array(jsonb_build_object('trip_id',own,'title','Meine Reise')),
    'joined',jsonb_build_array(jsonb_build_object('trip_id',joined,'title','Gast')))
  then raise exception 'preview'; end if;
  if public.album_account_confirm(actor,snap->'owned','[]')->>'status' is distinct from 'changed'
    or public.album_account_confirm(actor,null,snap->'joined')->>'status' is distinct from 'changed'
  then raise exception 'omitted confirmation'; end if;
  reset role;
  update public.trips set payload='{"title":"Geändert"}' where id=own;
  if public.album_account_confirm(actor,snap->'owned',snap->'joined')->>'status' is distinct from 'changed'
    then raise exception 'renamed trip'; end if;
  update public.trips set payload='{"title":"Meine Reise"}' where id=own;
  update public.trip_members set role='owner' where user_id=actor and trip_id=joined;
  if public.album_account_confirm(actor,snap->'owned',snap->'joined')->>'status' is distinct from 'changed'
    then raise exception 'changed ownership'; end if;
  update public.trip_members set role='member' where user_id=actor and trip_id=joined;
  if public.album_account_preview(actor) is distinct from snap then raise exception 'confirmation mutated rows'; end if;

  set local role service_role;
  result := public.album_account_confirm(actor,snap->'owned',snap->'joined');
  if result->>'status' is distinct from 'pending' or jsonb_array_length(result->'jobs')<>2
    or not (result->'jobs' ? old_job::text) or public.album_account_preview(actor) is distinct from result
    or public.album_account_confirm(actor,snap->'owned',snap->'joined') is distinct from result
  then raise exception 'retry state'; end if;
  reset role;
  if exists(select from public.trips where id=own)
    or exists(select from public.trip_members where user_id=actor)
    or not exists(select from public.trip_members where trip_id=joined and user_id=other and role='owner')
    or not exists(select from public.trip_feature_entries where id=feature and owner_id=actor and author_retired
      and active_author_id is null and payload='{"kept":true}')
  then raise exception 'membership or feature retention'; end if;
  begin
    update public.trip_feature_entries set deleted=true where id=feature;
    raise exception 'historical entry changed';
  exception when insufficient_privilege then null;
  end;
  begin
    delete from auth.users where id=actor;
    raise exception 'premature Auth deletion';
  exception when foreign_key_violation then
    if sqlerrm <> 'ALBUM_ACCOUNT_CLEANUP_PENDING' then raise; end if;
  end;
  select id into strict job from trip_cleanup_private.jobs where trip_id=own;
  perform public.album_trip_cleanup_batch(old_job);
  if jsonb_array_length(public.album_trip_cleanup_batch(job)->'objects') is distinct from 3 then raise exception 'bucket scope'; end if;
  delete from storage.objects where name=own||'/file';
  if jsonb_array_length(public.album_trip_cleanup_batch(job)->'objects') is distinct from 2
    or public.album_account_preview(actor)->>'status' is distinct from 'pending' then raise exception 'partial failure'; end if;
  delete from storage.objects where name like own||'/%';
  perform public.album_trip_cleanup_batch(job);
  if public.album_account_preview(actor) is distinct from '{"status":"ready","jobs":[]}'::jsonb then raise exception 'ready'; end if;
  delete from auth.users where id=actor;
  if exists(select from trip_cleanup_private.account_deletions)
    or exists(select from public.assistant_usage_user_monthly)
    or exists(select from public.assistant_usage_requests)
    or exists(select from public.place_rating_usage_requests)
    or exists(select from discovery_private.rate_limits)
    or exists(select from place_enrichment_private.jobs)
    or exists(select from place_enrichment_private.google_usage_calls)
    or exists(select from place_photo_private.resolution_runs)
    or exists(select from place_photo_private.upstream_calls)
    or exists(select from place_photo_private.endpoint_calls where user_id=actor)
    or exists(select from place_photo_private.private_cache where user_id=actor or trip_id=own)
    or exists(select from public.place_member_votes where user_id=actor)
  then raise exception 'personal rows retained'; end if;
  if not exists(select from public.place_member_votes where user_id=other)
    or not exists(select from place_photo_private.endpoint_calls where user_id=other)
    or not exists(select from place_photo_private.private_cache where user_id is null and trip_id=joined)
    or not exists(select from public.trip_feature_entries e where to_jsonb(e)=saved)
    or not exists(select from storage.objects where name=joined||'/'||actor||'/keep.jpg')
    or not exists(select from trip_cleanup_private.jobs where requested_by=other)
  then raise exception 'other data lost'; end if;
  raise notice 'ok: grants, snapshot, ownership, preserved content, retries, three buckets and personal rows';
end $$;

do $$
declare
  actor uuid := '10000000-0000-4000-8000-000000000005';
  state jsonb;
  first_job uuid;
begin
  for i in 1..13 loop perform public.create_trip_for_user(actor,'large-'||i); end loop;
  state := public.album_account_preview(actor);
  if jsonb_array_length(state->'owned') is distinct from 13 then raise exception 'partial preview'; end if;
  state := public.album_account_confirm(actor,state->'owned',state->'joined');
  if jsonb_array_length(state->'jobs') is distinct from 13 then raise exception 'partial job list'; end if;
  first_job := (state->'jobs'->>0)::uuid;
  insert into storage.objects(bucket_id,name)
    select 'trip-files',trip_id||'/retry' from trip_cleanup_private.jobs where id=first_job;
  perform public.album_trip_cleanup_batch(first_job);
  if (public.album_account_preview(actor)->'jobs'->>-1)::uuid is distinct from first_job then
    raise exception 'failing cleanup starves untried jobs';
  end if;
  raise notice 'ok: all 13 jobs and untried jobs first';
end $$;
