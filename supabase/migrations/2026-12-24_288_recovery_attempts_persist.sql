-- بند ٢٨٨ — عدّاد محاولات الاسترجاع كان بيرجع مع الـrollback.
--
-- العَرَض: ٣ كودات غلط والعدّاد 3→3، وحد الـ٢٠ في الساعة ما بيوصلهوش أبدًا (1/13 على التجريبي).
-- السبب: `insert into recovery_redeem_attempts` كان جوه نفس المعاملة اللي بترمي استثناء
-- (`code_not_found` وأخواتها)، فأي رفض بيرجّع الصف معاه. يعني العدّاد بيعدّ المحاولات **الناجحة** بس.
--
-- Postgres مفيهاش autonomous transactions، فالحل هنا: الرفض **بيرجع** نتيجة بدل ما يرمي استثناء،
-- فالمعاملة بتكمّل والمحاولة بتفضل مسجّلة. التوقيع بقى `returns jsonb` بشكل
-- `{"ok": bool, "reason": text}`، والأسباب بنفس أسماء الأكواد القديمة عشان خريطة الرسائل في
-- التطبيق ما تتغيّرش.
--
-- ⚠ التطبيق لازم يقرا `ok` من الرد (AppModel.redeemRecoveryCode). من غير السطر ده، كود غلط
--   هيتقري كنجاح.
--
-- الترتيب: الملف ده الأول، وبعده `2026-12-24_292_redeem_refuses_discharged.sql` (نفس الدالة
-- بفحص العضوية مضاف). لو الملفين اتطبّقوا بالعكس، ٢٩٢ بيرجع للنسخة اللي فيها الفحص — والاتنين
-- ما بيرجّعوش العدّاد.
--
-- مفيش تنفيذ على أي قاعدة بيانات من هنا. التجريبي والإنتاج بإيد طاهر / وكيل التجريبي.

drop function if exists public.redeem_recovery_code(text, text);

create or replace function public.redeem_recovery_code(p_code text, p_new_password text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions'
as $function$
declare
  h text;
  row public.recovery_codes;
  c int;
begin
  -- شكل المدخلات: ده مش «محاولة على كود»، فمفيش صف بيتسجل ومفيش استثناء
  if p_code is null or length(replace(p_code, '-', '')) < 12 then
    return jsonb_build_object('ok', false, 'reason', 'code_required');
  end if;
  if p_new_password is null or char_length(p_new_password) < 8 then
    return jsonb_build_object('ok', false, 'reason', 'password_too_short');
  end if;

  h := encode(extensions.digest(upper(replace(p_code, '-', '')), 'sha256'), 'hex');
  perform pg_advisory_xact_lock(hashtext('redeem:' || h));

  -- الحد بيتحسب **قبل** أي محاولة، من الجدول اللي بقى بيعيش بعد الرفض
  select count(*) into c from public.recovery_redeem_attempts a where a.at > now() - interval '1 hour';
  if c >= 20 then
    return jsonb_build_object('ok', false, 'reason', 'too_many_tries');
  end if;

  -- المحاولة بتتسجل دلوقتي، والرفض تحت بيرجع مش بيرمي — فالصف بيفضل بعد المعاملة
  insert into public.recovery_redeem_attempts(code_hash) values (h);
  delete from public.recovery_redeem_attempts where at < now() - interval '2 days';

  select * into row from public.recovery_codes r where r.code_hash = h for update;
  if row.id is null then
    return jsonb_build_object('ok', false, 'reason', 'code_not_found');
  end if;
  if row.used_at is not null then
    return jsonb_build_object('ok', false, 'reason', 'code_used');
  end if;
  if row.expires_at < now() then
    return jsonb_build_object('ok', false, 'reason', 'code_expired');
  end if;
  if row.attempts >= 5 then
    return jsonb_build_object('ok', false, 'reason', 'code_burned');
  end if;

  update public.recovery_codes set used_at = now(), attempts = attempts + 1 where id = row.id;

  update auth.users
     set encrypted_password = extensions.crypt(p_new_password, extensions.gen_salt('bf', 10)),
         updated_at = now()
   where id = row.user_id;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'user_not_found');
  end if;

  -- الجلسات القديمة بتتقطع: اللي معاه توكن مسروق ما يفضلش داخل بكلمة السر القديمة
  delete from auth.refresh_tokens where user_id = row.user_id::text;

  return jsonb_build_object('ok', true, 'reason', 'ok');
end $function$;

-- الصلاحيات: نفس اللي كانت — النداء مفتوح للجميع لأنه بيشتغل قبل الدخول
revoke all on function public.redeem_recovery_code(text, text) from public;
grant execute on function public.redeem_recovery_code(text, text) to anon, authenticated;

-- إثبات بعد التطبيق (بند ٢٨٨): ٣ كودات غلط ورا بعض، وبعدها
--   select count(*) from public.recovery_redeem_attempts where at > now() - interval '1 hour';
-- لازم يطلع ٣ (كان بيطلع صفر). و٢١ محاولة ورا بعض لازم ترجّع too_many_tries.
