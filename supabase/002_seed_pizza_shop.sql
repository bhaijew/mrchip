-- ============================================================================
-- Optional Demo Seed: Starter Pakistani Pizza Shop Menu
-- Run AFTER creating your first owner account in Supabase Auth (or signing up in Web Admin).
-- Automatically attaches the starter shop + menu to your first auth.users account if no shop exists yet.
-- ============================================================================

do $$
declare
  v_owner uuid;
  v_shop  uuid;
  c_pizza uuid;
  c_deal  uuid;
  c_side  uuid;
  c_drink uuid;
begin
  select id into v_owner from auth.users order by created_at asc limit 1;
  if v_owner is null then
    raise exception 'Create an owner user in Supabase Authentication -> Users first, then re-run this seed.';
  end if;

  select id into v_shop from public.shops where owner_id = v_owner limit 1;
  if v_shop is null then
    insert into public.shops (owner_id, name, phone, address, currency, footer_text, paper_width)
    values (
      v_owner,
      'PIZZA HOUSE',
      '0300-1234567',
      'Main Boulevard, Lahore',
      'Rs.',
      'Fresh & Hot! Thank you for ordering.',
      58
    )
    returning id into v_shop;
  end if;

  if not exists (select 1 from public.categories where shop_id = v_shop) then
    insert into public.categories (shop_id, name, color_hex, sort_order)
    values (v_shop, 'Pizzas', '#dc2626', 1) returning id into c_pizza;

    insert into public.categories (shop_id, name, color_hex, sort_order)
    values (v_shop, 'Deals', '#ea580c', 2) returning id into c_deal;

    insert into public.categories (shop_id, name, color_hex, sort_order)
    values (v_shop, 'Sides', '#d97706', 3) returning id into c_side;

    insert into public.categories (shop_id, name, color_hex, sort_order)
    values (v_shop, 'Drinks', '#0284c7', 4) returning id into c_drink;

    insert into public.products (shop_id, category_id, name, description, price, variants, sort_order) values
      (v_shop, c_pizza, 'Chicken Tikka', 'Desi tikka chunks, onions & mozzarella', 650,
       '[{"name":"Small","price":650},{"name":"Medium","price":1150},{"name":"Large","price":1650}]'::jsonb, 1),
      (v_shop, c_pizza, 'Chicken Fajita', 'Spiced fajita chicken, bell peppers & olives', 650,
       '[{"name":"Small","price":650},{"name":"Medium","price":1150},{"name":"Large","price":1650}]'::jsonb, 2),
      (v_shop, c_pizza, 'Crown Crust', 'Signature kebab-stuffed crown crust', 850,
       '[{"name":"Small","price":850},{"name":"Medium","price":1390},{"name":"Large","price":1890}]'::jsonb, 3),
      (v_shop, c_pizza, 'Pepperoni Feast', 'Loaded beef pepperoni & double cheese', 750,
       '[{"name":"Small","price":750},{"name":"Medium","price":1290},{"name":"Large","price":1790}]'::jsonb, 4),
      (v_shop, c_pizza, 'Malai Boti', 'Creamy malai boti with jalapenos', 750,
       '[{"name":"Small","price":750},{"name":"Medium","price":1290},{"name":"Large","price":1790}]'::jsonb, 5),

      (v_shop, c_deal, 'Family Deal 1', '2 Large Pizzas + 1.5L Drink + Garlic Bread', 3490, '[]'::jsonb, 1),
      (v_shop, c_deal, 'Student Deal', '1 Small Pizza + Regular Drink', 790, '[]'::jsonb, 2),
      (v_shop, c_deal, 'Duo Deal', '2 Medium Pizzas + 1L Drink', 2390, '[]'::jsonb, 3),

      (v_shop, c_side, 'Garlic Bread (4 pcs)', 'Toasted butter garlic bread', 350, '[]'::jsonb, 1),
      (v_shop, c_side, 'Oven Baked Wings', 'Crispy spiced chicken wings', 550,
       '[{"name":"6 Pcs","price":550},{"name":"12 Pcs","price":990}]'::jsonb, 2),
      (v_shop, c_side, 'Loaded Fries', 'Cheese & jalapeno fries', 480, '[]'::jsonb, 3),

      (v_shop, c_drink, 'Cold Drink', 'Chilled soft drink', 120,
       '[{"name":"345ml","price":120},{"name":"1.5L","price":260}]'::jsonb, 1),
      (v_shop, c_drink, 'Mineral Water', 'Chilled water bottle', 80,
       '[{"name":"500ml","price":80},{"name":"1.5L","price":140}]'::jsonb, 2);
  end if;
end $$;
