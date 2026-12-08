-- ============================================================================
-- Pizza POS Suite — Migration 013:
-- Full Stock Ledger (Total Received, Total Sold Out, Remaining & History Logs)
-- ============================================================================

alter table public.stock_items
  add column if not exists total_received numeric(10, 2) not null default 0,
  add column if not exists total_sold numeric(10, 2) not null default 0;

-- Backfill existing stock items so total_received >= current quantity
update public.stock_items
   set total_received = greatest(total_received, quantity)
 where total_received = 0 and quantity > 0;

create table if not exists public.stock_logs (
  id            uuid primary key default gen_random_uuid(),
  shop_id       uuid not null references public.shops(id) on delete cascade,
  stock_item_id uuid not null references public.stock_items(id) on delete cascade,
  item_name     text not null,
  unit          text not null default 'pcs',
  change_type   text not null check (change_type in ('stock_in', 'sale_out', 'adjustment')),
  qty           numeric(10, 2) not null check (qty >= 0),
  note          text not null default '',
  created_at    timestamptz not null default now()
);

create index if not exists idx_stock_logs_shop_created on public.stock_logs (shop_id, created_at desc);

grant select, insert, update, delete on public.stock_logs to authenticated, anon;
alter table public.stock_logs enable row level security;

drop policy if exists "stock_logs_owner_all" on public.stock_logs;
create policy "stock_logs_owner_all" on public.stock_logs for all to authenticated
  using (exists (select 1 from public.shops s where s.id = stock_logs.shop_id and s.owner_id = (select auth.uid())))
  with check (exists (select 1 from public.shops s where s.id = stock_logs.shop_id and s.owner_id = (select auth.uid())));

drop policy if exists "stock_logs_pin_all" on public.stock_logs;
create policy "stock_logs_pin_all" on public.stock_logs for all to anon
  using (exists (select 1 from public.shops s where s.id = stock_logs.shop_id and s.pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4))
  with check (exists (select 1 from public.shops s where s.id = stock_logs.shop_id and s.pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4));

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'stock_logs') then
    alter publication supabase_realtime add table public.stock_logs;
  end if;
end $$;
