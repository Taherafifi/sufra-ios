-- ═══════════════════════════════════════════════════════════════════════════
-- توحيد توقيع hand_over مع النسخة الأخيرة
--
-- الإنتاج:  p_to uuid, p_base integer, p_data jsonb            (من غير DEFAULT)
-- التجريبي: p_to uuid, p_base integer DEFAULT NULL::integer, p_data jsonb DEFAULT NULL::jsonb
--
-- العبارة دي بتضيف الـDEFAULT على النسخة اللي من غيرهم، **من غير ما تلمس الجسم**:
-- بتقرا التعريف الحقيقي بـ`pg_get_functiondef` وبتستبدل سطر الرأس بس، وبعدها بتنفّذ.
-- الصلاحيات مابتتغيّرش (create or replace)، والجسم بيفضل زي ما هو (prosrc ما بيتغيّرش).
-- إعادة التشغيل آمنة: لو الـDEFAULT موجود بالفعل بتطلع notice وبس.
--
-- التراجع: نفس العبارة بتبديل الاتجاه (شيل DEFAULT من الرأس) — أو أعد تعريف الدالة من الدامب.
-- ═══════════════════════════════════════════════════════════════════════════
do $mig$
declare
  def text;
  args text;
  header text;
  new_header text;
  patched text;
begin
  select pg_get_functiondef(p.oid), pg_get_function_arguments(p.oid)
    into def, args
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'hand_over'
   limit 1;

  if def is null then
    raise exception 'مش لاقي public.hand_over — مفيش تعديل';
  end if;

  if position('DEFAULT' in args) > 0 then
    raise notice 'hand_over فيها DEFAULT بالفعل: %', args;
    return;
  end if;

  header := 'FUNCTION public.hand_over(' || args || ')';
  new_header := 'FUNCTION public.hand_over(p_to uuid, p_base integer DEFAULT NULL::integer, p_data jsonb DEFAULT NULL::jsonb)';

  if position(header in def) = 0 then
    raise exception 'شكل رأس hand_over مش متوقّع — مفيش تعديل';
  end if;

  patched := replace(def, header, new_header);

  if position(new_header in patched) = 0 or position('DEFAULT NULL::integer' in patched) = 0 then
    raise exception 'الاستبدال ما اتركّبش — مفيش تنفيذ';
  end if;

  execute patched;
  raise notice 'hand_over: الـDEFAULT اتضاف';
end $mig$;

-- تحقق بعد التنفيذ:
-- select pg_get_function_arguments(oid), pg_get_function_result(oid), md5(prosrc), length(prosrc)
-- from pg_proc where proname = 'hand_over';
-- المتوقع: p_to uuid, p_base integer DEFAULT NULL::integer, p_data jsonb DEFAULT NULL::jsonb → integer
-- وmd5(prosrc) زي ما كان قبل التنفيذ بالحرف.
