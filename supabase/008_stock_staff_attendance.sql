-- ============================================================================
-- Pizza POS Suite — Migration 008:
-- Stock Inventory, Staff Employees, Attendance & Salary (No Demo Data)
-- Includes Owner + PIN-scoped (anon + x-pos-pin) RLS + Realtime
-- ============================================================================

-- 1. STOCK ITEMS (Raw materials / inventory)
create table if not exists public.stock_items (
  id                  uuid primary key default gen_random_uuid(),
  shop_id             uuid not null references public.shops(id) on delete cascade,
  name                text not null,
  unit                text not null default 'pcs',
  quantity            numeric(10, 2) not null default 0 check (quantity >= 0),
  low_stock_threshold numeric(10, 2) not null default 10 check (low_stock_threshold >= 0),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

create index if not exists idx_stock_items_shop on public.stock_items (shop_id, name);

drop trigger if exists trg_stock_items_updated on public.stock_items;
create trigger trg_stock_items_updated before update on public.stock_items
  for each row execute function public.set_updated_at();

-- 2. EMPLOYEES
create table if not exists public.employees (
  id             uuid primary key default gen_random_uuid(),
  shop_id        uuid not null references public.shops(id) on delete cascade,
  name           text not null,
  role           text not null default 'Staff',
  monthly_salary numeric(10, 2) not null default 0 check (monthly_salary >= 0),
  is_active      boolean not null default true,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

create index if not exists idx_employees_shop on public.employees (shop_id, name);

drop trigger if exists trg_employees_updated on public.employees;
create trigger trg_employees_updated before update on public.employees
  for each row execute function public.set_updated_at();

-- 3. ATTENDANCE LOGS
create table if not exists public.attendance_logs (
  id          uuid primary key default gen_random_uuid(),
  shop_id     uuid not null references public.shops(id) on delete cascade,
  employee_id uuid not null references public.employees(id) on delete cascade,
  att_date    date not null default current_date,
  status      text not null default 'present' check (status in ('present', 'late', 'absent')),
  check_in    text not null default '',
  check_out   text not null default '',
  created_at  timestamptz not null default now(),
  unique (employee_id, att_date)
);

create index if not exists idx_attendance_shop_date on public.attendance_logs (shop_id, att_date desc);

-- 4. SALARY PAYMENTS
create table if not exists public.salary_payments (
  id           uuid primary key default gen_random_uuid(),
  shop_id      uuid not null references public.shops(id) on delete cascade,
  employee_id  uuid not null references public.employees(id) on delete cascade,
  salary_month text not null,
  amount       numeric(10, 2) not null check (amount >= 0),
  status       text not null default 'paid' check (status in ('paid', 'pending')),
  paid_at      timestamptz not null default now(),
  created_at   timestamptz not null default now(),
  unique (employee_id, salary_month)
);

create index if not exists idx_salary_shop_month on public.salary_payments (shop_id, salary_month desc);

-- ============================================================================
-- GRANTS & RLS (authenticated owner + anon PIN-scoped)
-- ============================================================================
grant select, insert, update, delete on public.stock_items, public.employees, public.attendance_logs, public.salary_payments to authenticated, anon;

alter table public.stock_items     enable row level security;
alter table public.employees       enable row level security;
alter table public.attendance_logs enable row level security;
alter table public.salary_payments enable row level security;

-- Owner policies
drop policy if exists "stock_items_owner_all" on public.stock_items;
create policy "stock_items_owner_all" on public.stock_items for all to authenticated
  using (exists (select 1 from public.shops s where s.id = stock_items.shop_id and s.owner_id = (select auth.uid())))
  with check (exists (select 1 from public.shops s where s.id = stock_items.shop_id and s.owner_id = (select auth.uid())));

drop policy if exists "employees_owner_all" on public.employees;
create policy "employees_owner_all" on public.employees for all to authenticated
  using (exists (select 1 from public.shops s where s.id = employees.shop_id and s.owner_id = (select auth.uid())))
  with check (exists (select 1 from public.shops s where s.id = employees.shop_id and s.owner_id = (select auth.uid())));

drop policy if exists "attendance_owner_all" on public.attendance_logs;
create policy "attendance_owner_all" on public.attendance_logs for all to authenticated
  using (exists (select 1 from public.shops s where s.id = attendance_logs.shop_id and s.owner_id = (select auth.uid())))
  with check (exists (select 1 from public.shops s where s.id = attendance_logs.shop_id and s.owner_id = (select auth.uid())));

drop policy if exists "salary_owner_all" on public.salary_payments;
create policy "salary_owner_all" on public.salary_payments for all to authenticated
  using (exists (select 1 from public.shops s where s.id = salary_payments.shop_id and s.owner_id = (select auth.uid())))
  with check (exists (select 1 from public.shops s where s.id = salary_payments.shop_id and s.owner_id = (select auth.uid())));

-- PIN-scoped anon policies
drop policy if exists "stock_items_pin_all" on public.stock_items;
create policy "stock_items_pin_all" on public.stock_items for all to anon
  using (exists (select 1 from public.shops s where s.id = stock_items.shop_id and s.pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4))
  with check (exists (select 1 from public.shops s where s.id = stock_items.shop_id and s.pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4));

drop policy if exists "employees_pin_all" on public.employees;
create policy "employees_pin_all" on public.employees for all to anon
  using (exists (select 1 from public.shops s where s.id = employees.shop_id and s.pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4))
  with check (exists (select 1 from public.shops s where s.id = employees.shop_id and s.pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4));

drop policy if exists "attendance_pin_all" on public.attendance_logs;
create policy "attendance_pin_all" on public.attendance_logs for all to anon
  using (exists (select 1 from public.shops s where s.id = attendance_logs.shop_id and s.pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4))
  with check (exists (select 1 from public.shops s where s.id = attendance_logs.shop_id and s.pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4));

drop policy if exists "salary_pin_all" on public.salary_payments;
create policy "salary_pin_all" on public.salary_payments for all to anon
  using (exists (select 1 from public.shops s where s.id = salary_payments.shop_id and s.pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4))
  with check (exists (select 1 from public.shops s where s.id = salary_payments.shop_id and s.pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4));

-- Realtime
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'stock_items') then
    alter publication supabase_realtime add table public.stock_items;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'employees') then
    alter publication supabase_realtime add table public.employees;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'attendance_logs') then
    alter publication supabase_realtime add table public.attendance_logs;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'salary_payments') then
    alter publication supabase_realtime add table public.salary_payments;
  end if;
end $$;
