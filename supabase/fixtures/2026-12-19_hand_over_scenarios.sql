-- سيناريوهات تسليم الميس — **التجريبي بس. ميتنفذش على الإنتاج.**
--
-- الترتيب: نفّذ `2026-12-19_hand_over.sql` الأول (بيعمل الدالة)، وبعدها الملف ده.
--
-- الملف كله جوه transaction وبيعمل rollback في الآخر: مفيش دور بيتغيّر ومفيش مستند بيتكتب.
-- الجلسة بتتقلّد بـ`request.jwt.claims` عشان `auth.uid()` يرجّع اللي إحنا عايزينه.
--
-- **السيناريو السعيد آخر واحد عن قصد:** هو الوحيد اللي بيحفظ المستند، فلو كان في النص كان حرّك
-- النسخة وبقّي باقي السيناريوهات بتشتغل على نسخة قديمة.
--
-- غيّر الست قيم دول بس:
--   <BATTALION_ID>        كتيبة اختبار
--   <OWNER_USER_ID>       صاحب الكتيبة الحالي فيها
--   <DEPUTY_USER_ID>      عضو نشط فيها، مش صاحبها (هو المستلم في السيناريو السعيد)
--   <DISCHARGED_USER_ID>  عضو فيها `status` بتاعه مش 'active'
--   <OUTSIDER_USER_ID>    عضو في كتيبة تانية
--   <OTHER_BATTALION_ID>  كتيبة تانية موجودة، عشان س١١ تجهّز فيها صف تاني لنفس صاحب الكتيبة
--
-- المتوقع مكتوب في كل سطر. أي «طلع» غير المتوقع = السيناريو فشل، والعدّاد بيقوله في الآخر.
--
-- العدد: ١٣ سيناريو و١٥ تحقّق (س٧ب و س٨ب تحقّقين زيادة جوّه س٧ و س٨، و س٩ب سيناريو لوحده).
--
-- **مفيش سيناريو للتزامن** (تسليمين في نفس اللحظة) عن قصد: الملف بيلعب بجلسة واحدة، و`do` واحد
-- مابيقدرش يشغّل معاملتين متوازيتين. اللي بيغطي الحالة دي هو `for update` و`if not found` في
-- الدالة، والفحص النهائي تحت بيقول لو كتيبة بقى فيها أكتر من صاحب.

begin;

do $$
declare
  b          uuid := '<BATTALION_ID>';
  owner_user uuid := '<OWNER_USER_ID>';
  deputy     uuid := '<DEPUTY_USER_ID>';
  gone       uuid := '<DISCHARGED_USER_ID>';
  outsider   uuid := '<OUTSIDER_USER_ID>';
  other_b    uuid := '<OTHER_BATTALION_ID>';

  base        jsonb;
  ver         int;
  got         text;
  newv        int;
  r_owner     text;
  r_deputy    text;
  r_other     text;
  before_roles jsonb;
  after_roles  jsonb;
  changed     int;
  owners      int;
  fails       int := 0;
