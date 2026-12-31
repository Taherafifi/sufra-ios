-- باب ٤ / الحالة: أي حالة غير `active` تترفض — من غير تسامح مع الفارغ.
--
-- الحالة على القاعدة (قراءة من التجريبي ٢٠٢٦-١٢-٣١، قراءة بس):
--   • `public.members.status`: نوعه `text`، **NOT NULL**، افتراضي `'active'`.
--   • القيد `members_status_chk`: `CHECK (status = ANY (ARRAY['active','discharged']))`.
--   يعني الحالة الفارغة مستحيلة على مستوى الجدول، وأي قيمة غير الاتنين بتترفض من القيد.
--
-- المشكلة اللي الملف ده بيقفلها: `public.sufra_is_manager(uuid)` كانت بتقرا
-- `coalesce(me.status, 'active') = 'active'` — يعني لو الحالة بقت فاضية يوم من الأيام (قيد اتشال،
-- صف جاي من مسار تاني، استيراد)، العضو بيرجع مسؤول بدل ما يترفض. الحارس الحقيقي هو القيد،
-- والملف ده بيشيل التسامح اللي بيداري عليه.
--
-- اللي اتغيّر: `sufra_is_manager` بس — بقت `me.status = 'active'` صريح.
--
-- اللي ما اتغيّرش لأنه **أصلًا صريح** (نص التعريف من القاعدة، مش من الدماغ):
--   • `public.is_manager()`       → `... where user_id = auth.uid() and status = 'active'`
--     (الـ`coalesce` حوالين نتيجة الاستعلام كلها — بترجّع `false` لما مفيش صف — مش حوالين الحالة).
--   • `public.my_role()`          → `... where user_id = auth.uid() and status = 'active'`.
--   • `public.is_usable_member()` → `m.status = 'active'`.
--   • `public.my_battalion()`     → `... where user_id = auth.uid() and status = 'active'`.
--
-- الفحص الشامل اللي اتعمل على التجريبي: كل دوال `public` اللي جسمها فيه `coalesce` جنب `status`
-- اتطلعت — مفيش غير `sufra_is_manager` بتسامح على الحالة. مفيش سياسة RLS بتستخدم
-- `coalesce(status, ...)`.
--
-- مفيش تنفيذ على أي قاعدة بيانات من هنا.

-- الشرط اللي الملف مبني عليه — لو الجدول مختلف، بنفشل بجملة واضحة مش بنسكت.
do $do$
begin
  if not exists (
    select 1 from information_schema.columns
     where table_schema = 'public' and table_name = 'members'
       and column_name = 'status' and is_nullable = 'NO'
  ) then
    raise exception 'members.status مش NOT NULL على القاعدة دي — الملف ده مش للفورم دي';
  end if;
end $do$;

create or replace function public.sufra_is_manager(p_battalion uuid)
returns boolean
language sql
stable
security definer
set search_path = 'public'
as $function$
  -- الحالة صريحة: `active` بس. مفيش `coalesce` — أي حالة تانية (أو فاضية، لو القيد اتشال يوم)
  -- معناها مش مسؤول.
  select exists (
    select 1 from public.members me
     where me.user_id = auth.uid()
       and me.battalion_id = p_battalion
       and me.role in ('owner','deputy')
       and me.status = 'active'
  );
$function$;

-- الرجوع (لو احتاج): إعادة الجسم القديم بالحرف — بس مش قبل ما القيد يرجع مكانه.
--   create or replace function public.sufra_is_manager(p_battalion uuid)
--   returns boolean language sql stable security definer set search_path = 'public'
--   as $old$
--     select exists (
--       select 1 from public.members me
--        where me.user_id = auth.uid()
--          and me.battalion_id = p_battalion
--          and me.role in ('owner','deputy')
--          and coalesce(me.status, 'active') = 'active'
--     );
--   $old$;

-- إثبات بعد التطبيق:
--   • pg_get_functiondef('public.sufra_is_manager(uuid)'::regprocedure) ما فيهوش `coalesce(me.status`
--   • عضو بـ`status = 'discharged'` → `sufra_is_manager(الكتيبة)` بترجّع false (نفس السلوك قبل الملف،
--     لأن `'discharged' = 'active'` كانت false أصلًا — الفرق بيظهر بس لو الحالة بقت NULL)
--   • `update members set status = null` → 23502 (NOT NULL)؛ `status = ''` → 23514 (القيد)
