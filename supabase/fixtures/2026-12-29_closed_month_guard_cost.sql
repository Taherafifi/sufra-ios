-- تكلفة حارس الشهر المقفول — مقاسة، مش مقدّرة.
--
-- بيبني مستند بحجم واقعي (٦٠ وجبة · ٣٠٠ تحصيل · ٤٠٠ مشترى · ١٥٠ سداد · ٦٠ سلة · ٥٠ سطر تصحيح)،
-- وبعدين بيقيس تكلفة الحارس على ٢٠٠ حفظ: مرة بالtrigger شغال ومرة مقفول، وبيطبع المتوسط بالمللي
-- ثانية لكل حفظ وحجم المستند بالبايت. الأرقام دي على PostgreSQL 14 محلي؛ قياس التجريبي لازم يكون
-- على مستند المشروع الحقيقي لأنه أكبر.
--
-- التشغيل: psql -f migrations/2026-12-29_closed_month_guard.sql -f fixtures/2026-12-29_closed_month_guard_cost.sql

\set ON_ERROR_STOP on

create table if not exists public.battalion_data (
  battalion_id uuid primary key,
  version integer not null,
  data jsonb not null
);

delete from public.battalion_data where battalion_id = '00000000-0000-0000-0000-0000000000c1';

insert into public.battalion_data(battalion_id, version, data)
select '00000000-0000-0000-0000-0000000000c1', 100, jsonb_build_object(
  'schema', 1, 'bid', 'b-1', 'per', 4, 'perStart', '2026-12-01', 'locked', true,
  'closeUndo', jsonb_build_object('per', 3, 'label', 'شهر 3', 'at', 1, 'st', '{}'),
  'months', jsonb_build_array(jsonb_build_object('per', 3, 'approved', true)),
  'officers', (select jsonb_agg(jsonb_build_object('id', 'o' || i, 'name', 'ضابط ' || i))
                 from generate_series(1, 15) i),
  'pays', (select jsonb_agg(jsonb_build_object('id', 'p' || i, 'a', 100,
                                               'd', '2026-12-0' || (1 + i % 9),
                                               'p', case when i % 5 = 0 then 3 else 4 end))
             from generate_series(1, 300) i),
  'meals', (select jsonb_agg(jsonb_build_object('id', 'm' || i, 'p', 4, 'd', '2026-12-15',
                                                'total', 30, 'eaters', 10))
              from generate_series(1, 600) i),
  'buys', (select jsonb_agg(jsonb_build_object('id', 'b' || i, 'item', 'صنف ' || i, 'total', 50,
                                               'p', 4, 'd', '2026-12-15',
                                               'ph', jsonb_build_array('ph' || i)))
             from generate_series(1, 400) i),
  'odue', (select jsonb_agg(jsonb_build_object('o', 'o' || (1 + i % 15), 'a', 100, 'why', 'x',
                                               'per', 3, 'corr', true))
             from generate_series(1, 50) i),
  'spends', (select jsonb_agg(jsonb_build_object('id', 's' || i, 'a', 20, 'd', '2026-12-15', 'p', 4))
               from generate_series(1, 150) i),
  'trash', (select jsonb_agg(jsonb_build_object('id', 't' || i, 'kind', 'buy', 'label', 'x',
                                                'at', 1, 'row', jsonb_build_object('id', 'b' || i)))
              from generate_series(1, 60) i)
);

create or replace function public.fixture_cost(p_runs int) returns void
language plpgsql as $f$
declare
  t0 timestamptz;
  t1 timestamptz;
  i int;
  bytes int;
  with_ms numeric;
  without_ms numeric;
begin
  select octet_length(data::text) into bytes from public.battalion_data
   where battalion_id = '00000000-0000-0000-0000-0000000000c1';

  t0 := clock_timestamp();
  for i in 1..p_runs loop
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{pays}',
                       (data->'pays') || jsonb_build_array(
                         jsonb_build_object('id', 'n' || i, 'a', 1, 'd', '2026-12-25', 'p', 4)))
     where battalion_id = '00000000-0000-0000-0000-0000000000c1';
  end loop;
  t1 := clock_timestamp();
  with_ms := round((extract(epoch from (t1 - t0)) * 1000 / p_runs)::numeric, 3);

  alter table public.battalion_data disable trigger closed_month_guard;

  t0 := clock_timestamp();
  for i in 1..p_runs loop
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{pays}',
                       (data->'pays') || jsonb_build_array(
                         jsonb_build_object('id', 'z' || i, 'a', 1, 'd', '2026-12-25', 'p', 4)))
     where battalion_id = '00000000-0000-0000-0000-0000000000c1';
  end loop;
  t1 := clock_timestamp();
  without_ms := round((extract(epoch from (t1 - t0)) * 1000 / p_runs)::numeric, 3);

  alter table public.battalion_data enable trigger closed_month_guard;

  raise notice 'document % bytes · % runs · with trigger % ms/update · without % ms/update · cost % ms',
    bytes, p_runs, with_ms, without_ms, round(with_ms - without_ms, 3);
end $f$;

select public.fixture_cost(200);

select 'COST MEASURED' as result;
