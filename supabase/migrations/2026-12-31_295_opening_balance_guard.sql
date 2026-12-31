-- باب ٤ / الرصيد الافتتاحي: حارس على السيرفر، مش في التطبيق بس.
--
-- القرار المسجّل (طاهر، ٢٠٢٦-١٢-٢٠ ٢:١٢ص، تأكيدًا لما نشره muse): **الرصيد الافتتاحي بيقفل بالكامل
-- بعد أول حركة حقيقية، والتصحيح بعد كده بيحتاج سبب وتأكيد وسطر سجل.**
--
-- اللي كان على التجريبي (قراءة ٢٠٢٦-١٢-٣١): مفيش أي حارس على السيرفر. `battalion_data` عليها
-- `battalion_data_version_guard` (النسخة) و`closed_month_guard` (الشهر المقفول)، ومفيش حاجة بتمنع
-- تغيير الافتتاحي بعد ما الشغل يبدأ — أي `push` بيعدّي. الحارس كان في التطبيق بس، وأي مسار تاني
-- (نداء مباشر لـ`save_data`، جهاز تاني، استيراد) بيعدّي من غير ما حد يشوف.
--
-- المفتاح الافتتاحي في المستند (نفس أسماء `Sufra/Models.swift`):
--   cash0 (النقدية أول المدة) · ost (بضاعة أول المدة) · ogas (غاز قديم) · open (أرصدة افتتاحية
--   للضباط) · odebt (ديون موردين افتتاحية) · odue (مستحقات ضباط افتتاحية) · perStart (بداية المدة).
--
-- «أول حركة حقيقية» = أي مفتاح تاني في المستند فيه مصفوفة مش فاضية أو كائن مش فاضي، ما عدا مفاتيح
-- البيانات الأساسية (officers · settings · templates · mealTemplates · items · suppliers). الأرقام
-- المجرّدة (per · fee · misc · gas) مش حركة. أي نوع بيانات أساسية جديد لازم يتضاف في
-- `public.battalion_master_keys()` وإلا هيتحسب حركة ويقفل الافتتاحي بدري.
--
-- القفل بيبدأ بـ**أول حركة حقيقية بس**. `openingLog` مستثنى من `battalion_has_movements` (مش حركة)
-- ومش بداية قفل بذاته: قبل أول حركة الرصيد حر أصلًا، فتصحيح قبل الحركة مايقفلش الكتيبة. والباب
-- الخلفي مقفول من جهة الحركة مش من جهة السجل: بعد أول حركة الـtrigger بيرفض أي تعديل مباشر،
-- والتصحيح بيمشي بس من `correct_opening_balance` بسبب وتأكيد وسطر سجل.
--
-- ⚠ الحارس بيمنع التغيير **المباشر** بس. مسار التصحيح المسجّل هو `public.correct_opening_balance`:
--   سبب (١٠ حروف على الأقل) + تأكيد صريح + سطر في `openingLog` بيتحقق منه الـtrigger نفسه.
--
-- مفيش تنفيذ على أي قاعدة بيانات من هنا.

do $do$
begin
  if not exists (
    select 1 from information_schema.columns
     where table_schema = 'public' and table_name = 'battalion_data' and column_name = 'data'
  ) or not exists (
    select 1 from information_schema.columns
     where table_schema = 'public' and table_name = 'battalion_data' and column_name = 'version'
  ) then
    raise exception 'battalion_data مش بالشكل المتوقع (data/version) — الملف ده مش للفورم دي';
  end if;
end $do$;

-- ── ١) المفاتيح الافتتاحية والمقارنة ──────────────────────────────────────────

create or replace function public.opening_keys()
returns text[]
language sql
immutable
as $function$
  select array['cash0','ost','ogas','open','odebt','odue','perStart']::text[]
$function$;

-- لقطة الافتتاحي: المفاتيح السبعة كلها، والمفتاح الغايب = null صريح، فالمقارنة مش بتفرق بين
-- «مش موجود» و«فاضي».
create or replace function public.opening_snapshot(p_data jsonb)
returns jsonb
language sql
immutable
as $function$
  select coalesce(jsonb_object_agg(k, coalesce(p_data -> k, 'null'::jsonb)), '{}'::jsonb)
    from unnest(public.opening_keys()) as k
