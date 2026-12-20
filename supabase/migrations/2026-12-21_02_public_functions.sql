-- Sufra: baseline of the production `public` schema (schema-only snapshot).
-- Source: production project rooooavlrlvveuznoxul, generated 2026-12-21.
-- Scope: schema `public` only. No rows, no data, no row counts.
-- The repo's earlier migrations only carried 3 tables (code_attempts, recovery_codes,
-- recovery_redeem_attempts); every other object was created straight on production.
-- This set is the missing baseline so a fresh database can be built to match production.
--
-- Generated with pg_catalog queries (tables/columns/constraints/indexes/RLS, functions,
-- policies, grants). Statements are written to be safe on a fresh database.

CREATE OR REPLACE FUNCTION public.admin_battalions()
 RETURNS TABLE(id uuid, name text, created_at timestamp with time zone, members integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select b.id, b.name, b.created_at,
         (select count(*)::int from public.members m where m.battalion_id = b.id)
    from public.battalions b
   where public.is_admin()
   order by b.created_at desc
$function$;

CREATE OR REPLACE FUNCTION public.admin_codes()
 RETURNS TABLE(code text, note text, created_at timestamp with time zone, expires_at timestamp with time zone, used_at timestamp with time zone, battalion_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select i.code, i.note, i.created_at, i.expires_at, i.used_at,
         (select b.name from public.members m join public.battalions b on b.id = m.battalion_id where m.user_id = i.used_by)
    from public.invites i
   where i.kind = 'battalion' and public.is_admin()
   order by i.created_at desc limit 50
$function$;

CREATE OR REPLACE FUNCTION public.admin_new_code(p_note text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v text;
begin
  if not public.is_admin() then raise exception 'forbidden'; end if;
  insert into public.invites(kind, note, created_by, expires_at)
    values ('battalion', left(btrim(coalesce(p_note,'')), 80), auth.uid(), now() + interval '30 days')
    returning code into v;
  return v;
end $function$;

CREATE OR REPLACE FUNCTION public.admin_revoke_code(p_code text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.is_admin() then raise exception 'forbidden'; end if;
  delete from public.invites
   where kind = 'battalion' and used_at is null
     and code = upper(regexp_replace(coalesce(p_code,''), '[^A-Za-z0-9]', '', 'g'));
end $function$;

CREATE OR REPLACE FUNCTION public.archive_old_chat(p_b uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_n integer := 0;
begin
 if p_b is null or p_b is distinct from public.my_battalion() then
   raise exception using errcode='PT403', message='forbidden';
 end if;
 with old as (
   select m.* from public.messages m
   where m.battalion_id = p_b
     and m.created_at < now() - interval '60 days'
     and m.kind = 'chat'
     and not exists (select 1 from public.messages r where r.reply_to = m.id)
 ), ins as (
   insert into public.messages_archive(id, battalion_id, user_id, sender_name, body, created_at, deleted_at, mentions, reply_to)
   select id, battalion_id, user_id, sender_name, body, created_at, deleted_at, mentions, reply_to from old
   on conflict (id) do nothing
 )
 delete from public.messages where id in (select id from old);
 get diagnostics v_n = row_count;
 return v_n;
end $function$;

CREATE OR REPLACE FUNCTION public.cancel_payment(p_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  update public.payment_requests set status = 'cancelled', decided_at = now()
   where id = p_id and user_id = auth.uid() and status = 'pending';
  if not found then raise exception 'not_found'; end if;
  delete from public.payment_proofs where request_id = p_id;
end $function$;

CREATE OR REPLACE FUNCTION public.chat_ping()
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  insert into public.chat_reads(user_id, last_seen) select auth.uid(), now() where public.my_battalion() is not null
  on conflict (user_id) do update set last_seen = now()
$function$;

CREATE OR REPLACE FUNCTION public.chat_receipts()
 RETURNS TABLE(user_id uuid, display_name text, role text, rid bigint, did bigint, last_seen timestamp with time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select m.user_id, m.display_name, m.role,
         coalesce(c.last_read_id, 0),
         greatest(coalesce(c.last_delivered_id, 0), coalesce(c.last_read_id, 0)),
         c.last_seen
    from public.members m left join public.chat_reads c on c.user_id = m.user_id
   where m.battalion_id = public.my_battalion()
$function$;

CREATE OR REPLACE FUNCTION public.chat_set_typing()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v public.members%rowtype;
begin
  select * into v from public.members where user_id = auth.uid() and status = 'active';
  if not found or v.muted then return; end if;
  insert into public.chat_typing(user_id, battalion_id, name, at)
    values (v.user_id, v.battalion_id, v.display_name, now())
  on conflict (user_id) do update set at = now(), battalion_id = excluded.battalion_id, name = excluded.name;
  insert into public.chat_reads(user_id, last_seen) values (auth.uid(), now())
  on conflict (user_id) do update set last_seen = now();
end $function$;

CREATE OR REPLACE FUNCTION public.chat_typing_now()
 RETURNS TABLE(user_id uuid, name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select t.user_id, t.name from public.chat_typing t
   where t.battalion_id = public.my_battalion() and t.user_id <> auth.uid()
     and t.at > now() - interval '5 seconds'
$function$;

CREATE OR REPLACE FUNCTION public.clear_chat()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_n integer;
begin
  if not public.is_manager() then raise exception 'forbidden'; end if;
  delete from public.messages where battalion_id = public.my_battalion();
  get diagnostics v_n = row_count;
  return v_n;
end $function$;

CREATE OR REPLACE FUNCTION public.code_kind(p_code text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_hdr jsonb; v_ip text; v_code text; v_hash text; v_kind text;
  c15 int; c60 int; ccode int;
begin
  v_hdr := coalesce(nullif(current_setting('request.headers', true), '')::jsonb, '{}'::jsonb);
  v_ip  := coalesce(nullif(v_hdr->>'cf-connecting-ip',''),
                    nullif(v_hdr->>'sb-forwarded-for',''),
                    'unknown');

  v_code := upper(regexp_replace(coalesce(p_code,''), '[^A-Za-z0-9]', '', 'g'));
  if v_code = '' then return null; end if;
  v_hash := encode(extensions.digest(v_code, 'sha256'), 'hex');

  delete from public.code_kind_attempts a
   where a.at < now() - interval '2 days'
     and (select count(*) from public.code_kind_attempts b where b.code_hash = a.code_hash) < 10;

  select count(*) into c15   from public.code_kind_attempts a where a.ip = v_ip        and a.at > now() - interval '15 minutes';
  select count(*) into c60   from public.code_kind_attempts a where a.ip = v_ip        and a.at > now() - interval '1 hour';
  select count(*) into ccode from public.code_kind_attempts a where a.code_hash = v_hash;

  if c15   >= 5  then raise exception 'too_many_tries' using errcode = '42501'; end if;
  if c60   >= 20 then raise exception 'too_many_tries' using errcode = '42501'; end if;
  if ccode >= 10 then raise exception 'code_locked'    using errcode = '42501'; end if;

  select i.kind into v_kind
    from public.invites i
   where i.code = v_code
     and i.kind in ('battalion','deputy','officer')
     and i.used_at is null
     and i.expires_at >= now()
   limit 1;

  if v_kind is not null then return v_kind; end if;

  insert into public.code_kind_attempts (ip, code_hash) values (v_ip, v_hash);
  return null;
end $function$;

CREATE OR REPLACE FUNCTION public.create_invite(p_kind text, p_officer_ref text, p_name text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_b     uuid := public.my_battalion();
  v_code  text;
  v_ref   text := nullif(btrim(coalesce(p_officer_ref, '')), '');
  v_taken text;
begin
  if not public.is_manager() then raise exception 'forbidden'; end if;
  if p_kind not in ('officer','deputy') then raise exception 'bad_kind'; end if;
  if p_kind = 'deputy' and public.my_role() <> 'owner' then raise exception 'forbidden'; end if;
  if p_kind = 'officer' and v_ref is null then raise exception 'bad_officer'; end if;

  if v_ref is not null then
    select coalesce(nullif(btrim(m.display_name), ''), 'الضابط') into v_taken
      from public.members m
     where m.battalion_id = v_b
       and m.officer_ref = v_ref
       and m.status = 'active'
     limit 1;
    if found then
      raise exception 'officer_taken:%', v_taken;
    end if;
    delete from public.invites
      where battalion_id = v_b
        and officer_ref = v_ref
        and used_at is null;
  end if;

  insert into public.invites(kind, battalion_id, officer_ref, display_name, created_by, expires_at)
    values (p_kind, v_b, v_ref, left(btrim(coalesce(p_name,'')), 60), auth.uid(), now() + interval '14 days')
    returning code into v_code;
  return v_code;
end $function$;

CREATE OR REPLACE FUNCTION public.decide_payment(p_id bigint, p_confirm boolean, p_amount numeric, p_note text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v public.payment_requests%rowtype;
begin
  if not public.is_manager() then raise exception 'forbidden'; end if;
  select * into v from public.payment_requests
   where id = p_id and battalion_id = public.my_battalion() for update;
  if not found then raise exception 'not_found'; end if;
  if v.status <> 'pending' then raise exception 'already_decided'; end if;
  if p_confirm then
    if p_amount is null or p_amount < 0.01 or p_amount > 10000000 then raise exception 'bad_amount'; end if;
    update public.payment_requests
       set status = 'confirmed', confirmed_amount = round(p_amount, 2), decided_at = now(), decided_by = auth.uid(),
           decision_note = left(btrim(coalesce(p_note,'')), 200)
     where id = p_id;
  else
    update public.payment_requests
       set status = 'rejected', decided_at = now(), decided_by = auth.uid(),
           decision_note = left(btrim(coalesce(p_note,'')), 200)
     where id = p_id;
    delete from public.payment_proofs where request_id = p_id;
  end if;
end $function$;

CREATE OR REPLACE FUNCTION public.del_push_sub(p_endpoint text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ delete from public.push_subs where endpoint = btrim(coalesce(p_endpoint,'')) and user_id = auth.uid() $function$;

CREATE OR REPLACE FUNCTION public.delete_message(p_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_msg public.messages%rowtype;
begin
  select * into v_msg from public.messages
   where id = p_id and battalion_id = public.my_battalion() and deleted_at is null for update;
  if not found then raise exception 'not_found'; end if;
  if public.is_manager() then
    null;
  elsif v_msg.user_id = auth.uid() then
    if v_msg.created_at <= now() - interval '15 minutes' then raise exception 'too_late'; end if;
  else
    raise exception 'forbidden';
  end if;
  update public.messages set body = '', deleted_at = now() where id = p_id;
end $function$;

CREATE OR REPLACE FUNCTION public.delete_my_account()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid  uuid := auth.uid();
  v_m    public.members%rowtype;
  v_ref  text;
  v_snap jsonb;
  v_bal  numeric;
begin
  if v_uid is null then raise exception 'not_authenticated'; end if;

  select * into v_m from public.members where user_id = v_uid;

  if found then
    v_ref := v_m.officer_ref;

    if v_m.role = 'owner' then
      if exists (select 1 from public.members m
                  where m.battalion_id = v_m.battalion_id
                    and m.user_id <> v_uid
                    and m.status = 'active') then
        raise exception 'owner_has_members';
      end if;
    end if;

    if v_ref is not null then
      select data into v_snap from public.officer_snapshots
       where battalion_id = v_m.battalion_id and officer_ref = v_ref;
      if found then
        if v_snap->>'bal' is null then raise exception 'balance_unknown'; end if;
        v_bal := (v_snap->>'bal')::numeric;
        if abs(v_bal) >= 0.005 then raise exception 'balance_not_zero:%', v_bal; end if;
      end if;
    end if;
  end if;

  begin
    delete from public.officer_snapshots
     where v_ref is not null
       and battalion_id = v_m.battalion_id
       and officer_ref = v_ref;
  exception when others then raise warning 'cleanup_failed: %', SQLERRM; end;

  begin delete from public.members       where user_id = v_uid;
  exception when others then raise warning 'cleanup_failed: %', SQLERRM; end;
  begin delete from public.device_tokens where user_id = v_uid;
  exception when others then raise warning 'cleanup_failed: %', SQLERRM; end;
  begin delete from public.chat_typing   where user_id = v_uid;
  exception when others then raise warning 'cleanup_failed: %', SQLERRM; end;
  begin delete from public.recovery_codes where user_id = v_uid;
  exception when others then raise warning 'cleanup_failed: %', SQLERRM; end;

  delete from auth.users where id = v_uid;
end $function$;

CREATE OR REPLACE FUNCTION public.discharge_member(p_user uuid, p_name text DEFAULT NULL::text, p_fee_full numeric DEFAULT 0, p_prorated numeric DEFAULT 0, p_paid numeric DEFAULT 0, p_bal numeric DEFAULT 0, p_cash numeric DEFAULT 0, p_served integer DEFAULT 0, p_period integer DEFAULT 0)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_b uuid := public.my_battalion(); v_t public.members%rowtype; v_by text;
begin
  if not public.is_manager() then raise exception 'forbidden'; end if;
  select * into v_t from public.members where user_id=p_user and battalion_id=v_b;
  if not found then raise exception 'not_found'; end if;
  if v_t.role='owner' or v_t.user_id=auth.uid() then raise exception 'forbidden'; end if;
  if v_t.role='deputy' and public.my_role() <> 'owner' then raise exception 'forbidden'; end if;
  if v_t.status='discharged' then raise exception 'already_discharged'; end if;
  if abs(coalesce(p_prorated,0)+coalesce(p_bal,0)-coalesce(p_paid,0)-coalesce(p_cash,0)) > 0.02 then
    raise exception 'settlement_mismatch';
  end if;
  select display_name into v_by from public.members where user_id=auth.uid();
  insert into public.member_settlements(battalion_id,user_id,officer_ref,name,fee_full,prorated,paid_fee,balance,cash_moved,days_served,period_days,by_user,by_name)
  values (v_b,p_user,v_t.officer_ref,coalesce(p_name,v_t.display_name),p_fee_full,p_prorated,p_paid,p_bal,p_cash,p_served,p_period,auth.uid(),v_by);
  update public.members set status='discharged', discharged_at=now(), discharged_by=auth.uid()
  where user_id=p_user and battalion_id=v_b;
  delete from public.officer_snapshots where battalion_id=v_b and officer_ref=v_t.officer_ref;
  delete from public.device_tokens where user_id=p_user;
end $function$;

CREATE OR REPLACE FUNCTION public.enforce_battalion_code()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_code text;
begin
  if coalesce(new.raw_app_meta_data->>'batt_bypass','') = 'true' then return new; end if;
  v_code := upper(regexp_replace(coalesce(new.raw_user_meta_data->>'batt_code',''), '[^A-Za-z0-9]', '', 'g'));
  if v_code = '' then raise exception 'battalion_code_required' using errcode='P0001'; end if;
  if not exists (select 1 from public.invites i where i.code = v_code and i.kind in ('battalion','deputy','officer') and i.used_at is null and i.expires_at >= now()) then
    raise exception 'battalion_code_invalid' using errcode='P0001';
  end if;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.gas_validate(p_base jsonb, p_new jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  c jsonb; m jsonb; s jsonb; bm jsonb; bcyl jsonb;
  cyl_ids text[] := '{}'; cid text; src text; mper text; open_id text; base_last text;
  open_count int := 0; alloc bigint; base_alloc bigint; shares_sum bigint;
BEGIN
  IF NOT (p_new ? 'gasCylinders') THEN
    IF jsonb_array_length(coalesce(p_base->'gasCylinders','[]'::jsonb)) > 0 THEN
      RAISE EXCEPTION USING errcode='PT422', message='gas_state_missing'; END IF;
    RETURN;
  END IF;
  IF jsonb_typeof(p_new->'gasCylinders') <> 'array' THEN RAISE EXCEPTION USING errcode='PT422', message='gas_cylinders_type'; END IF;
  FOR c IN SELECT x.v FROM jsonb_array_elements(p_new->'gasCylinders') AS x(v) LOOP
    IF jsonb_typeof(c) <> 'object' THEN RAISE EXCEPTION USING errcode='PT422', message='gas_cylinder_shape'; END IF;
    cid := c->>'id';
    IF coalesce(cid,'') = '' THEN RAISE EXCEPTION USING errcode='PT422', message='gas_cylinder_id'; END IF;
    IF cyl_ids @> ARRAY[cid] THEN RAISE EXCEPTION USING errcode='PT422', message='gas_duplicate_cylinder'; END IF;
    cyl_ids := cyl_ids || cid;
    IF (c->>'costCents') IS NULL OR (c->>'costCents') !~ '^[0-9]+$' THEN RAISE EXCEPTION USING errcode='PT422', message='gas_cost_integer'; END IF;
    IF (c->>'remainingCents') IS NULL OR (c->>'remainingCents') !~ '^[0-9]+$' THEN RAISE EXCEPTION USING errcode='PT422', message='gas_remaining_integer'; END IF;
    src := c->>'source';
    IF src IS NULL OR src NOT IN ('i','b') THEN RAISE EXCEPTION USING errcode='PT422', message='gas_source'; END IF;
    IF src = 'i' AND (c->>'costCents')::bigint <> 0 THEN RAISE EXCEPTION USING errcode='PT422', message='gas_issued_cost'; END IF;
    IF src = 'b' AND (c->>'costCents')::bigint <= 0 THEN RAISE EXCEPTION USING errcode='PT422', message='gas_purchase_cost'; END IF;
    IF coalesce((c->>'closed')::boolean, false) = false AND coalesce((c->>'waiting')::boolean, false) = false THEN open_count := open_count + 1; open_id := cid; END IF;
  END LOOP;
  IF open_count > 1 THEN RAISE EXCEPTION USING errcode='PT422', message='gas_multiple_open'; END IF;
  -- Closed-period meals are stored as flat entries in the live client.
  FOR bm IN SELECT value FROM jsonb_array_elements(coalesce(p_base->'arch','[]'::jsonb)) LOOP
    IF bm ? 'gasCylinder' AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_new->'arch','[]'::jsonb)) n WHERE n=bm) THEN
      RAISE EXCEPTION USING errcode='PT422', message='gas_closed_history_changed'; END IF;
  END LOOP;
  FOR m IN SELECT value FROM jsonb_array_elements(coalesce(p_new->'arch','[]'::jsonb)) LOOP
    CONTINUE WHEN NOT (m ? 'gasCylinder');
    CONTINUE WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_base->'arch','[]'::jsonb)) a WHERE a=m);
    IF jsonb_typeof(m->'gasCents') IS DISTINCT FROM 'number'
       OR m->>'per' IS DISTINCT FROM p_base->>'per'
       OR coalesce(p_new->>'per','') !~ '^[0-9]+$'
       OR (p_new->>'per')::numeric <> (p_base->>'per')::numeric+1
       OR NOT EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_base->'meals','[]'::jsonb)) q WHERE q=m-'per' OR q=m)
    THEN RAISE EXCEPTION USING errcode='PT422', message='gas_invalid_archive_transfer'; END IF;
  END LOOP;
  FOR bm IN SELECT value FROM jsonb_array_elements(coalesce(p_base->'meals','[]'::jsonb)) LOOP
    CONTINUE WHEN NOT (bm ? 'gasCents') OR (p_new->>'per') IS NOT DISTINCT FROM (p_base->>'per');
    IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_new->'arch','[]'::jsonb)) q WHERE q=bm||jsonb_build_object('per',p_base->'per')) THEN
      RAISE EXCEPTION USING errcode='PT422', message='gas_invalid_archive_transfer'; END IF;
  END LOOP;
  FOR m IN SELECT x.v FROM jsonb_array_elements(coalesce(p_new->'meals','[]'::jsonb)) AS x(v) LOOP
    CONTINUE WHEN coalesce(m->>'gasCylinder','') = '';
    IF NOT (cyl_ids @> ARRAY[m->>'gasCylinder']) THEN RAISE EXCEPTION USING errcode='PT422', message='gas_meal_unlinked'; END IF;
    mper := coalesce(m->>'per', p_new->>'per');
    IF mper IS NULL OR mper IS DISTINCT FROM p_new->>'per' THEN RAISE EXCEPTION USING errcode='PT422', message='gas_period_mismatch'; END IF;
    IF jsonb_typeof(m->'gasCents') IS DISTINCT FROM 'number' THEN
      IF open_id IS DISTINCT FROM (m->>'gasCylinder') THEN RAISE EXCEPTION USING errcode='PT422', message='gas_unsettled_not_open'; END IF;
    ELSE
      IF (m->>'gasCents') !~ '^[0-9]+$' THEN RAISE EXCEPTION USING errcode='PT422', message='gas_cents_integer'; END IF;
      shares_sum := 0;
      FOR s IN SELECT x.v FROM jsonb_array_elements(coalesce(m->'gasShares','[]'::jsonb)) AS x(v) LOOP
        IF coalesce(s->>'cents','') !~ '^[0-9]+$' THEN RAISE EXCEPTION USING errcode='PT422', message='gas_share_integer'; END IF;
        shares_sum := shares_sum + (s->>'cents')::bigint;
        IF NOT (coalesce(m->'eaters','[]'::jsonb) @> jsonb_build_array(s->>'id')) THEN RAISE EXCEPTION USING errcode='PT422', message='gas_share_not_eater'; END IF;
        IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_new->'officers','[]'::jsonb)) o WHERE o->>'id' = s->>'id') THEN RAISE EXCEPTION USING errcode='PT422', message='gas_share_guest'; END IF;
      END LOOP;
      IF shares_sum <> (m->>'gasCents')::bigint THEN RAISE EXCEPTION USING errcode='PT422', message='gas_shares_sum'; END IF;
      IF (SELECT x.v->>'settledPeriod' FROM jsonb_array_elements(p_new->'gasCylinders') AS x(v) WHERE x.v->>'id' = m->>'gasCylinder') IS DISTINCT FROM mper THEN
        RAISE EXCEPTION USING errcode='PT422', message='gas_period_mismatch'; END IF;
      SELECT x.v INTO bm FROM jsonb_array_elements(coalesce(p_base->'meals','[]'::jsonb)) AS x(v) WHERE x.v->>'id' = m->>'id';
      IF bm IS NOT NULL AND jsonb_typeof(bm->'gasCents') = 'number'
         AND ((bm->>'date') IS DISTINCT FROM (m->>'date') OR (bm->'eaters') IS DISTINCT FROM (m->'eaters')) THEN
        RAISE EXCEPTION USING errcode='PT422', message='gas_settled_meal_changed'; END IF;
      IF EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_new->'months','[]'::jsonb)) mo
                  WHERE coalesce((mo->>'closed')::boolean,false) AND (mo->>'n') = mper)
         AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_base->'meals','[]'::jsonb)) bq
                  WHERE bq->>'id' = m->>'id' AND bq->>'gasCents' = m->>'gasCents') THEN
        RAISE EXCEPTION USING errcode='PT422', message='gas_closed_period_allocation'; END IF;
    END IF;
  END LOOP;
  FOR c IN SELECT x.v FROM jsonb_array_elements(p_new->'gasCylinders') AS x(v) LOOP
    cid := c->>'id';
    SELECT coalesce(sum((y.v->>'gasCents')::bigint),0) INTO alloc
      FROM jsonb_array_elements(coalesce(p_new->'meals','[]'::jsonb)) AS y(v)
      WHERE jsonb_typeof(y.v->'gasCents') = 'number' AND (y.v->>'gasCylinder' = cid OR (coalesce(y.v->>'gasCylinder','') = '' AND open_count = 1 AND cid = open_id));
    alloc := alloc + coalesce((SELECT sum((z->>'gasCents')::bigint)
      FROM jsonb_array_elements(coalesce(p_new->'arch','[]'::jsonb)) z
      WHERE z->>'gasCylinder' = cid AND jsonb_typeof(z->'gasCents') = 'number'),0);
    IF (c->>'costCents')::bigint <> (c->>'remainingCents')::bigint + alloc THEN
      RAISE EXCEPTION USING errcode='PT422', message='gas_conservation'; END IF;
  END LOOP;

  IF EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_new->'arch','[]'::jsonb)) a WHERE a ? 'gasCylinder' AND NOT (cyl_ids @> ARRAY[a->>'gasCylinder'])) THEN
    RAISE EXCEPTION USING errcode='PT422', message='gas_meal_unlinked'; END IF;
  SELECT x.v->>'id' INTO base_last FROM jsonb_array_elements(coalesce(p_base->'gasCylinders','[]'::jsonb)) WITH ORDINALITY AS x(v,ord) ORDER BY x.ord DESC LIMIT 1;
  FOR bcyl IN SELECT x.v FROM jsonb_array_elements(coalesce(p_base->'gasCylinders','[]'::jsonb)) AS x(v) LOOP
    CONTINUE WHEN bcyl->>'id' = base_last OR coalesce(bcyl->>'settledPeriod','') = '';
    SELECT coalesce(sum((y.v->>'gasCents')::bigint),0) INTO base_alloc FROM jsonb_array_elements(coalesce(p_base->'meals','[]'::jsonb)) AS y(v)
      WHERE y.v->>'gasCylinder' = bcyl->>'id' AND jsonb_typeof(y.v->'gasCents') = 'number';
    SELECT coalesce(sum((z.v->>'gasCents')::bigint),0) INTO alloc FROM jsonb_array_elements(coalesce(p_new->'meals','[]'::jsonb)) AS z(v)
      WHERE z.v->>'gasCylinder' = bcyl->>'id' AND jsonb_typeof(z.v->'gasCents') = 'number';
    IF (p_new->>'per') IS NOT DISTINCT FROM (p_base->>'per') AND alloc <> base_alloc THEN RAISE EXCEPTION USING errcode='PT422', message='gas_reversal_not_latest'; END IF;
  END LOOP;

  FOR bm IN SELECT x.v FROM jsonb_array_elements(coalesce(p_base->'months','[]'::jsonb)) AS x(v) LOOP
    CONTINUE WHEN NOT EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_base->'arch','[]'::jsonb)) a WHERE a ? 'gasCylinder' AND a->>'per'=bm->>'n');
    IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_new->'months','[]'::jsonb)) nm WHERE nm->'n'=bm->'n' AND nm->'d'=bm->'d') THEN
      RAISE EXCEPTION USING errcode='PT422', message='gas_closed_month_changed'; END IF;
  END LOOP;
