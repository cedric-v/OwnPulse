-- ============================================================================
-- OwnPulse — Replace the anonymous `contact_urls` view with a lookup RPC
-- Run once per project (after migration_refresh_contact.sql), THEN reload the
-- extension and redeploy keepalive-worker (both now call the RPC).
--
-- Why:
--   `contact_urls` (id + social URLs of every contact, no owner filter) was
--   readable with the publishable anon key, which ships in the extension. Anyone
--   holding that key could dump `GET /rest/v1/contact_urls` and list the
--   LinkedIn / Threads / Instagram profiles of every contact of every user.
--
-- Design:
--   * find_contact_ids_by_urls(text[]) answers only "which contact ids match
--     these exact URLs" — the caller must already know a URL, so the table can
--     no longer be enumerated, and no URL is ever returned.
--   * Dedup semantics are unchanged (global, like the view), so captures made
--     with the anon key still detect contacts already in the CRM.
--   * Input bounded (1..12 URLs, 500 chars each) and result capped.
--   * The view is kept for the dashboard/owner but its anon grant is revoked.
-- ============================================================================

create or replace function public.find_contact_ids_by_urls(p_urls text[])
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

revoke all on function public.find_contact_ids_by_urls(text[]) from public;
grant execute on function public.find_contact_ids_by_urls(text[]) to anon, authenticated;

-- Anonymous bulk read of the URLs is no longer possible.
revoke select on public.contact_urls from anon;
