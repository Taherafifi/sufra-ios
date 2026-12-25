-- ═══════════════════════════════════════════════════════════════════════════
-- إنتاج — بند ٢٨٦ (+ تحقق ٢٨٧) · الهيد 4ad99ed
-- المشروع: rooooavlrlrveuznoxul (سُفرة · eu-west-3) · لا يُشغّل إلا بكلمة طاهر
--
-- ٢٨٦: الملف المنشور 2026-12-24_286_hand_over_requires_document.sql (4615 بايت في 4ad99ed)
--      منسوخ هنا حرفيًا في الخطوة ٢ — مش نسخة مكتوبة من دماغنا.
-- ٢٨٧: مالهاش ملف ميجريشن. هي سلوك save_data لما p_base = null (بيتخطّى حارس النسخة).
--      مفيش أي DDL لـ٢٨٧ — التحقق منها في الخطوة ٤ بقراءة تعريف الدالة.
--
-- الترتيب: ٠) احفظ التراجع · ١) لقطة قبل · ٢) تطبيق ٢٨٦ · ٣) لقطة بعد · ٤) تحقق · ٥) سلوك (اختياري) · ٦) تراجع
-- ═══════════════════════════════════════════════════════════════════════════

-- ── الخطوة ٠: شغّل ده الأول واحفظ الناتج في ملف rollback_prod_hand_over.sql ──
select pg_get_functiondef('public.hand_over(uuid,integer,jsonb)'::regprocedure) as rollback_hand_over;

-- ── الخطوة ١: لقطة قبل — سجّل الأرقام دي ──
select k, v from (
  select 1 o,'hand_over_md5_len' k,(select md5(prosrc)||' · '||length(prosrc) from pg_proc where proname='hand_over') v
  union all select 2,'hand_over_has_286',(select (prosrc like '%hand_over_no_document%')::text from pg_proc where proname='hand_over')
  union all select 3,'hand_over_args_result',(select pg_get_function_arguments(oid)||' → '||pg_get_function_result(oid) from pg_proc where proname='hand_over')
  union all select 4,'save_data_md5_len',(select md5(prosrc)||' · '||length(prosrc) from pg_proc where proname='save_data')
  union all select 5,'save_data_has_289c',(select (prosrc like '%الإكراه ما بيتخطّاش حارس النسخة%')::text from pg_proc where proname='save_data')
  union all select 6,'save_data_p_base_null_ok',(select (prosrc like '%and p_base is not null%' and prosrc like '%v_cur <> p_base%')::text from pg_proc where proname='save_data')
  union all select 7,'trigger_on_battalion_data',(select coalesce(string_agg(tgname,','),'(none)') from pg_trigger where tgrelid='public.battalion_data'::regclass and not tgisinternal)
  union all select 8,'battalion_data_rows',(select count(*)::text from public.battalion_data)
  union all select 9,'battalion_data_fp',(select coalesce(md5(string_agg(battalion_id::text||':'||version::text,',' order by battalion_id)),'(none)') from public.battalion_data)
  union all select 10,'members_total',(select count(*)::text from public.members)
  union all select 11,'role_counts',(select coalesce(string_agg(role||'='||c,',' order by role),'(none)') from (select role,count(*) c from public.members group by 1) x)
  union all select 12,'redeem_md5_len',(select md5(prosrc)||' · '||length(prosrc) from pg_proc where proname='redeem_recovery_code')
  union all select 13,'discharge_members_md5_len',(select coalesce(md5(prosrc)||' · '||length(prosrc),'(none)') from pg_proc where proname='discharge_members')
) t order by o;

