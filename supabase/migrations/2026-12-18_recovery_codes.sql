-- بند ٢٣٧ و٧٦ — الاسترجاع بالسؤال يتقفل، والاسترجاع يبقى بكود من مسؤول الكتيبة.
--
-- الإذن: طاهر كتب في شات ٢٠٢٦-١٢-١٨ الساعة ٢٠:٥٨: «نفّذ الاختيار الأول على الإنتاج، الاسترجاع
-- بالسؤال يتقفل والاسترجاع يبقى بكود من مسؤول الكتيبة، وابعت لميوز دليل الإصلاح». وصفه هو المرجع.
--
-- **لسه ما اتنفذش.** الملف ده للمراجعة قبل التنفيذ.
--
-- اللي بيعمله:
--   ١) `recover_key` ما بقتش ترجّع أي مادة استرجاع. بترفض برسالة واحدة واضحة.
--   ٢) `set_security_key` بتتقفل كمان: مفيش سؤال جديد بيتخزن من النهاردة.
--   ٣) جدول `recovery_codes`: بصمة الكود (مش الكود)، الكتيبة، الضابط، الإصدار، الانتهاء، الاستخدام.
--   ٤) `issue_recovery_code`: مسؤول الكتيبة بس، لضابط في كتيبته بس، بيرجّع الكود نصًا مرة واحدة.
--   ٥) `redeem_recovery_code`: من غير تسجيل دخول، حد محاولات، والكود بيتحرق بعد الاستخدام،
--      وبيغيّر كلمة السر وبيقطع الجلسات القديمة.
--
-- **اللي اتأكد من مخطط الإنتاج (فحص قراءة، ٢٠٢٦-١٢-١٨):**
--   • `members.battalion_id` موجود، نوعه `uuid`. و`payment_requests.battalion_id` كمان.
--   • `security_keys` أعمده: `user_id, question, answer_len, salt, nonce, ciphertext, iters,
--     updated_at`. مفيش عمود للإجابة نفسها، الطول بس — يعني الجواب عمره ما اتخزن.
--   • `security_keys` فيه **صفر صفوف**: مفيش نصوص مشفّرة قديمة، فمفيش مسح مطلوب.
--   • `pgcrypto` في schema `extensions`.
--   • `public.sufra_is_manager` **موجودة على الإنتاج** (اتنفذت هناك)، وجسمها الحالي بيشترط
--     `role = 'owner'` بس. الملف ده **مش بيعيد تعريفها**، عشان ما يوسّعش الصلاحية من غير قرار.
--   • **قيم `role`:** `owner` و`officer` بس، ومفيش default (يعني ممكن NULL)، والقيد بيسمح بـ`deputy`
--     وله صفر صفوف.
--   • **حالة العضوية:** العمود `status` موجود، `text NOT NULL default 'active'`، قيمه `active`/`discharged`،
--     وكل الصفوف `active`. فيه كمان `discharged_at` و`discharged_by`.
--   • `set_security_key` كان معاه EXECUTE لـ`anon` — اتشال في `2026-12-18_grants_cleanup.sql`.
--
-- **قرار لسه مفتوح (مش هيتنفذ من نفسي):** النائب مسؤول ولا لأ، وهل المفصول لازم يتشال من الفحص.
--   • `extensions.crypt` و`gen_salt('bf', 10)`: GoTrue بيقرا الـbcrypt ده لأن الـcost متخزن في الهاش
--     نفسه. أول استخدام يبقى على حساب اختبار، مش على حساب ضابط، لحد ما يتأكد.
--   • `auth.refresh_tokens.user_id` نص، فمكتوب `::text` صريح.
--   • سياسات RLS الحالية على `security_keys`: تتقري الأول، وبعدها تتقفل القراءة المباشرة.

-- ١) الاسترجاع بالسؤال يتقفل
create or replace function public.recover_key(p_name text)
returns table(display_name text, question text, salt text, nonce text, ciphertext text, iters integer)
language plpgsql
security definer
set search_path to 'public'
as $function$
begin
  raise exception 'question_recovery_closed' using errcode = '42501';
