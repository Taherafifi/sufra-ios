-- Sufra: baseline of the production `public` schema (schema-only snapshot).
-- Source: production project rooooavlrlvveuznoxul, generated 2026-12-21.
-- Scope: schema `public` only. No rows, no data, no row counts.
-- The repo's earlier migrations only carried 3 tables (code_attempts, recovery_codes,
-- recovery_redeem_attempts); every other object was created straight on production.
-- This set is the missing baseline so a fresh database can be built to match production.
--
-- Generated with pg_catalog queries (tables/columns/constraints/indexes/RLS, functions,
-- policies, grants). Statements are written to be safe on a fresh database.

grant SELECT on table public.battalion_data to authenticated;

grant DELETE on table public.battalion_data to service_role;

grant INSERT on table public.battalion_data to service_role;

grant MAINTAIN on table public.battalion_data to service_role;

grant REFERENCES on table public.battalion_data to service_role;

grant SELECT on table public.battalion_data to service_role;

grant TRIGGER on table public.battalion_data to service_role;

grant TRUNCATE on table public.battalion_data to service_role;

grant UPDATE on table public.battalion_data to service_role;

grant SELECT on table public.battalions to authenticated;

grant DELETE on table public.battalions to service_role;

grant INSERT on table public.battalions to service_role;

grant MAINTAIN on table public.battalions to service_role;

grant REFERENCES on table public.battalions to service_role;

grant SELECT on table public.battalions to service_role;

grant TRIGGER on table public.battalions to service_role;

grant TRUNCATE on table public.battalions to service_role;

grant UPDATE on table public.battalions to service_role;

grant DELETE on table public.chat_reads to service_role;

grant INSERT on table public.chat_reads to service_role;

grant MAINTAIN on table public.chat_reads to service_role;

grant REFERENCES on table public.chat_reads to service_role;

grant SELECT on table public.chat_reads to service_role;

grant TRIGGER on table public.chat_reads to service_role;

grant TRUNCATE on table public.chat_reads to service_role;

grant UPDATE on table public.chat_reads to service_role;

grant SELECT on table public.chat_typing to authenticated;

grant DELETE on table public.chat_typing to service_role;

grant INSERT on table public.chat_typing to service_role;

grant MAINTAIN on table public.chat_typing to service_role;

grant REFERENCES on table public.chat_typing to service_role;

grant SELECT on table public.chat_typing to service_role;

grant TRIGGER on table public.chat_typing to service_role;

grant TRUNCATE on table public.chat_typing to service_role;

grant UPDATE on table public.chat_typing to service_role;

grant DELETE on table public.code_kind_attempts to anon;

grant INSERT on table public.code_kind_attempts to anon;

grant MAINTAIN on table public.code_kind_attempts to anon;

grant REFERENCES on table public.code_kind_attempts to anon;

grant SELECT on table public.code_kind_attempts to anon;

grant TRIGGER on table public.code_kind_attempts to anon;

grant TRUNCATE on table public.code_kind_attempts to anon;

grant UPDATE on table public.code_kind_attempts to anon;

grant DELETE on table public.code_kind_attempts to authenticated;

grant INSERT on table public.code_kind_attempts to authenticated;

grant MAINTAIN on table public.code_kind_attempts to authenticated;

grant REFERENCES on table public.code_kind_attempts to authenticated;

grant SELECT on table public.code_kind_attempts to authenticated;

grant TRIGGER on table public.code_kind_attempts to authenticated;

grant TRUNCATE on table public.code_kind_attempts to authenticated;

grant UPDATE on table public.code_kind_attempts to authenticated;

grant DELETE on table public.code_kind_attempts to service_role;

grant INSERT on table public.code_kind_attempts to service_role;

grant MAINTAIN on table public.code_kind_attempts to service_role;

grant REFERENCES on table public.code_kind_attempts to service_role;

grant SELECT on table public.code_kind_attempts to service_role;

grant TRIGGER on table public.code_kind_attempts to service_role;

grant TRUNCATE on table public.code_kind_attempts to service_role;

grant UPDATE on table public.code_kind_attempts to service_role;

grant SELECT on sequence public.code_kind_attempts_id_seq to anon;

grant UPDATE on sequence public.code_kind_attempts_id_seq to anon;

grant USAGE on sequence public.code_kind_attempts_id_seq to anon;

grant SELECT on sequence public.code_kind_attempts_id_seq to authenticated;

grant UPDATE on sequence public.code_kind_attempts_id_seq to authenticated;

grant USAGE on sequence public.code_kind_attempts_id_seq to authenticated;

grant SELECT on sequence public.code_kind_attempts_id_seq to service_role;

grant UPDATE on sequence public.code_kind_attempts_id_seq to service_role;

