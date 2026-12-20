-- Sufra: objects that live outside the `public` schema (baseline from production).
-- Source: production project rooooavlrlrveuznoxul, 2026-12-21.
-- Applied and verified on the staging project; the storage policy behaviour was
-- checked as an authenticated user (own battalion allowed, another battalion denied).
-- No rows, no data, no secrets in this file.

-- 1) Realtime publication
do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    execute 'create publication supabase_realtime';
  end if;
end $$;
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'chat_typing') then
    execute 'alter publication supabase_realtime add table public.chat_typing';
  end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'messages') then
    execute 'alter publication supabase_realtime add table public.messages';
  end if;
end $$;

-- 2) Storage buckets
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('apk', 'apk', true, null, null)
on conflict (id) do nothing;
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('receipts', 'receipts', false, 1048576, array['image/jpeg'])
on conflict (id) do nothing;

-- 3) Storage policies: one folder per battalion, first path segment = battalion id
drop policy if exists "receipts read own battalion" on storage.objects;
create policy "receipts read own battalion" on storage.objects for select to authenticated
using ((bucket_id = 'receipts'::text) and ((storage.foldername(name))[1] = (select (m.battalion_id)::text from public.members m where m.user_id = auth.uid() limit 1)));

drop policy if exists "receipts insert own battalion" on storage.objects;
create policy "receipts insert own battalion" on storage.objects for insert to authenticated
with check ((bucket_id = 'receipts'::text) and ((storage.foldername(name))[1] = (select (m.battalion_id)::text from public.members m where m.user_id = auth.uid() limit 1)));

drop policy if exists "receipts delete own battalion" on storage.objects;
create policy "receipts delete own battalion" on storage.objects for delete to authenticated
using ((bucket_id = 'receipts'::text) and ((storage.foldername(name))[1] = (select (m.battalion_id)::text from public.members m where m.user_id = auth.uid() limit 1)));

-- 4) Signup gate: every new auth user must carry a valid battalion code
drop trigger if exists enforce_battalion_code_bi on auth.users;
create trigger enforce_battalion_code_bi before insert on auth.users
for each row execute function public.enforce_battalion_code();

-- 5) Scheduled jobs on production -- recorded, NOT created by this migration.
--    purge-old-messages  | 17 3 * * * | select public.purge_old_messages()
--    purge-old-proofs    | 23 3 * * * | select public.purge_old_proofs()
--    sofra-push          | 0 * * * *  | net.http_post to the push-alerts edge function,
--                                       with the project anon key and a shared function key
--                                       in its command text.
--    sofra-push is deliberately not reproduced here: its command embeds two production
--    credentials. It has to move to vault first (see the rotation plan), then be recreated
--    as a job that calls a wrapper function reading the secrets at run time.
--    Nothing in this file creates a cron job.