begin
  select data, version into base, ver from public.battalion_data where battalion_id = b;
  if base is null then
    raise exception 'مفيش مستند للكتيبة %', b;
  end if;
  select jsonb_object_agg(user_id::text, role) into before_roles
    from public.members where battalion_id = b;

  -- ═══ تجهيز س١١: صف تاني لنفس صاحب الكتيبة في كتيبة تانية ═══
  -- عضو واحد ممكن يكون ليه صف في أكتر من كتيبة، وده بالظبط اللي بيسرّب التحديث لو الفلتر على
  -- `user_id` بس. الصف بيتعمل جوه المعاملة وبيتشال مع الـrollback في الآخر.
  begin
    insert into public.members (user_id, battalion_id, role, status, display_name)
    select owner_user, other_b, 'owner', 'active', 'صف تجريبي — س١١'
     where not exists (select 1 from public.members
                        where user_id = owner_user and battalion_id = other_b);
  exception when others then
    raise notice 'س١١ ماقدرتش أجهّز الصف التاني في الكتيبة التانية: %', sqlerrm;
  end;

  -- ═══ س١: التسليم لنفسه ═══
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => owner_user, p_base => ver, p_data => base);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  raise notice 'س١ لنفسه | المتوقع hand_over_self | طلع %', got;
  if got <> 'hand_over_self' then fails := fails + 1; end if;

  -- ═══ س٢: المستلم مش عضو في أي كتيبة ═══
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => gen_random_uuid(), p_base => ver, p_data => base);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  raise notice 'س٢ مستلم مش موجود | المتوقع hand_over_recipient_missing | طلع %', got;
  if got <> 'hand_over_recipient_missing' then fails := fails + 1; end if;

  -- ═══ س٣: المستلم في كتيبة تانية ═══
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => outsider, p_base => ver, p_data => base);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  raise notice 'س٣ مستلم في كتيبة تانية | المتوقع hand_over_recipient_missing | طلع %', got;
  if got <> 'hand_over_recipient_missing' then fails := fails + 1; end if;

  -- ═══ س٤: المستلم حسابه مش نشط ═══
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => gone, p_base => ver, p_data => base);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  raise notice 'س٤ مستلم مفصول | المتوقع hand_over_recipient_inactive | طلع %', got;
  if got <> 'hand_over_recipient_inactive' then fails := fails + 1; end if;

  -- ═══ س٥: اللي بينده نائب مش صاحب الكتيبة ═══
  perform set_config('request.jwt.claims', json_build_object('sub', deputy)::text, true);
  begin
    newv := public.hand_over(p_to => owner_user, p_base => ver, p_data => base);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  select role into r_owner from public.members
   where user_id = owner_user and battalion_id = b;
  raise notice 'س٥ نائب بيسلّم | المتوقع hand_over_caller_not_owner ودور المالك owner | طلع % / %',
    got, r_owner;
  if got <> 'hand_over_caller_not_owner' or r_owner <> 'owner' then fails := fails + 1; end if;

  -- ═══ س٦: من غير جلسة ═══
  perform set_config('request.jwt.claims', '', true);
  begin
    newv := public.hand_over(p_to => deputy, p_base => ver, p_data => base);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  raise notice 'س٦ من غير جلسة | المتوقع hand_over_not_signed_in | طلع %', got;
  if got <> 'hand_over_not_signed_in' then fails := fails + 1; end if;

  -- ═══ س١٠: اللي بيسلّم حسابه مش نشط — الدور owner لوحده مش كفاية ═══
  -- المتوقع: رفض hand_over_caller_inactive، والدور والمستند ما بيتغيّرش
  -- `discharged` هي القيمة الوحيدة غير `active` اللي القيد بيسمح بيها (`members_status_chk`)؛
  -- `inactive` كانت هتفشل على القيد قبل ما أي تحقّق يشتغل.
  update public.members set status = 'discharged'
   where user_id = owner_user and battalion_id = b;
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => deputy, p_base => ver, p_data => base);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  update public.members set status = 'active'
   where user_id = owner_user and battalion_id = b;
  select role into r_owner from public.members
   where user_id = owner_user and battalion_id = b;
  raise notice 'س١٠ اللي بيسلّم مش نشط | المتوقع hand_over_caller_inactive و owner زي ما هو | طلع % / %',
    got, r_owner;
  if got <> 'hand_over_caller_inactive' or r_owner <> 'owner' then fails := fails + 1; end if;

  -- ═══ س٧: نسخة قديمة — الكل أو مفيش ═══
  -- المتوقع: رفض من save_data_v2، والدور **ما بيتغيّرش**، والمستند **ما بيتغيّرش**
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => deputy, p_base => ver - 1, p_data => base);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  select role into r_owner  from public.members
   where user_id = owner_user and battalion_id = b;
  select role into r_deputy from public.members
   where user_id = deputy and battalion_id = b;
  raise notice 'س٧ نسخة قديمة | المتوقع رفض و owner/deputy زي ما هم | طلع % / % / %',
    got, r_owner, r_deputy;
  if got like 'ok:%' or r_owner <> 'owner' or r_deputy <> 'deputy' then fails := fails + 1; end if;

  raise notice 'س٧ب المستند بعد الرفض | المتوقع نسخة % | طلع %', ver,
    (select version from public.battalion_data where battalion_id = b);
  if (select version from public.battalion_data where battalion_id = b) <> ver then
    fails := fails + 1;
  end if;

  -- ═══ س٨: المسار السعيد — آخر واحد، لأنه بيحفظ المستند ═══
  -- المتوقع: بيرجع نسخة أحدث، اللي سلّم بقى **officer** (ضابط عادي، مش نائب — القاعدة اتصحّحت
  -- ٩:٠٦ م)، والمستلم بقى owner
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => deputy, p_base => ver, p_data => base);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  select role into r_owner  from public.members
   where user_id = owner_user and battalion_id = b;
  select role into r_deputy from public.members
   where user_id = deputy and battalion_id = b;
  raise notice 'س٨ المسار السعيد | المتوقع ok و owner→officer و recipient→owner | طلع % / % / %',
    got, r_owner, r_deputy;
  if got not like 'ok:%' or r_owner <> 'officer' or r_deputy <> 'owner' then fails := fails + 1; end if;

  raise notice 'س٨ب المستند بعد التسليم | المتوقع نسخة أحدث من % | طلع %', ver,
    (select version from public.battalion_data where battalion_id = b);
  if (select version from public.battalion_data where battalion_id = b) <= ver then
    fails := fails + 1;
  end if;

  -- ═══ س٩: مفيش حد تاني اتغيّر، وصاحب الكتيبة واحد ═══
  -- المتوقع: صفين بس اتغيّروا (اللي سلّم والمستلم)، ومالك واحد في الكتيبة وهو المستلم
  select jsonb_object_agg(user_id::text, role) into after_roles
    from public.members where battalion_id = b;
  select count(*) into changed
    from jsonb_each_text(after_roles) a
   where a.value is distinct from (before_roles ->> a.key);
  select count(*) into owners from public.members where battalion_id = b and role = 'owner';
  raise notice 'س٩ الأدوار | المتوقع صفين اتغيّروا ومالك واحد | طلع % / %', changed, owners;
  if changed <> 2 or owners <> 1 then fails := fails + 1; end if;

  -- ═══ س٩ب: النواب اللي كانوا قبل التسليم ومش المستلم — لسه نواب، بالاسم ═══
  select count(*) into changed
    from jsonb_each_text(before_roles) a
   where a.value = 'deputy' and a.key <> deputy::text
     and (after_roles ->> a.key) is distinct from 'deputy';
  raise notice 'س٩ب النواب التانيين | المتوقع صفر اتغيّر | طلع %', changed;
  if changed <> 0 then fails := fails + 1; end if;

  -- ═══ س١١: نفس المستخدم في كتيبة تانية — صفه هناك ما بيتغيّرش ═══
  -- المتوقع: الصف التاني لسه owner، واللي اتغيّر في كتيبة التسليم بس
  select role into r_other from public.members
   where user_id = owner_user and battalion_id = other_b;
  raise notice 'س١١ نفس المستخدم في كتيبة تانية | المتوقع owner زي ما هو | طلع %',
    coalesce(r_other, '(مفيش صف)');
  if coalesce(r_other, '') <> 'owner' then fails := fails + 1; end if;

  -- ═══ س١٢: اللي بيسلّم صاحب أكتر من كتيبة — رفض صريح، مش «أول صف» ═══
  -- المتوقع: hand_over_caller_ambiguous، ومفيش دور اتغيّر. المستلم هنا مابيتلمسش أصلًا لأن الرفض
  -- بيحصل قبل أي كتابة.
  begin
    insert into public.members (user_id, battalion_id, role, status, display_name)
    select deputy, other_b, 'owner', 'active', 'صف تجريبي — س١٢'
     where not exists (select 1 from public.members
                        where user_id = deputy and battalion_id = other_b);
  exception when others then
    raise notice 'س١٢ ماقدرتش أجهّز الصف التاني في الكتيبة التانية: %', sqlerrm;
  end;
  perform set_config('request.jwt.claims', json_build_object('sub', deputy)::text, true);
  begin
    newv := public.hand_over(p_to => owner_user, p_base => ver, p_data => base);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  select role into r_owner from public.members
   where user_id = owner_user and battalion_id = b;
  raise notice 'س١٢ صاحب كتيبتين | المتوقع hand_over_caller_ambiguous و owner زي ما هو | طلع % / %',
    got, r_owner;
  if got <> 'hand_over_caller_ambiguous' or r_owner <> 'officer' then fails := fails + 1; end if;

  raise notice '── إجمالي الفشل: % من ١٥ تحقّق ──', fails;
  if fails > 0 then
    raise exception 'فيه % تحقّق فشل', fails;
  end if;
end $$;

rollback;
