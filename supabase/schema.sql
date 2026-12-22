-- ============================================================================
-- OwnPulse Supabase Schema — hardened bootstrap
-- For NEW projects only. NEVER re-run this file on an existing project:
-- it is an initialization script. Existing projects are updated with the
-- hardening_*.sql scripts instead.
--
-- Security model (GDPR / LPD friendly, multi-user ready):
--   * All tables are RLS-enabled and owner-scoped (user_id = auth.uid()).
--   * Anonymous (extension) access is minimal and whitelisted:
--       - find_contact_ids_by_urls() -> exact-URL dedup lookup (ids only)
--       - capture_contact()  -> whitelisted INSERT, always unclaimed row
--   * Anon has NO grants on any data table.
-- ============================================================================

-- Enable UUID extension
create extension if not exists "uuid-ossp";

-- ---------------------------------------------------------------------------
-- Companies
-- ---------------------------------------------------------------------------
create table companies (
  id uuid primary key default uuid_generate_v4(),
  name text not null unique,
  linkedin_url text,
  website_url text,
  city text,
  logo_url text,
  notes text,
  value decimal(12,2) default 0,
  user_id uuid references auth.users(id) default auth.uid(),
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

grant select, insert, update, delete on public.companies to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Contacts
--   user_id NULL = row captured anonymously by the extension (unclaimed).
--   The first authenticated edit claims it (user_id set); afterwards only
--   the owner sees it.
-- ---------------------------------------------------------------------------
create table contacts (
  id uuid primary key default uuid_generate_v4(),
  first_name text,
  last_name text,
  email text,
  linkedin_url text,
  threads_url text,
  instagram_url text,
  company text, -- Legacy/display name
  company_id uuid references companies(id) on delete set null,
  company_role text,
  status text default 'Prospect',
  list text default 'Prospects', -- Comma separated lists
  value decimal(12,2) default 0,
  phone text,
  location text,
  website text,
  avatar_url text,
  notes text,
  user_id uuid references auth.users(id), -- NULL = unclaimed (anon capture)
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

grant select, insert, update, delete on public.contacts to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Tasks
-- ---------------------------------------------------------------------------
create table tasks (
  id uuid primary key default uuid_generate_v4(),
  description text not null,
  due_date timestamptz,
  contact_id uuid references contacts(id) on delete cascade,
  completed boolean default false,
  priority text default 'Medium',
  category text default 'General',
  user_id uuid references auth.users(id) default auth.uid(),
  created_at timestamptz default now()
);

grant select, insert, update, delete on public.tasks to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Prospecting activity history
--   One row per outreach action. This is deliberately separate from the
--   contact's permanent notes and from tasks (future follow-ups).
-- ---------------------------------------------------------------------------
create table contact_activities (
  id uuid primary key default uuid_generate_v4(),
  contact_id uuid not null references contacts(id) on delete cascade,
  user_id uuid not null references auth.users(id) default auth.uid(),
  channel text not null check (channel in ('LinkedIn', 'Email', 'Phone', 'WhatsApp', 'SMS', 'Instagram', 'Threads', 'Other')),
  outcome text not null check (outcome in ('Message sent', 'Conversation started', 'No response', 'Follow-up needed', 'Meeting booked', 'Not interested', 'Wrong contact', 'Other')),
  note text,
  created_at timestamptz not null default now()
);

grant select, insert, update, delete on public.contact_activities to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Row Level Security — owner-scoped
-- ---------------------------------------------------------------------------
alter table companies enable row level security;
alter table contacts enable row level security;
alter table tasks enable row level security;
alter table contact_activities enable row level security;

create policy "owner_full_access" on contact_activities for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "owner_full_access" on companies for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "owner_full_access" on tasks for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- contacts: claim-on-edit semantics
create policy "owner_or_unclaimed_select" on contacts for select to authenticated
  using (user_id = auth.uid() or user_id is null);
create policy "owner_or_unclaimed_insert" on contacts for insert to authenticated
  with check (user_id = auth.uid() or user_id is null);
create policy "owner_claim_update" on contacts for update to authenticated
  using (user_id = auth.uid() or user_id is null)
  with check (user_id = auth.uid() or user_id is null);
create policy "owner_or_unclaimed_delete" on contacts for delete to authenticated
  using (user_id = auth.uid() or user_id is null);

-- ---------------------------------------------------------------------------
-- Anonymous extension access — minimal, whitelisted
-- ---------------------------------------------------------------------------

-- 1) URL-based dedup only (no emails/phones/notes exposed)
create view contact_urls as
select id, linkedin_url, threads_url, instagram_url
from contacts;

revoke all on contact_urls from public;
-- No anon grant on the view: it would let anyone holding the publishable key
-- list every contact's social URLs. The extension and the keep-alive use the
-- exact-match lookup below instead (see migration_find_contact_rpc.sql).

create or replace function find_contact_ids_by_urls(p_urls text[])
returns table (id uuid)
language sql
stable
security definer
set search_path = public
as $$
  select c.id
  from public.contacts c
  where coalesce(array_length(p_urls, 1), 0) between 1 and 12
    and not exists (select 1 from unnest(p_urls) u where u is null or length(u) > 500)
    and (
      c.linkedin_url = any (p_urls)
      or c.threads_url = any (p_urls)
      or c.instagram_url = any (p_urls)
    )
  order by c.created_at nulls last
  limit 5;
$$;

revoke all on function find_contact_ids_by_urls(text[]) from public;
grant execute on function find_contact_ids_by_urls(text[]) to anon, authenticated;

-- Trim one captured text value (abusive payloads cannot fill the database).
create or replace function capture_text(p_payload jsonb, p_key text, p_max int)
returns text
language sql
immutable
set search_path = public
as $$ select left(p_payload->>p_key, p_max) $$;

revoke all on function capture_text(jsonb, text, int) from public, anon, authenticated;

-- 2) Whitelisted capture entry point (extension /rest/v1/rpc/capture_contact)
--    SECURITY DEFINER: only inserts, only whitelisted columns, always an
--    unclaimed (user_id NULL) row. No read/update/delete exposed.
--    The publishable key is public, so logged-out captures are capped at
--    100 per hour (all visitors together). Logged-in captures are not.
create or replace function capture_contact(p_payload jsonb)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare v_id uuid;
begin
  if auth.uid() is null and (
    select count(*) from contacts
    where user_id is null and created_at > now() - interval '1 hour'
  ) >= 100 then
    raise sqlstate 'PT429' using message = 'Too many anonymous captures, log in or retry later';
  end if;

  insert into contacts (
    first_name, last_name, email, linkedin_url, threads_url, instagram_url,
    company, company_role, status, list, value, phone, location, website,
    avatar_url, notes
  )
  values (
    capture_text(p_payload, 'first_name', 200),
    capture_text(p_payload, 'last_name', 200),
    capture_text(p_payload, 'email', 320),
    capture_text(p_payload, 'linkedin_url', 500),
    capture_text(p_payload, 'threads_url', 500),
    capture_text(p_payload, 'instagram_url', 500),
    capture_text(p_payload, 'company', 300),
    capture_text(p_payload, 'company_role', 1000),
    capture_text(p_payload, 'status', 50),
    capture_text(p_payload, 'list', 300),
    (nullif(p_payload->>'value', ''))::numeric,
    capture_text(p_payload, 'phone', 50),
    capture_text(p_payload, 'location', 300),
    capture_text(p_payload, 'website', 500),
    capture_text(p_payload, 'avatar_url', 2000),
    capture_text(p_payload, 'notes', 5000)
  )
  returning id into v_id;
  return v_id;
