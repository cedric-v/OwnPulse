-- Limit what the public (publishable) key can do through the extension RPCs:
-- capped payload sizes, 100 anonymous captures per hour, and anonymous
-- refreshes that only fill empty fields. Safe to run more than once.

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
