-- سيناريوهات حارس الحذف — **التجريبي بس.** ميتنفذش على الإنتاج.
--
-- الترتيب: نفّذ `2026-12-19_delete_guard_from_document.sql` الأول (بيعمل الدالة)، وبعدها الملف ده.
--
-- الملف ده بيلعب على مستند كتيبة اختبار **جوه transaction وبيعمله rollback في الآخر**: مفيش حاجة
-- بتفضل. كل سيناريو بيحط شكل المستند، بينده الدالة، وبيقارن المتوقع باللي رجع.
--
-- غيّر التلات قيم دول بس:
--   <BATTALION_ID>  كتيبة اختبار
--   <TEST_USER_ID>  حساب اختبار **عضو فيها** (فيه صف في members)
--   <OFFICER_ID>    معرّف صفّه في مستند الكتيبة (`officers[].id`) — لازم يطابق `members.officer_ref`
--
-- المتوقع مكتوب في كل سطر. اللي بيطلع غير المتوقع = فشل السيناريو.

begin;

do $$
declare
  b uuid := '<BATTALION_ID>';
  u uuid := '<TEST_USER_ID>';
  o text := '<OFFICER_ID>';
  base jsonb;
  doc jsonb;
  got text;
  fails int := 0;
begin
  select data into base from public.battalion_data where battalion_id = b;
  if base is null then
    raise exception 'مفيش مستند للكتيبة %', b;
  end if;

  -- ── س١: عضو مش على الجدول ──
  -- المتوقع: not_on_roll — مفيش حاجة في المستند تخصه
  doc := base || jsonb_build_object('officers', '[]'::jsonb, 'settle', '[]'::jsonb,
                                    'pays', '[]'::jsonb, 'meals', '[]'::jsonb,
                                    'cl', '[]'::jsonb, 'odue', '[]'::jsonb, 'open', '{}'::jsonb);
  update public.battalion_data set data = doc where battalion_id = b;
  got := public.officer_account_state(b, u);
  raise notice 'س١ مش على الجدول | المتوقع not_on_roll | طلع %', got;
  if got <> 'not_on_roll' then fails := fails + 1; end if;

  -- ── س٢: على الجدول، مفيش أي حركة، مفيش تسوية ──
  -- المتوقع: no_movement — مسموح
  doc := base || jsonb_build_object(
           'officers', jsonb_build_array(jsonb_build_object('id', o, 'name', 'ضابط اختبار')),
           'settle', '[]'::jsonb, 'pays', '[]'::jsonb, 'meals', '[]'::jsonb,
           'cl', '[]'::jsonb, 'odue', '[]'::jsonb, 'open', '{}'::jsonb);
  update public.battalion_data set data = doc where battalion_id = b;
  got := public.officer_account_state(b, u);
  raise notice 'س٢ مفيش حركة | المتوقع no_movement | طلع %', got;
  if got <> 'no_movement' then fails := fails + 1; end if;

  -- ── س٣: أكل وجبة، مفيش تسوية ──
  -- المتوقع: open — رصيده مجهول/موجب/سالب، كله مرفوض لأن الحساب مفتوح
  doc := doc || jsonb_build_object(
           'meals', jsonb_build_array(jsonb_build_object(
                      'date', '2026-12-01', 'en', jsonb_build_array('ضابط اختبار'),
                      'eaters', jsonb_build_array(o), 'total', 200, 'name', 'وجبة')));
  update public.battalion_data set data = doc where battalion_id = b;
  got := public.officer_account_state(b, u);
  raise notice 'س٣ أكل ومفيش تسوية | المتوقع open | طلع %', got;
  if got <> 'open' then fails := fails + 1; end if;

  -- ── س٤: عليه دفعة، مفيش تسوية ──
  -- المتوقع: open
  doc := base || jsonb_build_object(
           'officers', jsonb_build_array(jsonb_build_object('id', o, 'name', 'ضابط اختبار')),
           'pays', jsonb_build_array(jsonb_build_object('o', o, 'n', 'ضابط اختبار',
                                                        'a', 500, 'd', '2026-12-02')),
           'settle', '[]'::jsonb, 'meals', '[]'::jsonb,
           'cl', '[]'::jsonb, 'odue', '[]'::jsonb, 'open', '{}'::jsonb);
  update public.battalion_data set data = doc where battalion_id = b;
  got := public.officer_account_state(b, u);
  raise notice 'س٤ عليه دفعة ومفيش تسوية | المتوقع open | طلع %', got;
  if got <> 'open' then fails := fails + 1; end if;

  -- ── س٥: حركة + تسوية **مدفوعة** ──
  -- المتوقع: closed — مسموح
  doc := doc || jsonb_build_object(
           'settle', jsonb_build_array(jsonb_build_object('id', 's1', 'o', o,
                                                          'n', 'ضابط اختبار', 'paid', true)));
  update public.battalion_data set data = doc where battalion_id = b;
  got := public.officer_account_state(b, u);
  raise notice 'س٥ حركة + تسوية مدفوعة | المتوقع closed | طلع %', got;
  if got <> 'closed' then fails := fails + 1; end if;

  -- ── س٦: حركة + تسوية **مش مدفوعة** ──
  -- المتوقع: open — التسوية اللي ما اتدفعتش مش بتقفل الحساب
  doc := doc || jsonb_build_object(
           'settle', jsonb_build_array(jsonb_build_object('id', 's1', 'o', o,
                                                          'n', 'ضابط اختبار', 'paid', false)));
  update public.battalion_data set data = doc where battalion_id = b;
  got := public.officer_account_state(b, u);
  raise notice 'س٦ حركة + تسوية مش مدفوعة | المتوقع open | طلع %', got;
  if got <> 'open' then fails := fails + 1; end if;

  -- ── س٧: حساب مش عضو في الكتيبة ──
  -- المتوقع: not_member
  -- `gen_random_uuid()` في schema `extensions` على الإنتاج، فالـliteral أوثق في سكربت اختبار
  got := public.officer_account_state(b, '00000000-0000-0000-0000-000000000000'::uuid);
  raise notice 'س٧ حساب مش عضو | المتوقع not_member | طلع %', got;
  if got <> 'not_member' then fails := fails + 1; end if;

  if fails > 0 then
    raise exception 'فشل % سيناريو من ٧', fails;
  end if;
  raise notice 'كل السيناريوهات السبعة طلعت زي المتوقع';
end $$;

-- كل حاجة بترجع زي ما كانت: المستند ما اتغيرش، والدالة بس هي اللي فضلت.
rollback;

-- ═══ سيناريو المالك اللي عنده أعضاء — **مش في السكربت ده** ═══
--
-- ده حارس تاني (`delete_my_account`)، مش `officer_account_state`. تجربته معناها نداء حذف حقيقي
-- بحساب مالك على التجريبي — عملية تدميرية، فبتتعمل بإيد لو طاهر طلبها، مش في سكربت بيتنفذ مرة واحدة.
--
-- لو اتعملت: مالك عنده عضو واحد على الأقل → النداء يرفض، و`members` و`auth.users` ما بيتغيروش.
