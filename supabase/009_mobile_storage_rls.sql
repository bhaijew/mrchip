-- ============================================================================
-- Pizza POS Suite — Migration 009:
-- Allow PIN-authenticated Mobile POS (anon + x-pos-pin header) to upload
-- product images into the public 'product-images' storage bucket.
-- ============================================================================

drop policy if exists "product_images_pin_insert" on storage.objects;
create policy "product_images_pin_insert" on storage.objects
  for insert to anon
  with check (
    bucket_id = 'product-images'
    and exists (
      select 1 from public.shops s
      where s.pos_pin = public.request_pos_pin()
        and length(public.request_pos_pin()) >= 4
    )
  );

drop policy if exists "product_images_pin_update" on storage.objects;
create policy "product_images_pin_update" on storage.objects
  for update to anon
  using (
    bucket_id = 'product-images'
    and exists (
      select 1 from public.shops s
      where s.pos_pin = public.request_pos_pin()
        and length(public.request_pos_pin()) >= 4
    )
  );
