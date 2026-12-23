-- سيناريوهات تسليم الميس — **التجريبي بس. ميتنفذش على الإنتاج.**
--
-- العقد الجديد (قرار الناظر): **push هو اللي بيكتب المستند، و`hand_over` بيحرّك الدور بس.**
-- يعني:
--   • المستند (و`version` و`updated_at` و`updated_by` والختم) بيتكتبوا في خطوة push، مش في الـRPC.
--   • الـRPC مابيلمسش `battalion_data` خالص — لا قراءة-كتابة ولا تحديث نسخة.
--   • الرفض = صفر تغيير في المستند وصفر تغيير في الأدوار.
--   • `p_data` في توقيع الـRPC بقت معامل مهمَل: التطبيق لسه بيبعته، والسيرفر مابيقراهوش.
--
-- الترتيب مقصود: كل الرفض الأول (ومفيش حاجة اتكتبت)، وبعده **س٠ push** (الكتابة الوحيدة)،
-- وبعده **س٨ التسليم** (الدور بس)، وبعده س٩/س٩ب/س١١ (قراءة).
--
-- الملف كله جوّه transaction وبيعمل rollback في الآخر: مفيش دور بيتغيّر ومفيش مستند بيتكتب.
-- الجلسة بتتقلّد بـ`request.jwt.claims` عشان `auth.uid()` يرجّع اللي إحنا عايزينه.
--
-- غيّر الخمس قيم دول بس:
--   <BATTALION_ID>        كتيبة اختبار
--   <OWNER_USER_ID>       صاحب الكتيبة الحالي فيها
--   <DEPUTY_USER_ID>      عضو نشط فيها، مش صاحبها (هو المستلم في السيناريو السعيد)
--   <DISCHARGED_USER_ID>  عضو فيها `status` بتاعه مش 'active'
--   <OUTSIDER_USER_ID>    عضو في كتيبة تانية
--
-- العدد: **١١ سيناريو و١٦ تحقّق**. أي «طلع» غير المتوقع = السيناريو فشل.
--
-- **مفيش سيناريو للتزامن** (تسليمين في نفس اللحظة) عن قصد: الملف بيلعب بجلسة واحدة، و`do` واحد
-- مابيقدرش يشغّل معاملتين متوازيتين. اللي بيغطي الحالة دي هو `for update` و`if not found` في
-- الدالة، والفحص النهائي تحت بيقول لو كتيبة بقى فيها أكتر من صاحب.

-- **مفيش سيناريو لـ`hand_over_caller_ambiguous`** لأن `members_user_id_key` (unique على `user_id`)
-- بيمنع الحالة أصلًا — س١١ بتتأكد من القيد. لو القيد اتشال يوم، الفرع يبقى محتاج سيناريو.

begin;

do $$
declare
  b          uuid := '<BATTALION_ID>';
  owner_user uuid := '<OWNER_USER_ID>';
  deputy     uuid := '<DEPUTY_USER_ID>';
  gone       uuid := '<DISCHARGED_USER_ID>';
  outsider   uuid := '<OUTSIDER_USER_ID>';

  base        jsonb;
  ver         int;
  got         text;
  newv        int;
  r_owner     text;
  r_deputy    text;
  before_roles jsonb;
  after_roles  jsonb;
  changed     int;
  owners      int;
  fails       int := 0;

  md5_0       text;
  v_push      int;
  md5_push    text;
  upd_push    timestamptz;
  by_push     uuid;
  hand_push   jsonb;