grant USAGE on sequence public.code_kind_attempts_id_seq to service_role;

grant DELETE on table public.device_tokens to service_role;

grant INSERT on table public.device_tokens to service_role;

grant MAINTAIN on table public.device_tokens to service_role;

grant REFERENCES on table public.device_tokens to service_role;

grant SELECT on table public.device_tokens to service_role;

grant TRIGGER on table public.device_tokens to service_role;

grant TRUNCATE on table public.device_tokens to service_role;

grant UPDATE on table public.device_tokens to service_role;

grant SELECT on table public.invites to authenticated;

grant DELETE on table public.invites to service_role;

grant INSERT on table public.invites to service_role;

grant MAINTAIN on table public.invites to service_role;

grant REFERENCES on table public.invites to service_role;

grant SELECT on table public.invites to service_role;

grant TRIGGER on table public.invites to service_role;

grant TRUNCATE on table public.invites to service_role;

grant UPDATE on table public.invites to service_role;

grant SELECT on table public.member_settlements to authenticated;

grant DELETE on table public.member_settlements to service_role;

grant INSERT on table public.member_settlements to service_role;

grant MAINTAIN on table public.member_settlements to service_role;

grant REFERENCES on table public.member_settlements to service_role;

grant SELECT on table public.member_settlements to service_role;

grant TRIGGER on table public.member_settlements to service_role;

grant TRUNCATE on table public.member_settlements to service_role;

grant UPDATE on table public.member_settlements to service_role;

grant SELECT on sequence public.member_settlements_id_seq to anon;

grant UPDATE on sequence public.member_settlements_id_seq to anon;

grant USAGE on sequence public.member_settlements_id_seq to anon;

grant SELECT on sequence public.member_settlements_id_seq to authenticated;

grant UPDATE on sequence public.member_settlements_id_seq to authenticated;

grant USAGE on sequence public.member_settlements_id_seq to authenticated;

grant SELECT on sequence public.member_settlements_id_seq to service_role;

grant UPDATE on sequence public.member_settlements_id_seq to service_role;

grant USAGE on sequence public.member_settlements_id_seq to service_role;

grant SELECT on table public.members to authenticated;

grant DELETE on table public.members to service_role;

grant INSERT on table public.members to service_role;

grant MAINTAIN on table public.members to service_role;

grant REFERENCES on table public.members to service_role;

grant SELECT on table public.members to service_role;

grant TRIGGER on table public.members to service_role;

grant TRUNCATE on table public.members to service_role;

grant UPDATE on table public.members to service_role;

grant SELECT on table public.messages to authenticated;

grant DELETE on table public.messages to service_role;

grant INSERT on table public.messages to service_role;

grant MAINTAIN on table public.messages to service_role;

grant REFERENCES on table public.messages to service_role;

grant SELECT on table public.messages to service_role;

grant TRIGGER on table public.messages to service_role;

grant TRUNCATE on table public.messages to service_role;

grant UPDATE on table public.messages to service_role;

grant SELECT on table public.messages_archive to authenticated;

grant DELETE on table public.messages_archive to service_role;

grant INSERT on table public.messages_archive to service_role;

grant MAINTAIN on table public.messages_archive to service_role;

grant REFERENCES on table public.messages_archive to service_role;

grant SELECT on table public.messages_archive to service_role;

grant TRIGGER on table public.messages_archive to service_role;

grant TRUNCATE on table public.messages_archive to service_role;

grant UPDATE on table public.messages_archive to service_role;

grant SELECT on sequence public.messages_id_seq to anon;

grant UPDATE on sequence public.messages_id_seq to anon;

grant USAGE on sequence public.messages_id_seq to anon;

grant SELECT on sequence public.messages_id_seq to authenticated;

grant UPDATE on sequence public.messages_id_seq to authenticated;

grant USAGE on sequence public.messages_id_seq to authenticated;

grant SELECT on sequence public.messages_id_seq to service_role;

grant UPDATE on sequence public.messages_id_seq to service_role;

grant USAGE on sequence public.messages_id_seq to service_role;

grant SELECT on table public.officer_snapshots to authenticated;

grant DELETE on table public.officer_snapshots to service_role;

grant INSERT on table public.officer_snapshots to service_role;

grant MAINTAIN on table public.officer_snapshots to service_role;

grant REFERENCES on table public.officer_snapshots to service_role;

grant SELECT on table public.officer_snapshots to service_role;

grant TRIGGER on table public.officer_snapshots to service_role;

grant TRUNCATE on table public.officer_snapshots to service_role;

grant UPDATE on table public.officer_snapshots to service_role;

grant SELECT on table public.officer_statements to authenticated;

grant DELETE on table public.officer_statements to service_role;

grant INSERT on table public.officer_statements to service_role;

