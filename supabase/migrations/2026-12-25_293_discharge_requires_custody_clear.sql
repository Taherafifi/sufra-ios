-- ═══════════════════════════════════════════════════════════════════════════
-- ٢٩٣ — حارس العهدة على السيرفر
--
-- العَرَض: `discharge_member` بتفصل العضو وبتسجّل التسوية، ومفيش أي فحص لعهدته.
-- عضو رصيده صفر (فحص `settlement_mismatch` بيعدّي) وعنده عهدة مفتوحة بيتفصل عادي،
-- وعهدته تفضل معلّقة على اسمه من غير ما حد ياخد باله.
--
-- الحل: دالة مساعدة `custody_open(battalion, user)` بتحسب رصيد العهدة بنفس معادلة
-- التطبيق (`BalanceEngine.custodyBalance`): adv − ret − spent − trOut + trIn − written + old،
-- وبترجّع true لو |الرصيد| > 0.02. وبعدها شرط محقون في `discharge_member` **بعد**
-- `already_discharged` و**قبل** فحص التسوية — يعني قبل أي كتابة.
--
-- الحقن بنفس أسلوب ٢٨٦: بيقرا التعريف الحقيقي بـ`pg_get_functiondef` ويحقن عند علامة
-- `if abs(coalesce(p_prorated` — ولو العلامة مش موجودة بيرمي استثناء وما بيلمسش الدالة.
-- التوقيع ما بيتغيّرش، وإعادة التشغيل آمنة (بيفحص إن الشرط موجود).
--
-- مفيش تنفيذ على الإنتاج من هنا.
-- ═══════════════════════════════════════════════════════════════════════════

create or replace function public.custody_open(p_battalion uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $fn$
 with m as (
   select coalesce(officer_ref, '') as ref, coalesce(display_name, '') as name
   from public.members where battalion_id = p_battalion and user_id = p_user
 ), d as (
   select coalesce(data->'cl', '[]'::jsonb) as cl, coalesce(data->'buys', '[]'::jsonb) as buys
   from public.battalion_data where battalion_id = p_battalion
 ), mine as (
   select c from d, jsonb_array_elements(d.cl) c, m
   where (coalesce(c->>'officer', '') <> '' and (c->>'officer') = m.ref)
      or (coalesce(c->>'who', '') <> '' and (c->>'who') = m.name)
 ), trin as (
   select c from d, jsonb_array_elements(d.cl) c, m
   where (c->>'k') = 'tr' and coalesce(c->>'to', '') <> '' and (c->>'to') = m.name
 ), spent as (
   select b from d, jsonb_array_elements(d.buys) b, m
   where coalesce(b->>'cu', '') <> '' and (b->>'cu') = m.name
 )
 select abs(
     coalesce((select sum((c->>'a')::numeric) from mine where (c->>'k') = 'adv'), 0)
   - coalesce((select sum((c->>'a')::numeric) from mine where (c->>'k') = 'ret'), 0)
   - coalesce((select sum((c->>'a')::numeric) from mine where (c->>'k') = 'tr'), 0)
   - coalesce((select sum((c->>'a')::numeric) from mine where (c->>'k') = 'wo'), 0)
   + coalesce((select sum((c->>'a')::numeric) from mine where (c->>'k') = 'oadv'), 0)
   + coalesce((select sum((c->>'a')::numeric) from trin), 0)
   - coalesce((select sum((b->>'paid')::numeric) from spent), 0)
 ) > 0.02
$fn$;

revoke all on function public.custody_open(uuid, uuid) from public;
revoke all on function public.custody_open(uuid, uuid) from anon;

do $mig$
declare
  def text;
  lower_def text;
  anchor int;
  patched text;
  guard text;
begin
  guard := E'\n -- ٢٩٣: حارس العهدة — الفصل ما بيمشيش وعهدة العضو مفتوحة\n'
        || E' if public.custody_open(public.my_battalion(), p_user) then\n'
        || E' raise exception ''custody_open'';\n'
        || E' end if;\n';

  select pg_get_functiondef(p.oid)
    into def
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'discharge_member'
   limit 1;

  if def is null then
    raise exception 'مش لاقي public.discharge_member — مفيش تعديل';
  end if;

  if position('حارس العهدة' in def) > 0 then
    raise notice 'discharge_member فيها شرط العهدة بالفعل';
    return;
  end if;

  lower_def := lower(def);
  anchor := position('if abs(coalesce(p_prorated' in lower_def);
  if anchor = 0 then
    raise exception 'مش لاقي مكان الحقن (if abs(coalesce(p_prorated)) — مفيش تعديل';
  end if;

  patched := substr(def, 1, anchor - 1) || guard || E'\n ' || substr(def, anchor);

  if position('custody_open' in patched) = 0 then
    raise exception 'الحقن ما اتركّبش — مفيش تنفيذ';
  end if;

  execute patched;
  raise notice 'discharge_member: شرط العهدة اتحقن';
end $mig$;

-- إثبات بعد التطبيق (بند ٢٩٣):
-- • عضو رصيده صفر وعليه عهدة مفتوحة (سطر `cl` بـk='adv') → `discharge_member` بترمي
--   `custody_open`، وحالته تفضل active، ومفيش صف `member_settlements` اتكتب، والمستند ما اتغيّرش.
-- • عضو تاني من غير عهدة → الفصل بيمشي زي الأول.
--
-- الرجوع: إعادة تعريف `discharge_member` من الدامب + `drop function public.custody_open(uuid, uuid);`
