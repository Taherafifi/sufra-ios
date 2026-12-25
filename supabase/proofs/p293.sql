-- إثبات ٢٩٣ على التجريبي — جوه begin/rollback
begin;
drop table if exists t293;
create temp table t293(n serial, step text, val text);
do $do$
declare
  b uuid := '08f5c210-2350-458a-9ed4-3e935da3c81f';
  mgr uuid := '3832ba88-00d1-463f-8d8d-d2088334978e';
  tgt uuid; tgt2 uuid; nm text; nm2 text; d0 jsonb; newdoc jsonb; d1 jsonb; v0 int;
  msg text; st text; bs text; as2 text; settles int;
begin
  select user_id, display_name into tgt, nm
    from public.members where battalion_id=b and status='active' and role is distinct from 'owner' and user_id <> mgr
   order by user_id limit 1;
  select user_id, display_name into tgt2, nm2
    from public.members where battalion_id=b and status='active' and role is distinct from 'owner' and user_id not in (mgr, tgt)
   order by user_id limit 1;

  insert into t293(step,val) values ('battalion', b::text), ('manager', mgr::text);
  insert into t293(step,val) values ('target_with_custody', tgt::text||' · '||nm);
  insert into t293(step,val) values ('control_without_custody', tgt2::text||' · '||nm2);

  perform set_config('request.jwt.claims', json_build_object('sub', mgr::text)::text, true);
  insert into t293(step,val) values ('caller_is_manager', public.is_manager()::text);

  select version, data into v0, d0 from public.battalion_data where battalion_id=b;
  newdoc := jsonb_set(d0, '{cl}', coalesce(d0->'cl','[]'::jsonb) || jsonb_build_object(
              'id', gen_random_uuid()::text, 'k', 'adv', 'who', nm, 'a', 150,
              'd', '2026-12-25', 'at', (extract(epoch from now())*1000)::bigint,
              'by', 'probe293', 'note', 'اختبار حارس العهدة', 'p', 0));
  perform public.save_data(p_base => v0, p_data => newdoc);
  insert into t293(step,val) values ('doc_after_adding_custody', 'v '||v0::text||' → '||(select version::text from public.battalion_data where battalion_id=b));

  insert into t293(step,val) values ('custody_open_target', public.custody_open(b, tgt)::text);
  insert into t293(step,val) values ('custody_open_control', public.custody_open(b, tgt2)::text);

  select status into bs from public.members where battalion_id=b and user_id=tgt;
  select count(*) into settles from public.member_settlements where battalion_id=b and user_id=tgt;
  insert into t293(step,val) values ('before_status_settlements', bs||' · settlements='||settles::text);
  select data into d1 from public.battalion_data where battalion_id=b;
  insert into t293(step,val) values ('doc_md5_before_call', md5(d1::text));

  begin
    perform public.discharge_member(p_user => tgt);
    insert into t293(step,val) values ('discharge_with_custody','PASSED — المفروض يترفض');
  exception when others then
    get stacked diagnostics msg=message_text, st=returned_sqlstate;
    insert into t293(step,val) values ('discharge_with_custody','REJECTED · '||msg||' · '||st);
  end;

  select status into as2 from public.members where battalion_id=b and user_id=tgt;
  insert into t293(step,val) values ('after_status', as2);
  insert into t293(step,val) values ('settlements_after', (select count(*)::text from public.member_settlements where battalion_id=b and user_id=tgt));
  insert into t293(step,val) values ('doc_unchanged_after_reject', ((select md5(data::text) from public.battalion_data where battalion_id=b) = md5(d1::text))::text);

  begin
    perform public.discharge_member(p_user => tgt2);
    insert into t293(step,val) values ('discharge_control','PASSED');
  exception when others then
    get stacked diagnostics msg=message_text, st=returned_sqlstate;
    insert into t293(step,val) values ('discharge_control','REJECTED · '||msg||' · '||st);
  end;
  insert into t293(step,val) values ('control_status_after', (select status from public.members where battalion_id=b and user_id=tgt2));
end $do$;
select n, step, val from t293 order by n;
rollback;