grant MAINTAIN on table public.officer_statements to service_role;

grant REFERENCES on table public.officer_statements to service_role;

grant SELECT on table public.officer_statements to service_role;

grant TRIGGER on table public.officer_statements to service_role;

grant TRUNCATE on table public.officer_statements to service_role;

grant UPDATE on table public.officer_statements to service_role;

grant DELETE on table public.payment_proofs to service_role;

grant INSERT on table public.payment_proofs to service_role;

grant MAINTAIN on table public.payment_proofs to service_role;

grant REFERENCES on table public.payment_proofs to service_role;

grant SELECT on table public.payment_proofs to service_role;

grant TRIGGER on table public.payment_proofs to service_role;

grant TRUNCATE on table public.payment_proofs to service_role;

grant UPDATE on table public.payment_proofs to service_role;

grant SELECT on table public.payment_requests to authenticated;

grant DELETE on table public.payment_requests to service_role;

grant INSERT on table public.payment_requests to service_role;

grant MAINTAIN on table public.payment_requests to service_role;

grant REFERENCES on table public.payment_requests to service_role;

grant SELECT on table public.payment_requests to service_role;

grant TRIGGER on table public.payment_requests to service_role;

grant TRUNCATE on table public.payment_requests to service_role;

grant UPDATE on table public.payment_requests to service_role;

grant SELECT on sequence public.payment_requests_id_seq to anon;

grant UPDATE on sequence public.payment_requests_id_seq to anon;

grant USAGE on sequence public.payment_requests_id_seq to anon;

grant SELECT on sequence public.payment_requests_id_seq to authenticated;

grant UPDATE on sequence public.payment_requests_id_seq to authenticated;

grant USAGE on sequence public.payment_requests_id_seq to authenticated;

grant SELECT on sequence public.payment_requests_id_seq to service_role;

grant UPDATE on sequence public.payment_requests_id_seq to service_role;

grant USAGE on sequence public.payment_requests_id_seq to service_role;

grant DELETE on table public.platform_admins to service_role;

grant INSERT on table public.platform_admins to service_role;

grant MAINTAIN on table public.platform_admins to service_role;

grant REFERENCES on table public.platform_admins to service_role;

grant SELECT on table public.platform_admins to service_role;

grant TRIGGER on table public.platform_admins to service_role;

grant TRUNCATE on table public.platform_admins to service_role;

grant UPDATE on table public.platform_admins to service_role;

grant DELETE on table public.push_log to service_role;

grant INSERT on table public.push_log to service_role;

grant MAINTAIN on table public.push_log to service_role;

grant REFERENCES on table public.push_log to service_role;

grant SELECT on table public.push_log to service_role;

grant TRIGGER on table public.push_log to service_role;

grant TRUNCATE on table public.push_log to service_role;

grant UPDATE on table public.push_log to service_role;

grant SELECT on sequence public.push_log_id_seq to anon;

grant UPDATE on sequence public.push_log_id_seq to anon;

grant USAGE on sequence public.push_log_id_seq to anon;

grant SELECT on sequence public.push_log_id_seq to authenticated;

grant UPDATE on sequence public.push_log_id_seq to authenticated;

grant USAGE on sequence public.push_log_id_seq to authenticated;

grant SELECT on sequence public.push_log_id_seq to service_role;

grant UPDATE on sequence public.push_log_id_seq to service_role;

grant USAGE on sequence public.push_log_id_seq to service_role;

grant DELETE on table public.push_subs to anon;

grant INSERT on table public.push_subs to anon;

grant MAINTAIN on table public.push_subs to anon;

grant REFERENCES on table public.push_subs to anon;

grant SELECT on table public.push_subs to anon;

grant TRIGGER on table public.push_subs to anon;

grant TRUNCATE on table public.push_subs to anon;

grant UPDATE on table public.push_subs to anon;

grant DELETE on table public.push_subs to authenticated;

grant INSERT on table public.push_subs to authenticated;

grant MAINTAIN on table public.push_subs to authenticated;

grant REFERENCES on table public.push_subs to authenticated;

grant SELECT on table public.push_subs to authenticated;

grant TRIGGER on table public.push_subs to authenticated;

grant TRUNCATE on table public.push_subs to authenticated;

grant UPDATE on table public.push_subs to authenticated;

grant DELETE on table public.push_subs to service_role;

grant INSERT on table public.push_subs to service_role;

grant MAINTAIN on table public.push_subs to service_role;

grant REFERENCES on table public.push_subs to service_role;

grant SELECT on table public.push_subs to service_role;

grant TRIGGER on table public.push_subs to service_role;

grant TRUNCATE on table public.push_subs to service_role;

grant UPDATE on table public.push_subs to service_role;