end $function$;

comment on function public.recover_key(text) is
  'مقفولة بقرار ٢٠٢٦-١٢-١٨: الاسترجاع بالسؤال اتشال، والاسترجاع بكود من مسؤول الكتيبة.';

-- ٢) مفيش سؤال جديد بيتخزن
create or replace function public.set_security_key(p_question text, p_answer_len integer,
                                                   p_salt text, p_nonce text,
                                                   p_ciphertext text, p_iters integer default 600000)
returns void
language plpgsql
security definer
set search_path to 'public'
as $function$
begin
  raise exception 'question_recovery_closed' using errcode = '42501';
end $function$;

comment on function public.set_security_key(text, integer, text, text, text, integer) is
  'مقفولة بقرار ٢٠٢٦-١٢-١٨: مفيش سؤال أمان جديد بيتخزن.';

-- ٣) المسؤول — **مش بيتعرّف هنا.**
--
-- `sufra_is_manager` موجودة على الإنتاج بالفعل، وجسمها الحالي بيشترط `role = 'owner'` بس. لو الملف
-- ده عرّفها تاني بـ`('owner','deputy')` هيوسّع الصلاحية لنواب مالهمش صف في الجدول من غير قرار.
-- فالسطر اللي تحت مش CRI، وبيتأكد بس إن المنح صح.
--
-- الجسم الحالي على الإنتاج (للمرجع، للقراءة بس):
--   select exists (select 1 from public.members me
--                   where me.user_id = auth.uid()
--                     and me.battalion_id = p_battalion
--                     and me.role = 'owner');
--
-- لو القرار بقى «النائب مسؤول» أو «المفصول ما يبقاش مسؤول»، ده تغيير منفصل ومعتمد:
--   create or replace function public.sufra_is_manager(p_battalion uuid)
--   returns boolean language sql stable security definer set search_path to 'public'
--   as $$
--     select exists (
--       select 1 from public.members me
--        where me.user_id = auth.uid()
--          and me.battalion_id = p_battalion
--          and me.role in ('owner', 'deputy')      -- النائب: قرار
--          and me.status = 'active'                -- المفصول: قرار
--     );
--   $$;

revoke all on function public.sufra_is_manager(uuid) from public;
grant execute on function public.sufra_is_manager(uuid) to authenticated;

-- ٤) أكواد الاسترجاع
create table if not exists public.recovery_codes (
  id uuid primary key default gen_random_uuid(),
  battalion_id uuid not null,
  user_id uuid not null,
  code_hash text not null unique,
  issued_by uuid not null,
  issued_at timestamptz not null default now(),
  expires_at timestamptz not null,
  used_at timestamptz,
  attempts integer not null default 0
);

create index if not exists recovery_codes_user on public.recovery_codes (user_id);
create index if not exists recovery_codes_expiry on public.recovery_codes (expires_at);

alter table public.recovery_codes enable row level security;
-- مفيش policy: الجدول بيتقرا ويكتب من الدوال تحت بس.

create table if not exists public.recovery_redeem_attempts (
  id bigserial primary key,
  at timestamptz not null default now(),
  code_hash text
);

create index if not exists recovery_redeem_attempts_at on public.recovery_redeem_attempts (at);
alter table public.recovery_redeem_attempts enable row level security;

