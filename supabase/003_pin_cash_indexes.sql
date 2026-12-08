-- ============================================================================
-- Pizza POS Suite — Migration 003:
-- 1) POS 4-Digit PIN Login on shops
-- 2) Cash Drawer Sessions & Cash Transactions (Sales / Cash In / Cash Out / Expenses)
-- 3) Production Postgres Indexes (Partial, Composite, Unique Open-Drawer, GIN)
-- 4) RLS + Explicit Grants + Supabase Realtime
-- ============================================================================

-- 1. POS PIN COLUMNS ON SHOPS
alter table public.shops
  add column if not exists pos_pin text not null default '1234',
  add column if not exists pin_lock_enabled boolean not null default true;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'shops_pos_pin_digits_chk'
  ) then
    alter table public.shops
      add constraint shops_pos_pin_digits_chk check (pos_pin ~ '^[0-9]{4,6}$');
  end if;
end $$;

-- 2. CASH DRAWER SESSIONS (Open Shift / Close Day Z-Report)
create table if not exists public.cash_sessions (
  id            uuid primary key default gen_random_uuid(),
  shop_id       uuid not null references public.shops(id) on delete cascade,
  opening_cash  numeric(10, 2) not null default 0 check (opening_cash >= 0),
  closing_cash  numeric(10, 2),
  expected_cash numeric(10, 2),
  difference    numeric(10, 2),
  status        text not null default 'open' check (status in ('open', 'closed')),
  notes         text not null default '',
  opened_at     timestamptz not null default now(),
  closed_at     timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

-- 3. CASH TRANSACTIONS (Auto cash_sale + Manual cash_in / cash_out / expense)
create table if not exists public.cash_transactions (
  id         uuid primary key default gen_random_uuid(),
  shop_id    uuid not null references public.shops(id) on delete cascade,
  session_id uuid references public.cash_sessions(id) on delete set null,
  order_id   uuid references public.orders(id) on delete set null,
  tx_type    text not null check (tx_type in ('cash_sale', 'cash_in', 'cash_out', 'expense')),
  amount     numeric(10, 2) not null check (amount > 0),
  reason     text not null default '',
  created_at timestamptz not null default now()
);

drop trigger if exists trg_cash_sessions_updated on public.cash_sessions;
create trigger trg_cash_sessions_updated before update on public.cash_sessions
  for each row execute function public.set_updated_at();

-- Auto-record cash_sale transaction when a cash order is created (SECURITY INVOKER)
create or replace function public.log_cash_order_transaction()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_session_id uuid;
begin
  if new.payment_method = 'cash' and new.total > 0 and new.status <> 'cancelled' then
    select id into v_session_id
      from public.cash_sessions
     where shop_id = new.shop_id and status = 'open'
     limit 1;

    insert into public.cash_transactions (shop_id, session_id, order_id, tx_type, amount, reason)
    values (new.shop_id, v_session_id, new.id, 'cash_sale', new.total, 'Order #' || new.order_number);
  end if;
  return new;
end;
$$;

drop trigger if exists trg_orders_log_cash on public.orders;
create trigger trg_orders_log_cash after insert on public.orders
  for each row execute function public.log_cash_order_transaction();

-- ============================================================================
-- 4. PRODUCTION POSTGRES INDEXING (Partial + Composite + Unique + GIN)
-- ============================================================================

-- Hot POS menu reads (partial indexes only index active rows)
create index if not exists idx_categories_active_menu
  on public.categories (shop_id, sort_order, name)
  where is_active = true;

create index if not exists idx_products_active_menu
  on public.products (shop_id, category_id, sort_order, name)
  where is_active = true;

-- JSONB GIN index on product size variants
create index if not exists idx_products_variants_gin
  on public.products using gin (variants);

-- Hot live order queue (partial index for open/in-progress orders)
create index if not exists idx_orders_active_queue
  on public.orders (shop_id, created_at desc)
  where status in ('pending', 'preparing', 'ready');

-- Fast daily sales & payment-method breakdown (Cash vs Online vs Card)
create index if not exists idx_orders_shop_payment_created
  on public.orders (shop_id, payment_method, created_at desc);

-- Fast order number lookup per shop
create index if not exists idx_orders_shop_order_number
  on public.orders (shop_id, order_number desc);

-- Enforce at most ONE open cash drawer session per shop at database level
create unique index if not exists idx_cash_sessions_one_open_per_shop
  on public.cash_sessions (shop_id)
  where status = 'open';

create index if not exists idx_cash_sessions_shop_opened
  on public.cash_sessions (shop_id, opened_at desc);

-- Foreign-key & reporting indexes on cash_transactions
create index if not exists idx_cash_tx_shop_created
  on public.cash_transactions (shop_id, created_at desc);

create index if not exists idx_cash_tx_session_type
  on public.cash_transactions (session_id, tx_type);

create index if not exists idx_cash_tx_order_id
  on public.cash_transactions (order_id);

-- ============================================================================
-- 5. GRANTS, RLS POLICIES & REALTIME
-- ============================================================================
grant select, insert, update, delete on public.cash_sessions, public.cash_transactions to authenticated;

alter table public.cash_sessions     enable row level security;
alter table public.cash_transactions enable row level security;

-- cash_sessions policies
drop policy if exists "cash_sessions_select_own" on public.cash_sessions;
create policy "cash_sessions_select_own" on public.cash_sessions
  for select to authenticated
  using (exists (
    select 1 from public.shops s where s.id = cash_sessions.shop_id and s.owner_id = (select auth.uid())
  ));

drop policy if exists "cash_sessions_insert_own" on public.cash_sessions;
create policy "cash_sessions_insert_own" on public.cash_sessions
  for insert to authenticated
  with check (exists (
    select 1 from public.shops s where s.id = cash_sessions.shop_id and s.owner_id = (select auth.uid())
  ));

drop policy if exists "cash_sessions_update_own" on public.cash_sessions;
create policy "cash_sessions_update_own" on public.cash_sessions
  for update to authenticated
  using (exists (
    select 1 from public.shops s where s.id = cash_sessions.shop_id and s.owner_id = (select auth.uid())
  ))
  with check (exists (
    select 1 from public.shops s where s.id = cash_sessions.shop_id and s.owner_id = (select auth.uid())
  ));

drop policy if exists "cash_sessions_delete_own" on public.cash_sessions;
create policy "cash_sessions_delete_own" on public.cash_sessions
  for delete to authenticated
  using (exists (
    select 1 from public.shops s where s.id = cash_sessions.shop_id and s.owner_id = (select auth.uid())
  ));

-- cash_transactions policies
drop policy if exists "cash_tx_select_own" on public.cash_transactions;
create policy "cash_tx_select_own" on public.cash_transactions
  for select to authenticated
  using (exists (
    select 1 from public.shops s where s.id = cash_transactions.shop_id and s.owner_id = (select auth.uid())
  ));

drop policy if exists "cash_tx_insert_own" on public.cash_transactions;
create policy "cash_tx_insert_own" on public.cash_transactions
  for insert to authenticated
  with check (exists (
    select 1 from public.shops s where s.id = cash_transactions.shop_id and s.owner_id = (select auth.uid())
  ));

drop policy if exists "cash_tx_update_own" on public.cash_transactions;
create policy "cash_tx_update_own" on public.cash_transactions
  for update to authenticated
  using (exists (
    select 1 from public.shops s where s.id = cash_transactions.shop_id and s.owner_id = (select auth.uid())
  ))
  with check (exists (
    select 1 from public.shops s where s.id = cash_transactions.shop_id and s.owner_id = (select auth.uid())
  ));

drop policy if exists "cash_tx_delete_own" on public.cash_transactions;
create policy "cash_tx_delete_own" on public.cash_transactions
  for delete to authenticated
  using (exists (
    select 1 from public.shops s where s.id = cash_transactions.shop_id and s.owner_id = (select auth.uid())
  ));

-- Enable Supabase Realtime on cash tables
do $$
begin
  if not exists (
    select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'cash_sessions'
  ) then
    alter publication supabase_realtime add table public.cash_sessions;
  end if;
  if not exists (
    select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'cash_transactions'
  ) then
    alter publication supabase_realtime add table public.cash_transactions;
  end if;
end $$;