grant SELECT on sequence public.push_subs_id_seq to anon;

grant UPDATE on sequence public.push_subs_id_seq to anon;

grant USAGE on sequence public.push_subs_id_seq to anon;

grant SELECT on sequence public.push_subs_id_seq to authenticated;

grant UPDATE on sequence public.push_subs_id_seq to authenticated;

grant USAGE on sequence public.push_subs_id_seq to authenticated;

grant SELECT on sequence public.push_subs_id_seq to service_role;

grant UPDATE on sequence public.push_subs_id_seq to service_role;

grant USAGE on sequence public.push_subs_id_seq to service_role;

grant DELETE on table public.recovery_attempts to service_role;

grant INSERT on table public.recovery_attempts to service_role;

grant MAINTAIN on table public.recovery_attempts to service_role;

grant REFERENCES on table public.recovery_attempts to service_role;

grant SELECT on table public.recovery_attempts to service_role;

grant TRIGGER on table public.recovery_attempts to service_role;

grant TRUNCATE on table public.recovery_attempts to service_role;

grant UPDATE on table public.recovery_attempts to service_role;

grant DELETE on table public.recovery_codes to anon;

grant INSERT on table public.recovery_codes to anon;

grant MAINTAIN on table public.recovery_codes to anon;

grant REFERENCES on table public.recovery_codes to anon;

grant SELECT on table public.recovery_codes to anon;

grant TRIGGER on table public.recovery_codes to anon;

grant TRUNCATE on table public.recovery_codes to anon;

grant UPDATE on table public.recovery_codes to anon;

grant DELETE on table public.recovery_codes to authenticated;

grant INSERT on table public.recovery_codes to authenticated;

grant MAINTAIN on table public.recovery_codes to authenticated;

grant REFERENCES on table public.recovery_codes to authenticated;

grant SELECT on table public.recovery_codes to authenticated;

grant TRIGGER on table public.recovery_codes to authenticated;

grant TRUNCATE on table public.recovery_codes to authenticated;

grant UPDATE on table public.recovery_codes to authenticated;

grant DELETE on table public.recovery_codes to service_role;

grant INSERT on table public.recovery_codes to service_role;

grant MAINTAIN on table public.recovery_codes to service_role;

grant REFERENCES on table public.recovery_codes to service_role;

grant SELECT on table public.recovery_codes to service_role;

grant TRIGGER on table public.recovery_codes to service_role;

grant TRUNCATE on table public.recovery_codes to service_role;

grant UPDATE on table public.recovery_codes to service_role;

grant DELETE on table public.recovery_redeem_attempts to anon;

grant INSERT on table public.recovery_redeem_attempts to anon;

grant MAINTAIN on table public.recovery_redeem_attempts to anon;

grant REFERENCES on table public.recovery_redeem_attempts to anon;

grant SELECT on table public.recovery_redeem_attempts to anon;

grant TRIGGER on table public.recovery_redeem_attempts to anon;

grant TRUNCATE on table public.recovery_redeem_attempts to anon;

grant UPDATE on table public.recovery_redeem_attempts to anon;

grant DELETE on table public.recovery_redeem_attempts to authenticated;

grant INSERT on table public.recovery_redeem_attempts to authenticated;

grant MAINTAIN on table public.recovery_redeem_attempts to authenticated;

grant REFERENCES on table public.recovery_redeem_attempts to authenticated;

grant SELECT on table public.recovery_redeem_attempts to authenticated;

grant TRIGGER on table public.recovery_redeem_attempts to authenticated;

grant TRUNCATE on table public.recovery_redeem_attempts to authenticated;

grant UPDATE on table public.recovery_redeem_attempts to authenticated;

grant DELETE on table public.recovery_redeem_attempts to service_role;

grant INSERT on table public.recovery_redeem_attempts to service_role;

grant MAINTAIN on table public.recovery_redeem_attempts to service_role;

grant REFERENCES on table public.recovery_redeem_attempts to service_role;

grant SELECT on table public.recovery_redeem_attempts to service_role;

grant TRIGGER on table public.recovery_redeem_attempts to service_role;

grant TRUNCATE on table public.recovery_redeem_attempts to service_role;

grant UPDATE on table public.recovery_redeem_attempts to service_role;

grant SELECT on sequence public.recovery_redeem_attempts_id_seq to anon;

grant UPDATE on sequence public.recovery_redeem_attempts_id_seq to anon;

grant USAGE on sequence public.recovery_redeem_attempts_id_seq to anon;

grant SELECT on sequence public.recovery_redeem_attempts_id_seq to authenticated;

grant UPDATE on sequence public.recovery_redeem_attempts_id_seq to authenticated;

grant USAGE on sequence public.recovery_redeem_attempts_id_seq to authenticated;