-- ٥) إصدار كود: مسؤول الكتيبة، لضابط في كتيبته
create or replace function public.issue_recovery_code(p_officer_user uuid)
returns text
language plpgsql
security definer
set search_path to 'public', 'extensions'
as $function$
declare
  my_battalion uuid;
  their_battalion uuid;
  alphabet text := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  bytes bytea;
  i int;
  out_code text := '';
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '42501'; end if;

  select m.battalion_id into my_battalion from public.members m where m.user_id = auth.uid();
  if my_battalion is null or not public.sufra_is_manager(my_battalion) then
    raise exception 'not_manager' using errcode = '42501';
  end if;

  select m.battalion_id into their_battalion from public.members m where m.user_id = p_officer_user;
  if their_battalion is null or their_battalion <> my_battalion then
    raise exception 'not_in_battalion' using errcode = '42501';
  end if;

  bytes := extensions.gen_random_bytes(12);
  for i in 0..11 loop
    out_code := out_code || substr(alphabet, (get_byte(bytes, i) % 32) + 1, 1);
  end loop;

  insert into public.recovery_codes (battalion_id, user_id, code_hash, issued_by, expires_at)
  values (my_battalion, p_officer_user,
          encode(extensions.digest(out_code, 'sha256'), 'hex'),
          auth.uid(), now() + interval '1 hour');

  return out_code;  -- يتعرض للمسؤول مرة واحدة، ومش بيتخزن نصًا في أي مكان
end $function$;

-- ٦) استخدام الكود: من غير تسجيل دخول، بحد، وبحرق
create or replace function public.redeem_recovery_code(p_code text, p_new_password text)
returns void
language plpgsql
security definer
set search_path to 'public', 'extensions'
as $function$
declare
  h text;
  row public.recovery_codes;
  c int;
begin
  if p_code is null or length(replace(p_code, '-', '')) < 12 then
    raise exception 'code_required';
  end if;
  if p_new_password is null or char_length(p_new_password) < 8 then
    raise exception 'password_too_short';
  end if;

  h := encode(extensions.digest(upper(replace(p_code, '-', '')), 'sha256'), 'hex');
  perform pg_advisory_xact_lock(hashtext('redeem:' || h));

  select count(*) into c from public.recovery_redeem_attempts a where a.at > now() - interval '1 hour';
  if c >= 20 then raise exception 'too_many_tries'; end if;
  insert into public.recovery_redeem_attempts(code_hash) values (h);
  delete from public.recovery_redeem_attempts where at < now() - interval '2 days';

  select * into row from public.recovery_codes r where r.code_hash = h for update;
  if row.id is null then raise exception 'code_not_found'; end if;
  if row.used_at is not null then raise exception 'code_used'; end if;
  if row.expires_at < now() then raise exception 'code_expired'; end if;
  if row.attempts >= 5 then raise exception 'code_burned'; end if;

  update public.recovery_codes set used_at = now(), attempts = attempts + 1 where id = row.id;

  update auth.users
     set encrypted_password = extensions.crypt(p_new_password, extensions.gen_salt('bf', 10)),
         updated_at = now()
   where id = row.user_id;
  if not found then raise exception 'user_not_found'; end if;

  -- الجلسات القديمة بتتقطع: اللي معاه توكن مسروق ما يفضلش داخل بكلمة السر القديمة
  delete from auth.refresh_tokens where user_id = row.user_id::text;
end $function$;

-- ٧) الصلاحيات: مفيش نداء من anon على الإصدار، والاستخدام مفتوح للجميع لأنه لازم يشتغل قبل الدخول
revoke all on function public.recover_key(text) from public;
grant execute on function public.recover_key(text) to anon, authenticated;

revoke all on function public.set_security_key(text, integer, text, text, text, integer) from public;
grant execute on function public.set_security_key(text, integer, text, text, text, integer) to authenticated;

revoke all on function public.issue_recovery_code(uuid) from public;
revoke all on function public.issue_recovery_code(uuid) from anon;
grant execute on function public.issue_recovery_code(uuid) to authenticated;

revoke all on function public.redeem_recovery_code(text, text) from public;
grant execute on function public.redeem_recovery_code(text, text) to anon, authenticated;

-- ٨) خطوات معلّقة:
--   • سياسات RLS الحالية على `security_keys` — تتقري الأول، وبعدها تتقفل القراءة المباشرة.
--   • واجهة التطبيق خلصت: `RecoveryCodeView` (كود + كلمة سر جديدة) بدل شاشة السؤال، وقسم إصدار
--     الكود عند المسؤول في شاشة الأعضاء.