-- ═══════════════════════════════════════════════════════════════════════════
-- الخطوة ٢: تطبيق ٢٨٦ — الملف المنشور كما هو (بيدوّر جسم الدالة الحقيقي ويحقن الشرط
-- في أول begin، ولو الشكل مش متوقّع بيرمي استثناء وما بيلمسش الدالة؛ إعادة تشغيله آمنة)
-- ═══════════════════════════════════════════════════════════════════════════
-- بند ٢٨٦ — `hand_over` بيسلّم الدور ويرجّع `null` لما صف `battalion_data` مش موجود.
--
-- اللي بيحصل دلوقتي: حارس النسخة بيقرا `cur_version` من `battalion_data`، ولما مفيش صف بيبقى
-- `cur_version` = null، والفحص (`p_base is not null and cur_version is distinct from p_base`)
-- بيتخطّى. بعدها الدور بيتنقل فعلًا في `members`، والدالة بترجّع `null` — يعني التطبيق يشوف رد
-- غير متوقع ويعتبره فشل، والسيرفر يكون التسليم حصل. المستند ما اتحفظش، فالحساب اتنقل لضابط
-- والتطبيق لسه فاكر إن التسليم ما تمّش.
--
-- الميجريشن ده بيحقن الشرط **جوه الدالة نفسها**، في أول جسمها، قبل أي تحديث دور:
--
-- if auth.uid() is not null and not exists (
-- select 1 from public.battalion_data d
-- join public.members m on m.battalion_id = d.battalion_id
-- where m.user_id = auth.uid())
-- then
-- raise exception 'hand_over_no_document';
-- end if;
--
-- الشرط مستقل بنفسه (بيقرا `auth.uid()` بنفسه) عشان ما يعتمدش على متغيّرات الدالة أو ترتيب
-- جملها. و`auth.uid() is not null` مقصودة: اللي مش مسجّل دخول لازم ياخد `hand_over_not_signed_in`
-- زي ما كان، مش `hand_over_no_document`.
--
-- جسم الدالة مش في الريبو، فالميجريشن بيقرا التعريف الحقيقي بـ`pg_get_functiondef` ويحقن في أول
-- `begin` بتاع الجسم. ولو الشكل مش متوقّع (مفيش `begin`، أو الدالة مش موجودة، أو الشرط موجود
-- بالفعل) بيفشل بجملة واضحة وما بيلمسش الدالة. **مفيش تنفيذ على أي قاعدة بيانات من هنا.**

do $mig$
declare
 def text;
 lower_def text;
 tag_end int;
 body_at int;
 patched text;
 guard text;
begin
 guard := E'\n -- ٢٨٦: التسليم ما بيمشيش على مستند مش موجود\n'
 || E' if auth.uid() is not null and not exists (\n'
 || E' select 1 from public.battalion_data d\n'
 || E' join public.members m on m.battalion_id = d.battalion_id\n'
 || E' where m.user_id = auth.uid())\n'
 || E' then\n'
 || E' raise exception ''hand_over_no_document'';\n'
 || E' end if;\n';

 select pg_get_functiondef(p.oid)
 into def
 from pg_proc p
 join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and p.proname = 'hand_over'
 limit 1;

 if def is null then
 raise exception 'مش لاقي public.hand_over — مفيش تعديل';
 end if;

 if position('التسليم ما بيمشيش على مستند مش موجود' in def) > 0 then
 raise notice 'hand_over فيها الشرط بالفعل';
 return;
 end if;

 lower_def := lower(def);

 -- أول «as $» في التعريف هي فاتحة الجسم (`AS $function$` أو `AS $$`)
 tag_end := 0;
 for i in 1..length(lower_def) loop
 if substr(lower_def, i, 4) = 'as $' then
 tag_end := i + 3; -- أول حرف بعد «as »
 exit;
 end if;
 end loop;
 if tag_end = 0 then
 raise exception 'مش لاقي بداية الجسم في تعريف hand_over — مفيش تعديل';
 end if;

 -- أول `begin` بعد بداية الجسم = جسم الدالة نفسه
 body_at := position('begin' in substr(lower_def, tag_end));
 if body_at = 0 then
 raise exception 'مش لاقي begin في جسم hand_over — مفيش تعديل';
 end if;
 body_at := tag_end + body_at - 1 + 4; -- أول حرف بعد كلمة begin

 patched := substr(def, 1, body_at) || guard || substr(def, body_at + 1);

 if position('التسليم ما بيمشيش على مستند مش موجود' in patched) = 0 then
 raise exception 'الحقن ما اتركّبش في hand_over — مفيش تنفيذ';
 end if;

 execute patched;
 raise notice 'hand_over: الشرط اتحقن';