grant SELECT on sequence public.recovery_redeem_attempts_id_seq to service_role;

grant UPDATE on sequence public.recovery_redeem_attempts_id_seq to service_role;

grant USAGE on sequence public.recovery_redeem_attempts_id_seq to service_role;

grant DELETE on table public.security_keys to service_role;

grant INSERT on table public.security_keys to service_role;

grant MAINTAIN on table public.security_keys to service_role;

grant REFERENCES on table public.security_keys to service_role;

grant SELECT on table public.security_keys to service_role;

grant TRIGGER on table public.security_keys to service_role;

grant TRUNCATE on table public.security_keys to service_role;

grant UPDATE on table public.security_keys to service_role;

grant EXECUTE on function public.admin_battalions() to authenticated;

grant EXECUTE on function public.admin_battalions() to service_role;

grant EXECUTE on function public.admin_codes() to authenticated;

grant EXECUTE on function public.admin_codes() to service_role;

grant EXECUTE on function public.admin_new_code(p_note text) to authenticated;

grant EXECUTE on function public.admin_new_code(p_note text) to service_role;

grant EXECUTE on function public.admin_revoke_code(p_code text) to authenticated;

grant EXECUTE on function public.admin_revoke_code(p_code text) to service_role;

grant EXECUTE on function public.archive_old_chat(p_b uuid) to service_role;

grant EXECUTE on function public.cancel_payment(p_id bigint) to authenticated;

grant EXECUTE on function public.cancel_payment(p_id bigint) to service_role;

grant EXECUTE on function public.chat_ping() to authenticated;

grant EXECUTE on function public.chat_ping() to service_role;

grant EXECUTE on function public.chat_receipts() to authenticated;

grant EXECUTE on function public.chat_receipts() to service_role;

grant EXECUTE on function public.chat_set_typing() to authenticated;

grant EXECUTE on function public.chat_set_typing() to service_role;

grant EXECUTE on function public.chat_typing_now() to authenticated;

grant EXECUTE on function public.chat_typing_now() to service_role;

grant EXECUTE on function public.clear_chat() to authenticated;

grant EXECUTE on function public.clear_chat() to service_role;

grant EXECUTE on function public.code_kind(p_code text) to anon;

grant EXECUTE on function public.code_kind(p_code text) to authenticated;

grant EXECUTE on function public.code_kind(p_code text) to service_role;

grant EXECUTE on function public.create_invite(p_kind text, p_officer_ref text, p_name text) to authenticated;

grant EXECUTE on function public.create_invite(p_kind text, p_officer_ref text, p_name text) to service_role;

grant EXECUTE on function public.decide_payment(p_id bigint, p_confirm boolean, p_amount numeric, p_note text) to authenticated;

grant EXECUTE on function public.decide_payment(p_id bigint, p_confirm boolean, p_amount numeric, p_note text) to service_role;

grant EXECUTE on function public.del_push_sub(p_endpoint text) to authenticated;

grant EXECUTE on function public.del_push_sub(p_endpoint text) to service_role;

grant EXECUTE on function public.delete_message(p_id bigint) to authenticated;

grant EXECUTE on function public.delete_message(p_id bigint) to service_role;

grant EXECUTE on function public.delete_my_account() to authenticated;

grant EXECUTE on function public.delete_my_account() to service_role;

grant EXECUTE on function public.discharge_member(p_user uuid, p_name text, p_fee_full numeric, p_prorated numeric, p_paid numeric, p_bal numeric, p_cash numeric, p_served integer, p_period integer) to authenticated;

grant EXECUTE on function public.discharge_member(p_user uuid, p_name text, p_fee_full numeric, p_prorated numeric, p_paid numeric, p_bal numeric, p_cash numeric, p_served integer, p_period integer) to service_role;

grant EXECUTE on function public.enforce_battalion_code() to public;

grant EXECUTE on function public.enforce_battalion_code() to anon;

grant EXECUTE on function public.enforce_battalion_code() to authenticated;

grant EXECUTE on function public.enforce_battalion_code() to service_role;

grant EXECUTE on function public.gas_validate(p_base jsonb, p_new jsonb) to service_role;

grant EXECUTE on function public.get_payment_proof(p_id bigint) to authenticated;

grant EXECUTE on function public.get_payment_proof(p_id bigint) to service_role;

grant EXECUTE on function public.hand_over(p_to uuid, p_base integer, p_data jsonb) to authenticated;

grant EXECUTE on function public.hand_over(p_to uuid, p_base integer, p_data jsonb) to service_role;

grant EXECUTE on function public.invites_require_officer_link() to public;

grant EXECUTE on function public.invites_require_officer_link() to anon;

grant EXECUTE on function public.invites_require_officer_link() to authenticated;