$function$;

-- البيانات الأساسية: موجودة من إنشاء الكتيبة، وتغيّرها مش حركة.
-- `openingLog` جواه: التصحيح الافتتاحي بيكتبه، ولو اتحسب «حركة» كان أول تصحيح بيقفل الكتيبة
-- على نفسها (الحارس بيشوف السجل اللي التصحيح نفسه كتبه). السجل مش حركة — هو دليل على تصحيح.
create or replace function public.battalion_master_keys()
returns text[]
language sql
immutable
as $function$
  select array['officers','settings','templates','mealTemplates','items','suppliers',
               'openingLog']::text[]
$function$;

-- هل المستند فيه حركة حقيقية واحدة على الأقل؟
create or replace function public.battalion_has_movements(p_data jsonb)
returns boolean
language sql
immutable
as $function$
  select exists (
    select 1
      from jsonb_object_keys(coalesce(p_data, '{}'::jsonb)) as k
     where k <> all (public.opening_keys() || public.battalion_master_keys())
       and (
         (jsonb_typeof(p_data -> k) = 'array' and jsonb_array_length(p_data -> k) > 0)
         or (jsonb_typeof(p_data -> k) = 'object' and p_data -> k <> '{}'::jsonb)
       )
  )
$function$;

-- ── ٢) الحارس ─────────────────────────────────────────────────────────────────

create or replace function public.battalion_data_opening_guard()
returns trigger
language plpgsql
as $function$
declare
  v_before  jsonb := public.opening_snapshot(old.data);
  v_after   jsonb := public.opening_snapshot(new.data);
  v_old_log jsonb := coalesce(old.data -> 'openingLog', '[]'::jsonb);
  v_new_log jsonb := coalesce(new.data -> 'openingLog', '[]'::jsonb);
  v_entry   jsonb;
begin
  if tg_op <> 'UPDATE' then
    return new;
  end if;
  -- الأعمدة الإدارية (`updated_at` · `updated_by` · `version`) برّه المقارنة: الحارس بيقارن
  -- المستند (`data`) بس. تحديث بيغيّر الأعمدة دي لوحدها مش كتابة افتتاحي، وبيخرج من هنا قبل أي
  -- مقارنة لقطة.
  if new.data is null or new.data = old.data then
    return new;
  end if;
  -- الافتتاحي ما اتغيّرش: الشغل العادي ماشي
  if v_before = v_after then
    return new;
  end if;

  -- لسه مفيش حركة حقيقية: الافتتاحي حر. وسطر `openingLog` لوحده مش بداية قفل — التصحيح قبل أول
  -- حركة مايقفلش الكتيبة، لأن القفل من الحركة مش من السجل.
  if not public.battalion_has_movements(old.data) then
    return new;
  end if;

  -- مسار التصحيح: علم المعاملة (بيتحدد جوه correct_opening_balance بس) + سطر سجل جديد بيتحقق منه
  if coalesce(current_setting('sufra.opening_correction', true), '') = 'on'
     and jsonb_typeof(v_new_log) = 'array'
     and jsonb_array_length(v_new_log) = jsonb_array_length(v_old_log) + 1 then
    v_entry := v_new_log -> (jsonb_array_length(v_new_log) - 1);
    if jsonb_typeof(v_entry) = 'object'
       and char_length(btrim(coalesce(v_entry ->> 'why', ''))) >= 10
       and (v_entry ->> 'by') = coalesce(auth.uid()::text, '')
       and (v_entry -> 'before') = v_before
       and (v_entry -> 'after') = v_after then
      return new;
    end if;
    raise exception 'opening_correction_invalid' using errcode = 'P0001',
      detail = 'سطر التصحيح لازم يكون آخر سطر في openingLog، وفيه سبب ١٠ حروف على الأقل، ومسجّل باسم اللي بيكتب، والحالة قبل/بعد مطابقة للتغيير الفعلي';
  end if;

  raise exception 'opening_balance_locked' using errcode = 'P0001',
    detail = 'الرصيد الافتتاحي مقفول بعد أول حركة — التصحيح بيتم من correct_opening_balance بسبب وتأكيد وسطر سجل';
