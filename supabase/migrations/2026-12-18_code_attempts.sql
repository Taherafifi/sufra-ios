-- بند ٢٣٢ — كود الدعوة بيتجرّب بلا حد.
--
-- **مستند، مش جاهز للتنفيذ.** تعديل جسم `code_kind` و`join_with_code` محتاج تعريفهم الحالي، وأنا مش
-- قادر أقراه. الحد اللي في التطبيق (`CodeAttempts`: ١٠ محاولات في الساعة) بيمنع المحاولة السهلة من
-- التطبيق، ومش بيمنع نداء مباشر على الـRPC.

-- ═══ ١) الجدول ═══
--
-- بيعمل إيه: سجل محاولات، بيتقرا منه العدّاد.
-- إزاي ترجع: `drop table public.code_attempts;` (مفيش بيانات تهم، والجدول جديد).
create table if not exists public.code_attempts (
  id bigserial primary key,
  at timestamptz not null default now(),
  user_id uuid
);

create index if not exists code_attempts_at on public.code_attempts (at);

alter table public.code_attempts enable row level security;
-- مفيش policy: بيتكتب ويتقرا من الدوال بس.

-- ═══ ٢) السطر في أول كل دالة ═══
--
-- في `code_kind` و`join_with_code`: اقرا الجسم الحالي، حط السطر ده في أوله، وبعدها `create or
-- replace` بالجسم القديم + السطر.
--
-- الأثر: بعد ٢٠ محاولة في الساعة من نفس الحساب، النداء بيرجع `too_many_tries` بدل ما يجرّب.
-- إزاي ترجع: شيل السطر ونفّذ `create or replace` بالجسم القديم (احفظه قبل التعديل).
--
--   declare c int;
--   begin
--     select count(*) into c from public.code_attempts a
--       where a.at > now() - interval '1 hour'
--         and coalesce(a.user_id, '00000000-0000-0000-0000-000000000000'::uuid)
--             = coalesce(auth.uid(), '00000000-0000-0000-0000-000000000000'::uuid);
--     if c >= 20 then raise exception 'too_many_tries'; end if;
--     insert into public.code_attempts(user_id) values (auth.uid());
--     delete from public.code_attempts where at < now() - interval '2 days';
--
-- والتطبيق بيعرض `too_many_tries` زي رسالة العدّاد المحلي.
--
-- ملاحظة: المفتاح `auth.uid()`، والكود بيتجرّب قبل الدخول كمان (signup) وساعتها uid فاضي، فكل
-- الزوار الغير مسجلين بيتشاركوا نفس العدّاد. لو عايز حد لكل IP، ده محتاج هيدر الـIP من الحافة —
-- قرار تاني (وحدة القياس)، ومش هخمّنه.