END $function$;

CREATE OR REPLACE FUNCTION public.get_payment_proof(p_id bigint)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select pr.data from public.payment_proofs pr
    join public.payment_requests r on r.id = pr.request_id
   where pr.request_id = p_id and r.battalion_id = public.my_battalion()
     and (public.is_manager() or r.user_id = auth.uid())
$function$;

CREATE OR REPLACE FUNCTION public.hand_over(p_to uuid, p_base integer, p_data jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  my_battalion uuid;
  my_role      text;
  my_status    text;
  my_owner_rows integer;
  to_role      text;
  to_status    text;
  to_battalion uuid;
  new_version  integer;
begin
  -- ١) مين بينده
  if auth.uid() is null then
    raise exception 'hand_over_not_signed_in';
  end if;
  if p_to = auth.uid() then
    raise exception 'hand_over_self';
  end if;

  -- صف اللي بيسلّم: `user_id = auth.uid() and role = 'owner'`.
  --
  -- `members_user_id_key` قيد unique على `(user_id)`، يعني الحساب مالوش أكتر من صف واحد في
  -- الجدول كله — فالحساب ما ينفعش يكون عضو في كتيبتين، و`role = 'owner'` زيادة تأكيد مش شرط
  -- لتمييز صف من صفوف. وفرع التعدد تحت حماية دفاعية: لو القيد اتشال يوم، النداء بيرفض بالاسم
  -- بدل ما ياخد أول صف بالترتيب وياخد قرار مش قراره.
  select count(*) into my_owner_rows
    from public.members m
   where m.user_id = auth.uid() and m.role = 'owner';
  if my_owner_rows > 1 then
    raise exception 'hand_over_caller_ambiguous';
  end if;

  -- `for update`: صف اللي بيسلّم مقفول لحد آخر المعاملة، فتسليمين في نفس اللحظة من نفس الحساب
  -- بيتنفذوا واحد ورا التاني، والتاني بيقع على فحص النسخة (`save_data_v2`) ومابينقلش الدور تاني.
  select m.battalion_id, m.role, m.status
    into my_battalion, my_role, my_status
    from public.members m
   where m.user_id = auth.uid() and m.role = 'owner'
   for update;

  -- صاحب الكتيبة بس. النائب بيفصل ويشيل، بس ما بيسلّمش الكتيبة.
  if my_battalion is null or my_role is distinct from 'owner' then
    raise exception 'hand_over_caller_not_owner';
  end if;

  -- ونشاط اللي بيسلّم نفسه: الحساب الموقوف/المفصول بيحتفظ بدوره القديم، فدور `owner` لوحده مش
  -- دليل إنه لسه ماسك الكتيبة. `is distinct from 'active'` مش `coalesce(..., 'active')`: الفحص
  -- صريح على القيمة، فلو العمود وصل nil بأي طريق الحساب يبقى مش نشط ومش يعدّي.
  if my_status is distinct from 'active' then
    raise exception 'hand_over_caller_inactive';
  end if;

  -- ٢) المستلم: موجود، في نفس الكتيبة، وحسابه نشط
  -- `for update` هنا مش تزيين: من غير القفل، الصف ممكن يتشال (فصل/خروج من الكتيبة) بين الفحص
  -- والتحديث، فالتحديث بيصيب صفر صفوف، واللي سلّم يبقى `officer` والكتيبة تخلص **من غير صاحب**.
  -- القفل بيخلي الحذف يستنى لحد ما المعاملة دي تخلص.
  --
  -- (`order by` بيفضّل صف كتيبة اللي بينده لو الحساب بقى له أكتر من صف يوم — القيد بيمنعها،
  -- والترتيب سطر دفاعي بسيط.)
  select m.role, m.status, m.battalion_id
    into to_role, to_status, to_battalion
    from public.members m
   where m.user_id = p_to
   -- صف الكتيبة اللي بنسلّم فيها الأول لو المستخدم عضو في أكتر من كتيبة، وبعده أي صف تاني
   -- (عشان «مش في الكتيبة» تفضل ليها نفس الرسالة)
   order by (m.battalion_id = my_battalion) desc, m.battalion_id
   limit 1
   for update;

  if to_battalion is null or to_battalion <> my_battalion then
    raise exception 'hand_over_recipient_missing';
  end if;

  -- صريح على `status`، مش مستنتج من الدور: الحساب المفصول بيحتفظ بدوره القديم، فلو الفحص كان على
  -- الدور كان هيعدّي. و`is distinct from 'active'` زي فحص اللي بيسلّم بالحرف.
  if to_status is distinct from 'active' then
    raise exception 'hand_over_recipient_inactive';
  end if;

  -- ٣) المستند الأول — ولسه الدور مع اللي بيسلّم
  new_version := public.save_data_v2(p_base => p_base, p_data => p_data);

  -- ٤) وبعدين الدور: اللي سلّم يبقى ضابط عادي (مش نائب)، والمستلم يبقى owner، والنواب اللي
  --    كانوا قبل التسليم زي ما هما. تحديثين بس — مفيش update بيمسّ أي صف تالت، فاللي مش اللي
  --    سلّم ولا المستلم ما بيتغيّرش أصلاً.
  --
  --    والكتيبة محصورة بالاسم في الاتنين كمان (`and battalion_id = my_battalion`). القيد
  --    `members_user_id_key` على `(user_id)` بيمنع أصلًا إن يكون للحساب صف في كتيبة تانية، فالشرط
  --    دفاعي مش إصلاح لحالة بتحصل — بس لو القيد اتشال يوم، الكتابة تفضل محصورة في الكتيبة اللي
  --    اتنادى عليها التسليم.
  update public.members set role = 'officer'
   where user_id = auth.uid() and battalion_id = my_battalion;
  if not found then
    raise exception 'hand_over_caller_not_owner';
  end if;

  update public.members set role = 'owner'
   where user_id = p_to and battalion_id = my_battalion;
  if not found then
    raise exception 'hand_over_recipient_missing';
  end if;

  return new_version;