end $function$;

drop trigger if exists battalion_data_opening_guard on public.battalion_data;
create trigger battalion_data_opening_guard
  before update on public.battalion_data
  for each row execute function public.battalion_data_opening_guard();

-- ── ٣) مسار التصحيح ───────────────────────────────────────────────────────────

create or replace function public.correct_opening_balance(
  p_base integer,
  p_changes jsonb,
  p_reason text,
  p_confirm boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $function$
declare
  v_b      uuid := public.my_battalion();
  v_doc    jsonb;
  v_ver    integer;
  v_reason text := btrim(coalesce(p_reason, ''));
  v_before jsonb;
  v_after  jsonb;
  v_entry  jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  if v_b is null then raise exception 'not_member'; end if;
  if not public.is_manager() then raise exception 'forbidden'; end if;
  if not coalesce(p_confirm, false) then raise exception 'confirmation_required'; end if;
  if char_length(v_reason) < 10 then raise exception 'reason_required'; end if;
  if p_changes is null or jsonb_typeof(p_changes) <> 'object' then raise exception 'bad_changes'; end if;
  if exists (select 1 from jsonb_object_keys(p_changes) as k
              where k <> all (public.opening_keys())) then
    raise exception 'bad_changes';
  end if;

  select data, version into v_doc, v_ver
    from public.battalion_data
   where battalion_id = v_b
   for update;
  if not found then raise exception 'no_document'; end if;
  if p_base is not null and p_base <> v_ver then raise exception 'version_conflict'; end if;

  v_before := public.opening_snapshot(v_doc);
  v_after  := public.opening_snapshot(v_doc || p_changes);
  if v_before = v_after then raise exception 'nothing_to_change'; end if;

  v_entry := jsonb_build_object(
    'at', now(), 'by', auth.uid(), 'why', v_reason,
    'before', v_before, 'after', v_after);

  -- العلم ده هو اللي الحارس بيسمح بيه — وبيتحدد جوه الدالة دي بس، بعد كل الفحوص فوق
  perform set_config('sufra.opening_correction', 'on', true);

  update public.battalion_data
     set data = (v_doc || p_changes)
                || jsonb_build_object('openingLog',
                     coalesce(v_doc -> 'openingLog', '[]'::jsonb) || v_entry),
         version = v_ver + 1,
         updated_at = now(),
         updated_by = auth.uid()
   where battalion_id = v_b;

  return jsonb_build_object('ok', true, 'version', v_ver + 1,
                            'before', v_before, 'after', v_after);
end $function$;

-- الدالة دي بتكتب مستند الكتيبة، فمش متسابة لـanon زي أي دالة كتابة تانية.
revoke execute on function public.correct_opening_balance(integer, jsonb, text, boolean) from anon;
grant execute on function public.correct_opening_balance(integer, jsonb, text, boolean) to authenticated;
revoke execute on function public.opening_keys() from anon;
revoke execute on function public.opening_snapshot(jsonb) from anon;
revoke execute on function public.battalion_master_keys() from anon;
revoke execute on function public.battalion_has_movements(jsonb) from anon;
revoke execute on function public.battalion_data_opening_guard() from anon;

-- الرجوع (لو احتاج):
--   drop trigger if exists battalion_data_opening_guard on public.battalion_data;
--   drop function if exists public.correct_opening_balance(integer, jsonb, text, boolean);
--   drop function if exists public.battalion_data_opening_guard();
--   drop function if exists public.battalion_has_movements(jsonb);
--   drop function if exists public.battalion_master_keys();
--   drop function if exists public.opening_snapshot(jsonb);
--   drop function if exists public.opening_keys();

-- إثبات بعد التطبيق: سيناريوهات جاهزة في `supabase/fixtures/2026-12-31_opening_guard_scenarios.sql`
-- (بتشتغل جوه معاملة واحدة وبترجع rollback — مفيش أثر على البيانات).
