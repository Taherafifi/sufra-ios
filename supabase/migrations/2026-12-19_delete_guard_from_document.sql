-- حارس الحذف من المستند الحي — **تصميم، ميتنفذش قبل موافقة طاهر.**
--
-- المشكلة في النسخة اللي على الاستيجينج: بتقرا الرصيد من `officer_snapshots`، والتطبيق ما بيحدّثوش.
-- فكل عضو جديد مالوش لقطة → الحارس بيمنع حذفه، والمشكلة الحقيقية (الرصيد) مستخبية ورا منع عام.
-- وكمان الدالة الحالية فيها `delete from public.officer_snapshots`، وده بيمسح بيانات الضابط اللي
-- طاهر عايزها تفضل مقروءة باسمه. **السطر ده بيتشال في التصميم ده.**
--
-- ═══ القاعدة اللي الحارس بيمشي عليها ═══
--
-- الحارس **مابيحسبش فلوس**. السبب: الرقم اللي التطبيق بيطبعه (`BalanceEngine.accounts().standing`)
-- بيتكوّن من: أكله + ضيوفه + نصيبه من المدعوم + النثريات + الغاز + الموزّع من الهالك + المرحّل +
-- المستحق − اللي دفعه − أساسي الميس، ومقفول لو فيه تسوية مدفوعة. نسخة من الحساب ده في SQL هتختلف
-- عن المحرك مع أول تعديل في قواعده، والاختلاف في رقم فلوس أسوأ من مفيش رقم.
--
-- فالحارس بيسأل سؤال واحد: **حساب الضابط مقفول بتسوية مدفوعة؟** ده نفس السؤال اللي المحرك بيسأله
-- (`SettleEngine.closedByPaidSettle`: `settle[].o == officer && settle[].paid`)، ومحتاج قراءة وجود
-- مش حساب.
--
--   • مفيش حركة عليه خالص → مسموح (مفيش حاجة تضيع)
--   • فيه تسوية مدفوعة → مسموح (حسابه مقفول)
--   • غير كده → مرفوض: «حسابه ما اتسوّاش» — سواء عليه أو له، لأن فصله بيضيّع الرقم في الاتجاهين

create or replace function public.officer_account_state(p_battalion uuid, p_user uuid)
returns text
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  doc jsonb;
  my_ref text;
  my_name text;
  on_roll boolean;
  closed boolean;
  moved boolean;
begin
  select m.officer_ref, m.display_name into my_ref, my_name
    from public.members m
   where m.user_id = p_user
     and m.battalion_id = p_battalion
   limit 1;

  -- مش عضو في الكتيبة دي: مفيش حاجة نحميها
  if my_ref is null and my_name is null then
    return 'not_member';
  end if;

  select d.data into doc from public.battalion_data d
   where d.battalion_id = p_battalion limit 1;
  if doc is null then
    return 'no_document';
  end if;

  -- صفّه في الجدول: بالمعرّف اللي على حسابه، وإلا بالاسم (زي ما التطبيق بيعمل في
  -- `OfficerEngine.officerID`)
  select exists (
    select 1 from jsonb_array_elements(coalesce(doc->'officers', '[]'::jsonb)) o
     where (coalesce(my_ref, '') <> '' and coalesce(o->>'id', '') = my_ref)
        or (coalesce(my_ref, '') = '' and btrim(coalesce(o->>'name', '')) = btrim(coalesce(my_name, '')))
  ) into on_roll;

  if not on_roll then
    return 'not_on_roll';
  end if;

  select exists (
    select 1 from jsonb_array_elements(coalesce(doc->'settle', '[]'::jsonb)) s
     where (coalesce(s->>'o', '') = coalesce(my_ref, ''))
       and coalesce((s->>'paid')::boolean, false)
  ) into closed;

  if closed then
    return 'closed';
  end if;

  -- أي حركة مالية عليه: وجبة أكلها، دفعة، عهدة، مرحّل، مستحق
  select
       exists (select 1 from jsonb_array_elements(coalesce(doc->'meals', '[]'::jsonb)) m
                where coalesce(m->'eaters', '[]'::jsonb) @> to_jsonb(coalesce(my_ref, '')))
    or exists (select 1 from jsonb_array_elements(coalesce(doc->'pays', '[]'::jsonb)) p
                where coalesce(p->>'o', '') = coalesce(my_ref, ''))
    or exists (select 1 from jsonb_array_elements(coalesce(doc->'cl', '[]'::jsonb)) c
                where btrim(coalesce(c->>'who', '')) = btrim(coalesce(my_name, '')))
    or exists (select 1 from jsonb_array_elements(coalesce(doc->'odue', '[]'::jsonb)) u
                where coalesce(u->>'o', '') = coalesce(my_ref, ''))
    or (coalesce(doc->'open', '{}'::jsonb) ? coalesce(my_ref, ''))
    into moved;

  if moved then
    return 'open';
  end if;

  return 'no_movement';
end $function$;

comment on function public.officer_account_state(uuid, uuid) is
  'حالة حساب عضو قبل فصله: not_member / not_on_roll / no_document / closed / open / no_movement. '
  'بتقرا من مستند الكتيبة الحي، مش من officer_snapshots.';

revoke all on function public.officer_account_state(uuid, uuid) from public;
grant execute on function public.officer_account_state(uuid, uuid) to authenticated;

-- ═══ الاستخدام في الحارس (بعد الموافقة) ═══
--
-- في `remove_member`، قبل أي كتابة:
--
--   if public.officer_account_state(v_b, p_user) = 'open' then
--     raise exception 'account_not_settled' using errcode = '42501';
--   end if;
--
-- و**بيتشال** السطر `delete from public.officer_snapshots where user_id = p_user;` — بيانات الضابط
-- تفضل مقروءة باسمه، وده قرار طاهر.
--
-- التطبيق بيترجم `account_not_settled` لرسالة عربي في `teamMessage`.

-- ═══ اللي التصميم ده **مش** بيعمله ═══
--
-- مابيقولش عليه ولا له. عشان الرسالة تفرّق بين «عليه ٥٠٠» و«ليه ٤٠٠»، محتاجين نسخة من
-- `BalanceEngine` في SQL — بند لوحده، وتكلفته إن الرقم لازم يفضل مطابق للمحرك للأبد.
-- القرار: الرسالة واحدة («حسابه ما اتسوّاش، اعمل تصفية الأول») والفرق يظهر في شاشة الضابط.
