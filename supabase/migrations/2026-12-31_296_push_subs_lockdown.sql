-- بند push_subs: الجدول مفتوح لـanon بصلاحيات الجدول كلها، والسياسات على دور public.
--
-- قراءة الإنتاج (٢٠٢٦-١٢-٣١، SELECTs على الكتالوج بس — صفر تعديل):
--   • RLS شغال على `public.push_subs` (`relrowsecurity = true`، `force = false`).
--   • `anon` معاه SELECT/INSERT/UPDATE/DELETE/TRUNCATE/REFERENCES/TRIGGER على الجدول.
--   • السياسات `ps_sel`/`ps_ins`/`ps_upd`/`ps_del` شرطها `user_id = auth.uid()` لكن الدور `public`
--     (يعني بتتقيّم لـanon كمان؛ الشرط نفسه بيحميها لأن `auth.uid()` فاضي لـanon، لكن المنح نفسه مش
--     المفروض يكون موجود، و`TRUNCATE` مش بيحترم RLS أصلًا).
--   • المسار الفعلي للكتابة من التطبيق هو `save_push_sub` و`del_push_sub` — SECURITY DEFINER،
--     بيتحقق من العضوية بـ`auth.uid()` ويكتب الجدول بنفسه. يعني الوصول المباشر للجدول مش محتاج
--     لأي دور عميل، و`anon` مش محتاجه خالص.
--
-- اللي بيعمله الملف: يشيل صلاحيات `anon` من الجدول والتسلسل، ويعيد السياسات الأربعة على
-- `authenticated` بدل `public` بنفس الشروط بالحرف. مفيش تغيير في السلوك للي داخل، والـworker
-- (service_role) مش متأثر.
--
-- مفيش تنفيذ على أي قاعدة بيانات من هنا.

do $do$
begin
  if to_regclass('public.push_subs') is null then
    raise exception 'public.push_subs مش موجود على القاعدة دي — الملف ده مش ليها';
  end if;
end $do$;

revoke all on table public.push_subs from anon;

do $do$
declare r record;
begin
  for r in select c.oid::regclass as rel
             from pg_class c
            where c.relkind = 'S'
              and c.relnamespace = 'public'::regnamespace
              and c.relname like 'push_subs%'
  loop
    execute format('revoke all on sequence %s from anon', r.rel);
  end loop;
end $do$;

-- السياسات: نفس الشرط، ودور `authenticated` بس.
drop policy if exists ps_sel on public.push_subs;
drop policy if exists ps_ins on public.push_subs;
drop policy if exists ps_upd on public.push_subs;
drop policy if exists ps_del on public.push_subs;

create policy ps_sel on public.push_subs for select to authenticated using (user_id = auth.uid());
create policy ps_ins on public.push_subs for insert to authenticated with check (user_id = auth.uid());
create policy ps_upd on public.push_subs for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy ps_del on public.push_subs for delete to authenticated using (user_id = auth.uid());

-- الرجوع (لو احتاج): إعادة المنح والسياسات على `public` زي ما كانت.
--   grant select, insert, update, delete on public.push_subs to anon;
--   grant usage, select on sequence public.push_subs_id_seq to anon;
--   drop policy ps_sel on public.push_subs; create policy ps_sel on public.push_subs for select to public using (user_id = auth.uid());
--   (ونفس الحكاية في ps_ins/ps_upd/ps_del)

-- إثبات بعد التطبيق:
--   • `select privilege_type from information_schema.role_table_grants where table_name='push_subs' and grantee='anon'` → صفر صفوف
--   • `select policyname, roles from pg_policies where tablename='push_subs'` → كلهم `{authenticated}`
--   • `save_push_sub` من تطبيق داخل بيفضل شغال زي ما هو (SECURITY DEFINER)
