-- Sufra: baseline of the production `public` schema (schema-only snapshot).
-- Source: production project rooooavlrlvveuznoxul, generated 2026-12-21.
-- Scope: schema `public` only. No rows, no data, no row counts.
-- The repo's earlier migrations only carried 3 tables (code_attempts, recovery_codes,
-- recovery_redeem_attempts); every other object was created straight on production.
-- This set is the missing baseline so a fresh database can be built to match production.
--
-- Generated with pg_catalog queries (tables/columns/constraints/indexes/RLS, functions,
-- policies, grants). Statements are written to be safe on a fresh database.

drop policy if exists data_sel on public.battalion_data;

create policy data_sel on public.battalion_data as permissive for select to authenticated using ((is_manager() AND (battalion_id = my_battalion())));

drop policy if exists bn_sel on public.battalions;

create policy bn_sel on public.battalions as permissive for select to authenticated using ((id = my_battalion()));

drop policy if exists typ_sel on public.chat_typing;

create policy typ_sel on public.chat_typing as permissive for select to authenticated using ((battalion_id = my_battalion()));

drop policy if exists inv_sel on public.invites;

create policy inv_sel on public.invites as permissive for select to authenticated using ((is_manager() AND (battalion_id = my_battalion())));

drop policy if exists ms_sel on public.member_settlements;

create policy ms_sel on public.member_settlements as permissive for select to authenticated using (((battalion_id = my_battalion()) AND is_manager()));

drop policy if exists mem_sel on public.members;

create policy mem_sel on public.members as permissive for select to authenticated using (((battalion_id = my_battalion()) AND is_usable_member()));

drop policy if exists msg_sel on public.messages;

create policy msg_sel on public.messages as permissive for select to authenticated using (((battalion_id = my_battalion()) AND is_usable_member() AND (is_manager() OR (kind = 'chat'::text) OR (owner = auth.uid()) OR (user_id = auth.uid()))));

drop policy if exists m_arch_sel on public.messages_archive;

create policy m_arch_sel on public.messages_archive as permissive for select to authenticated using (((battalion_id = my_battalion()) AND is_manager()));

drop policy if exists snap_sel on public.officer_snapshots;

create policy snap_sel on public.officer_snapshots as permissive for select to authenticated using (((battalion_id = my_battalion()) AND (is_manager() OR (officer_ref = my_officer_ref()))));

drop policy if exists m_stmt_sel on public.officer_statements;

create policy m_stmt_sel on public.officer_statements as permissive for select to authenticated using (((battalion_id = my_battalion()) AND (is_manager() OR (officer_ref = ( SELECT m.officer_ref
   FROM members m
  WHERE (m.user_id = auth.uid()))))));

drop policy if exists payreq_sel on public.payment_requests;

create policy payreq_sel on public.payment_requests as permissive for select to authenticated using (((battalion_id = my_battalion()) AND (is_manager() OR (user_id = auth.uid()))));

drop policy if exists ps_del on public.push_subs;

create policy ps_del on public.push_subs as permissive for delete to public using ((user_id = auth.uid()));

drop policy if exists ps_ins on public.push_subs;

create policy ps_ins on public.push_subs as permissive for insert to public with check ((user_id = auth.uid()));

drop policy if exists ps_sel on public.push_subs;

create policy ps_sel on public.push_subs as permissive for select to public using ((user_id = auth.uid()));

drop policy if exists ps_upd on public.push_subs;

create policy ps_upd on public.push_subs as permissive for update to public using ((user_id = auth.uid())) with check ((user_id = auth.uid()));
