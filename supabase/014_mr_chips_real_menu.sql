-- ============================================================================
-- Pizza POS Suite — Migration 014:
-- Replace ALL fake/demo menu items with the REAL Mr Chips (Sohawa) Menu
-- Extracted from D:\apps\pizza-pos-suite\menu\
-- ============================================================================

do $$
declare
  v_shop   uuid;
  c_fries  uuid;
  c_chick  uuid;
  c_samosa uuid;
begin
  select id into v_shop from public.shops order by created_at asc limit 1;
  if v_shop is null then
    raise exception 'No shop found in public.shops. Create your shop in Web Admin first.';
  end if;

  -- Update Shop Branding & Contact from Mr Chips Rate Card
  update public.shops
     set name        = 'MR CHIPS',
         phone       = '03337135425',
         address     = 'Sohawa',
         currency    = 'Rs.',
         footer_text = 'Fresh • Hygienic • Tasty | #MrChipsSohawa'
   where id = v_shop;

  -- Remove ALL old fake/demo products and categories for this shop
  delete from public.products where shop_id = v_shop;
  delete from public.categories where shop_id = v_shop;

  -- Create Real Categories
  insert into public.categories (shop_id, name, color_hex, sort_order, is_active)
  values (v_shop, 'Fries', '#eab308', 1, true)
  returning id into c_fries;

  insert into public.categories (shop_id, name, color_hex, sort_order, is_active)
  values (v_shop, 'Chicken Specials', '#dc2626', 2, true)
  returning id into c_chick;

  insert into public.categories (shop_id, name, color_hex, sort_order, is_active)
  values (v_shop, 'Samosa Bites', '#ea580c', 3, true)
  returning id into c_samosa;

  -- 1. FRIES
  insert into public.products (shop_id, category_id, name, description, price, variants, image_url, sort_order, is_active) values
    (
      v_shop, c_fries,
      'Plain Fries',
      'Fresh golden crispy salted potato fries',
      150,
      '[{"name":"Regular","price":150},{"name":"Half Kg","price":400},{"name":"1 Kg","price":800}]'::jsonb,
      '/menu-items/chatpata-fries.jpg',
      1, true
    ),
    (
      v_shop, c_fries,
      'Masala Fries',
      'Classic desi masala seasoned crispy fries',
      150,
      '[{"name":"Regular","price":150},{"name":"Half Kg","price":400},{"name":"1 Kg","price":800}]'::jsonb,
      '/menu-items/peri-peri-fries.jpg',
      2, true
    ),
    (
      v_shop, c_fries,
      'Peri Peri Flavour Fries',
      'Spicy peri peri masala fries — Best Taste Ever',
      200,
      '[{"name":"Regular","price":200},{"name":"Half Kg","price":500},{"name":"1 Kg","price":1000}]'::jsonb,
      '/menu-items/peri-peri-fries.jpg',
      3, true
    ),
    (
      v_shop, c_fries,
      'Chatpata Flavour Fries',
      'Tangy & spicy chatpata masala fries',
      200,
      '[{"name":"Regular","price":200},{"name":"Half Kg","price":500},{"name":"1 Kg","price":1000}]'::jsonb,
      '/menu-items/chatpata-fries.jpg',
      4, true
    ),
    (
      v_shop, c_fries,
      'Cheetos Flavour Fries',
      '1st time in Sohawa — crispy fries topped with Cheetos flavour',
      200,
      '[{"name":"Regular","price":200},{"name":"Half Kg","price":500},{"name":"1 Kg","price":1000}]'::jsonb,
      '/menu-items/cheetos-fries.jpg',
      5, true
    ),
    (
      v_shop, c_fries,
      'Lemon Achar Flavour Fries',
      '100% desi taste — tangy lemon achar seasoned fries',
      200,
      '[{"name":"Regular","price":200},{"name":"Half Kg","price":500},{"name":"1 Kg","price":1000}]'::jsonb,
      '/menu-items/lemon-achar-fries.jpg',
      6, true
    ),
    (
      v_shop, c_fries,
      'Kids Sweet Fries',
      'Sweet chocolate drizzled crispy fries for kids',
      200,
      '[]'::jsonb,
      '/menu-items/cheese-fries.jpg',
      7, true
    ),
    (
      v_shop, c_fries,
      'Cheese Fries',
      'Rich melted cheese with signature sauce',
      350,
      '[]'::jsonb,
      '/menu-items/cheese-fries.jpg',
      8, true
    );

  -- 2. CHICKEN SPECIALS
  insert into public.products (shop_id, category_id, name, description, price, variants, image_url, sort_order, is_active) values
    (
      v_shop, c_chick,
      'Chicken Strips',
      'Crunchy golden fried chicken strips with dip sauce',
      300,
      '[{"name":"Small 100g","price":300},{"name":"Medium 200g","price":580},{"name":"Large 300g","price":800}]'::jsonb,
      '/menu-items/chicken-chips-plate.jpg',
      1, true
    ),
    (
      v_shop, c_chick,
      'Chicken Nuggets',
      'Crispy golden chicken nuggets with ketchup & garlic sauce',
      370,
      '[{"name":"6 Piece","price":370},{"name":"12 Piece","price":700},{"name":"18 Piece","price":1000}]'::jsonb,
      '/menu-items/chicken-nuggets.jpg',
      2, true
    ),
    (
      v_shop, c_chick,
      'Chicken Donuts',
      'Crunchy savory chicken donuts with two dip sauces',
      450,
      '[{"name":"6 Piece","price":450},{"name":"12 Piece","price":850},{"name":"18 Piece","price":1200}]'::jsonb,
      '/menu-items/chicken-donuts.jpg',
      3, true
    ),
    (
      v_shop, c_chick,
      'Chicken Chips Full Plate',
      'Loaded full plate of crispy chicken strips, fries & special sauces',
      700,
      '[]'::jsonb,
      '/menu-items/chicken-chips-plate.jpg',
      4, true
    ),
    (
      v_shop, c_chick,
      'Fish Popcorn (Winter Edition)',
      'Coming Soon — crispy golden fish popcorn with tartar dip',
      0,
      '[]'::jsonb,
      '/menu-items/fish-popcorn.jpg',
      5, false
    );

  -- 3. SAMOSA BITES
  insert into public.products (shop_id, category_id, name, description, price, variants, image_url, sort_order, is_active) values
    (
      v_shop, c_samosa,
      'Chicken Vegetable Samosa Bites',
      'Crispy outside, delicious chicken & vegetable filling inside',
      270,
      '[{"name":"6 Piece","price":270},{"name":"12 Piece","price":500},{"name":"18 Piece","price":750}]'::jsonb,
      '/menu-items/chicken-samosa.jpg',
      1, true
    ),
    (
      v_shop, c_samosa,
      'Beef Samosa Bites',
      'Crunchy outside, juicy spiced beef filling inside',
      350,
      '[{"name":"6 Piece","price":350}]'::jsonb,
      '/menu-items/beef-samosa.jpg',
      2, true
    );
end $$;
