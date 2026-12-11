# Kaizen back office — database

**Separation rule:** this schema is for the **Kaizen** Supabase project only
(account `support@kaizencapitalgrp.com`). It must **never** be applied to the
KairosX project (KCG-PM org / `predictkairos@gmail.com`).

## Files
- `migrations/0001_backoffice_init.sql` — tables, RLS, auth triggers for the
  member back office (profiles, membership tiers, signals, courses, lessons,
  progress, mentors, academy sessions).
- `seed.sql` — tiers, mentors and the 8 starter courses. **Tier prices are
  placeholders** ($149 / $499 / $1,500) — change with a simple `UPDATE`.

## To go live
1. Create a Supabase org/project under `support@kaizencapitalgrp.com`.
2. Connect that project to Claude (or run the SQL in the Supabase SQL editor /
   `supabase db push`).
3. Apply `migrations/0001_backoffice_init.sql`, then `seed.sql`.
4. Set the Kaizen Vercel project env vars: `NEXT_PUBLIC_SUPABASE_URL`,
   `NEXT_PUBLIC_SUPABASE_ANON_KEY` (and a service-role key for admin tasks,
   server-side only).

## Gating model
- `membership_tiers.rank` orders access (higher = more).
- `signals.min_rank`, `courses.min_rank`, `academy_sessions.min_rank` gate each
  item; `0` = visible to every member. RLS enforces it per signed-in user.
- Admins (`profiles.is_admin = true`) see and edit everything.
