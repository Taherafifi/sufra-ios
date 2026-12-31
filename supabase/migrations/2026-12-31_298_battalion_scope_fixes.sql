-- بند «تسريب ما بين الكتائب»: نطاق الكتيبة على `recover_key`، وإصلاح التسريب التاني اللي لقيته.
--
-- قراءة الإنتاج (٢٠٢٦-١٢-٣١، SELECTs على الكتالوج بس):
--   • `public.recover_key(p_name text)` في الإنتاج = جسم واحد بيرمي `question_recovery_closed` فورًا.
--     يعني **التسريب مش حيّ على الإنتاج**، لكن أي إعادة تفعيل للدالة بالجسم القديم بترجّع التسريب.
--     الجسم القديم كان بيرجّع السؤال والملح والnonce والنص المشفّر لكل عضو في **كل الكتائب** اللي اسمه
--     بيطابق الاسم المدخل.
--   • `public.msg_is_complaint(p_id bigint)` — SECURITY DEFINER، بيفحص `messages` بالـid **من غير
--     أي نطاق كتيبة**. أي مستخدم داخل يقدر يسأل عن أي id في أي كتيبة ويعرف هل ده شكوى. ده تسريب
--     بين كتائب حيّ على الإنتاج (بت واحد لكل id، بس برضه تسريب).
--   • الباقي من دوال `SECURITY DEFINER` اتفحص: كلها إما بنطاق كتيبة (`my_battalion`/`battalion_id`/
--     `auth.uid`) أو محروسة بـ`is_admin()` أو مقفولة بجسم بيرمي. مفيش تسريب تاني.
--   • `sufra_norm_name` و`security_keys` (question · salt · nonce · ciphertext · iters) موجودين
--     على الإنتاج زي ما الميجريشن القديم `2026-12-18_recover_key_battalion_scope.sql` بيفترض.
--
-- اللي بيعمله الملف:
--   ١) `recover_key` بقت بنطاق كتيبة صريح: الاسم اللي في أكتر من كتيبة بيرفع `name_ambiguous`
--      وبيرجّع صفر صفوف؛ والاسم اللي في كتيبة واحدة بس هو اللي بيرجع. والحد بقى لكل IP ولكل اسم
--      بدل حد عالمي.
--   ٢) **الدالة بتفضل مقفولة** زي الإنتاج بالحرف (`question_recovery_closed`) — قرار ١٨ ديسمبر:
--      الاسترجاع بكود من مسؤول الكتيبة، مش بسؤال. الفتح قرار منتج لطاهر، ومكانه سطر واحد
--      (`v_open := true`) وهو موثّق تحت. الملف بيمنع التسريب إن الدالة اتفتحت يوم، مش بيفتحها.
--   ٣) `msg_is_complaint` بقت بنطاق الكتيبة.
--
-- التوقيع: الدالة القديمة (باراميتر واحد) بتتشال وتتحل محلها واحدة بباراميترين والتاني افتراضي
-- `null`، فالنداء القديم `{"p_name": ...}` بيفضل شغال زي ما هو.
--
-- مفيش تنفيذ على أي قاعدة بيانات من هنا.

do $do$
begin
  if to_regclass('public.messages') is null
     or to_regclass('public.members') is null
     or to_regclass('public.security_keys') is null
     or to_regclass('public.recovery_attempts') is null then
    raise exception 'جداول النطاق مش موجودة بالشكل المتوقع — الملف ده مش للفورم دي';
  end if;
end $do$;

alter table public.recovery_attempts add column if not exists ip text;
create index if not exists recovery_attempts_ip_at_idx on public.recovery_attempts (ip, at);

-- ── ١) msg_is_complaint: نطاق الكتيبة ────────────────────────────────────────

create or replace function public.msg_is_complaint(p_id bigint)
returns boolean
language sql
stable
security definer
set search_path to 'public'
as $function$
  select exists (
    select 1 from public.messages m
     where m.id = p_id
       and m.battalion_id = public.my_battalion()
       and coalesce(m.body, '') like '%في حاجة غلط%'
  );
$function$;

-- ── ٢) recover_key: نطاق الكتيبة + حد لكل IP، ومقفولة زي ما هي ──────────────

drop function if exists public.recover_key(text);