grant EXECUTE on function public.invites_require_officer_link() to service_role;

grant EXECUTE on function public.is_admin() to authenticated;

grant EXECUTE on function public.is_admin() to service_role;

grant EXECUTE on function public.is_manager() to authenticated;

grant EXECUTE on function public.is_manager() to service_role;

grant EXECUTE on function public.is_usable_member() to anon;

grant EXECUTE on function public.is_usable_member() to authenticated;

grant EXECUTE on function public.is_usable_member() to service_role;

grant EXECUTE on function public.issue_recovery_code(p_officer_user uuid) to authenticated;

grant EXECUTE on function public.issue_recovery_code(p_officer_user uuid) to service_role;

grant EXECUTE on function public.join_with_code(p_code text) to authenticated;

grant EXECUTE on function public.join_with_code(p_code text) to service_role;

grant EXECUTE on function public.mark_delivered(p_id bigint) to authenticated;

grant EXECUTE on function public.mark_delivered(p_id bigint) to service_role;

grant EXECUTE on function public.mark_read() to authenticated;

grant EXECUTE on function public.mark_read() to service_role;

grant EXECUTE on function public.mentions_count() to authenticated;

grant EXECUTE on function public.mentions_count() to service_role;

grant EXECUTE on function public.msg_is_complaint(p_id bigint) to authenticated;

grant EXECUTE on function public.msg_is_complaint(p_id bigint) to service_role;

grant EXECUTE on function public.msg_mine(p_id bigint) to authenticated;

grant EXECUTE on function public.msg_mine(p_id bigint) to service_role;

grant EXECUTE on function public.my_battalion() to authenticated;

grant EXECUTE on function public.my_battalion() to service_role;

grant EXECUTE on function public.my_officer_ref() to authenticated;

grant EXECUTE on function public.my_officer_ref() to service_role;

grant EXECUTE on function public.my_role() to authenticated;

grant EXECUTE on function public.my_role() to service_role;

grant EXECUTE on function public.publish_snapshots(p_items jsonb) to authenticated;

grant EXECUTE on function public.publish_snapshots(p_items jsonb) to service_role;

grant EXECUTE on function public.publish_snapshots_v2(p_base integer, p_items jsonb) to authenticated;

grant EXECUTE on function public.publish_snapshots_v2(p_base integer, p_items jsonb) to service_role;

grant EXECUTE on function public.publish_statements_v2(p_base integer, p_items jsonb) to authenticated;

grant EXECUTE on function public.publish_statements_v2(p_base integer, p_items jsonb) to service_role;

grant EXECUTE on function public.purge_old_messages() to service_role;

grant EXECUTE on function public.purge_old_proofs() to service_role;

grant EXECUTE on function public.recover_key(p_name text) to anon;

grant EXECUTE on function public.recover_key(p_name text) to authenticated;

grant EXECUTE on function public.recover_key(p_name text) to service_role;

grant EXECUTE on function public.redeem_recovery_code(p_code text, p_new_password text) to anon;

grant EXECUTE on function public.redeem_recovery_code(p_code text, p_new_password text) to authenticated;

grant EXECUTE on function public.redeem_recovery_code(p_code text, p_new_password text) to service_role;

grant EXECUTE on function public.register_battalion(p_code text, p_name text, p_my_name text) to authenticated;

grant EXECUTE on function public.register_battalion(p_code text, p_name text, p_my_name text) to service_role;

grant EXECUTE on function public.register_device(p_token text, p_platform text) to authenticated;

grant EXECUTE on function public.register_device(p_token text, p_platform text) to service_role;

grant EXECUTE on function public.remove_member(p_user uuid) to authenticated;

grant EXECUTE on function public.remove_member(p_user uuid) to service_role;

grant EXECUTE on function public.revoke_invite(p_code text) to authenticated;

grant EXECUTE on function public.revoke_invite(p_code text) to service_role;

grant EXECUTE on function public.save_data(p_base integer, p_data jsonb, p_force boolean) to authenticated;

grant EXECUTE on function public.save_data(p_base integer, p_data jsonb, p_force boolean) to service_role;

grant EXECUTE on function public.save_data_v2(p_base integer, p_data jsonb) to authenticated;

grant EXECUTE on function public.save_data_v2(p_base integer, p_data jsonb) to service_role;

grant EXECUTE on function public.save_push_sub(p_endpoint text, p_p256dh text, p_auth text, p_ua text) to authenticated;

grant EXECUTE on function public.save_push_sub(p_endpoint text, p_p256dh text, p_auth text, p_ua text) to service_role;

grant EXECUTE on function public.send_message(p_body text, p_mentions uuid[], p_reply_to bigint, p_kind text) to authenticated;

grant EXECUTE on function public.send_message(p_body text, p_mentions uuid[], p_reply_to bigint, p_kind text) to service_role;

