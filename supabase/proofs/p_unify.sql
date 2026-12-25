-- اختبار توحيد توقيع hand_over — على دالة بروب بنفس الجسم (جوه begin/rollback)
-- ملاحظة: Postgres بيرفض شيل الـDEFAULT من دالة موجودة (42P13) وبيطلب DROP — فالاختبار
-- بيبني نسخة بروب من نفس الجسم **من غير** DEFAULT، وبعدين يشغّل نفس عبارة التوحيد عليها.
begin;
drop table if exists tu;
create temp table tu(n serial, step text, val text);

insert into tu(step,val) select 'hand_over_args', pg_get_function_arguments(oid) from pg_proc where proname='hand_over';
insert into tu(step,val) select 'hand_over_prosrc_md5_len', md5(prosrc)||' · '||length(prosrc) from pg_proc where proname='hand_over';

-- ١) نبني hand_over_probe بنفس الجسم، من غير DEFAULT
do $mk$
declare def text; bare text;
begin
  select pg_get_functiondef(p.oid) into def from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname='public' and p.proname='hand_over' limit 1;
  def := replace(def, 'FUNCTION public.hand_over(p_to uuid, p_base integer DEFAULT NULL::integer, p_data jsonb DEFAULT NULL::jsonb)',
                      'FUNCTION public.hand_over_probe(p_to uuid, p_base integer, p_data jsonb)');
  if position('hand_over_probe' in def) = 0 then raise exception 'البروب ما اتبناش'; end if;
  execute def;
end $mk$;

insert into tu(step,val) select 'probe_args_before', pg_get_function_arguments(oid) from pg_proc where proname='hand_over_probe';
insert into tu(step,val) select 'probe_prosrc_md5_len', md5(prosrc)||' · '||length(prosrc) from pg_proc where proname='hand_over_probe';

-- ٢) نفس عبارة ملف الإنتاج، على البروب
do $mig$
declare
  def text; args text; header text; new_header text; patched text;
begin
  select pg_get_functiondef(p.oid), pg_get_function_arguments(p.oid)
    into def, args
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'hand_over_probe' limit 1;
  if def is null then raise exception 'مش لاقي الدالة — مفيش تعديل'; end if;
  if position('DEFAULT' in args) > 0 then raise notice 'فيها DEFAULT بالفعل: %', args; return; end if;
  header := 'FUNCTION public.hand_over_probe(' || args || ')';
  new_header := 'FUNCTION public.hand_over_probe(p_to uuid, p_base integer DEFAULT NULL::integer, p_data jsonb DEFAULT NULL::jsonb)';
  if position(header in def) = 0 then raise exception 'شكل الرأس مش متوقّع — مفيش تعديل'; end if;
  patched := replace(def, header, new_header);
  if position('DEFAULT NULL::integer' in patched) = 0 then raise exception 'الاستبدال ما اتركّبش'; end if;
  execute patched;
  raise notice 'الـDEFAULT اتضاف';
end $mig$;

insert into tu(step,val) select 'probe_args_after', pg_get_function_arguments(oid) from pg_proc where proname='hand_over_probe';
insert into tu(step,val) select 'probe_prosrc_md5_len_after', md5(prosrc)||' · '||length(prosrc) from pg_proc where proname='hand_over_probe';
insert into tu(step,val) select 'probe_result_after', pg_get_function_result(oid) from pg_proc where proname='hand_over_probe';
insert into tu(step,val) select 'hand_over_untouched', md5(prosrc)||' · '||length(prosrc) from pg_proc where proname='hand_over';
insert into tu(step,val) select 'probe_has_286_guard', (prosrc like '%hand_over_no_document%')::text from pg_proc where proname='hand_over_probe';

select n, step, val from tu order by n;
rollback;
