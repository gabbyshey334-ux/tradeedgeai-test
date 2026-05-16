# Supabase + Stripe (tradeedge-ai-test)

Small Supabase-backed setup: a `trades` table with strict per-user Row Level Security, a `subscriptions` table updated from Stripe, and an Edge Function that handles `customer.subscription.updated` webhooks.

## Supabase project

| | |
| --- | --- |
| **API URL** | https://emlhzbluoyqkyfkvasfi.supabase.co |
| **Dashboard (inspect RLS)** | https://supabase.com/dashboard/project/emlhzbluoyqkyfkvasfi/database/tables |

In the dashboard, open **Table editor** → `trades` or `subscriptions` → **Policies** to see live RLS definitions.

## What was built

### 1. Schema (`supabase/migrations/20260515120000_initial_schema.sql`)

- **`public.trades`**: `user_id` (FK to `auth.users`), `ticker`, `entry_price`, `exit_price`, `trade_date`, `notes`, plus `id` and `created_at`.
- **`public.subscriptions`**: mirrors Stripe for the webhook: `user_id`, `stripe_customer_id`, `stripe_subscription_id`, `plan_status`, optional `stripe_price_id` and `current_period_end`, and `updated_at`.

### 2. RLS

- **`trades`**: RLS enabled. Four policies, each **`to authenticated` only**: `SELECT`, `INSERT`, `UPDATE`, and `DELETE` where `(select auth.uid()) = user_id` on both `USING` and `WITH CHECK` as required. No `anon` policies and no broad `to public` shortcuts.
- **`subscriptions`**: RLS enabled. Authenticated users may **`SELECT` only** their own rows. Inserts/updates are intended to run with the **service role** from the Edge Function (bypasses RLS), not from the browser.

Using `(select auth.uid())` keeps policies stable under PostgreSQL’s optimizer quirks for `auth.*` helpers.

### 3. Stripe webhook (`supabase/functions/stripe-subscription-webhook`)

- Supabase **Edge Function** (Deno), **`verify_jwt` disabled** so Stripe can POST without a Supabase JWT; security is **Stripe signature verification** via `STRIPE_WEBHOOK_SECRET`.
- Handles **`customer.subscription.updated`** only (other event types return `200` with `ignored`).
- Upserts into `public.subscriptions` on conflict **`stripe_subscription_id`**.
- **Decision:** Stripe’s subscription object must include **`metadata.user_id`** set to the Supabase `auth.users` id (UUID string). Without it, the function returns `400` so you never write a row to the wrong user. When creating Checkout or Subscriptions in your app, set `metadata: { user_id: <supabase user id> }`.

## Configure secrets

In the Supabase dashboard: **Project Settings → Edge Functions → Secrets** (or CLI):

- `STRIPE_WEBHOOK_SECRET` — from the Stripe webhook endpoint (“Signing secret”).

`SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are available to Edge Functions by default.

## Stripe dashboard

1. **Developers → Webhooks → Add endpoint**  
   URL: `https://emlhzbluoyqkyfkvasfi.supabase.co/functions/v1/stripe-subscription-webhook`  
2. Select event **`customer.subscription.updated`**.  
3. Copy the signing secret into `STRIPE_WEBHOOK_SECRET`.

## Local development

Requires [Supabase CLI](https://supabase.com/docs/guides/cli).

```bash
supabase link --project-ref emlhzbluoyqkyfkvasfi
supabase db push   # or migrate up on a linked project
supabase secrets set STRIPE_WEBHOOK_SECRET=whsec_...
supabase functions serve stripe-subscription-webhook --no-verify-jwt
```

## GitHub

This folder is ready to be the root of a new repository (`git init` if needed, then create an empty repo on GitHub and `git remote add` + `git push`).