end;
$$;

revoke all on function capture_contact(jsonb) from public;
grant execute on function capture_contact(jsonb) to anon, authenticated;

-- 3) Whitelisted refresh entry point (extension /rest/v1/rpc/refresh_contact_from_capture)
--    SECURITY DEFINER: updates only whitelisted profile fields on a row the
--    caller may touch (owner or unclaimed). Emails, phones, notes, status,
--    list, value and user_id are never modified. Returns NULL otherwise.
--    Logged out, it only fills empty fields: existing data cannot be
--    overwritten with the public key.
create or replace function refresh_contact_from_capture(
  p_contact_id uuid,
  p_payload jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
  v_overwrite boolean := auth.uid() is not null;
begin
  select id into v_id
  from contacts
  where id = p_contact_id
    and (user_id = auth.uid() or user_id is null)
  for update;

  if v_id is null then
    return null;
  end if;

  update contacts set
    first_name    = coalesce(nullif(first_name, ''), nullif(capture_text(p_payload, 'first_name', 200), '')),
    last_name     = coalesce(nullif(last_name, ''), nullif(capture_text(p_payload, 'last_name', 200), '')),
    company       = case when v_overwrite or coalesce(company, '') = ''
      then coalesce(nullif(capture_text(p_payload, 'company', 300), ''), company) else company end,
    company_role  = case when v_overwrite or coalesce(company_role, '') = ''
      then coalesce(nullif(capture_text(p_payload, 'company_role', 1000), ''), company_role) else company_role end,
    avatar_url    = case when v_overwrite or coalesce(avatar_url, '') = ''
      then coalesce(nullif(capture_text(p_payload, 'avatar_url', 2000), ''), avatar_url) else avatar_url end,
    linkedin_url  = case when v_overwrite or coalesce(linkedin_url, '') = ''
      then coalesce(nullif(capture_text(p_payload, 'linkedin_url', 500), ''), linkedin_url) else linkedin_url end,
    threads_url   = case when v_overwrite or coalesce(threads_url, '') = ''
      then coalesce(nullif(capture_text(p_payload, 'threads_url', 500), ''), threads_url) else threads_url end,
    instagram_url = case when v_overwrite or coalesce(instagram_url, '') = ''
      then coalesce(nullif(capture_text(p_payload, 'instagram_url', 500), ''), instagram_url) else instagram_url end,
    updated_at    = now()
  where id = v_id;

  return v_id;
end;
$$;

revoke all on function refresh_contact_from_capture(uuid, jsonb) from public;
grant execute on function refresh_contact_from_capture(uuid, jsonb) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Indexes
-- ---------------------------------------------------------------------------
create index if not exists idx_companies_user_id on companies(user_id);
create index if not exists idx_contacts_user_id on contacts(user_id);
create index if not exists idx_tasks_user_id on tasks(user_id);
create index if not exists idx_contact_activities_contact_id on contact_activities(contact_id);
create index if not exists idx_contact_activities_user_created_at on contact_activities(user_id, created_at desc);

-- ---------------------------------------------------------------------------
-- One-time data migration: create companies from existing contacts
-- ---------------------------------------------------------------------------
-- insert into companies (name)
-- select distinct company from contacts where company is not null
-- on conflict (name) do nothing;
-- update contacts set company_id = c.id from companies c where contacts.company = c.name;
