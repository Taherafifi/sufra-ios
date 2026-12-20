-- Sufra: baseline of the production `public` schema (schema-only snapshot).
-- Source: production project rooooavlrlvveuznoxul, generated 2026-12-21.
-- Scope: schema `public` only. No rows, no data, no row counts.
-- The repo's earlier migrations only carried 3 tables (code_attempts, recovery_codes,
-- recovery_redeem_attempts); every other object was created straight on production.
-- This set is the missing baseline so a fresh database can be built to match production.
--
-- Generated with pg_catalog queries (tables/columns/constraints/indexes/RLS, functions,
-- policies, grants). Statements are written to be safe on a fresh database.

create extension if not exists pg_stat_statements with schema extensions;

create extension if not exists "uuid-ossp" with schema extensions;

create extension if not exists pgcrypto with schema extensions;

create extension if not exists supabase_vault with schema vault;

create extension if not exists pg_cron with schema pg_catalog;

create extension if not exists pg_net with schema extensions;

create sequence if not exists public.code_kind_attempts_id_seq as bigint increment by 1 minvalue 1 maxvalue 9223372036854775807 start with 1 cache 1 no cycle;

create sequence if not exists public.member_settlements_id_seq as bigint increment by 1 minvalue 1 maxvalue 9223372036854775807 start with 1 cache 1 no cycle;

create sequence if not exists public.messages_id_seq as bigint increment by 1 minvalue 1 maxvalue 9223372036854775807 start with 1 cache 1 no cycle;

create sequence if not exists public.payment_requests_id_seq as bigint increment by 1 minvalue 1 maxvalue 9223372036854775807 start with 1 cache 1 no cycle;

create sequence if not exists public.push_log_id_seq as bigint increment by 1 minvalue 1 maxvalue 9223372036854775807 start with 1 cache 1 no cycle;

create sequence if not exists public.push_subs_id_seq as bigint increment by 1 minvalue 1 maxvalue 9223372036854775807 start with 1 cache 1 no cycle;

create sequence if not exists public.recovery_redeem_attempts_id_seq as bigint increment by 1 minvalue 1 maxvalue 9223372036854775807 start with 1 cache 1 no cycle;

create table if not exists public.battalion_data (battalion_id uuid not null, data jsonb default '{}'::jsonb not null, version integer default 0 not null, updated_at timestamp with time zone default now() not null, updated_by uuid);

create table if not exists public.battalions (id uuid default gen_random_uuid() not null, name text not null, created_at timestamp with time zone default now() not null, gas_enrolled boolean default false not null, gas_enabled boolean default false not null);

create table if not exists public.chat_reads (user_id uuid not null, last_read_id bigint default 0 not null, last_delivered_id bigint default 0 not null, last_seen timestamp with time zone default now() not null);

create table if not exists public.chat_typing (user_id uuid not null, battalion_id uuid not null, name text not null, at timestamp with time zone default now() not null);

create table if not exists public.code_kind_attempts (id bigint default nextval('code_kind_attempts_id_seq'::regclass) not null, ip text not null, code_hash text not null, at timestamp with time zone default now() not null);

create table if not exists public.device_tokens (token text not null, user_id uuid not null, battalion_id uuid not null, platform text, updated_at timestamp with time zone default now() not null);

create table if not exists public.invites (code text default upper(substr(replace((gen_random_uuid())::text, '-'::text, ''::text), 1, 12)) not null, kind text not null, battalion_id uuid, officer_ref text, display_name text, note text, created_by uuid, created_at timestamp with time zone default now() not null, expires_at timestamp with time zone default (now() + '30 days'::interval) not null, used_by uuid, used_at timestamp with time zone);

create table if not exists public.member_settlements (id bigint generated always as identity not null, battalion_id uuid not null, user_id uuid, officer_ref text, name text, fee_full numeric, prorated numeric, paid_fee numeric, balance numeric, cash_moved numeric, days_served integer, period_days integer, by_user uuid, by_name text, at timestamp with time zone default now() not null, note text);

create table if not exists public.members (battalion_id uuid not null, user_id uuid not null, role text not null, officer_ref text, display_name text not null, muted boolean default false not null, joined_at timestamp with time zone default now() not null, status text default 'active'::text not null, discharged_at timestamp with time zone, discharged_by uuid);

create table if not exists public.messages (id bigint generated always as identity not null, battalion_id uuid not null, user_id uuid, sender_name text not null, body text default ''::text not null, created_at timestamp with time zone default now() not null, deleted_at timestamp with time zone, mentions uuid[], reply_to bigint, kind text default 'chat'::text not null, owner uuid);

