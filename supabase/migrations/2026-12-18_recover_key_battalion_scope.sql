-- بند ٢٣٧ و٧٦ — recover_key: نطاق الكتيبة.
--
-- الحالة اللي الملف ده بيعالجها: الدالة الحالية `public.recover_key(p_name)` بترجّع السؤال والملح
-- والnonce والنص المشفّر لكل عضو في **كل الكتائب** اللي اسمه بيطابق الاسم المدخل. يعني واحد في
-- كتيبة (أ) بيكتب اسم ضابط في كتيبة (ب) بياخد نصه المشفّر. ده تسريب بين كتائب، مش خيار تصميم.
--
-- اللي في الملف ده **واجب** ومش محتاج قرار: الرد ما يجيبش صفوف من أكتر من كتيبة في نفس النداء.
-- لو الاسم موجود في أكتر من كتيبة، الدالة بترفع `name_ambiguous` وبترجّع صفر صفوف، والشاشة بتقول
-- كلّم مسؤول الكتيبة. الاسم اللي في كتيبة واحدة بس بيفضل زي ما هو.
--
-- اللي **مش** في الملف ده لأنه قرار منتج لطاهر: اشتراط مستخدم مسجّل + مسؤول الكتيبة. ده بيقتل
-- الاسترجاع الذاتي لأي حد مش مسجّل دخول، ودي الحالة الوحيدة اللي الميزة موجودة عشانها. البلوك
-- متسجل تحت كتعليق جاهز للتشغيل، ومش هيتفعّل غير بقراره.
--
-- ملاحظة قبل التطبيق: اسم عمود الكتيبة في `public.members` مأخدش تأكيد من مخطط الإنتاج (قراءة
-- المخطط اتقفلت قبل ما تخلص). المكتوب `battalion_id`، ولو الاسم مختلف يتغيّر في المكانين قبل التنفيذ.
-- التطبيق مش حاصل: الملف ده مستند بس، ومحتاج مشروع استيجينج أو موافقة على الإنتاج.

create or replace function public.recover_key(p_name text, p_battalion uuid default null)
returns table(display_name text, question text, salt text, nonce text, ciphertext text, iters integer)
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  n text;
  c int;
  battalions int;
  target uuid;
begin
  -- القرار المعلّق (٢٣٧): شيل التعليق عن السطور دي لما طاهر يقرر إن الاسترجاع للمسؤول بس.
  -- if auth.uid() is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  -- if not exists (select 1 from public.members me
  --                 where me.user_id = auth.uid() and me.role in ('owner','deputy')) then
  --   raise exception 'not_manager' using errcode = '42501';
  -- end if;

  n := public.sufra_norm_name(p_name);
  if n is null or n = '' then raise exception 'name_required'; end if;

  perform pg_advisory_xact_lock(hashtext('recover_key:' || n));

  select count(*) into c from public.recovery_attempts a
    where a.name_norm = n and a.at > now() - interval '1 hour';
  if c >= 10 then raise exception 'too_many_tries'; end if;
  insert into public.recovery_attempts(name_norm) values (n);
  delete from public.recovery_attempts where at < now() - interval '2 days';

  -- الاسم ده في كام كتيبة؟ أكتر من واحدة = مفيش رد، عشان ما نرجّعش ناس مش من كتيبة السؤال.
  select count(distinct m.battalion_id) into battalions
    from public.members m
    join public.security_keys k on k.user_id = m.user_id
   where public.sufra_norm_name(m.display_name) = n
     and (p_battalion is null or m.battalion_id = p_battalion);

  if battalions > 1 then raise exception 'name_ambiguous'; end if;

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

-- ملاحظة على التوقيع: `p_battalion` افتراضي null عشان النداء القديم (`{"p_name": ...}`) يفضل شغال
-- زي ما هو. لما التطبيق يبقى عنده الكتيبة (بعد تسجيل الدخول)، بيبعتها وبيبقى الفلتر مضبوط من الأول.
