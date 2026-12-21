-- بوابة مفتاح الدالة: المقارنة بتحصل هنا، مش في الدالة.
--
-- الدالة (`supabase/functions/push-alerts/auth.ts`) بتبعت اللي وصلها (`candidate`) والمسار اللي
-- جه منه (`via`)، والمفتاح الصح مابيتقراش من أي متغير بيئة: البصمة (sha256 hex) موجودة في
-- الـvault، واللي في أسرار كلاودفلير هو المفتاح الخام اللي بيتبعت للكرون.
--
-- header: المسار الجديد `x-push-key` — بيقبل الحالي والسابق (وقت التدوير).
-- query : المسار القديم `?k=` — الحالي بس، عشان المفتاح السابق مايفضلش شغال في عنوان بيتسجل.
create or replace function public.push_key_ok(candidate text, via text default 'header')
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d text;
  v text := lower(btrim(coalesce(via, 'header')));
  hit boolean;
begin
  if candidate is null or btrim(candidate) = '' then
    return false;
  end if;
  if v not in ('header', 'query') then
    return false;
  end if;

  d := encode(sha256(convert_to(btrim(candidate), 'UTF8')), 'hex');

  if v = 'header' then
    select exists (
      select 1 from vault.decrypted_secrets s
      where s.name in ('push_key_sha256', 'push_key_sha256_prev')
        and s.decrypted_secret = d
    ) into hit;
  else
    select exists (
      select 1 from vault.decrypted_secrets s
      where s.name = 'push_key_sha256'
        and s.decrypted_secret = d
    ) into hit;
  end if;

  return coalesce(hit, false);
end;
$$;

revoke all on function public.push_key_ok(text, text) from public;
revoke all on function public.push_key_ok(text, text) from anon;
revoke all on function public.push_key_ok(text, text) from authenticated;
grant execute on function public.push_key_ok(text, text) to service_role;
alter function public.push_key_ok(text, text) owner to postgres;