create table if not exists public.messages_archive (id bigint not null, battalion_id uuid not null, user_id uuid, sender_name text, body text, created_at timestamp with time zone, deleted_at timestamp with time zone, mentions uuid[], reply_to bigint, archived_at timestamp with time zone default now() not null);

create table if not exists public.officer_snapshots (battalion_id uuid not null, officer_ref text not null, data jsonb not null, updated_at timestamp with time zone default now() not null, content_hash text);

create table if not exists public.officer_statements (battalion_id uuid not null, officer_ref text not null, idx integer not null, label text, html text, content_hash text, updated_at timestamp with time zone default now() not null);

create table if not exists public.payment_proofs (request_id bigint not null, battalion_id uuid not null, data text not null, created_at timestamp with time zone default now() not null);

create table if not exists public.payment_requests (id bigint generated always as identity not null, battalion_id uuid not null, officer_ref text not null, user_id uuid, officer_name text not null, amount numeric(12,2) not null, note text, status text default 'pending'::text not null, created_at timestamp with time zone default now() not null, decided_at timestamp with time zone, decided_by uuid, confirmed_amount numeric(12,2), decision_note text, client_key text);

create table if not exists public.platform_admins (user_id uuid not null);

create table if not exists public.push_log (id bigint default nextval('push_log_id_seq'::regclass) not null, kind text not null, ref_id bigint not null, battalion_id uuid, created_at timestamp with time zone default now() not null);

create table if not exists public.push_subs (id bigint default nextval('push_subs_id_seq'::regclass) not null, user_id uuid not null, battalion_id uuid not null, endpoint text not null, p256dh text not null, auth text not null, ua text, created_at timestamp with time zone default now() not null, last_ok_at timestamp with time zone);

create table if not exists public.recovery_attempts (name_norm text not null, at timestamp with time zone default now() not null);

create table if not exists public.recovery_codes (id uuid default gen_random_uuid() not null, battalion_id uuid not null, user_id uuid not null, code_hash text not null, issued_by uuid not null, issued_at timestamp with time zone default now() not null, expires_at timestamp with time zone not null, used_at timestamp with time zone, attempts integer default 0 not null);

create table if not exists public.recovery_redeem_attempts (id bigint default nextval('recovery_redeem_attempts_id_seq'::regclass) not null, at timestamp with time zone default now() not null, code_hash text);

create table if not exists public.security_keys (user_id uuid not null, question text not null, answer_len integer not null, salt text not null, nonce text not null, ciphertext text not null, iters integer default 600000 not null, updated_at timestamp with time zone default now() not null);

alter sequence public.code_kind_attempts_id_seq owned by public.code_kind_attempts.id;

alter sequence public.member_settlements_id_seq owned by public.member_settlements.id;

alter sequence public.messages_id_seq owned by public.messages.id;

alter sequence public.payment_requests_id_seq owned by public.payment_requests.id;

alter sequence public.push_log_id_seq owned by public.push_log.id;

alter sequence public.push_subs_id_seq owned by public.push_subs.id;

alter sequence public.recovery_redeem_attempts_id_seq owned by public.recovery_redeem_attempts.id;

alter table public.battalion_data add constraint battalion_data_pkey PRIMARY KEY (battalion_id);

alter table public.battalions add constraint battalions_pkey PRIMARY KEY (id);

alter table public.chat_reads add constraint chat_reads_pkey PRIMARY KEY (user_id);

alter table public.chat_typing add constraint chat_typing_pkey PRIMARY KEY (user_id);

alter table public.code_kind_attempts add constraint code_kind_attempts_pkey PRIMARY KEY (id);

alter table public.device_tokens add constraint device_tokens_pkey PRIMARY KEY (token);

alter table public.invites add constraint invites_pkey PRIMARY KEY (code);

alter table public.member_settlements add constraint member_settlements_pkey PRIMARY KEY (id);

alter table public.members add constraint members_pkey PRIMARY KEY (battalion_id, user_id);

alter table public.messages add constraint messages_pkey PRIMARY KEY (id);

alter table public.messages_archive add constraint messages_archive_pkey PRIMARY KEY (id);

alter table public.officer_snapshots add constraint officer_snapshots_pkey PRIMARY KEY (battalion_id, officer_ref);

alter table public.officer_statements add constraint officer_statements_pkey PRIMARY KEY (battalion_id, officer_ref, idx);

alter table public.payment_proofs add constraint payment_proofs_pkey PRIMARY KEY (request_id);

