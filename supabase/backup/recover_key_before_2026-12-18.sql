-- نسخة الرجوع: تعريف `public.recover_key` و`public.set_security_key` زي ما كانوا في قاعدة الإنتاج
-- (المشروع rooooavlrlrveuznoxul) قبل تغيير ٢٠٢٦-١٢-١٨.
--
-- المصدر: `pg_get_functiondef` من القاعدة نفسها، مقروء الساعة ٢٠:٤٥ بتوقيت القاهرة يوم ٢٠٢٦-١٢-١٨.
-- **اللي مش في الملف ده**: تعريف جداول `members` و`security_keys` و`recovery_attempts` (الأعمدة
-- والأنواع)، والصلاحيات (grants)، وسياسات RLS على `security_keys`. مسار قراءة المخطط في Management
-- API قفل بعد أول قراءة، فالسطور دي لازم تتقري من الداشبورد وتتحفظ هنا **قبل** أي تنفيذ.
--
-- للرجوع: شغّل التعريفين دول زي ما هما. مفيش أي بيانات بتتغيّر بالرجوع.

CREATE OR REPLACE FUNCTION public.recover_key(p_name text)
 RETURNS TABLE(display_name text, question text, salt text, nonce text, ciphertext text, iters integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare n text; c int;
begin
  n := public.sufra_norm_name(p_name);
  if n is null or n = '' then raise exception 'name_required'; end if;
  perform pg_advisory_xact_lock(hashtext('recover_key:' || n));
  select count(*) into c from public.recovery_attempts a
    where a.name_norm = n and a.at > now() - interval '1 hour';
  if c >= 10 then raise exception 'too_many_tries'; end if;
  insert into public.recovery_attempts(name_norm) values (n);
  delete from public.recovery_attempts where at < now() - interval '2 days';
  return query
    select m.display_name, k.question, k.salt, k.nonce, k.ciphertext, k.iters
    from public.members m
    join public.security_keys k on k.user_id = m.user_id
    where public.sufra_norm_name(m.display_name) = n;
end $function$

CREATE OR REPLACE FUNCTION public.set_security_key(p_question text, p_answer_len integer, p_salt text, p_nonce text, p_ciphertext text, p_iters integer DEFAULT 600000)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  if p_answer_len is null or p_answer_len < 8 then raise exception 'answer_too_short'; end if;
  if coalesce(char_length(p_question),0) < 3 then raise exception 'question_required'; end if;
  if p_iters is null or p_iters < 100000 or p_iters > 2000000 then raise exception 'bad_iters'; end if;
  insert into public.security_keys as k
    (user_id, question, answer_len, salt, nonce, ciphertext, iters, updated_at)
  values (auth.uid(), p_question, p_answer_len, p_salt, p_nonce, p_ciphertext, p_iters, now())
  on conflict (user_id) do update set
    question = excluded.question, answer_len = excluded.answer_len, salt = excluded.salt,
    nonce = excluded.nonce, ciphertext = excluded.ciphertext, iters = excluded.iters,
    updated_at = now();
end $function$
