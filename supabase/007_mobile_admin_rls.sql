-- ============================================================================
-- Pizza POS Suite — Migration 007:
-- Allow PIN-authenticated Mobile POS (anon + x-pos-pin header) to manage:
--   - shops (update shop & receipt settings / PIN)
--   - categories (insert, update, delete)
--   - products & deals (insert, update, delete)
-- ============================================================================

grant update on public.shops to anon;
grant insert, update, delete on public.categories, public.products to anon;

-- SHOPS: PIN-scoped update
drop policy if exists "shops_update_pin" on public.shops;
create policy "shops_update_pin" on public.shops
  for update to anon
  using (pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4)
  with check (pos_pin = public.request_pos_pin() and length(public.request_pos_pin()) >= 4);

-- CATEGORIES: PIN-scoped insert / update / delete
drop policy if exists "categories_insert_pin" on public.categories;
create policy "categories_insert_pin" on public.categories
  for insert to anon
  with check (exists (
    select 1 from public.shops s
    where s.id = categories.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "categories_update_pin" on public.categories;
create policy "categories_update_pin" on public.categories
  for update to anon
  using (exists (
    select 1 from public.shops s
    where s.id = categories.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ))
  with check (exists (
    select 1 from public.shops s
    where s.id = categories.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "categories_delete_pin" on public.categories;
create policy "categories_delete_pin" on public.categories
  for delete to anon
  using (exists (
    select 1 from public.shops s
    where s.id = categories.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

-- PRODUCTS: PIN-scoped insert / update / delete
drop policy if exists "products_insert_pin" on public.products;
create policy "products_insert_pin" on public.products
  for insert to anon
  with check (exists (
    select 1 from public.shops s
    where s.id = products.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "products_update_pin" on public.products;
create policy "products_update_pin" on public.products
  for update to anon
  using (exists (
    select 1 from public.shops s
    where s.id = products.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ))
  with check (exists (
    select 1 from public.shops s
    where s.id = products.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));

drop policy if exists "products_delete_pin" on public.products;
create policy "products_delete_pin" on public.products
  for delete to anon
  using (exists (
    select 1 from public.shops s
    where s.id = products.shop_id
      and s.pos_pin = public.request_pos_pin()
      and length(public.request_pos_pin()) >= 4
  ));
