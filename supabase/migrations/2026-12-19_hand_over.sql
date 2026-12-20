-- تسليم الميس — الدالة الوحيدة اللي بتنقل المسؤولية.
--
-- **التجريبي بس. ميتنفذش على الإنتاج قبل ما الـ١٢ سيناريو (١٤ تحقّق) في
-- `supabase/fixtures/2026-12-19_hand_over_scenarios.sql` يعدّوا هناك.**
--
-- القاعدة (قرار طاهر، متصحّحة ٩:٠٦ م): التسليم فوري من غير قبول من المستلم، والمستلم لازم حسابه
-- نشط، **واللي بيسلّم كمان لازم حسابه نشط** (دوره `owner` مش كفاية)، واللي سلّم يبقى **ضابط
-- عادي**، والنواب الموجودين بيفضلوا نواب زي ما هما، والكل أو مفيش.
--
-- «الكل أو مفيش» هنا ضمان مش نية: نقل الدور وحفظ المستند في **معاملة واحدة**. الترتيب مقصود —
-- الحفظ الأول (واللي سلّم لسه `owner`، فحراسة `save_data_v2` بتعدّيه)، ونقل الدور بعده. أي رفض من
-- الحفظ بيرجّع كل حاجة، ومفيش لحظة يكون فيها الدور اتنقل والمستند ما اتحفظش.
--
-- مفيش trigger ومفيش job: الدالة دي **بتتنادى من التطبيق بس** عن طريق RPC
-- (`POST /rest/v1/rpc/hand_over` في `Sufra/AppModelDoc.swift`). مفيش حاجة جوه القاعدة بتناديها،
-- فمفيش تسليم بيحصل من غير ما حد يدوس في التطبيق، ومفيش نقل دور بيحصل لوحده.
--
-- الرجوع (rollback) — واللي بيتوقّع منه غلط: `drop function if exists public.hand_over(uuid, integer, jsonb);`
-- بيمسح الدالة وبس. مفيش جدول اتغيّر ومفيش صفوف اتكتبت (نقل الدور بيحصل جوّه الدالة)، فالقاعدة
-- بترجع زي ما كانت — **بس التطبيق مابيرجعش** لسلوكه القديم: التطبيق بينادي الـRPC دي وبيعتمد
-- عليها، ولو مش موجودة النداء بيرجع 404 والتسليم **بيقف خالص** (والمستند ما بيتحفظش كمان، لأن
-- الحفظ جوّه نفس النداء). يعني مسح الدالة بيوقف التسليم، مابيرجّعهوش لتسليم الفلوس والعهدة بس.
-- اللي عايز يرجّع السلوك القديم لازم يرجّع كمان نسخة التطبيق اللي كانت بتدفع المستند لوحده.

create or replace function public.hand_over(p_to uuid, p_base integer, p_data jsonb)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  my_battalion uuid;
  my_role      text;
  my_status    text;
  my_owner_rows integer;
  to_role      text;
  to_status    text;
  to_battalion uuid;
  new_version  integer;