create or replace function public.recover_key(p_name text, p_battalion uuid default null)
returns table(display_name text, question text, salt text, nonce text, ciphertext text, iters integer)
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  n text;
  v_hdr jsonb;
  v_ip text;
  c15 int;
  c60 int;
  cname int;
  cglobal int;
  battalions int;
  target uuid;
  -- قرار المنتج (١٨ ديسمبر): الاسترجاع بكود من مسؤول الكتيبة، والسؤال مقفول.
  -- الفتح بقرار طاهر: السطر ده بيتغيّر لـtrue، والباقي جاهز ومجرّب.
  v_open boolean := false;
begin
  if not v_open then
    raise exception 'question_recovery_closed' using errcode = '42501';
  end if;

  n := public.sufra_norm_name(p_name);
  if n is null or n = '' then raise exception 'name_required'; end if;

  v_hdr := coalesce(nullif(current_setting('request.headers', true), '')::jsonb, '{}'::jsonb);
  v_ip := coalesce(nullif(v_hdr->>'cf-connecting-ip', ''),
                   nullif(v_hdr->>'sb-forwarded-for', ''),
                   'unknown');

  perform pg_advisory_xact_lock(hashtext('recover_key:' || n));

  -- حد لكل IP ولكل اسم، مش عدّاد عالمي: واحد ما يقفلش الاسترجاع عن الكل
  select count(*) into c15 from public.recovery_attempts a
   where a.ip = v_ip and a.at > now() - interval '15 minutes';
  select count(*) into c60 from public.recovery_attempts a
   where a.ip = v_ip and a.at > now() - interval '1 hour';
  select count(*) into cname from public.recovery_attempts a
   where a.name_norm = n and a.at > now() - interval '1 hour';
  -- سقف عام صريح زي ٢٩٧: شبكة أمان ضد هجوم موزّع، مش العدّاد الوحيد
  select count(*) into cglobal from public.recovery_attempts a
   where a.at > now() - interval '1 hour';
  if c15 >= 5 or c60 >= 20 or cname >= 10 or cglobal >= 200 then
    raise exception 'too_many_tries';
  end if;
  insert into public.recovery_attempts(name_norm, ip) values (n, v_ip);
  delete from public.recovery_attempts where at < now() - interval '2 days';

  -- الاسم ده في كام كتيبة؟ أكتر من واحدة = مفيش رد، عشان ما نرجّعش ناس مش من كتيبة السؤال.
  select count(distinct m.battalion_id) into battalions
    from public.members m
    join public.security_keys k on k.user_id = m.user_id
   where public.sufra_norm_name(m.display_name) = n
     and (p_battalion is null or m.battalion_id = p_battalion);

  if battalions > 1 then raise exception 'name_ambiguous'; end if;
  if battalions = 0 then return; end if;

  select min(m.battalion_id) into target
    from public.members m
    join public.security_keys k on k.user_id = m.user_id
   where public.sufra_norm_name(m.display_name) = n
     and (p_battalion is null or m.battalion_id = p_battalion);

  return query
    select m.display_name, k.question, k.salt, k.nonce, k.ciphertext, k.iters
      from public.members m
      join public.security_keys k on k.user_id = m.user_id
     where public.sufra_norm_name(m.display_name) = n
       and m.battalion_id = target;
end $function$;

-- الدالة بتتنادى من غير تسجيل دخول (استرجاع ذاتي)، فـanon ليه EXECUTE زي ما كان.
revoke execute on function public.recover_key(text, uuid) from public;
grant execute on function public.recover_key(text, uuid) to anon, authenticated;

-- الرجوع (لو احتاج):
--   drop function if exists public.recover_key(text, uuid);
--   create function public.recover_key(p_name text) returns table(...) ... raise exception 'question_recovery_closed' ...
--   grant execute on function public.recover_key(text) to anon, authenticated;

-- إثبات بعد التطبيق:
--   • `select public.recover_key('أي اسم');` → `question_recovery_closed` (نفس سلوك الإنتاج، صفر تغيير)
--   • `select pg_get_function_identity_arguments('public.recover_key'::regproc)` → `p_name text, p_battalion uuid`
--   • `msg_is_complaint` على id من كتيبة تانية → false (قبل التغيير كان بيرجّع true)