alter table public.payment_requests add constraint payment_requests_pkey PRIMARY KEY (id);

alter table public.platform_admins add constraint platform_admins_pkey PRIMARY KEY (user_id);

alter table public.push_log add constraint push_log_pkey PRIMARY KEY (id);

alter table public.push_subs add constraint push_subs_pkey PRIMARY KEY (id);

alter table public.recovery_codes add constraint recovery_codes_pkey PRIMARY KEY (id);

alter table public.recovery_redeem_attempts add constraint recovery_redeem_attempts_pkey PRIMARY KEY (id);

alter table public.security_keys add constraint security_keys_pkey PRIMARY KEY (user_id);

alter table public.members add constraint members_user_id_key UNIQUE (user_id);

alter table public.push_log add constraint push_log_kind_ref_id_key UNIQUE (kind, ref_id);

alter table public.push_subs add constraint push_subs_endpoint_key UNIQUE (endpoint);

alter table public.recovery_codes add constraint recovery_codes_code_hash_key UNIQUE (code_hash);

alter table public.battalions add constraint battalions_name_check CHECK (((char_length(name) >= 2) AND (char_length(name) <= 80)));

alter table public.invites add constraint invites_check CHECK ((((kind = 'battalion'::text) AND (battalion_id IS NULL)) OR ((kind <> 'battalion'::text) AND (battalion_id IS NOT NULL))));

alter table public.invites add constraint invites_kind_check CHECK ((kind = ANY (ARRAY['battalion'::text, 'deputy'::text, 'officer'::text])));

alter table public.members add constraint members_display_name_check CHECK (((char_length(display_name) >= 1) AND (char_length(display_name) <= 60)));

alter table public.members add constraint members_role_check CHECK ((role = ANY (ARRAY['owner'::text, 'deputy'::text, 'officer'::text])));

alter table public.members add constraint members_status_chk CHECK ((status = ANY (ARRAY['active'::text, 'discharged'::text])));

alter table public.messages add constraint messages_kind_chk CHECK ((kind = ANY (ARRAY['chat'::text, 'complaint'::text, 'decision'::text])));

alter table public.payment_requests add constraint payment_requests_amount_check CHECK ((amount > (0)::numeric));

alter table public.payment_requests add constraint payment_requests_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'confirmed'::text, 'rejected'::text, 'cancelled'::text])));

alter table public.push_log add constraint push_log_kind_check CHECK ((kind = ANY (ARRAY['request'::text, 'chat'::text])));

alter table public.security_keys add constraint security_keys_answer_len_check CHECK ((answer_len >= 8));

alter table public.security_keys add constraint security_keys_iters_check CHECK (((iters >= 100000) AND (iters <= 2000000)));

alter table public.security_keys add constraint security_keys_question_check CHECK (((char_length(question) >= 3) AND (char_length(question) <= 200)));

alter table public.battalion_data add constraint battalion_data_battalion_id_fkey FOREIGN KEY (battalion_id) REFERENCES battalions(id) ON DELETE CASCADE;

alter table public.battalion_data add constraint battalion_data_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table public.chat_reads add constraint chat_reads_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.chat_typing add constraint chat_typing_battalion_id_fkey FOREIGN KEY (battalion_id) REFERENCES battalions(id) ON DELETE CASCADE;

alter table public.chat_typing add constraint chat_typing_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.device_tokens add constraint device_tokens_battalion_id_fkey FOREIGN KEY (battalion_id) REFERENCES battalions(id) ON DELETE CASCADE;

alter table public.device_tokens add constraint device_tokens_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.invites add constraint invites_battalion_id_fkey FOREIGN KEY (battalion_id) REFERENCES battalions(id) ON DELETE CASCADE;