begin
  select data, version into base, ver from public.battalion_data where battalion_id = b;
  if base is null then
    raise exception 'مفيش مستند للكتيبة %', b;
  end if;
  select md5(data::text) into md5_0 from public.battalion_data where battalion_id = b;
  select jsonb_object_agg(user_id::text, role) into before_roles
    from public.members where battalion_id = b;

  -- ═══ س١: التسليم لنفسه ═══
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => owner_user, p_base => ver);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  raise notice 'س١ لنفسه | المتوقع hand_over_self | طلع %', got;
  if got <> 'hand_over_self' then fails := fails + 1; end if;

  -- ═══ س٢: المستلم مش عضو في أي كتيبة ═══
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => gen_random_uuid(), p_base => ver);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  raise notice 'س٢ مستلم مش موجود | المتوقع hand_over_recipient_missing | طلع %', got;
  if got <> 'hand_over_recipient_missing' then fails := fails + 1; end if;

  -- ═══ س٣: المستلم في كتيبة تانية ═══
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => outsider, p_base => ver);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  raise notice 'س٣ مستلم في كتيبة تانية | المتوقع hand_over_recipient_missing | طلع %', got;
  if got <> 'hand_over_recipient_missing' then fails := fails + 1; end if;

  -- ═══ س٤: المستلم حسابه مش نشط ═══
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => gone, p_base => ver);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  raise notice 'س٤ مستلم مفصول | المتوقع hand_over_recipient_inactive | طلع %', got;
  if got <> 'hand_over_recipient_inactive' then fails := fails + 1; end if;

  -- ═══ س٥: اللي بينده نائب مش صاحب الكتيبة ═══
  perform set_config('request.jwt.claims', json_build_object('sub', deputy)::text, true);
  begin
    newv := public.hand_over(p_to => owner_user, p_base => ver);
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
    newv := public.hand_over(p_to => deputy, p_base => ver);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  raise notice 'س٦ من غير جلسة | المتوقع hand_over_not_signed_in | طلع %', got;
  if got <> 'hand_over_not_signed_in' then fails := fails + 1; end if;

  -- ═══ س١٠: اللي بيسلّم حسابه مش نشط ═══
  -- `discharged` هي القيمة الوحيدة غير `active` اللي القيد بيسمح بيها (`members_status_chk`).
  update public.members set status = 'discharged'
   where user_id = owner_user and battalion_id = b;
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => deputy, p_base => ver);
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

  -- ═══ س٧: نسخة قديمة — الرفض قبل أي تحديث دور ═══
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => deputy, p_base => ver - 1);
    got := 'ok:' || newv;
  exception when others then got := sqlerrm;
  end;
  select role into r_owner  from public.members
   where user_id = owner_user and battalion_id = b;
  select role into r_deputy from public.members
   where user_id = deputy and battalion_id = b;
  raise notice 'س٧ نسخة قديمة | المتوقع version_conflict و owner/deputy زي ما هم | طلع % / % / %',
    got, r_owner, r_deputy;
  if got <> 'version_conflict' or r_owner <> 'owner' or r_deputy <> 'deputy' then fails := fails + 1; end if;

  -- ═══ س٧ب: المستند بعد كل الرفض — نفس النسخة ونفس البصمة ═══
  raise notice 'س٧ب المستند بعد الرفض | المتوقع نسخة % و md5 % | طلع % / %', ver, md5_0,
    (select version from public.battalion_data where battalion_id = b),
    (select md5(data::text) from public.battalion_data where battalion_id = b);
  if (select version from public.battalion_data where battalion_id = b) <> ver
     or (select md5(data::text) from public.battalion_data where battalion_id = b) <> md5_0 then
    fails := fails + 1;
  end if;

  -- ═══ س٠: push — الكتابة الوحيدة (اللي التطبيق بيعملها: data + version+1 + updated_at + updated_by) ═══
  update public.battalion_data
     set data = jsonb_set(coalesce(data, '{}'::jsonb), '{hand}',
                  coalesce(data->'hand', '[]'::jsonb) || jsonb_build_array(
                    jsonb_build_object('to', deputy::text, 'from', owner_user::text,
                                       'at', (extract(epoch from now()) * 1000)::bigint)), true),
         version = version + 1,
         updated_at = now(),
         updated_by = auth.uid()
   where battalion_id = b and version = ver;
  select version, md5(data::text), updated_at, updated_by, data->'hand'
    into v_push, md5_push, upd_push, by_push, hand_push
    from public.battalion_data where battalion_id = b;
  raise notice 'س٠ push | المتوقع نسخة % ومستند متغيّر | طلع % / %',
    ver + 1, v_push, case when md5_push <> md5_0 then 'md5 اتغيّر' else 'md5 زي ما هو' end;
  if v_push <> ver + 1 or md5_push = md5_0 then fails := fails + 1; end if;

  -- ═══ س٨: المسار السعيد — الدور بس. و`p_data` بيتبعت بالقصد ومهمَل ═══
  perform set_config('request.jwt.claims', json_build_object('sub', owner_user)::text, true);
  begin
    newv := public.hand_over(p_to => deputy, p_base => v_push,
                             p_data => jsonb_build_object('ignored', true));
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

  -- ═══ س٨ب: الـRPC ماغيّرش النسخة (المستند مش بتاعه) ═══
  raise notice 'س٨ب النسخة بعد الـRPC | المتوقع % زي ما push سابها | طلع %', v_push,
    (select version from public.battalion_data where battalion_id = b);
  if (select version from public.battalion_data where battalion_id = b) <> v_push then
    fails := fails + 1;
  end if;

  -- ═══ س٨ج: المستند والختم وupdated_at/updated_by زي ما push سابهم، و`p_data` ما اتكتبش ═══
  raise notice 'س٨ج المستند بعد الـRPC | المتوقع نفس md5 ونفس الختم | طلع % / %',
    (select md5(data::text) = md5_push from public.battalion_data where battalion_id = b),
    (select (data->'hand') is not distinct from hand_push from public.battalion_data where battalion_id = b);
  if (select md5(data::text) from public.battalion_data where battalion_id = b) <> md5_push
     or (select (data->'hand') is distinct from hand_push from public.battalion_data where battalion_id = b)
     or (select (updated_at, updated_by) is distinct from (upd_push, by_push)
           from public.battalion_data where battalion_id = b) then
    fails := fails + 1;
  end if;

  -- ═══ س٩: مفيش حد تاني اتغيّر، وصاحب الكتيبة واحد ═══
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

  -- ═══ س١١: صف واحد لكل حساب (قيد unique على members.user_id) ═══
  select count(*) into changed
    from pg_index i
    join pg_class c on c.oid = i.indrelid
    join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'members'
     and i.indisunique
     and i.indnatts = 1
     and (select a.attname from pg_attribute a
           where a.attrelid = i.indrelid and a.attnum = i.indkey[0]) = 'user_id';
  raise notice 'س١١ صف واحد لكل حساب | المتوقع 1 (قيد unique على members.user_id) | طلع %', changed;
  if changed < 1 then fails := fails + 1; end if;

  raise notice '── إجمالي الفشل: % من ١٦ تحقّق ──', fails;
  if fails > 0 then
    raise exception 'فيه % تحقّق فشل', fails;
  end if;
end $$;

rollback;
