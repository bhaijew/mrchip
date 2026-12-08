-- ============================================================================
-- Pizza POS Suite — Migration 006:
-- 1) Public Supabase Storage Bucket 'product-images' with Owner-Scoped RLS
--    (INSERT + SELECT + UPDATE + DELETE so upsert & replacement work cleanly)
-- 2) Include image_url in get_public_menu() RPC for the public /menu website
-- ============================================================================

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'product-images',
  'product-images',
  true,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp', 'image/gif']
)
on conflict (id) do update
  set public = true,
      file_size_limit = 5242880,
      allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp', 'image/gif'];

-- Public read for menu website & mobile POS
drop policy if exists "product_images_public_read" on storage.objects;
create policy "product_images_public_read" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'product-images');

-- Authenticated owners can upload/replace/delete inside their own <auth.uid()>/ folder
drop policy if exists "product_images_owner_insert" on storage.objects;
create policy "product_images_owner_insert" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "product_images_owner_update" on storage.objects;
create policy "product_images_owner_update" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "product_images_owner_delete" on storage.objects;
create policy "product_images_owner_delete" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- Update get_public_menu() to include image_url (still strictly strips cost_price & pos_pin!)
create or replace function public.get_public_menu(p_shop_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_shop record;
  v_cats jsonb;
  v_prods jsonb;
begin
  if p_shop_id is not null then
    select id, name, phone, address, currency, footer_text, tax_percent
      into v_shop
      from public.shops
     where id = p_shop_id
     limit 1;
  else
    select id, name, phone, address, currency, footer_text, tax_percent
      into v_shop
      from public.shops
     order by created_at asc
     limit 1;
  end if;

  if v_shop is null then
    return null;
  end if;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', c.id,
      'name', c.name,
      'color_hex', c.color_hex,
      'sort_order', c.sort_order
    ) order by c.sort_order asc, c.name asc
  ), '[]'::jsonb)
  into v_cats
  from public.categories c
  where c.shop_id = v_shop.id and c.is_active = true;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', p.id,
      'category_id', p.category_id,
      'name', p.name,
      'description', p.description,
      'price', p.price,
      'image_url', coalesce(p.image_url, ''),
      'sort_order', p.sort_order,
      'variants', coalesce((
        select jsonb_agg(
          jsonb_build_object('name', v->>'name', 'price', (v->>'price')::numeric)
        )
        from jsonb_array_elements(coalesce(p.variants, '[]'::jsonb)) as v
      ), '[]'::jsonb)
    ) order by p.sort_order asc, p.name asc
  ), '[]'::jsonb)
  into v_prods
  from public.products p
  where p.shop_id = v_shop.id and p.is_active = true;

  return jsonb_build_object(
    'shop', jsonb_build_object(
      'id', v_shop.id,
      'name', v_shop.name,
      'phone', v_shop.phone,
      'address', v_shop.address,
      'currency', v_shop.currency,
      'footer_text', v_shop.footer_text,
      'tax_percent', v_shop.tax_percent
    ),
    'categories', v_cats,
    'products', v_prods
  );
end;
$$;
