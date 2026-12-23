-- بند ٢٩٢ — الحساب المفصول كان بيسترجع عادي.
--
-- `redeem_recovery_code` كانت بتغيّر كلمة السر لأي `user_id` ورا كود صحيح، من غير ما تبص على
-- حالة العضوية. يعني عضو مفصول (أو موقوف) لسه معاه كود صالح يقدر يرجع لحسابه بكلمة سر جديدة.
--
-- الفحص هنا **قبل** أي تغيير: قبل حرق الكود، وقبل كتابة `auth.users`، وقبل قطع الجلسات.
-- الكود المرفوض بيرجع `member_discharged`، والكود نفسه ما بيتحرقش (المشكلة في العضوية مش في الكود).
--
-- الترتيب: يتطبّق **بعد** `2026-12-24_288_recovery_attempts_persist.sql` (بياخد نسخته ويضيف عليها).
-- مفيش تنفيذ على أي قاعدة بيانات من هنا.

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
  who public.members;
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

  -- ٢٩٢: حالة العضوية قبل أي تغيير. المفصول ما بيرجعش بكود، والكود ما بيتحرقش
  select * into who from public.members m where m.user_id = row.user_id;
  if who.user_id is null then
    return jsonb_build_object('ok', false, 'reason', 'member_not_found');
  end if;
  if who.status is distinct from 'active' then
    return jsonb_build_object('ok', false, 'reason', 'member_discharged');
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

-- إثبات بعد التطبيق (بند ٢٩٢): كود صالح لعضو `status='discharged'` → الرد
--   {"ok": false, "reason": "member_discharged"}، و`used_at` بيفضل null، وكلمة السر ما اتغيّرتش.
