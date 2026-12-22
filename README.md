# 🛰️ OwnPulse
### **The Ultimate Pilot Tool for Solopreneurs: Social CRM, Marketing, and Financial Intelligence**

![OwnPulse Pipeline](assets/ownpulse-pipeline.jpg)
![OwnPulse Marketing Dashboard](assets/ownpulse-marketing-dashboard.jpg)
![OwnPulse Tasks](assets/ownpulse-tasks.jpg)

*Built by [Cedric V.](https://cedricv.com/en/) — architecting lightweight, sovereign systems for modern entrepreneurs.*

---

**OwnPulse** is the **ultimate tool for solopreneurs to pilot their business**. It provides a centralized, private view of your business growth and health, bridging the gap between **lead acquisition**, **marketing performance**, and **financial sustainability**.

---

## ✨ Core Pillars

### 1. ⚡ Sovereign Social CRM
- **Smart Capture:** Instantly save leads from **LinkedIn, Threads, and Instagram** via the dedicated Chrome Extension.
- **Pipeline Management:** Move leads through custom stages with a high-velocity, debounced interface.
- **Bi-directional Linking:** Connect sales directly to contacts for a 360° view of customer history.
- **Duplicate Merge:** Merge accidentally duplicated leads from the contact page or by multi-selecting rows in the leads table — fields, lists, notes, tasks, sales, and activities are consolidated and duplicates removed.
- **Accent-insensitive search:** Search fields ignore accents and letter case, so searching `ecole` finds the value `école`.

### 2. 📊 Marketing & Offer Intelligence
- **Acquisition Analysis:** Track exactly which social channels are driving your customers.
- **Conversion Velocity:** Measure the *time-to-conversion* from first contact to first sale.
- **Offer Mastery:** Manage complex service offers with integrated work-time calculators and automatic margin tracking.
- **Profitability Dashboard:** Visualize real vs. theoretical hourly rates and sales goals progress per offer.
- **Retention Tracking:** Visualize returning vs. new customer ratios to optimize long-term growth.
- **Exceptional Sales:** Flag a one-off sale so it is excluded from the Marketing statistics (growth levers, retention, acquisition channels, top offers, client lists) while staying fully counted in the CFO revenue. The mean purchase value is kept for the growth-lever identity; the median purchase value is shown alongside as a robust signal, and the exclusion can be toggled on the Marketing dashboard.

### 3. 💰 Financial Command (CFO Dashboard)
- **Revenue vs. Reality:** Track total sales against professional expenses and **actual remuneration**.
- **Net Profit Simulation:** Real-time visibility into your *true* margin after social contributions and taxes.
- **Runway Analysis:** Know exactly how many months of operation you have left based on current cash flow.

## 🛠️ Tech Stack

> 📋 **Sécurité & restes à faire** : voir [SECURITY.md](SECURITY.md) (état vérifié, rotation de clé, test multi-utilisateur, MFA…).
- **Frontend/Backend:** [Next.js 16](https://nextjs.org/) (App Router, Turbopack)
- **Database:** [Supabase](https://supabase.com/) (PostgreSQL, Real-time sync, Row-Level Security)
- **Styling & Components:** [Tailwind CSS](https://tailwindcss.com/) + [Shadcn UI](https://ui.shadcn.com/)
- **i18n:** Custom localized experience (FR/EN) with persistent settings.
- **Extension:** Chrome Manifest V3 for secure DOM scraping.
---

## 🚀 Getting Started

### 1. Database Setup (Supabase)
1. Create a free project on [Supabase](https://supabase.com).
2. Execute the SQL schema found in `/supabase/schema.sql` to initialize your `contacts`, `companies`, and `tasks` tables (already security-hardened: RLS owner-scoped, anonymous access limited to the `find_contact_ids_by_urls` / `capture_contact` / `refresh_contact_from_capture` RPCs).
3. Run the numbered migrations in `supabase/migrations/` in filename order (`supabase db push` with the Supabase CLI, or paste them one by one in the SQL editor). Optionally load `supabase/seed_generic.sql` for neutral demo data.
4. Retrieve your `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
5. Disable public signup: **Authentication > Providers > Email > "Allow new users to sign up" = OFF**, and enable 2FA/MFA on your account.

⚠️ **Never re-run `schema.sql` or the migrations on an existing project** — they are initialization scripts. Existing projects are updated with `supabase/migrations/20260217120008_hardening_security_rls.sql` and `supabase/migrations/20260217120009_hardening_multi_user_rls.sql` instead.

Note: from October 30, 2026, Supabase no longer auto-grants Data API access to newly created `public` tables (including tables created by migrations) for existing projects. Keep explicit `GRANT` statements alongside each `CREATE TABLE` migration.

**Security hardening (required for GDPR/LPD):** new projects are already hardened by `schema.sql` (see above). *Existing* projects: run `supabase/migrations/20260217120008_hardening_security_rls.sql` then `supabase/migrations/20260217120009_hardening_multi_user_rls.sql` once. They revoke anonymous access to personal/financial data, add `user_id` ownership (multi-user), and expose only whitelisted RPCs for the extension; then run `supabase/migrations/20260217120016_find_contact_rpc.sql` so the dedup no longer relies on an anon-readable `contact_urls` view. Finally run `supabase/migrations/20260217120021_limit_anonymous_capture.sql` to cap anonymous captures. Then, in the Supabase dashboard:
- **Authentication > Providers > Email > "Allow new users to sign up" = OFF** (otherwise anyone can create an account and read all data).
- Enable **2FA/MFA** on your account.
- Rotate the anon key if it was ever shared outside the extension.

### 2. Web App Installation (Local)
1. Clone the repository.
2. Go to the dashboard directory: `cd dashboard`.
3. Create a `.env.local` file:
   ```env
   NEXT_PUBLIC_SUPABASE_URL=your-supabase-url
   NEXT_PUBLIC_SUPABASE_ANON_KEY=your-supabase-anon-key
   ```
4. Install and run:
   ```bash
   npm install
   npm run dev
   ```

### 3. Extension Installation
1. Go to `chrome://extensions/`.
2. Enable **Developer Mode**.
3. Click **Load unpacked** and select the `/extension` folder from this repository.
4. After updating the extension, click **Reload** on the OwnPulse extension and refresh the social profile tab so the new content script is loaded.
5. Update the extension's configuration (Supabase URL and publishable key in `content.js` and `background.js`) with your Supabase endpoint.
6. Click the OwnPulse icon and **log in** with your dashboard account. This is required to refresh contacts that are already claimed (edited) in the CRM; anonymous capture of new contacts works without login.

When the profile URL is already captured, the extension automatically **refreshes the profile data** (company, role, names, avatar) in the same click — manual edits of email, phone, notes, status, and lists are never overwritten. Without logging in, a refresh only fills the empty fields of unclaimed (never-edited) contacts, and anonymous captures are capped at 100 per hour; **claimed contacts require the popup login** (the refresh then runs as the authenticated owner). On the dashboard, the **Company** and **Role** fields on a contact page are editable with auto-save, so you can also correct them manually. Search by the profile URL or username: the All Leads search includes LinkedIn, Threads, and Instagram URLs. If a profile is already present but not visible on the current page, it may be on another paginated results page.

### 4. Tooling Maintenance
- Keep `eslint` aligned with `eslint-config-next` compatibility, not simply with the latest ESLint major.
- If a new ESLint major is released before `eslint-config-next` fully supports it, keep the last compatible ESLint major in place.
- For this project, `npm run lint` must remain green before and after dependency upgrades; if `eslint` and `eslint-config-next` diverge, prefer keeping Next.js tooling compatibility first.
- Revisit ESLint major upgrades as a dedicated maintenance task after Next.js and `eslint-config-next` have published compatible releases.

**Dependency & security bots:**
- **[Renovate](https://github.com/apps/renovate) is the only dependency bot** on this repo (`renovate.json` at the repo root). It handles both regular updates and security-related bumps (GitHub Security Advisories), as `config:recommended` keeps it active across all manifests.
- **Auto-merge is enabled for patch/minor updates** (`:automergeMinor`): Renovate merges those PRs itself once all status checks (Vercel) pass (`:automergeRequireAllStatusChecks`, with `platformAutomerge` as fallback where no checks exist). Major updates and automerge failures still require a manual review.
- **Dependabot is disabled**: no `.github/dependabot.yml` exists and GitHub's *Automated security fixes* setting is turned off, so Dependabot will not open PRs.
- Security-sensitive dependency floors live in `dashboard/package.json` `overrides` (e.g. `postcss`, `hono`, `@hono/node-server`, `sharp`, `fast-uri`, `body-parser`, `ip-address`, `undici`, `source-map-js`, `proxy-addr`, `zod`, and scoped `brace-expansion@1` / `brace-expansion@5`). When a new advisory affects a transitive dependency, bump the matching floor to the patched version and verify with `npm audit --omit=dev` (target: `found 0 vulnerabilities`) + `npm run lint` + `npm run build`. `next` is a direct dependency, kept at the latest patched `16.4.x` (the unauthenticated Image Optimization RCE fixed in `16.4.1`).
- **Known residual (dev-only):** remaining advisories only reach the tree through lint/CLI dev tooling and have no non-breaking fix yet: `minimatch < 11` (`eslint` → `@eslint/*`, `eslint-plugin-*`) and `deepmerge` (no patched release upstream, via `shadcn`). They are never part of the production build, so `npm audit --omit=dev` stays at `found 0 vulnerabilities`; re-check after the next ESLint major / `shadcn` release.

### 5. Security & Privacy (GDPR / LPD)

OwnPulse stores personal data (contacts, notes, finances) and business secrets (offers, rates). Baseline practices:
- **Data access**: the dashboard talks to Supabase only with the user session (`authenticated` role); RLS is the single enforcement point — keep policies aligned with `supabase/migrations/20260217120008_hardening_security_rls.sql`. The extension uses the publishable key and is restricted to the `capture_contact` RPC (whitelisted INSERT), the `refresh_contact_from_capture` RPC (whitelisted UPDATE of profile fields only), and the `find_contact_ids_by_urls` RPC (exact-URL dedup lookup returning contact ids only — the table cannot be listed).
- **Planned**: authenticated capture — the extension will call a JWT-protected RPC that attaches each captured contact to its owner (`user_id = auth.uid()`), removing the anonymous capture path. Design, open decisions and verification checklist: [`CAPTURE_AUTHENTIFIE.md`](CAPTURE_AUTHENTIFIE.md) (not implemented yet).
- **Multi-user**: if more than one account will ever use the app, run `supabase/migrations/20260217120009_hardening_multi_user_rls.sql` — every row gets a `user_id`, all tables are scoped to `auth.uid()`, and anonymous captures land as "unclaimed" contacts that the first editor claims. Current data is backfilled to the first created user.
- **No secret keys in the repo**: only publishable keys appear in `extension/content.js`; the `service_role` key must never be committed, used in the browser, or put in the extension.
- **Env vars**: copy `dashboard/.env.local.example` → `.env.local`; never commit `.env.local` (already gitignored).
- **HTTP headers**: `dashboard/next.config.ts` sets CSP, HSTS, X-Frame-Options, X-Content-Type-Options, Referrer-Policy, Permissions-Policy, and disables the `X-Powered-By` banner.
- **Git hygiene**: gitleaks pre-commit hook (`.pre-commit-config.yaml`) blocks secret commits.

### 6. Prospecting workspace

The `/prospecting` workspace is designed for a configurable daily outreach goal (10 distinct leads by default). The goal can be changed under **Settings → General → Objectif quotidien de prospection**. It uses the existing contact statuses `Warm`, `Interested`, and `Engaged` for the warm-to-hot KPI card and the "Tièdes à chauds" filter; it does not introduce a duplicate temperature field. `contacts.notes`, `first_contact_date`, `acquisition_channel`, and the existing `tasks` table keep their original meanings.

The daily queue ordering is designed to stay motivating without hammering the same leads: due follow-ups stay at the top, the rest of the queue is reshuffled every day with a date-seeded deterministic shuffle (stable within a given day, different the next morning), and leads contacted within the last 14 days are demoted to the bottom of the list with a "Contacté aujourd'hui" / "Contacté hier" / "Contacté il y a X jours" badge (calendar-day based) and reduced opacity. A dedicated **Contactés récemment** filter shows exactly those recent contacts. Searching still surfaces any lead regardless of these exclusions.

The workflow is explicit: open the available channel, contact the person, then click **J’ai contacté cette personne** and confirm the channel actually used. The log panel includes a **Date du contact** field that defaults to today and can be backdated (not set in the future) for late reporting — e.g. an unlogged call from two days ago — so the contact history, the "Contacté il y a X jours" badges, and the daily goal of the chosen day all reflect the actual contact date. `first_contact_date` likewise uses the chosen date, not the logging date. Available outreach channels are MP LinkedIn, e-mail, WhatsApp, SMS, appel, MP Instagram, Threads, and autre. The quick actions open LinkedIn, e-mail, phone, WhatsApp, or SMS when the corresponding contact data is available.

Run `supabase/migrations/20260217120013_contact_activities.sql` once on an existing project. It adds the owner-scoped `contact_activities` history for the outreach channel, outcome, and short note, including the `SMS` channel constraint. A follow-up entered from the workspace creates an existing-style task. Multiple activities for the same lead on one day count as one distinct person toward the daily goal.

Each contact detail page (`/contacts/<id>`) displays the complete **Prospecting History**: total recorded actions, timestamp, channel, outcome, and note. The **Enregistrer une action** button reuses the prospecting log panel and opens it with the current contact selected, avoiding a second form to maintain. A newly created or imported lead keeps `first_contact_date` empty until a date is explicitly supplied or the first outreach is logged; the interface displays an explicit unknown-date state rather than implying that today is the contact date. Optional follow-up dates likewise remain empty until selected. Search inputs throughout contacts, prospecting, companies, tasks, and duplicate merging are accent- and case-insensitive.

### 7. Keep-Alive (Free Plan Anti-Pause)

On the Supabase free plan, projects are **paused after 7 days of inactivity**. A zero-cost **Cloudflare Worker** (`keepalive-worker/`) keeps the project active every 6 hours via cron, fully independent of repo activity and GitHub.

Each run sends two pings (belt-and-suspenders):
- **A real Postgres query** — `POST /rest/v1/rpc/find_contact_ids_by_urls` (with a URL that matches nothing) and the anon key: the unambiguous activity signal (REST API + Postgres engine), i.e. the most conservative guarantee against pausing.
- **The health endpoint fallback** — `GET /auth/v1/health` with the publishable key header (Supabase requires it): keeps the watcher green even if the table/view is renamed or its grants change.

**Deploy (one time, ~3 min):** paste each line separately:
1. `cd keepalive-worker`
2. `npx --yes wrangler@latest login` — authorize your Cloudflare account.
3. `echo "https://<project-ref>.supabase.co" | npx --yes wrangler@latest secret put SUPABASE_URL` — replace the URL (no trailing slash).
4. `echo "<publishable-anon-key>" | npx --yes wrangler@latest secret put SUPABASE_ANON_KEY` — anon key from Supabase dashboard > API.
5. `npx --yes wrangler@latest deploy` — deploys the worker and registers the cron trigger.

The `echo "..." |` form skips wrangler's interactive prompt, so the block is safe to copy-paste (inline `#` comments break interactive shells).

**Verify:** `curl "https://ownpulse-supabase-keepalive.<your-subdomain>.workers.dev/ping"` → `OK`. Scheduled runs are visible under **Workers & Pages > ownpulse-supabase-keepalive > Logs**.

**Caveat:** the ping RPC (`find_contact_ids_by_urls`, from `supabase/migrations/20260217120016_find_contact_rpc.sql`) must be granted to `anon` explicitly — new Supabase projects no longer expose `public` objects to the Data API by default (see AGENTS.md). If you need a different frequency, edit `[triggers] crons` in `keepalive-worker/wrangler.toml` and redeploy.

### 8. Merge duplicate leads

When the same person is captured twice (e.g. once via Instagram, once via LinkedIn), merge the duplicates from either place:
- **Contact page:** from the contact's detail page → **Quick Actions → Fusionner des contacts** (search the duplicate, then choose which record to keep).
- **Leads table:** on the home page, tick the checkboxes of the duplicate rows (2+), then **Fusionner** in the selection bar and choose the record to keep.

Run `supabase/migrations/20260217120014_merge_contacts.sql` once on an existing project. It adds the `merge_contacts(p_primary_id, p_duplicate_ids)` RPC (SECURITY DEFINER, `authenticated` only):
- **Field policy:** the kept (primary) contact's non-empty values win; its empty fields are filled from the duplicate(s). Lists are unioned (case-insensitive dedup) and notes are appended with a `--- Fusionné depuis ... ---` trace marker.
- **Related records:** tasks, sales, and prospecting activities are re-attached to the kept contact; the duplicate row is deleted.
- **Ownership:** only contacts owned by the caller, or unclaimed rows (`user_id` NULL, anonymous extension captures), can be merged. The kept contact becomes claimed (`user_id = auth.uid()`).
- The merge runs in a single transaction: any validation error rolls everything back.

The dedup lookup automatically stops matching the deleted duplicate's profile URLs, and the kept contact retains both profile URLs (LinkedIn + Instagram) so the extension will report **Already in CRM** for both.

### 9. Exceptional sales & marketing statistics

A single exceptional deal can distort the marketing averages and the growth levers. Instead of silently trimming outliers, the sale is flagged explicitly:

- **CFO → Sales:** open the `⋯` menu on a row → **Exclure des statistiques marketing** (or tick **Vente exceptionnelle** when creating/editing a sale). Flagged rows show a `Hors stats` badge.
- **Marketing:** exceptional sales are excluded from the page statistics by default. Use **Inclure les ventes exceptionnelles** next to the period selector to compare with them included.

Semantics:
- **Accounting is never affected.** The CFO revenue, expenses, net result, revenue-goal progress and offer profitability always include every sale. Only the Marketing statistics exclude flagged sales.
- **Mean vs median.** "Valeur moyenne par achat" stays an arithmetic mean so the growth-lever identity `Revenue ≈ clients × avg purchase value × frequency` holds. The **median purchase value** is shown underneath as a robust signal: when it is far below the mean, a single purchase is pulling the average up.
- The exclusion never deletes or modifies the sale; it only changes whether it is counted in the Marketing statistics.

Migration: run `supabase/migrations/20260217120018_sales_exclude_from_stats.sql` once on an existing project (adds `sales.exclude_from_stats BOOLEAN NOT NULL DEFAULT false`). No new grant/RLS is needed: the table-level grant and the `owner_full_access` policy already cover every column.

### 10. Offer profitability table (`/offers`): limits & possible improvements

Columns: revenue goal, default price, realized quantity, **realized revenue** (`Σ price_ht × quantity` of the offer's sales in the selected period), **remaining revenue** (`max(0, goal − realized)`), theoretical hourly rate.

Current limits:
- **Goals are entered in units, not CHF.** The revenue goal is `Σ monthly_counts × default_price`. A sale billed at a custom price (e.g. a 6'989 CHF flat fee with quantity 1) counts for its real amount against a goal valued at the default price.
- **Quantity is not comparable across sale types.** If an offer is sold both hourly (decimal quantity) and as flat fees (quantity 1), "Ventes réalisées" mixes hours and sales counts. Rely on the CHF columns for such offers.
- **The hourly rate is theoretical.** `(default_price − unit_cost) / Σ work_time hours` ignores actual sale prices and actual time spent.
- **Offers and sales are linked by name** (`sales.offer_name = offers.name`). Renaming an offer detaches its past sales from the table.
- **Only offers with a goal for the current year are shown by default** (filter toggle above the table).
- The period selector applies to the table; compare with the Marketing page only when both use the same period.

Possible improvements:
- Store goals directly in CHF (schema change on `sales_goals`) so flat-fee offers need no unit conversion.
- Compute an **actual hourly rate** from realized revenue and logged hours.
- Link sales to offers by `offer_id` instead of by name.
- Split "hourly" vs "flat fee" offers (or add a pricing-model field on the offer) and show quantity only where it makes sense.
- Hide or relabel the "Ventes réalisées" column for offers with mixed pricing.

---

## 📊 How it works
1. 📡 **Capture**: The Chrome extension scrapes the LinkedIn, Threads, or Instagram profile DOM securely — only when you click the button on a profile you opened manually (no background crawling, human pace).
2. ⚡ **Sync**: Data is sent instantly to your private Supabase PostgreSQL instance. If the profile is already in the CRM, its company/role/avatar are refreshed instead of creating a duplicate.
3. 🛰️ **Pulse**: Manage your relationships and pipeline stages via the OwnPulse dashboard.

---

## ⚖️ Legal Disclaimer

**IMPORTANT: READ THIS BEFORE USE.**
This project is for **educational and personal use only**. It is not affiliated with, authorized, maintained, sponsored, or endorsed by LinkedIn or its affiliates.
- **Compliance:** Using third-party extensions to modify platform behavior may violate Terms of Service of the respective platforms (LinkedIn, Threads, Instagram).
- **Risk:** Use this software at your own risk. The author is not responsible for any account warnings or suspensions.
- **No Warranty:** This software is provided "as is", without warranty of any kind.

---

## 📜 License
Distributed under the **BSD 3-Clause License**. See `LICENSE` for more information. This license protects the author's name from being used for endorsement of derivative works while allowing full freedom for personal and commercial use.