begin
  -- ١) مين بينده
  if auth.uid() is null then
    raise exception 'hand_over_not_signed_in';
  end if;
  if p_to = auth.uid() then
    raise exception 'hand_over_self';
  end if;

  -- صف اللي بيسلّم: `user_id = auth.uid() and role = 'owner'`.
  --
  -- `members_user_id_key` قيد unique على `(user_id)`، يعني الحساب مالوش أكتر من صف واحد في
  -- الجدول كله — فالحساب ما ينفعش يكون عضو في كتيبتين، و`role = 'owner'` زيادة تأكيد مش شرط
  -- لتمييز صف من صفوف. وفرع التعدد تحت حماية دفاعية: لو القيد اتشال يوم، النداء بيرفض بالاسم
  -- بدل ما ياخد أول صف بالترتيب وياخد قرار مش قراره.
  select count(*) into my_owner_rows
    from public.members m
   where m.user_id = auth.uid() and m.role = 'owner';
  if my_owner_rows > 1 then
    raise exception 'hand_over_caller_ambiguous';
  end if;

  -- `for update`: صف اللي بيسلّم مقفول لحد آخر المعاملة، فتسليمين في نفس اللحظة من نفس الحساب
  -- بيتنفذوا واحد ورا التاني، والتاني بيقع على فحص النسخة (`save_data_v2`) ومابينقلش الدور تاني.
  select m.battalion_id, m.role, m.status
    into my_battalion, my_role, my_status
    from public.members m
   where m.user_id = auth.uid() and m.role = 'owner'
   for update;

  -- صاحب الكتيبة بس. النائب بيفصل ويشيل، بس ما بيسلّمش الكتيبة.
  if my_battalion is null or my_role is distinct from 'owner' then
    raise exception 'hand_over_caller_not_owner';
  end if;

  -- ونشاط اللي بيسلّم نفسه: الحساب الموقوف/المفصول بيحتفظ بدوره القديم، فدور `owner` لوحده مش
  -- دليل إنه لسه ماسك الكتيبة. `is distinct from 'active'` مش `coalesce(..., 'active')`: الفحص
  -- صريح على القيمة، فلو العمود وصل nil بأي طريق الحساب يبقى مش نشط ومش يعدّي.
  if my_status is distinct from 'active' then
    raise exception 'hand_over_caller_inactive';
  end if;

  -- ٢) المستلم: موجود، في نفس الكتيبة، وحسابه نشط
  -- `for update` هنا مش تزيين: من غير القفل، الصف ممكن يتشال (فصل/خروج من الكتيبة) بين الفحص
  -- والتحديث، فالتحديث بيصيب صفر صفوف، واللي سلّم يبقى `officer` والكتيبة تخلص **من غير صاحب**.
  -- القفل بيخلي الحذف يستنى لحد ما المعاملة دي تخلص.
  --
  -- (`order by` بيفضّل صف كتيبة اللي بينده لو الحساب بقى له أكتر من صف يوم — القيد بيمنعها،
  -- والترتيب سطر دفاعي بسيط.)
  select m.role, m.status, m.battalion_id
    into to_role, to_status, to_battalion
    from public.members m
   where m.user_id = p_to
   -- صف الكتيبة اللي بنسلّم فيها الأول لو المستخدم عضو في أكتر من كتيبة، وبعده أي صف تاني
   -- (عشان «مش في الكتيبة» تفضل ليها نفس الرسالة)
   order by (m.battalion_id = my_battalion) desc, m.battalion_id
   limit 1
   for update;

  if to_battalion is null or to_battalion <> my_battalion then
    raise exception 'hand_over_recipient_missing';
  end if;

  -- صريح على `status`، مش مستنتج من الدور: الحساب المفصول بيحتفظ بدوره القديم، فلو الفحص كان على
  -- الدور كان هيعدّي. و`is distinct from 'active'` زي فحص اللي بيسلّم بالحرف.
  if to_status is distinct from 'active' then
    raise exception 'hand_over_recipient_inactive';
  end if;

  -- ٣) المستند الأول — ولسه الدور مع اللي بيسلّم
  new_version := public.save_data_v2(p_base => p_base, p_data => p_data);

  -- ٤) وبعدين الدور: اللي سلّم يبقى ضابط عادي (مش نائب)، والمستلم يبقى owner، والنواب اللي
  --    كانوا قبل التسليم زي ما هما. تحديثين بس — مفيش update بيمسّ أي صف تالت، فاللي مش اللي
  --    سلّم ولا المستلم ما بيتغيّرش أصلاً.
  --
  --    والكتيبة محصورة بالاسم في الاتنين كمان (`and battalion_id = my_battalion`). القيد
  --    `members_user_id_key` على `(user_id)` بيمنع أصلًا إن يكون للحساب صف في كتيبة تانية، فالشرط
  --    دفاعي مش إصلاح لحالة بتحصل — بس لو القيد اتشال يوم، الكتابة تفضل محصورة في الكتيبة اللي
  --    اتنادى عليها التسليم.
  update public.members set role = 'officer'
   where user_id = auth.uid() and battalion_id = my_battalion;
  if not found then
    raise exception 'hand_over_caller_not_owner';
  end if;

  update public.members set role = 'owner'
   where user_id = p_to and battalion_id = my_battalion;
  if not found then
    raise exception 'hand_over_recipient_missing';
  end if;

  return new_version;
end;
$$;

-- نفس قاعدة الصلاحيات اللي على باقي الدوال: مفيش تنفيذ للـanon، والتنفيذ للمستخدم المسجّل بس.
-- `revoke ... from public` لوحدها **مش كفاية**: Supabase بتدي EXECUTE لـanon وauthenticated
-- تلقائيًا على أي دالة جديدة، فلازم الـrevoke يكون منهم بالاسم.
revoke all on function public.hand_over(uuid, integer, jsonb) from public;
revoke all on function public.hand_over(uuid, integer, jsonb) from anon;
grant execute on function public.hand_over(uuid, integer, jsonb) to authenticated;

-- ── التحقق بعد التنفيذ ──
-- ١) الدالة موجودة ومعاها الصلاحيات الصح:
--   select proname, prosecdef from pg_proc where proname = 'hand_over';
--   select has_function_privilege('anon', 'public.hand_over(uuid,integer,jsonb)', 'execute');          -- false
--   select has_function_privilege('authenticated', 'public.hand_over(uuid,integer,jsonb)', 'execute'); -- true
-- ٢) صاحب الكتيبة واحد بس في كل كتيبة بعد أي تسليم:
--   select battalion_id, count(*) from public.members where role = 'owner' group by 1 having count(*) > 1;