end;
$function$;

CREATE OR REPLACE FUNCTION public.invites_require_officer_link()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.kind in ('officer','deputy') then
    if coalesce(btrim(new.officer_ref), '') = '' then
      raise exception 'invite_needs_officer_ref:%', new.kind;
    end if;
    if not exists (
         select 1 from public.battalion_data d,
                     jsonb_array_elements(coalesce(d.data -> 'officers', '[]'::jsonb)) e
          where d.battalion_id = new.battalion_id
            and e ->> 'id' = new.officer_ref) then
      raise exception 'officer_not_in_battalion:%', new.officer_ref;
    end if;
  elsif new.kind = 'battalion' then
    if coalesce(btrim(new.officer_ref), '') <> '' then
      raise exception 'battalion_invite_has_officer_ref';
    end if;
  end if;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select exists (select 1 from public.platform_admins where user_id = auth.uid()) $function$;

CREATE OR REPLACE FUNCTION public.is_manager()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select coalesce((select role in ('owner','deputy') from public.members where user_id = auth.uid() and status = 'active'), false) $function$;

CREATE OR REPLACE FUNCTION public.is_usable_member()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
SELECT EXISTS (
  SELECT 1 FROM public.members m
  WHERE m.user_id = auth.uid()
    AND m.status = 'active'
    AND (
      m.role IN ('owner', 'deputy')
      OR EXISTS (
        SELECT 1 FROM public.battalion_data bd
        WHERE bd.battalion_id = m.battalion_id
          AND EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
              CASE WHEN jsonb_typeof(bd.data->'officers') = 'array'
                   THEN bd.data->'officers' ELSE '[]'::jsonb END
            ) AS officer(value)
            WHERE officer.value->>'id' = m.officer_ref
          )
      )
    )
);
$function$;