end $mig$;

-- إثبات بعد التطبيق (بند ٢٨٦):
-- • كتيبة من غير صف `battalion_data` + نداء `hand_over` → `hand_over_no_document`،
-- والدور **ما اتنقلش** (`members.role` زي ما هو للاتنين).
-- • نفس الكتيبة وفيها صف → التسليم بيمشي زي الأول.
-- • مش مسجّل دخول → `hand_over_not_signed_in` (الجملة القديمة، مش الجديدة).
--
-- الرجوع: إعادة تعريف الدالة من الدامب — مفيش rollback تلقائي.


-- ═══════════════════════════════════════════════════════════════════════════
-- الخطوة ٣: لقطة بعد — شغّل نفس استعلام الخطوة ١ تاني
-- المتوقع: hand_over_has_286 = true · الطول = 4200 + 276 = 4476 (الشرط المحقون 276 حرف زي التجريبي)
-- وsave_data / الـtrigger / الصفوف / الأعضاء / redeem / discharge_members زي ما هم بالحرف.
-- (لو الطول طلع غير 4476، سجّل الرقم الحقيقي — 4476 تقدير من فرق التجريبي 2987-2711.)
-- ═══════════════════════════════════════════════════════════════════════════

-- ── الخطوة ٤: تحقق قراءة فقط ──
select k, v from (
  select 1 o,'guard_present' k,(select (prosrc like '%hand_over_no_document%')::text from pg_proc where proname='hand_over') v
  union all select 2,'guard_position',(select position('hand_over_no_document' in prosrc)::text from pg_proc where proname='hand_over')
  union all select 3,'first_role_update_position',(select position('update public.members' in prosrc)::text from pg_proc where proname='hand_over')
  union all select 4,'guard_before_role_update',(select (position('hand_over_no_document' in prosrc) > 0 and position('update public.members' in prosrc) > 0 and position('hand_over_no_document' in prosrc) < position('update public.members' in prosrc))::text from pg_proc where proname='hand_over')
  union all select 5,'signature_unchanged',(select (pg_get_function_arguments(oid)='p_to uuid, p_base integer, p_data jsonb' and pg_get_function_result(oid)='integer')::text from pg_proc where proname='hand_over')
  union all select 6,'save_data_untouched',(select (md5(prosrc)='035634d656995a48fb9dbbd34ff09fc3' and length(prosrc)=1163)::text from pg_proc where proname='save_data')
  union all select 7,'save_data_p_base_null_skips',(select (prosrc like '%and p_base is not null%' and prosrc like '%v_cur <> p_base%')::text from pg_proc where proname='save_data')
  union all select 8,'trigger_still_there',(select (count(*)=1)::text from pg_trigger where tgrelid='public.battalion_data'::regclass and tgname='battalion_data_version_guard')
) t order by o;

-- ── الخطوة ٥: إثبات السلوك — مش جزء من السكربت ده ──
-- الحالات التلاتة لـ٢٨٦ (من غير مستند / بمستند / مش مسجّل دخول) و٢٨٧ (p_base = null)
-- اتعملوا واتثبتوا على التجريبي بـ p286.sql و p5.sql. على الإنتاج البيانات ١ عضو و١ مستند،
-- فالحالات دي محتاجة صفوف مؤقتة جوه begin/rollback — تُجهّز وقت التنفيذ لو طاهر طلبها، مش هنا.

-- ═══════════════════════════════════════════════════════════════════════════
-- الخطوة ٦: التراجع
-- ١) شغّل محتوى rollback_prod_hand_over.sql (ناتج الخطوة ٠) — create or replace function …
-- ٢) تحقق: لازم ترجع 4990228dccec5a3fec8dfaa70f3af86f · 4200 و has_286 = false
-- ═══════════════════════════════════════════════════════════════════════════
select md5(prosrc)||' · '||length(prosrc) as hand_over_after_rollback,
       (prosrc like '%hand_over_no_document%') as has_286
from pg_proc where proname='hand_over';
