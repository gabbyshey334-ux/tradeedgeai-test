-- Trade journal: scoped to auth.users via user_id.
create table if not exists public.trades (
  id uuid primary key default gen_random_uuid (),
  user_id uuid not null references auth.users (id) on delete cascade,
  ticker text not null,
  entry_price numeric(18, 6) not null,
  exit_price numeric(18, 6),
  trade_date date not null,
  notes text,
  created_at timestamptz not null default now()
);

create index if not exists trades_user_id_idx on public.trades (user_id);
create index if not exists trades_user_trade_date_idx on public.trades (user_id, trade_date desc);

alter table public.trades enable row level security;

drop policy if exists trades_select_own on public.trades;
drop policy if exists trades_insert_own on public.trades;
drop policy if exists trades_update_own on public.trades;
drop policy if exists trades_delete_own on public.trades;
drop policy if exists "Users can read their own trades" on public.trades;
drop policy if exists "Users can insert their own trades" on public.trades;
drop policy if exists "Users can update their own trades" on public.trades;
drop policy if exists "Users can delete their own trades" on public.trades;

create policy trades_select_own on public.trades for select to authenticated using ((select auth.uid()) = user_id);

create policy trades_insert_own on public.trades for insert to authenticated with check ((select auth.uid()) = user_id);

create policy trades_update_own on public.trades for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create policy trades_delete_own on public.trades for delete to authenticated using ((select auth.uid()) = user_id);

-- Stripe subscription mirror (updated by stripe-subscription-webhook Edge Function).
create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid (),
  user_id uuid not null references auth.users (id) on delete cascade,
  stripe_customer_id text not null unique,
  stripe_subscription_id text not null unique,
  plan_status text not null default 'inactive',
  stripe_price_id text,
  current_period_end timestamptz,
  updated_at timestamptz not null default now()
);

create index if not exists subscriptions_user_id_idx on public.subscriptions (user_id);
create index if not exists subscriptions_stripe_customer_id_idx on public.subscriptions (stripe_customer_id);

alter table public.subscriptions enable row level security;

drop policy if exists subscriptions_select_own on public.subscriptions;
drop policy if exists "Users can read their own subscription" on public.subscriptions;

create policy subscriptions_select_own on public.subscriptions for select to authenticated using ((select auth.uid()) = user_id);
