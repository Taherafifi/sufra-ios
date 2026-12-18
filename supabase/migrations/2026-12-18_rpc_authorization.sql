-- بند ٢٤٠ (الجانب اللي على السيرفر) و١٢٦ (سياسة القراءة) — تحقق الصلاحية في الـRPCs.
--
-- **مستند، مش جاهز للتنفيذ.** السبب واحد: تعديل جسم دالة موجود محتاج تعريفها الحالي، وأنا مش قادر
-- أقراه (مسار SQL في Management API بيرجع 404 عندي). كتابة نسخة من دالة من الذاكرة أخطر من تركها.
-- اللي في الملف ده كامل من ناحية «إيه اللي يتعمل وإزاي يرجع»، وناقص منه الجسم الحالي للدوال.
--
-- القاعدة: الحارس في التطبيق (`WriteGate`) بيمنع الغلط، والسيرفر هو اللي بيمنع الإساءة. الحارس في
-- التطبيق اتكتب واتستّر؛ الجزء ده اللي بيمنع نداء يدوي بـanon أو بتوكن عضو عادي.

-- ═══ ١) المساعد ═══
--
-- بيعمل إيه: دالة تقول هل اللي بينادي مسؤول في كتيبة معيّنة، والمصدر `auth.uid()` و`members`.
-- إزاي ترجع: `drop function public.sufra_is_manager(uuid);`
-- ملاحظة: موجودة كمان في `2026-12-18_recovery_codes.sql`. لو التنين هيتنفذوا، نفّذ واحد فيهم بس
-- أو سيب التعريف زي ما هو (نفس الجسم).
create or replace function public.sufra_is_manager(p_battalion uuid)
returns boolean
language sql
stable
security definer
set search_path to 'public'
as $$
  -- ⚠ القيم دي لازم تتطابق مع `members.role` الحقيقي.
  select exists (
    select 1 from public.members me
     where me.user_id = auth.uid()
       and me.battalion_id = p_battalion
       and me.role in ('owner', 'deputy')
  );
$$;

revoke all on function public.sufra_is_manager(uuid) from public;
grant execute on function public.sufra_is_manager(uuid) to authenticated;

-- ═══ ٢) سطر واحد جوه كل دالة ═══
--
-- لكل دالة تحت: اقرا تعريفها الحالي (`select pg_get_functiondef('public.<name>'::regproc);`)، وحط
-- السطر في أول جسمها **بعد** أي فحص هوية موجود، وبعدها `create or replace` بالجسم القديم + السطر.
--
-- إزاي ترجع: شيل السطر ونفّذ `create or replace` بالجسم القديم اللي كنت قاريه (احفظه قبل التعديل).

-- ٢أ) discharge_member — فصل عضو
--     الشرط: مسؤول في كتيبة العضو المستهدف، والعضو في نفس الكتيبة.
--     الأثر: عضو عادي ما يقدرش يفصل حد حتى لو عنده توكن. الحالة الوحيدة اللي بتمنعها: نداء يدوي.
--     ⚠ اسم عمود الكتيبة في العضو المستهدف: `members.battalion_id` (اتأكد).
--
--   declare target_battalion uuid;
--   ...
--   select m.battalion_id into target_battalion from public.members m where m.user_id = p_user;
--   if target_battalion is null or not public.sufra_is_manager(target_battalion) then
--     raise exception 'not_manager' using errcode = '42501';
--   end if;

-- ٢ب) create_invite / revoke_invite — دعوات
--     الشرط: مسؤول في الكتيبة اللي الدعوة بتخصها.
--     الأثر: عضو عادي ما يقدرش يعمل ولا يلغي دعوة.
--     إزاي ترجع: شيل السطر.
--
--   declare my_battalion uuid;
--   begin
--     select m.battalion_id into my_battalion from public.members m where m.user_id = auth.uid();
--     if my_battalion is null or not public.sufra_is_manager(my_battalion) then
--       raise exception 'not_manager' using errcode = '42501';
--     end if;

-- ٢ج) decide_payment / cancel_payment — قرارات السداد
--     الشرط: مسؤول في كتيبة الطلب.
--     الأثر: ضابط عادي ما يقدرش يوافق أو يرفض أو يلغي طلب زميله.
--     إزاي ترجع: شيل السطر.
--
--   if not public.sufra_is_manager((select r.battalion_id from public.payment_requests r
--                                    where r.id = p_id)) then
--     raise exception 'not_manager' using errcode = '42501';
--   end if;

-- ٢د) submit_payment — إرسال طلب
--     الشرط: الصف اللي بيتكتب لازم `user_id = auth.uid()`.
--     الأثر: مفيش طلب باسم حد تاني. الطلب باسمك ما بيتغيرش.
--     إزاي ترجع: شيل السطر.
--     ⚠ التوقيع اللي التطبيق بيبعته (`p_amount, p_note, p_proof, p_key`) مفيهوش باراميتر مستخدم،
--       يعني `user_id` بيتحدد جوه الدالة. اقرا التعريف: لو مكتوب `auth.uid()` خلاص، الحارس موجود
--       ومش محتاج سطر. لو بياخد مستخدم من أي مكان تاني، الحارس ده اللي يمنعه.
--
--   if p_user is not null and p_user <> auth.uid() then
--     raise exception 'not_your_request' using errcode = '42501';
--   end if;

-- ٢هـ) save_data_v2 — حفظ المستند
--     الشرط: اللي بيحفظ عضو في الكتيبة اللي بيكتب عليها.
--     الأثر: توكن عضو في كتيبة ما يقدرش يكتب على مستند كتيبة تانية (تسريب بين كتائب).
--     إزاي ترجع: شيل السطر.
--
--   if not exists (select 1 from public.members m
--                   where m.user_id = auth.uid()
--                     and m.battalion_id = (select b.battalion_id from public.battalion_data b
--                                            where b.id = p_id)) then
--     raise exception 'not_in_battalion' using errcode = '42501';
--   end if;

-- ٢و) admin_new_code / admin_revoke_code — أكواد المنصة
--     الشرط: أدمن المنصة، مش مسؤول كتيبة. ده شرط مختلف ومصدره `is_admin()` الموجودة.
--     الأثر: مسؤول كتيبة ما يقدرش يعمل كود كتيبة جديدة.
--     إزاي ترجع: شيل السطر.
--
--   if not coalesce(public.is_admin(), false) then
--     raise exception 'not_admin' using errcode = '42501';
--   end if;

-- ═══ ٣) قراءة طلبات السداد (بند ١٢٦) ═══
--
-- بيعمل إيه: سياسة قراءة بتخلي الضابط يشوف طلباته، ومسؤولي كتيبته يشوفوا طلبات الكتيبة.
-- الأثر: الضابط ما بقاش يشوف طلبات زمايله. التطبيق بقى بيفلتر كمان (`PaymentsEngine.visible`)،
--   وده اللي بيمنع النداء المباشر.
-- إزاي ترجع: `drop policy if exists payment_requests_read on public.payment_requests;`
--   (لو كانت فيه سياسة قبل كده، احفظ تعريفها من `pg_policies` قبل التنفيذ.)
--
--   create policy payment_requests_read on public.payment_requests for select
--     using (
--       user_id = auth.uid()
--       or exists (select 1 from public.members me
--                   where me.user_id = auth.uid()
--                     and me.battalion_id = payment_requests.battalion_id
--                     and me.role in ('owner','deputy'))
--     );
