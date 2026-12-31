-- عدّاد محاولات استرجاع الباسورد: كان عالمي، فمتصل واحد يستنزف الحد عن الكل.
--
-- قراءة الإنتاج (٢٠٢٦-١٢-٣١، SELECTs على الكتالوج بس):
--   • `public.redeem_recovery_code(p_code, p_new_password)` بيعدّ
--     `select count(*) from public.recovery_redeem_attempts where at > now() - interval '1 hour'`
--     — **من غير أي تصفية**: لا بالكود ولا بالـIP. ٢٠ محاولة فاشلة من أي حد = `too_many_tries`
--     للجميع لمدة ساعة. ده حجب استرجاع عن الكل، مش حماية.
--   • `public.recovery_redeem_attempts` أعمدتها: `id · at · code_hash` (مفيش عمود IP).
--   • النمط الصح موجود في `public.code_kind` لنفس المشكلة: بيقرا IP العميل من هيدرز الطلب
--     (`cf-connecting-ip` ثم `sb-forwarded-for`) وبيعدّ ٥/١٥ دقيقة و٢٠/ساعة لكل IP و١٠ لكل كود.
--
-- اللي بيعمله الملف: يضيف عمود `ip`، ويعدّد نفس نمط `code_kind` بالحرف — ٥/١٥ دقيقة لكل IP،
-- ٢٠/ساعة لكل IP، ١٠/ساعة لكل كود — ويسيب سقف عام عالي (٢٠٠/ساعة) كشبكة أمان ضد هجوم موزّع.
-- العقد مع التطبيق زي ما هو: `{"ok": false, "reason": "..."}`، ومفيش استثناء جديد.
--
-- مفيش تنفيذ على أي قاعدة بيانات من هنا.

do $do$
begin
  if to_regclass('public.recovery_redeem_attempts') is null
     or to_regclass('public.recovery_codes') is null then
    raise exception 'جداول الاسترجاع مش موجودة بالشكل المتوقع — الملف ده مش للفورم دي';
  end if;
end $do$;

alter table public.recovery_redeem_attempts add column if not exists ip text;

create index if not exists recovery_redeem_attempts_ip_at_idx
  on public.recovery_redeem_attempts (ip, at);
create index if not exists recovery_redeem_attempts_code_at_idx
  on public.recovery_redeem_attempts (code_hash, at);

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
  v_hdr jsonb;
  v_ip text;
  c15 int;
  c60 int;
  ccode int;
  cglobal int;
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

  -- نفس قراءة IP اللي في `code_kind`: هيدرز الطلب، وبعدها `unknown`
  v_hdr := coalesce(nullif(current_setting('request.headers', true), '')::jsonb, '{}'::jsonb);
  v_ip := coalesce(nullif(v_hdr->>'cf-connecting-ip', ''),
                   nullif(v_hdr->>'sb-forwarded-for', ''),
                   'unknown');

  -- الحد بيتحسب **قبل** أي محاولة، من الجدول اللي بقى بيعيش بعد الرفض
  select count(*) into c15
    from public.recovery_redeem_attempts a
   where a.ip = v_ip and a.at > now() - interval '15 minutes';
  select count(*) into c60
    from public.recovery_redeem_attempts a
   where a.ip = v_ip and a.at > now() - interval '1 hour';
  select count(*) into ccode
    from public.recovery_redeem_attempts a
   where a.code_hash = h and a.at > now() - interval '1 hour';
  select count(*) into cglobal
    from public.recovery_redeem_attempts a
   where a.at > now() - interval '1 hour';

  -- الرفض بالكود نفسه زي قبل كده — التطبيق بيقرا `reason`
  if c15 >= 5 or c60 >= 20 or ccode >= 10 or cglobal >= 200 then
    return jsonb_build_object('ok', false, 'reason', 'too_many_tries');
  end if;

  -- المحاولة بتتسجل دلوقتي، والرفض تحت بيرجع مش بيرمي — فالصف بيفضل بعد المعاملة
  insert into public.recovery_redeem_attempts(code_hash, ip) values (h, v_ip);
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

-- الرجوع (لو احتاج): إعادة الجسم القديم (عدّاد عالمي) — والعمود `ip` يفضل مكانه ومش بيضر.
--   العمود مش بيتمسح، لأن مسحه بيمسح بيانات محاولات حقيقية.

-- إثبات بعد التطبيق:
--   • ٥ محاولات فاشلة من نفس الـIP في ١٥ دقيقة → `too_many_tries`
--   • نفس الـIP بعد ١٥ دقيقة أو IP تاني في نفس اللحظة → المحاولة بتعدّي (مش محجوبة)
--   • ١٠ محاولات على نفس الكود → `too_many_tries` للكود ده بس
--   • `select count(*) from public.recovery_redeem_attempts where ip is null and at > now() - interval '1 hour'` → صفر بعد أول محاولة
