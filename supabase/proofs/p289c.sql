-- ٢٨٩ج — الصورة الكاملة: مدخل ← متوقع ← فعلي · جوه begin/rollback
begin;
drop table if exists t289c;
create temp table t289c(n serial, scenario text, input text, expected text, actual text, version_path text);
do $do$
declare
  b uuid := '08f5c210-2350-458a-9ed4-3e935da3c81f';
  mgr uuid := '3832ba88-00d1-463f-8d8d-d2088334978e';
  v0 int; v int; d0 jsonb; msg text; st text;
begin
  select version, data into v0, d0 from public.battalion_data where battalion_id=b;
  perform set_config('request.jwt.claims', json_build_object('sub', mgr::text)::text, true);
  insert into t289c(scenario,input,expected,actual,version_path) values ('٠','خط الأساس', 'v='||v0, 'doc_md5='||md5(d0::text), v0::text);

  -- ١) base قديم + force
  v := v0;
  begin
    perform public.save_data(p_base => v0-1, p_data => d0, p_force => true);
    insert into t289c(scenario,input,expected,actual,version_path) values ('١','base = v-1 · force = true','version_conflict · النسخة ثابتة','PASSED (مش المفروض)', v::text||' → '||(select version::text from public.battalion_data where battalion_id=b));
  exception when others then
    get stacked diagnostics msg=message_text, st=returned_sqlstate;
    insert into t289c(scenario,input,expected,actual,version_path) values ('١','base = v-1 · force = true','version_conflict · النسخة ثابتة', msg||' · '||st, v::text||' → '||(select version::text from public.battalion_data where battalion_id=b));
  end;

  -- ٢) base قديم بدون force
  v := (select version from public.battalion_data where battalion_id=b);
  begin
    perform public.save_data(p_base => v-1, p_data => d0, p_force => false);
    insert into t289c(scenario,input,expected,actual,version_path) values ('٢','base = v-1 · force = false','version_conflict · النسخة ثابتة','PASSED (مش المفروض)', v::text||' → '||(select version::text from public.battalion_data where battalion_id=b));
  exception when others then
    get stacked diagnostics msg=message_text, st=returned_sqlstate;
    insert into t289c(scenario,input,expected,actual,version_path) values ('٢','base = v-1 · force = false','version_conflict · النسخة ثابتة', msg||' · '||st, v::text||' → '||(select version::text from public.battalion_data where battalion_id=b));
  end;

  -- ٣) base صح بدون force
  v := (select version from public.battalion_data where battalion_id=b);
  begin
    perform public.save_data(p_base => v, p_data => d0, p_force => false);
    insert into t289c(scenario,input,expected,actual,version_path) values ('٣','base = v · force = false','يمشي · النسخة +1','PASSED', v::text||' → '||(select version::text from public.battalion_data where battalion_id=b));
  exception when others then
    get stacked diagnostics msg=message_text, st=returned_sqlstate;
    insert into t289c(scenario,input,expected,actual,version_path) values ('٣','base = v · force = false','يمشي · النسخة +1', msg||' · '||st, v::text||' → '||(select version::text from public.battalion_data where battalion_id=b));
  end;

  -- ٤) base = null بدون force
  v := (select version from public.battalion_data where battalion_id=b);
  begin
    perform public.save_data(p_base => null, p_data => d0, p_force => false);
    insert into t289c(scenario,input,expected,actual,version_path) values ('٤','base = null · force = false','يتخطى الحارس · النسخة +1','PASSED', v::text||' → '||(select version::text from public.battalion_data where battalion_id=b));
  exception when others then
    get stacked diagnostics msg=message_text, st=returned_sqlstate;
    insert into t289c(scenario,input,expected,actual,version_path) values ('٤','base = null · force = false','يتخطى الحارس · النسخة +1', msg||' · '||st, v::text||' → '||(select version::text from public.battalion_data where battalion_id=b));
  end;

  insert into t289c(scenario,input,expected,actual,version_path) values ('٥','doc md5 في الآخر','زي الأساس', (select md5(data::text) from public.battalion_data where battalion_id=b), 'الأساس '||md5(d0::text));
end $do$;
select n, scenario, input, expected, actual, version_path from t289c order by n;
rollback;
