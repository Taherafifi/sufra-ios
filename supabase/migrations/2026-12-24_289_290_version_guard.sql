-- بندان ٢٨٩ و٢٩٠ — حارس النسخة على الطاولة نفسها، مش في الدالة.
--
-- ٢٨٩: `save_data(p_force => true)` بيتخطّى حارس النسخة، فأي عميل يقدر يكتب فوق نسخة أحدث.
-- ٢٩٠: مفيش دمج على السيرفر — إعادة الحفظ بنسخة قديمة بتضيّع شغل التاني **بصمت**.
--
-- الاتنين عيب واحد من ناحية الطاولة: كتابة بتوصل لـ`battalion_data` والنسخة مش متقدّمة. الحل هنا
-- trigger على الطاولة نفسها، فمش بيفرق بقى إذا النداء جه من `save_data_v2` بـ`p_force` ولا من أي
-- مسار تاني: أي UPDATE ما بيقدّمش النسخة **بيترفض**، وأي UPDATE بيقفز أكتر من خطوة **بيترفض**.
-- يعني بدل الضياع الصامت، السيرفر بيقول `version_conflict` — والعميل بيقرا من جديد ويعيد الحفظ.
--
-- ليه trigger مش تعديل الدالة: جسم `save_data_v2` مش في الريبو (دالة حيّة على القاعدة)، وأي نسخة
-- أكتبها هنا هتكون تخمين. الـtrigger بيحرس الطاولة من غير ما يلمس جسمها.
--
-- ⚠ الفرض: `public.battalion_data` فيها `battalion_id` و`version integer`. الملف بيتأكد من ده
--   الأول وبيفشل بجملة واضحة لو الطاولة مختلفة — مش بيسكت.
--
-- مفيش تنفيذ على أي قاعدة بيانات من هنا.

do $$
begin
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'public' and table_name = 'battalion_data'
                    and column_name = 'version') then
    raise exception 'battalion_data.version مش موجود — الميجريشن ده مش للفورم دي من الطاولة';
  end if;
end $$;

create or replace function public.battalion_data_version_guard()
returns trigger
language plpgsql
as $function$
begin
  if tg_op = 'UPDATE' then
    if new.version is null or old.version is null then
      raise exception 'version_missing' using errcode = '40001',
        detail = 'battalion_data.version لازم يكون موجود على الصف القديم والجديد';
    end if;
    -- ٢٨٩: الكتابة اللي ما بتقدّمش النسخة هي بالظبط اللي `p_force` كان بيعملها
    if new.version <= old.version then
      raise exception 'version_not_advanced' using errcode = '40001',
        detail = 'الحفظ لازم يقدّم النسخة؛ الكتابة فوق نسخة قائمة مرفوضة حتى لو p_force = true';
    end if;
    -- ٢٩٠: قفزة أكتر من خطوة معناها إن اللي بيكتب شاف نسخة قديمة — بنرفض بدل ما نضيّع شغل حد
    if new.version <> old.version + 1 then
      raise exception 'version_conflict' using errcode = '40001',
        detail = 'النسخة اللي بتحفظ عليها مش اللي بعد آخر نسخة — اقرا من جديد وحاول';
    end if;
  end if;
  return new;
end $function$;

drop trigger if exists battalion_data_version_guard on public.battalion_data;
create trigger battalion_data_version_guard
  before update on public.battalion_data
  for each row execute function public.battalion_data_version_guard();

-- إثبات بعد التطبيق:
--   • update battalion_data set version = version where battalion_id = '<b>';  → version_not_advanced
--   • update battalion_data set version = version + 5 where battalion_id = '<b>'; → version_conflict
--   • update battalion_data set version = version + 1, data = data where battalion_id = '<b>'; → عدّى
--   • حفظ عادي من التطبيق (p_force غايب أو false) → عدّى زي ما كان
--
-- الرجوع: `drop trigger battalion_data_version_guard on public.battalion_data;`