alter table public.invites add constraint invites_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table public.invites add constraint invites_used_by_fkey FOREIGN KEY (used_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table public.member_settlements add constraint member_settlements_battalion_id_fkey FOREIGN KEY (battalion_id) REFERENCES battalions(id) ON DELETE CASCADE;

alter table public.members add constraint members_battalion_id_fkey FOREIGN KEY (battalion_id) REFERENCES battalions(id) ON DELETE CASCADE;

alter table public.members add constraint members_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.messages add constraint messages_battalion_id_fkey FOREIGN KEY (battalion_id) REFERENCES battalions(id) ON DELETE CASCADE;

alter table public.messages add constraint messages_reply_to_fkey FOREIGN KEY (reply_to) REFERENCES messages(id) ON DELETE SET NULL;

alter table public.messages add constraint messages_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table public.officer_snapshots add constraint officer_snapshots_battalion_id_fkey FOREIGN KEY (battalion_id) REFERENCES battalions(id) ON DELETE CASCADE;

alter table public.officer_statements add constraint officer_statements_battalion_id_fkey FOREIGN KEY (battalion_id) REFERENCES battalions(id) ON DELETE CASCADE;

alter table public.payment_proofs add constraint payment_proofs_battalion_id_fkey FOREIGN KEY (battalion_id) REFERENCES battalions(id) ON DELETE CASCADE;

alter table public.payment_proofs add constraint payment_proofs_request_id_fkey FOREIGN KEY (request_id) REFERENCES payment_requests(id) ON DELETE CASCADE;

alter table public.payment_requests add constraint payment_requests_battalion_id_fkey FOREIGN KEY (battalion_id) REFERENCES battalions(id) ON DELETE CASCADE;

alter table public.payment_requests add constraint payment_requests_decided_by_fkey FOREIGN KEY (decided_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table public.payment_requests add constraint payment_requests_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table public.platform_admins add constraint platform_admins_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.push_subs add constraint push_subs_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.security_keys add constraint security_keys_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

CREATE INDEX IF NOT EXISTS code_kind_attempts_ip_at ON public.code_kind_attempts USING btree (ip, at);

CREATE INDEX IF NOT EXISTS code_kind_attempts_code_at ON public.code_kind_attempts USING btree (code_hash, at);

CREATE INDEX IF NOT EXISTS device_tokens_bn_idx ON public.device_tokens USING btree (battalion_id);

CREATE INDEX IF NOT EXISTS members_battalion_idx ON public.members USING btree (battalion_id);

CREATE UNIQUE INDEX IF NOT EXISTS members_one_active_account_per_officer ON public.members USING btree (battalion_id, officer_ref) WHERE ((officer_ref IS NOT NULL) AND (btrim(officer_ref) <> ''::text) AND (status = 'active'::text));

CREATE INDEX IF NOT EXISTS members_officer_ref_idx ON public.members USING btree (officer_ref);

CREATE INDEX IF NOT EXISTS messages_bn_idx ON public.messages USING btree (battalion_id, id DESC);

CREATE INDEX IF NOT EXISTS messages_time_idx ON public.messages USING btree (created_at);

CREATE INDEX IF NOT EXISTS messages_archive_bat_created ON public.messages_archive USING btree (battalion_id, created_at DESC);

CREATE INDEX IF NOT EXISTS payproof_time_idx ON public.payment_proofs USING btree (created_at);

CREATE INDEX IF NOT EXISTS payreq_bn_idx ON public.payment_requests USING btree (battalion_id, status, created_at DESC);

CREATE UNIQUE INDEX IF NOT EXISTS payreq_ck_uniq ON public.payment_requests USING btree (user_id, client_key) WHERE (client_key IS NOT NULL);

CREATE INDEX IF NOT EXISTS push_log_battalion_idx ON public.push_log USING btree (battalion_id, created_at DESC);

CREATE INDEX IF NOT EXISTS recovery_attempts_name_at ON public.recovery_attempts USING btree (name_norm, at DESC);

CREATE INDEX IF NOT EXISTS recovery_codes_user ON public.recovery_codes USING btree (user_id);

CREATE INDEX IF NOT EXISTS recovery_codes_expiry ON public.recovery_codes USING btree (expires_at);

CREATE INDEX IF NOT EXISTS recovery_redeem_attempts_at ON public.recovery_redeem_attempts USING btree (at);

alter table public.battalion_data enable row level security;

alter table public.battalions enable row level security;

alter table public.chat_reads enable row level security;

alter table public.chat_typing enable row level security;

alter table public.code_kind_attempts enable row level security;

alter table public.device_tokens enable row level security;

alter table public.invites enable row level security;

alter table public.member_settlements enable row level security;

alter table public.members enable row level security;

alter table public.messages enable row level security;

alter table public.messages_archive enable row level security;

alter table public.officer_snapshots enable row level security;

alter table public.officer_statements enable row level security;

alter table public.payment_proofs enable row level security;

alter table public.payment_requests enable row level security;

alter table public.platform_admins enable row level security;

alter table public.push_log enable row level security;

alter table public.push_subs enable row level security;

alter table public.recovery_attempts enable row level security;

alter table public.recovery_codes enable row level security;

alter table public.recovery_redeem_attempts enable row level security;

alter table public.security_keys enable row level security;

alter table public.security_keys force row level security;
