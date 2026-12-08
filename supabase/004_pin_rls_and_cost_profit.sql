-- ============================================================================
-- Pizza POS Suite — Migration 004:
-- 1) Cost Price & Profit Tracking (Products, Order Items, Orders, Cash Sessions)
-- 2) Secure PIN-Only Mobile POS Access via x-pos-pin header RLS (no email/password on mobile!)
-- 3) Performance Indexes for Day Closing & Profit Reports
-- ============================================================================

-- 1. ADD COST & PROFIT COLUMNS
alter table public.products
  add column if not exists cost_price numeric(10, 2) not null default 0 check (cost_price >= 0);

alter table public.order_items
  add column if not exists unit_cost numeric(10, 2) not null default 0 check (unit_cost >= 0),
  add column if not exists cost_total numeric(10, 2) not null default 0 check (cost_total >= 0),
  add column if not exists profit numeric(10, 2) not null default 0;

alter table public.orders
  add column if not exists total_cost numeric(10, 2) not null default 0 check (total_cost >= 0),
  add column if not exists net_profit numeric(10, 2) not null default 0;

alter table public.cash_sessions
  add column if not exists total_sales numeric(10, 2) not null default 0,
  add column if not exists cash_sales numeric(10, 2) not null default 0,
  add column if not exists online_sales numeric(10, 2) not null default 0,
  add column if not exists total_cost numeric(10, 2) not null default 0,
  add column if not exists gross_profit numeric(10, 2) not null default 0,
  add column if not exists total_expenses numeric(10, 2) not null default 0,
  add column if not exists net_profit numeric(10, 2) not null default 0;

-- Index for fast day-closing profit aggregation
create index if not exists idx_orders_shop_created_status
  on public.orders (shop_id, created_at desc, status);

create index if not exists idx_order_items_shop_created
  on public.order_items (shop_id, created_at desc);

-- 2. HELPER FUNCTION TO READ x-pos-pin REQUEST HEADER SAFELY (SECURITY INVOKER)
create or replace function public.request_pos_pin()
returns text
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(
    nullif(current_setting('request.headers', true), '')::jsonb ->> 'x-pos-pin',
    ''
  );
$$;

-- 3. GRANT anon ACCESS ONLY TO TABLES PROTECTED BY PIN-SCOPED RLS
grant usage on schema public to anon;
grant select on public.shops, public.categories, public.products to anon;
grant select, insert, update on public.orders, public.order_items, public.cash_sessions, public.cash_transactions to anon;
grant usage, select on all sequences in schema public to anon;

-- PIN-SCOPED RLS POLICIES FOR MOBILE POS (TO anon — requires exact matching x-pos-pin header!)
drop policy if exists "shops_select_pin" on public.shops;
create policy "shops_select_pin" on public.shops
  for select to anon
  using (pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4);

drop policy if exists "categories_select_pin" on public.categories;
create policy "categories_select_pin" on public.categories
  for select to anon
  using (exists (
    select 1 from public.shops s
    where s.id = categories.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "products_select_pin" on public.products;
create policy "products_select_pin" on public.products
  for select to anon
  using (exists (
    select 1 from public.shops s
    where s.id = products.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "orders_select_pin" on public.orders;
create policy "orders_select_pin" on public.orders
  for select to anon
  using (exists (
    select 1 from public.shops s
    where s.id = orders.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "orders_insert_pin" on public.orders;
create policy "orders_insert_pin" on public.orders
  for insert to anon
  with check (exists (
    select 1 from public.shops s
    where s.id = orders.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "orders_update_pin" on public.orders;
create policy "orders_update_pin" on public.orders
  for update to anon
  using (exists (
    select 1 from public.shops s
    where s.id = orders.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ))
  with check (exists (
    select 1 from public.shops s
    where s.id = orders.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "order_items_select_pin" on public.order_items;
create policy "order_items_select_pin" on public.order_items
  for select to anon
  using (exists (
    select 1 from public.shops s
    where s.id = order_items.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "order_items_insert_pin" on public.order_items;
create policy "order_items_insert_pin" on public.order_items
  for insert to anon
  with check (exists (
    select 1 from public.shops s
    where s.id = order_items.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "cash_sessions_select_pin" on public.cash_sessions;
create policy "cash_sessions_select_pin" on public.cash_sessions
  for select to anon
  using (exists (
    select 1 from public.shops s
    where s.id = cash_sessions.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "cash_sessions_insert_pin" on public.cash_sessions;
create policy "cash_sessions_insert_pin" on public.cash_sessions
  for insert to anon
  with check (exists (
    select 1 from public.shops s
    where s.id = cash_sessions.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "cash_sessions_update_pin" on public.cash_sessions;
create policy "cash_sessions_update_pin" on public.cash_sessions
  for update to anon
  using (exists (
    select 1 from public.shops s
    where s.id = cash_sessions.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ))
  with check (exists (
    select 1 from public.shops s
    where s.id = cash_sessions.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "cash_tx_select_pin" on public.cash_transactions;
create policy "cash_tx_select_pin" on public.cash_transactions
  for select to anon
  using (exists (
    select 1 from public.shops s
    where s.id = cash_transactions.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "cash_tx_insert_pin" on public.cash_transactions;
create policy "cash_tx_insert_pin" on public.cash_transactions
  for insert to anon
  with check (exists (
    select 1 from public.shops s
    where s.id = cash_transactions.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));