grant EXECUTE on function public.set_muted(p_user uuid, p_muted boolean) to authenticated;

grant EXECUTE on function public.set_muted(p_user uuid, p_muted boolean) to service_role;

grant EXECUTE on function public.set_security_key(p_question text, p_answer_len integer, p_salt text, p_nonce text, p_ciphertext text, p_iters integer) to authenticated;

grant EXECUTE on function public.set_security_key(p_question text, p_answer_len integer, p_salt text, p_nonce text, p_ciphertext text, p_iters integer) to service_role;

grant EXECUTE on function public.submit_payment(p_amount numeric, p_note text, p_proof text, p_key text) to authenticated;

grant EXECUTE on function public.submit_payment(p_amount numeric, p_note text, p_proof text, p_key text) to service_role;

grant EXECUTE on function public.sufra_is_manager(p_battalion uuid) to authenticated;

grant EXECUTE on function public.sufra_is_manager(p_battalion uuid) to service_role;

grant EXECUTE on function public.sufra_norm_name(t text) to public;

grant EXECUTE on function public.sufra_norm_name(t text) to anon;

grant EXECUTE on function public.sufra_norm_name(t text) to authenticated;

grant EXECUTE on function public.sufra_norm_name(t text) to service_role;

grant EXECUTE on function public.unread_count() to authenticated;

grant EXECUTE on function public.unread_count() to service_role;

grant EXECUTE on function public.unregister_device(p_token text) to authenticated;

grant EXECUTE on function public.unregister_device(p_token text) to service_role;

grant USAGE on schema public to public;

grant USAGE on schema public to postgres;

grant USAGE on schema public to anon;

grant USAGE on schema public to authenticated;

grant USAGE on schema public to service_role;

alter default privileges for role supabase_admin in schema public grant UPDATE on sequences to postgres;

alter default privileges for role supabase_admin in schema public grant UPDATE on sequences to anon;

alter default privileges for role supabase_admin in schema public grant SELECT on sequences to anon;

alter default privileges for role supabase_admin in schema public grant USAGE on sequences to postgres;

alter default privileges for role supabase_admin in schema public grant SELECT on sequences to postgres;

alter default privileges for role supabase_admin in schema public grant USAGE on sequences to service_role;

alter default privileges for role supabase_admin in schema public grant UPDATE on sequences to service_role;

alter default privileges for role supabase_admin in schema public grant SELECT on sequences to service_role;

alter default privileges for role supabase_admin in schema public grant USAGE on sequences to authenticated;

alter default privileges for role supabase_admin in schema public grant UPDATE on sequences to authenticated;

alter default privileges for role supabase_admin in schema public grant SELECT on sequences to authenticated;

alter default privileges for role supabase_admin in schema public grant USAGE on sequences to anon;

alter default privileges for role supabase_admin in schema public grant EXECUTE on functions to service_role;

alter default privileges for role supabase_admin in schema public grant EXECUTE on functions to authenticated;

alter default privileges for role supabase_admin in schema public grant EXECUTE on functions to anon;

alter default privileges for role supabase_admin in schema public grant EXECUTE on functions to postgres;

alter default privileges for role supabase_admin in schema public grant SELECT on tables to service_role;

alter default privileges for role supabase_admin in schema public grant INSERT on tables to postgres;

alter default privileges for role supabase_admin in schema public grant SELECT on tables to postgres;

alter default privileges for role supabase_admin in schema public grant UPDATE on tables to postgres;

alter default privileges for role supabase_admin in schema public grant DELETE on tables to postgres;

alter default privileges for role supabase_admin in schema public grant TRUNCATE on tables to postgres;

alter default privileges for role supabase_admin in schema public grant REFERENCES on tables to postgres;

alter default privileges for role supabase_admin in schema public grant TRIGGER on tables to postgres;

alter default privileges for role supabase_admin in schema public grant MAINTAIN on tables to postgres;

alter default privileges for role supabase_admin in schema public grant INSERT on tables to anon;

alter default privileges for role supabase_admin in schema public grant SELECT on tables to anon;

alter default privileges for role supabase_admin in schema public grant UPDATE on tables to anon;

alter default privileges for role supabase_admin in schema public grant DELETE on tables to anon;

alter default privileges for role supabase_admin in schema public grant TRUNCATE on tables to anon;

alter default privileges for role supabase_admin in schema public grant REFERENCES on tables to anon;

alter default privileges for role supabase_admin in schema public grant TRIGGER on tables to anon;

alter default privileges for role supabase_admin in schema public grant MAINTAIN on tables to anon;

alter default privileges for role supabase_admin in schema public grant INSERT on tables to authenticated;

alter default privileges for role supabase_admin in schema public grant SELECT on tables to authenticated;

