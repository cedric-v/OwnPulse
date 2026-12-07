# AGENTS.md

## Purpose
This repository contains OwnPulse:
- a Next.js 16 dashboard in `dashboard/`
- a Chrome extension in `extension/`
- SQL bootstrap and migration scripts for Supabase in the repo root and `supabase/`

Use this file as the project-specific operating guide before making changes.

## Repository Layout
- `dashboard/`: main app, App Router, Supabase auth/session handling, UI components
- `extension/`: Chrome extension that captures profile data and writes to Supabase
- `supabase/schema.sql`: base schema for core tables
- `supabase/migrations/`: numbered incremental migrations, to apply in filename order on existing projects (Supabase CLI compatible). New projects bootstrap from `supabase/schema.sql`.
- `README.md`: user-facing setup and maintenance notes

## Primary Commands
- Install root helper package metadata: `npm install`
- Install dashboard dependencies: `cd dashboard && npm install`
- Run dashboard locally: `cd dashboard && npm run dev`
- Lint dashboard: `cd dashboard && npm run lint`
- Build dashboard: `cd dashboard && npm run build`

Always run `npm run lint` and `npm run build` in `dashboard/` after meaningful app or dependency changes.

## Supabase Rules
- The app uses Supabase Data API access through `supabase-js` and direct REST calls from the extension.
- New tables created in `public` must include explicit `GRANT` statements. Do not rely on default Data API exposure.
- Keep RLS and grants aligned with actual callers:
  - dashboard uses `authenticated` and session-backed access, scoped by `user_id` (multi-user ready)
  - extension uses `anon` access limited to the `find_contact_ids_by_urls` RPC (exact-URL dedup, ids only) and the `capture_contact` RPC (whitelisted insert). Never grant `anon` a SELECT that can list contacts or their URLs (the former `contact_urls` grant did)
- `merge_contacts` RPC (dashboard, `authenticated` only): SECURITY DEFINER merge of duplicate contacts (`supabase/migrations/20260217120014_merge_contacts.sql`). It bypasses RLS as the definer, so ownership (owner or unclaimed rows) is enforced inside the function — keep that invariant if it changes.
- `schema.sql` is a **hardened bootstrap for new projects only** — never re-run it on an existing project (its older versions re-opened anonymous access). Existing projects use `supabase/migrations/20260217120008_hardening_security_rls.sql` + `supabase/migrations/20260217120009_hardening_multi_user_rls.sql`.
- The anti-pause watchdog (`keepalive-worker/`, Cloudflare cron) calls the `find_contact_ids_by_urls` RPC via the anon key. Keep its `GRANT EXECUTE ... TO anon` — if it is removed or renamed, the keep-alive falls back to `/auth/v1/health` and logs the 404.
- When changing schema or access patterns, update both SQL and documentation.

## Sales & Statistics Rules
- `sales.exclude_from_stats` (BOOLEAN, default `false`, added by `supabase/migrations/20260217120018_sales_exclude_from_stats.sql`) flags an exceptional sale. Preserve this invariant:
  - **CFO / accounting always includes every sale** (revenue, expenses, net result, revenue-goal progress, offer profitability).
  - **Marketing excludes flagged sales by default**, with a user-facing toggle to re-include them for comparison.
- In `dashboard/app/marketing/page.tsx`, derive a single `statsSales` scope upstream and use it for every indicator (growth levers, average basket, purchase frequency, retention, acquisition channels, top offers and the per-client dialog lists) so the numbers stay mutually consistent. `allStatsSales` is the all-time equivalent used for retention.
- "Valeur moyenne par achat" must remain the arithmetic **mean**: the Jay Abraham growth-lever identity (`revenue ≈ clients × avg purchase value × frequency`) only holds with the mean. The **median** is displayed alongside as a robust signal, never as a replacement.
- Do not auto-trim outliers (IQR/percentile/winsorization): outlier handling is explicit and reversible via the flag + Marketing toggle.
- Flag editing lives in the sale form (`new-sale-form.tsx`, `Checkbox` with a helper text) and in `sales-list.tsx` via a labeled actions menu. Never expose it as an icon-only control — the semantics are not self-evident.

## Extension Rules
- `extension/content.js` calls `/rest/v1/rpc/find_contact_ids_by_urls` for dedup, `/rest/v1/rpc/capture_contact` for inserts, and `/rest/v1/rpc/refresh_contact_from_capture` for whitelisted updates (profile fields only) of already-captured contacts, with the publishable key. `background.js` + `popup.html`/`popup.js` provide an optional Supabase login (session in `chrome.storage.local`): logged in, the refresh runs as the authenticated owner and may touch claimed contacts; with the anon key alone, only unclaimed rows can be refreshed (enforced inside the RPC).
- Anonymous access is intentionally locked down: no direct SELECT/INSERT/UPDATE on `contacts` with the anon key (personal data exposure risk). Keep this invariant — any future change must preserve the extension flow via `find_contact_ids_by_urls` + `capture_contact` + `refresh_contact_from_capture`.
- `refresh_contact_from_capture` (extension, `anon` + `authenticated`): SECURITY DEFINER refresh of profile fields (names fill-if-empty, company, role, avatar, social URLs). It never touches email, phone, notes, status, list, value, or `user_id`, and enforces ownership inside the function (owner or unclaimed rows only) — keep that invariant if it changes.
- Prefer a server-mediated or authenticated extension flow for future hardening, but do not partially migrate it without updating the full path.
- Planned (not implemented): the authenticated capture flow is designed in `CAPTURE_AUTHENTIFIE.md` (new `capture_contact_owned` RPC, `my_contact_urls` security-invoker view, JWT-only writes, per-user dedup, keep-alive ping view). Treat that document as the reference when the work starts; keep the anon invariants above until the migration is fully validated.

## Tooling Policy
- Keep `eslint` compatible with `eslint-config-next`. Do not force the newest ESLint major unless Next.js tooling supports it cleanly.
- Current intentional state:
  - `next`: `^16.4.6`
  - `eslint-config-next`: `^16.4.6`
  - `eslint`: `^9.39.5`
- `overrides` scoped `minimatch@^10.0.0` → `^11.0.9` : corrige l'avis DoS
  _globparts amplification_ (GHSA-g3hv-75wg-m249) remonté par `@ts-morph/common`
  (via la CLI `shadcn`) sans toucher le `minimatch@3` d'ESLint. Vérifié :
  `npm run lint` et `npm run build` passent.
- If testing a new ESLint major, verify `npm run lint` before keeping the upgrade.
- Dependency freshness matters, but build and lint stability take priority over chasing every new major immediately.

## UI / Frontend Expectations
- Preserve the existing design language unless the task explicitly asks for redesign.
- Prefer updating existing components in `dashboard/components/ui/` and existing patterns before introducing new abstractions.
- Keep mobile behavior intact when changing dashboard pages.

## Change Discipline
- Do not edit generated or vendored files in `node_modules/`.
- Prefer targeted changes over broad refactors.
- If you modify schema, auth, or dependency versions, also update the relevant docs in `README.md`.
- If a task touches security, grants, auth, or dependency upgrades, validate the result instead of stopping at code edits.

## Known Project-Specific Risks
- GitHub Dependabot may still report vulnerabilities after local upgrades; verify whether they are production, dev-only, or transitive before making disruptive changes.
- Next.js build may warn about multiple lockfiles in parent directories. Treat this as an environment warning unless the task is specifically about workspace/tooling cleanup.
- The extension contains project-specific Supabase endpoint configuration. Treat those values as sensitive operational config even if they are publishable keys.
