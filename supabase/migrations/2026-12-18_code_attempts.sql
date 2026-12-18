-- بند ٢٣٢ — كود الدعوة بيتجرّب بلا حد.
--
-- **مش مطبّق.** محتاج قراءة تعريف `code_kind` و`join_with_code` من القاعدة الحية الأول (مسار قراءة
-- المخطط في Management API قفل)، وتأكيد اسم عمود الكتيبة.
--
-- الحد اللي في التطبيق (`CodeAttempts`: ١٠ محاولات في الساعة) بيمنع المحاولة السهلة من التطبيق،
-- ومش بيمنع أي حد بينادي الـRPC مباشرة. الحد الحقيقي لازم يبقى هنا.

create table if not exists public.code_attempts (
  id bigserial primary key,
  at timestamptz not null default now(),
  ip text,
  user_id uuid
);

create index if not exists code_attempts_at on public.code_attempts (at);

-- في أول جسم `code_kind` و`join_with_code`:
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
-- والتطبيق بيعرض رسالة `too_many_tries` زي رسالة العدّاد المحلي.
--
-- ملاحظة: المفتاح هنا `auth.uid()` لأن الكود بيتجرّب قبل الدخول كمان (signup)، وساعتها uid فاضي.
-- لو عايز حد لكل IP كمان، ده محتاج هيدر الـIP من الحافة، وده قرار تاني (وحدة القياس).