alter default privileges for role supabase_admin in schema public grant UPDATE on tables to authenticated;

alter default privileges for role supabase_admin in schema public grant DELETE on tables to authenticated;

alter default privileges for role supabase_admin in schema public grant TRUNCATE on tables to authenticated;

alter default privileges for role supabase_admin in schema public grant REFERENCES on tables to authenticated;

alter default privileges for role supabase_admin in schema public grant TRIGGER on tables to authenticated;

alter default privileges for role supabase_admin in schema public grant MAINTAIN on tables to authenticated;

alter default privileges for role supabase_admin in schema public grant INSERT on tables to service_role;

alter default privileges for role supabase_admin in schema public grant UPDATE on tables to service_role;

alter default privileges for role supabase_admin in schema public grant DELETE on tables to service_role;

alter default privileges for role supabase_admin in schema public grant TRUNCATE on tables to service_role;

alter default privileges for role supabase_admin in schema public grant REFERENCES on tables to service_role;

alter default privileges for role supabase_admin in schema public grant TRIGGER on tables to service_role;

alter default privileges for role supabase_admin in schema public grant MAINTAIN on tables to service_role;

alter default privileges for role postgres in schema public grant USAGE on sequences to service_role;

alter default privileges for role postgres in schema public grant USAGE on sequences to authenticated;

alter default privileges for role postgres in schema public grant SELECT on sequences to service_role;

alter default privileges for role postgres in schema public grant UPDATE on sequences to service_role;

alter default privileges for role postgres in schema public grant SELECT on sequences to anon;

alter default privileges for role postgres in schema public grant UPDATE on sequences to anon;

alter default privileges for role postgres in schema public grant USAGE on sequences to anon;

alter default privileges for role postgres in schema public grant SELECT on sequences to authenticated;

alter default privileges for role postgres in schema public grant UPDATE on sequences to authenticated;

alter default privileges for role postgres in schema public grant EXECUTE on functions to authenticated;

alter default privileges for role postgres in schema public grant EXECUTE on functions to service_role;

alter default privileges for role postgres in schema public grant EXECUTE on functions to anon;

alter default privileges for role postgres in schema public grant INSERT on tables to service_role;

alter default privileges for role postgres in schema public grant MAINTAIN on tables to authenticated;

alter default privileges for role postgres in schema public grant TRIGGER on tables to authenticated;

alter default privileges for role postgres in schema public grant REFERENCES on tables to authenticated;

alter default privileges for role postgres in schema public grant TRUNCATE on tables to authenticated;

alter default privileges for role postgres in schema public grant DELETE on tables to authenticated;

alter default privileges for role postgres in schema public grant UPDATE on tables to authenticated;

alter default privileges for role postgres in schema public grant SELECT on tables to authenticated;

alter default privileges for role postgres in schema public grant INSERT on tables to authenticated;

alter default privileges for role postgres in schema public grant MAINTAIN on tables to anon;

alter default privileges for role postgres in schema public grant TRIGGER on tables to anon;

alter default privileges for role postgres in schema public grant INSERT on tables to anon;

alter default privileges for role postgres in schema public grant REFERENCES on tables to anon;

alter default privileges for role postgres in schema public grant UPDATE on tables to anon;

alter default privileges for role postgres in schema public grant SELECT on tables to anon;

alter default privileges for role postgres in schema public grant TRUNCATE on tables to anon;

alter default privileges for role postgres in schema public grant DELETE on tables to anon;

alter default privileges for role postgres in schema public grant SELECT on tables to service_role;

alter default privileges for role postgres in schema public grant UPDATE on tables to service_role;

alter default privileges for role postgres in schema public grant DELETE on tables to service_role;

alter default privileges for role postgres in schema public grant TRUNCATE on tables to service_role;

alter default privileges for role postgres in schema public grant REFERENCES on tables to service_role;

alter default privileges for role postgres in schema public grant TRIGGER on tables to service_role;

alter default privileges for role postgres in schema public grant MAINTAIN on tables to service_role;

comment on function public.recover_key(p_name text) is 'مقفولة بقرار ٢٠٢٦-١٢-١٨: الاسترجاع بالسؤال اتشال، والاسترجاع بكود من مسؤول الكتيبة.';

comment on function public.set_security_key(p_question text, p_answer_len integer, p_salt text, p_nonce text, p_ciphertext text, p_iters integer) is 'مقفولة بقرار ٢٠٢٦-١٢-١٨: مفيش سؤال أمان جديد بيتخزن.';

comment on function public.sufra_is_manager(p_battalion uuid) is 'هل اللي بينادي مسؤول (صاحب أو نائب) في الكتيبة دي؟ المصدر auth.uid() وmembers.role.';
