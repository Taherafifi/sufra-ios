-- بند ٢٤٠ (الجزء اللي على السيرفر) و١٢٦ (سياسة القراءة) — تحقق الصلاحية في الـRPCs.
--
-- **مش مطبّق.** و**مش جاهز للتطبيق قبل قراءة تعريف كل دالة من القاعدة الحية**: مسار قراءة المخطط
-- في Management API قفل قبل ما أقرا أجسام الدوال، وكتابة نسخة من دالة من الذاكرة أخطر من تركها.
-- اللي في الملف ده: المساعد اللي بيتحقق، والسطر اللي بيتحط في أول كل دالة، وقايمة الدوال اللي
-- محتاجة السطر ده. التنفيذ: اقرا `pg_get_functiondef` للدالة، زوّد السطر في أول جسمها، وطبّق.
--
-- القاعدة اللي بيحميها: كل نداء بيغيّر عضوية الكتيبة أو فلوسها لازم يتأكد إن اللي بينادي عضو في
-- نفس الكتيبة وبصلاحية مسؤول. التحقق في التطبيق (WriteGate وcanDecide) بيمنع الغلط، والسيرفر هو
-- اللي بيمنع الإساءة.

create or replace function public.sufra_is_manager(p_battalion uuid)
returns boolean
language sql
stable
security definer
set search_path to 'public'
as $$
  select exists (
    select 1 from public.members me
     where me.user_id = auth.uid()
       and me.battalion_id = p_battalion
       and me.role in ('owner','deputy')
  );
$$;

comment on function public.sufra_is_manager(uuid) is
  'هل اللي بينادي مسؤول (صاحب أو نائب) في الكتيبة دي؟ auth.uid() هو المصدر.';

-- كل دالة تحت محتاجة، في أول جسمها، سطر زي ده (بعد ما تتأكد من اسم عمود الكتيبة):
--
--   if not public.sufra_is_manager(<battalion of the row being changed>) then
--     raise exception 'not_manager' using errcode = '42501';
--   end if;
--
-- ١) discharge_member(p_user, p_name, …)  — فصل عضو: لازم مسؤول، والعضو في نفس الكتيبة.
--    (الجزء بتاع التطبيق خلص في ٢٤٠: قراءة فاشلة بترفض. ده الجزء اللي بيمنع النداء اليدوي.)
-- ٢) create_invite / revoke_invite — نفس الشرط، والدعوة بتخص كتيبة اللي بينادي بس.
-- ٣) decide_payment / cancel_payment — مسؤول، والطلب بتاع كتيبته.
-- ٤) submit_payment — العضو نفسه بس (الطلب باسمه)، مش باسم عضو تاني.
-- ٥) admin_new_code / admin_revoke_code — أدمن المنصة، مش أي مسؤول كتيبة (شرط مختلف: دور المنصة).
-- ٦) save_data_v2 — العضو في الكتيبة اللي بيكتب عليها (لو مش موجود، ده تسريب بين كتائب).
--
-- وسياسة القراءة على `payment_requests` (بند ١٢٦): القراءة لصاحب الطلب ولمسؤولي كتيبته بس.
-- التطبيق بقى بيفلتر (PaymentsEngine.visible)، والسيرفر لازم يفلتر كمان:
--
--   create policy payment_requests_read on public.payment_requests for select
--     using (
--       user_id = auth.uid()
--       or exists (select 1 from public.members me
--                   where me.user_id = auth.uid()
--                     and me.battalion_id = payment_requests.battalion_id
--                     and me.role in ('owner','deputy'))
--     );
--
-- (اسم عمود الكتيبة في `payment_requests` محتاج تأكيد زي الباقي.)