CREATE OR REPLACE FUNCTION public.issue_recovery_code(p_officer_user uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare
  my_battalion uuid;
  their_battalion uuid;
  alphabet text := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  bytes bytea;
  i int;
  out_code text := '';
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '42501'; end if;

  select m.battalion_id into my_battalion from public.members m where m.user_id = auth.uid();
  if my_battalion is null or not public.sufra_is_manager(my_battalion) then
    raise exception 'not_manager' using errcode = '42501';
  end if;

  select m.battalion_id into their_battalion from public.members m where m.user_id = p_officer_user;
  if their_battalion is null or their_battalion <> my_battalion then
    raise exception 'not_in_battalion' using errcode = '42501';
  end if;

  bytes := extensions.gen_random_bytes(12);
  for i in 0..11 loop
    out_code := out_code || substr(alphabet, (get_byte(bytes, i) % 32) + 1, 1);
  end loop;

  insert into public.recovery_codes (battalion_id, user_id, code_hash, issued_by, expires_at)
  values (my_battalion, p_officer_user,
          encode(extensions.digest(out_code, 'sha256'), 'hex'),
          auth.uid(), now() + interval '1 hour');

  return out_code;  -- يتعرض للمسؤول مرة واحدة، ومش بيتخزن نصًا في أي مكان
end $function$;

CREATE OR REPLACE FUNCTION public.join_with_code(p_code text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid  uuid := auth.uid();
  v_code text := upper(regexp_replace(coalesce(p_code,''), '[^A-Za-z0-9]', '', 'g'));
  v_inv  public.invites%rowtype;
  v_role text;
  v_mem  public.members%rowtype;
  v_bn   text; v_mgr text; v_ph text;
begin
  if v_uid is null then raise exception 'not_authenticated'; end if;
  select * into v_mem from public.members where user_id = v_uid;
  if found and v_mem.status = 'active' then
    select b.name into v_bn from public.battalions b where b.id = v_mem.battalion_id;
    select m.display_name,
           coalesce(nullif(btrim(u.phone::text),''),
                    (select nullif(btrim(x.data->>'wa'),'') from public.officer_snapshots x where x.battalion_id = v_mem.battalion_id limit 1),
                    nullif(regexp_replace(coalesce(m.display_name,''), '[^0-9]', '', 'g'),''),
                    '') into v_mgr, v_ph
      from public.members m left join auth.users u on u.id = m.user_id
     where m.battalion_id = v_mem.battalion_id and m.role = 'owner'
     limit 1;
    raise exception 'still_attached:%:%:%',
      coalesce(nullif(btrim(v_bn),''),'الكتيبة'),
      coalesce(nullif(btrim(v_mgr),''),'مسؤول الكتيبة'),
      coalesce(nullif(btrim(v_ph),''),'الرقم مش متسجل');
  end if;
  select * into v_inv from public.invites where code = v_code and kind in ('deputy','officer') for update;
  if not found or v_inv.used_at is not null or v_inv.expires_at < now() then
    raise exception 'code_invalid';
  end if;
  v_role := case v_inv.kind when 'deputy' then 'deputy' else 'officer' end;

  if coalesce(btrim(v_inv.officer_ref), '') = '' then
    raise exception 'officer_link_missing:%', v_inv.kind;
  end if;
  if not exists (
       select 1 from public.battalion_data d,
                   jsonb_array_elements(coalesce(d.data -> 'officers', '[]'::jsonb)) e
        where d.battalion_id = v_inv.battalion_id
          and e ->> 'id' = v_inv.officer_ref) then
    raise exception 'officer_not_in_battalion:%', v_inv.officer_ref;
  end if;
  if exists (
       select 1 from public.members x
        where x.battalion_id = v_inv.battalion_id
          and x.officer_ref = v_inv.officer_ref
          and x.user_id <> v_uid
          and x.status = 'active') then
    raise exception 'officer_taken:%',
      coalesce(nullif(btrim(v_inv.display_name), ''), 'الضابط');
  end if;

  if v_mem.user_id is not null then
    update public.members
       set battalion_id = v_inv.battalion_id, role = v_role, officer_ref = v_inv.officer_ref,
           display_name = coalesce(nullif(btrim(v_inv.display_name),''), 'member'),
           status = 'active', discharged_at = null, discharged_by = null, muted = false, joined_at = now()
     where user_id = v_uid;
  else
    insert into public.members(battalion_id, user_id, role, officer_ref, display_name)
      values (v_inv.battalion_id, v_uid, v_role, v_inv.officer_ref,
              coalesce(nullif(btrim(v_inv.display_name),''), 'member'));
  end if;
  update public.invites set used_by = v_uid, used_at = now() where code = v_code;
  return v_role;
end $function$;

CREATE OR REPLACE FUNCTION public.mark_delivered(p_id bigint)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  insert into public.chat_reads(user_id, last_delivered_id, last_seen)
  select auth.uid(), least(p_id, coalesce((select max(id) from public.messages where battalion_id = public.my_battalion()), 0)), now()
   where public.my_battalion() is not null
  on conflict (user_id) do update
    set last_delivered_id = greatest(public.chat_reads.last_delivered_id, excluded.last_delivered_id), last_seen = now()
$function$;

CREATE OR REPLACE FUNCTION public.mark_read()
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  insert into public.chat_reads(user_id, last_read_id, last_delivered_id, last_seen)
  select auth.uid(), x.m, x.m, now()
    from (select coalesce(max(id), 0) as m from public.messages where battalion_id = public.my_battalion()) x
   where public.my_battalion() is not null
  on conflict (user_id) do update
    set last_read_id = excluded.last_read_id,
        last_delivered_id = greatest(public.chat_reads.last_delivered_id, excluded.last_delivered_id),
        last_seen = now()
$function$;

CREATE OR REPLACE FUNCTION public.mentions_count()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::int from public.messages m
   where m.battalion_id = public.my_battalion()
     and m.deleted_at is null
     and m.user_id is distinct from auth.uid()
     and m.mentions @> array[auth.uid()]
     and m.id > coalesce((select last_read_id from public.chat_reads where user_id = auth.uid()), 0)
$function$;

CREATE OR REPLACE FUNCTION public.msg_is_complaint(p_id bigint)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (select 1 from public.messages m where m.id = p_id and coalesce(m.body,'') like '%في حاجة غلط%');
$function$;

CREATE OR REPLACE FUNCTION public.msg_mine(p_id bigint)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (select 1 from public.messages m where m.id = p_id and m.user_id = auth.uid());
$function$;

CREATE OR REPLACE FUNCTION public.my_battalion()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select battalion_id from public.members where user_id = auth.uid() and status = 'active' $function$;

CREATE OR REPLACE FUNCTION public.my_officer_ref()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select officer_ref from public.members where user_id = auth.uid() and status = 'active' $function$;

CREATE OR REPLACE FUNCTION public.my_role()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select role from public.members where user_id = auth.uid() and status = 'active' $function$;

CREATE OR REPLACE FUNCTION public.publish_snapshots(p_items jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_b uuid := public.my_battalion();
begin
 if not public.is_manager() then raise exception 'forbidden'; end if;
 if (select coalesce(gas_enrolled, false) from public.battalions where id = v_b) then
   raise exception using errcode='PT409', message='upgrade_required'; end if;
 if jsonb_typeof(p_items) <> 'array' then raise exception 'bad_items'; end if;
 if octet_length(p_items::text) > 20000000 then raise exception 'too_large'; end if;
 insert into public.officer_snapshots(battalion_id, officer_ref, data, updated_at)
 select distinct on (e->>'ref') v_b, e->>'ref', e->'data', now()
 from jsonb_array_elements(p_items) e
 where coalesce(e->>'ref','') <> '' and jsonb_typeof(e->'data') = 'object'
 on conflict (battalion_id, officer_ref) do update set data = excluded.data, updated_at = now();
 delete from public.officer_snapshots s
 where s.battalion_id = v_b
   and s.officer_ref not in (select e->>'ref' from jsonb_array_elements(p_items) e where coalesce(e->>'ref','') <> '')
   and not exists (select 1 from public.members m where m.battalion_id = v_b and m.officer_ref = s.officer_ref);
 return jsonb_array_length(p_items);
end $function$;

CREATE OR REPLACE FUNCTION public.publish_snapshots_v2(p_base integer, p_items jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_b uuid := public.my_battalion(); v_cur integer; v_n integer := 0;
begin
 if not public.is_manager() then raise exception using errcode='PT403', message='forbidden'; end if;
 if jsonb_typeof(p_items) <> 'array' then raise exception 'bad_items'; end if;
 if octet_length(p_items::text) > 20000000 then raise exception 'too_large'; end if;
 select version into v_cur from public.battalion_data where battalion_id = v_b for update;
 if not found then raise exception 'not_found'; end if;
 if v_cur <> p_base then raise exception using errcode='PT409', message='version_conflict'; end if;
 with src as (
   select distinct on (e->>'ref') e->>'ref' as ref, e->'data' as data
   from jsonb_array_elements(p_items) e
   where coalesce(e->>'ref','') <> '' and jsonb_typeof(e->'data') = 'object'
 ), h as (
   select ref, data, md5(data::text) as hash from src
 )
 insert into public.officer_snapshots(battalion_id, officer_ref, data, updated_at, content_hash)
 select v_b, h.ref, h.data, now(), h.hash from h
 on conflict (battalion_id, officer_ref) do update
   set data = excluded.data, updated_at = now(), content_hash = excluded.content_hash
   where officer_snapshots.content_hash is distinct from excluded.content_hash
      or officer_snapshots.data is distinct from excluded.data;
 get diagnostics v_n = row_count;
 delete from public.officer_snapshots s
 where s.battalion_id = v_b
   and s.officer_ref not in (select e->>'ref' from jsonb_array_elements(p_items) e where coalesce(e->>'ref','') <> '')
   and not exists (select 1 from public.members m where m.battalion_id = v_b and m.officer_ref = s.officer_ref);
 return v_n;
end $function$;

CREATE OR REPLACE FUNCTION public.publish_statements_v2(p_base integer, p_items jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_b uuid := public.my_battalion(); v_cur integer; v_n integer := 0;
begin
 if not public.is_manager() then raise exception using errcode='PT403', message='forbidden'; end if;
 if jsonb_typeof(p_items) <> 'array' then raise exception 'bad_items'; end if;
 if octet_length(p_items::text) > 20000000 then raise exception 'too_large'; end if;
 select version into v_cur from public.battalion_data where battalion_id = v_b;
 if not found then raise exception 'not_found'; end if;
 if v_cur <> p_base then raise exception using errcode='PT409', message='version_conflict'; end if;
 with src as (
   select e->>'ref' as ref, m as month, (m->>'i')::int as idx, m->>'l' as label, m->>'h' as html
   from jsonb_array_elements(p_items) e,
        lateral jsonb_array_elements(coalesce(e->'months','[]'::jsonb)) m
   where coalesce(e->>'ref','') <> '' and jsonb_typeof(m) = 'object' and (m->>'i') is not null
 ), h as (
   select ref, idx, label, html, md5(coalesce(html,'')) as hash from src
 )
 insert into public.officer_statements(battalion_id, officer_ref, idx, label, html, updated_at, content_hash)
 select v_b, h.ref, h.idx, h.label, h.html, now(), h.hash from h
 on conflict (battalion_id, officer_ref, idx) do update
   set label = excluded.label, html = excluded.html, updated_at = now(), content_hash = excluded.content_hash
   where officer_statements.content_hash is distinct from excluded.content_hash;
 get diagnostics v_n = row_count;
 delete from public.officer_statements s
 where s.battalion_id = v_b
   and exists (select 1 from jsonb_array_elements(p_items) e where e->>'ref' = s.officer_ref)
   and not exists (
     select 1 from jsonb_array_elements(p_items) e,
                  lateral jsonb_array_elements(coalesce(e->'months','[]'::jsonb)) m
     where e->>'ref' = s.officer_ref and (m->>'i')::int = s.idx);
 return v_n;
end $function$;

CREATE OR REPLACE FUNCTION public.purge_old_messages()
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ delete from public.messages where created_at < now() - interval '60 days' $function$;

CREATE OR REPLACE FUNCTION public.purge_old_proofs()
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ delete from public.payment_proofs where created_at < now() - interval '7 days' $function$;

CREATE OR REPLACE FUNCTION public.recover_key(p_name text)
 RETURNS TABLE(display_name text, question text, salt text, nonce text, ciphertext text, iters integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  raise exception 'question_recovery_closed' using errcode = '42501';
end $function$;

CREATE OR REPLACE FUNCTION public.redeem_recovery_code(p_code text, p_new_password text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare
  h text;
  row public.recovery_codes;
  c int;
begin
  if p_code is null or length(replace(p_code, '-', '')) < 12 then
    raise exception 'code_required';
  end if;
  if p_new_password is null or char_length(p_new_password) < 8 then
    raise exception 'password_too_short';
  end if;

  h := encode(extensions.digest(upper(replace(p_code, '-', '')), 'sha256'), 'hex');
  perform pg_advisory_xact_lock(hashtext('redeem:' || h));

  select count(*) into c from public.recovery_redeem_attempts a where a.at > now() - interval '1 hour';
  if c >= 20 then raise exception 'too_many_tries'; end if;
  insert into public.recovery_redeem_attempts(code_hash) values (h);
  delete from public.recovery_redeem_attempts where at < now() - interval '2 days';

  select * into row from public.recovery_codes r where r.code_hash = h for update;
  if row.id is null then raise exception 'code_not_found'; end if;
  if row.used_at is not null then raise exception 'code_used'; end if;
  if row.expires_at < now() then raise exception 'code_expired'; end if;
  if row.attempts >= 5 then raise exception 'code_burned'; end if;

  update public.recovery_codes set used_at = now(), attempts = attempts + 1 where id = row.id;

  update auth.users
     set encrypted_password = extensions.crypt(p_new_password, extensions.gen_salt('bf', 10)),
         updated_at = now()
   where id = row.user_id;
  if not found then raise exception 'user_not_found'; end if;

  -- الجلسات القديمة بتتقطع: اللي معاه توكن مسروق ما يفضلش داخل بكلمة السر القديمة
  delete from auth.refresh_tokens where user_id = row.user_id::text;
end $function$;

CREATE OR REPLACE FUNCTION public.register_battalion(p_code text, p_name text, p_my_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid  uuid := auth.uid();
  v_code text := upper(regexp_replace(coalesce(p_code,''), '[^A-Za-z0-9]', '', 'g'));
  v_inv  public.invites%rowtype;
  v_b    uuid;
  v_mem  public.members%rowtype;
  v_officer text;
  v_bn text; v_mgr text; v_ph text;
begin
  if v_uid is null then raise exception 'not_authenticated'; end if;
  select * into v_mem from public.members where user_id = v_uid;
  if found and v_mem.status = 'active' then
    select b.name into v_bn from public.battalions b where b.id = v_mem.battalion_id;
    select m.display_name,
           coalesce(nullif(btrim(u.phone::text),''),
                    (select nullif(btrim(x.data->>'wa'),'') from public.officer_snapshots x where x.battalion_id = v_mem.battalion_id limit 1),
                    nullif(regexp_replace(coalesce(m.display_name,''), '[^0-9]', '', 'g'),''),
                    '') into v_mgr, v_ph
      from public.members m left join auth.users u on u.id = m.user_id
     where m.battalion_id = v_mem.battalion_id and m.role = 'owner'
     limit 1;
    raise exception 'still_attached:%:%:%',
      coalesce(nullif(btrim(v_bn),''),'الكتيبة'),
      coalesce(nullif(btrim(v_mgr),''),'مسؤول الكتيبة'),
      coalesce(nullif(btrim(v_ph),''),'الرقم مش متسجل');
  end if;
  select * into v_inv from public.invites where code = v_code and kind = 'battalion' for update;
  if not found or v_inv.used_at is not null or v_inv.expires_at < now() then
    raise exception 'code_invalid';
  end if;
  insert into public.battalions(name) values (btrim(p_name)) returning id into v_b;

  v_officer := 'o' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 8);

  if v_mem.user_id is not null then
    update public.members set battalion_id = v_b, role = 'owner', officer_ref = v_officer,
      display_name = btrim(p_my_name), status = 'active', discharged_at = null, discharged_by = null, joined_at = now()
     where user_id = v_uid;
  else
    insert into public.members(battalion_id, user_id, role, officer_ref, display_name)
      values (v_b, v_uid, 'owner', v_officer, btrim(p_my_name));
  end if;
  insert into public.battalion_data(battalion_id) values (v_b);
  update public.battalion_data
     set data = jsonb_set(coalesce(data, '{}'::jsonb), '{officers}',
                          coalesce(data -> 'officers', '[]'::jsonb)
                            || jsonb_build_object('id', v_officer, 'name', btrim(p_my_name)),
                          true)
   where battalion_id = v_b;
  update public.invites set used_by = v_uid, used_at = now() where code = v_code;
  return v_b;
end $function$;

CREATE OR REPLACE FUNCTION public.register_device(p_token text, p_platform text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if public.my_battalion() is null then raise exception 'not_member'; end if;
  if coalesce(btrim(p_token),'') = '' then raise exception 'bad_token'; end if;
  insert into public.device_tokens(token, user_id, battalion_id, platform)
    values (p_token, auth.uid(), public.my_battalion(), left(coalesce(p_platform,''), 20))
  on conflict (token) do update
    set user_id = auth.uid(), battalion_id = public.my_battalion(), platform = excluded.platform, updated_at = now();
end $function$;

CREATE OR REPLACE FUNCTION public.remove_member(p_user uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_t public.members%rowtype; v_snap jsonb; v_bal numeric;
begin
  if not public.is_manager() then raise exception 'forbidden'; end if;
  select * into v_t from public.members where user_id = p_user and battalion_id = public.my_battalion();
  if not found then raise exception 'not_found'; end if;
  if v_t.user_id = auth.uid() or v_t.role = 'owner' then raise exception 'forbidden'; end if;
  if v_t.role = 'deputy' and public.my_role() <> 'owner' then raise exception 'forbidden'; end if;

  if v_t.role = 'officer' and v_t.officer_ref is not null then
    select data into v_snap from public.officer_snapshots
    where battalion_id = v_t.battalion_id and officer_ref = v_t.officer_ref;
    if found then
      if v_snap->>'bal' is null then raise exception 'balance_unknown'; end if;
      v_bal := (v_snap->>'bal')::numeric;
      if abs(v_bal) >= 0.005 then raise exception 'balance_not_zero:%', v_bal; end if;
    end if;
  end if;

  if v_t.officer_ref is not null then
    delete from public.officer_snapshots
    where battalion_id = v_t.battalion_id and officer_ref = v_t.officer_ref;
  end if;
  delete from public.device_tokens where user_id = p_user;
  delete from public.chat_reads where user_id = p_user;
  delete from public.members where user_id = p_user;
end $function$;

CREATE OR REPLACE FUNCTION public.revoke_invite(p_code text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.is_manager() then raise exception 'forbidden'; end if;
  delete from public.invites
    where code = upper(regexp_replace(coalesce(p_code,''), '[^A-Za-z0-9]', '', 'g'))
      and battalion_id = public.my_battalion() and used_at is null;
end $function$;

CREATE OR REPLACE FUNCTION public.save_data(p_base integer, p_data jsonb, p_force boolean DEFAULT false)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_b uuid := public.my_battalion(); v_cur integer; v_new integer;
begin
 if not public.is_manager() then raise exception 'forbidden'; end if;
 if (select coalesce(gas_enrolled, false) from public.battalions where id = v_b) then
   raise exception using errcode='PT409', message='upgrade_required'; end if;
 if octet_length(p_data::text) > 8000000 then raise exception 'too_large'; end if;
 select version into v_cur from public.battalion_data where battalion_id = v_b for update;
 if not found then raise exception 'not_found'; end if;
 if not coalesce(p_force, false) and v_cur <> p_base then raise exception 'version_conflict'; end if;
 update public.battalion_data set data = p_data, version = v_cur + 1, updated_at = now(), updated_by = auth.uid()
   where battalion_id = v_b returning version into v_new;
 return v_new;
end $function$;

CREATE OR REPLACE FUNCTION public.save_data_v2(p_base integer, p_data jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_b uuid := public.my_battalion(); v_cur integer; v_new integer;
begin
 if not public.is_manager() then raise exception using errcode='PT403', message='forbidden'; end if;
 if octet_length(p_data::text) > 8000000 then raise exception 'too_large'; end if;
 select version into v_cur from public.battalion_data where battalion_id = v_b for update;
 if not found then raise exception 'not_found'; end if;
 if v_cur <> p_base then raise exception using errcode='PT409', message='version_conflict'; end if;
 if (select gas_enrolled from public.battalions where id = v_b) then
   perform public.gas_validate((select data from public.battalion_data where battalion_id = v_b), p_data);
 end if;
 update public.battalion_data set data = p_data, version = v_cur + 1, updated_at = now(), updated_by = auth.uid()
   where battalion_id = v_b returning version into v_new;
 return v_new;
end $function$;

CREATE OR REPLACE FUNCTION public.save_push_sub(p_endpoint text, p_p256dh text, p_auth text, p_ua text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_m public.members%rowtype;
begin
  select * into v_m from public.members where user_id = auth.uid() and status = 'active';
  if not found then raise exception 'not_member'; end if;
  if coalesce(btrim(p_endpoint),'') = '' or coalesce(btrim(p_p256dh),'') = '' or coalesce(btrim(p_auth),'') = '' then raise exception 'bad_sub'; end if;
  insert into public.push_subs(user_id, battalion_id, endpoint, p256dh, auth, ua)
    values (auth.uid(), v_m.battalion_id, btrim(p_endpoint), btrim(p_p256dh), btrim(p_auth), left(coalesce(p_ua,''),120))
  on conflict (endpoint) do update set user_id = excluded.user_id, battalion_id = excluded.battalion_id,
        p256dh = excluded.p256dh, auth = excluded.auth, ua = excluded.ua;
end $function$;

CREATE OR REPLACE FUNCTION public.send_message(p_body text, p_mentions uuid[] DEFAULT NULL::uuid[], p_reply_to bigint DEFAULT NULL::bigint, p_kind text DEFAULT NULL::text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_m public.members%rowtype;
  v_body text := btrim(coalesce(p_body,''));
  v_id bigint;
  v_men uuid[];
  v_rep bigint;
  v_kind text;
  v_owner uuid;
  v_pkind text;
  v_powner uuid;
begin
  select * into v_m from public.members where user_id = auth.uid() and status = 'active';
  if not found then raise exception 'not_member'; end if;
  if not public.is_usable_member() then raise exception 'not_usable_member'; end if;
  if v_m.muted then raise exception 'muted'; end if;
  if char_length(v_body) = 0 or char_length(v_body) > 1000 then raise exception 'bad_body'; end if;
  if (select count(*) from public.messages where user_id = auth.uid() and created_at > now() - interval '1 minute') >= 20 then raise exception 'rate_limited'; end if;
  if p_reply_to is not null then
    select id into v_rep from public.messages where id = p_reply_to and battalion_id = v_m.battalion_id;
    if v_rep is null then raise exception 'bad_reply'; end if;
    select kind, owner into v_pkind, v_powner from public.messages where id = v_rep;
  end if;
  if p_mentions is not null then
    select array_agg(distinct u) into v_men from unnest(p_mentions) u
    where u <> auth.uid() and exists (select 1 from public.members mm where mm.user_id = u and mm.battalion_id = v_m.battalion_id);
    if v_men is not null and array_length(v_men,1) > 10 then v_men := v_men[1:10]; end if;
  end if;
  if p_kind in ('chat','complaint','decision') then
    v_kind := p_kind;
  elsif v_pkind = 'complaint' then
    v_kind := 'decision';
  elsif coalesce(v_body,'') like '%في حاجة غلط%' then
    v_kind := 'complaint';
  else
    v_kind := 'chat';
  end if;
  if v_kind = 'complaint' then
    v_owner := auth.uid();
  elsif v_kind = 'decision' then
    v_owner := coalesce(v_powner, (select user_id from public.messages where id = v_rep));
  else
    v_owner := null;
  end if;
  perform public.archive_old_chat(v_m.battalion_id);
  insert into public.messages(battalion_id, user_id, sender_name, body, mentions, reply_to, kind, owner)
    values (v_m.battalion_id, v_m.user_id, v_m.display_name, v_body, v_men, v_rep, v_kind, v_owner)
    returning id into v_id;
  return v_id;
end
$function$;

CREATE OR REPLACE FUNCTION public.set_muted(p_user uuid, p_muted boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.is_manager() then raise exception 'forbidden'; end if;
  update public.members set muted = coalesce(p_muted, false)
    where user_id = p_user and battalion_id = public.my_battalion() and role = 'officer';
  if not found then raise exception 'not_found'; end if;
end $function$;

CREATE OR REPLACE FUNCTION public.set_security_key(p_question text, p_answer_len integer, p_salt text, p_nonce text, p_ciphertext text, p_iters integer DEFAULT 600000)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  raise exception 'question_recovery_closed' using errcode = '42501';
end $function$;

CREATE OR REPLACE FUNCTION public.submit_payment(p_amount numeric, p_note text, p_proof text, p_key text DEFAULT NULL::text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_m public.members%rowtype; v_name text; v_id bigint; v_key text := nullif(left(btrim(coalesce(p_key,'')),80),'');
begin
  select * into v_m from public.members where user_id = auth.uid() and status = 'active';
  if not found or v_m.role <> 'officer' or v_m.officer_ref is null then raise exception 'forbidden'; end if;
  if p_amount is null or p_amount < 0.01 or p_amount > 10000000 then raise exception 'bad_amount'; end if;
  if p_proof is null or p_proof not like 'data:image/%;base64,%' or length(p_proof) > 700000 then raise exception 'bad_proof'; end if;
  if v_key is not null then
    select id into v_id from public.payment_requests where user_id = auth.uid() and client_key = v_key limit 1;
    if found then return v_id; end if;
  end if;
  select id into v_id from public.payment_requests
   where user_id = auth.uid() and status = 'pending'
     and round(amount,2) = round(p_amount,2)
     and created_at > now() - interval '2 minutes'
   order by id desc limit 1;
  if found then
    if v_key is not null then
      update public.payment_requests set client_key = v_key where id = v_id and client_key is null;
    end if;
    return v_id;
  end if;
  if (select count(*) from public.payment_requests where user_id = auth.uid() and status = 'pending') >= 5 then
    raise exception 'too_many_pending';
  end if;
  select data->>'name' into v_name from public.officer_snapshots
   where battalion_id = v_m.battalion_id and officer_ref = v_m.officer_ref;
  delete from public.payment_proofs where created_at < now() - interval '7 days';
  insert into public.payment_requests(battalion_id, officer_ref, user_id, officer_name, amount, note, client_key)
    values (v_m.battalion_id, v_m.officer_ref, auth.uid(), coalesce(v_name, v_m.display_name),
            round(p_amount, 2), left(btrim(coalesce(p_note,'')), 200), v_key)
    returning id into v_id;
  insert into public.payment_proofs(request_id, battalion_id, data) values (v_id, v_m.battalion_id, p_proof);
  return v_id;
exception when unique_violation then
  select id into v_id from public.payment_requests where user_id = auth.uid() and client_key = v_key limit 1;
  if v_id is not null then return v_id; end if;
  raise;
end $function$;

CREATE OR REPLACE FUNCTION public.sufra_is_manager(p_battalion uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  -- القيم مؤكدة من قاعدة الإنتاج (٢٠٢٦-١٢-١٨): `role` فيه 'owner' و'officer'،
  -- و'owner'/'deputy' مسموحين في القيد. العضو المفصول (status <> 'active') مش مسؤول.
  select exists (
    select 1 from public.members me
     where me.user_id = auth.uid()
       and me.battalion_id = p_battalion
       and me.role in ('owner','deputy')
       and coalesce(me.status, 'active') = 'active'
  );
$function$;

CREATE OR REPLACE FUNCTION public.sufra_norm_name(t text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select btrim(regexp_replace(
    translate(lower(coalesce(t,'')), 'أإآةىـًٌٍَُِّْ', 'ااهي'),
    '\s+', ' ', 'g'))
$function$;

CREATE OR REPLACE FUNCTION public.unread_count()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::int from public.messages m
   where m.battalion_id = public.my_battalion()
     and m.deleted_at is null
     and m.user_id is distinct from auth.uid()
     and m.id > coalesce((select last_read_id from public.chat_reads where user_id = auth.uid()), 0)
$function$;

CREATE OR REPLACE FUNCTION public.unregister_device(p_token text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ delete from public.device_tokens where token = p_token and user_id = auth.uid() $function$;
