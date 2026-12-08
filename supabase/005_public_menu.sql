-- ============================================================================
-- Pizza POS Suite — Migration 005:
-- Public Customer Menu Website (/menu) Secure Read & Server-Verified Order RPCs
-- Never exposes pos_pin, owner_id, cost_price, or cash data to public users.
-- ============================================================================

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

  -- Strip cost_price from both base product and variants JSONB!
  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', p.id,
      'category_id', p.category_id,
      'name', p.name,
      'description', p.description,
      'price', p.price,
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

-- Server-verified public order placement (looks up real sale & cost prices from DB; prevents client tampering)
create or replace function public.place_public_order(
  p_shop_id uuid,
  p_order_type text,
  p_customer_name text,
  p_customer_phone text,
  p_delivery_address text,
  p_table_number text,
  p_notes text,
  p_items jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_shop record;
  v_order_id uuid;
  v_order_num integer;
  v_subtotal numeric(10,2) := 0;
  v_total_cost numeric(10,2) := 0;
  v_tax numeric(10,2) := 0;
  v_total numeric(10,2) := 0;
  v_item jsonb;
  v_prod record;
  v_qty integer;
  v_vname text;
  v_note text;
  v_uprice numeric(10,2);
  v_ucost numeric(10,2);
  v_vobj jsonb;
begin
  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'Order must contain at least one item';
  end if;

  if p_order_type not in ('dine_in', 'takeaway', 'delivery') then
    raise exception 'Invalid order type';
  end if;

  select id, tax_percent into v_shop from public.shops where id = p_shop_id limit 1;
  if v_shop is null then
    raise exception 'Shop not found';
  end if;

  -- First pass: compute trusted subtotal & cost directly from DB products
  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := greatest(1, least(50, coalesce((v_item->>'qty')::integer, 1)));
    v_vname := coalesce(trim(v_item->>'variant_name'), '');

    select id, name, price, cost_price, variants
      into v_prod
      from public.products
     where id = (v_item->>'product_id')::uuid
       and shop_id = p_shop_id
       and is_active = true
     limit 1;

    if v_prod is null then
      raise exception 'One of the selected items is no longer available';
    end if;

    v_uprice := v_prod.price;
    v_ucost := v_prod.cost_price;

    if v_vname <> '' and jsonb_array_length(coalesce(v_prod.variants, '[]'::jsonb)) > 0 then
      select elem into v_vobj
        from jsonb_array_elements(v_prod.variants) elem
       where elem->>'name' = v_vname
       limit 1;
      if v_vobj is not null then
        v_uprice := coalesce((v_vobj->>'price')::numeric, v_prod.price);
        v_ucost := coalesce((v_vobj->>'cost_price')::numeric, v_prod.cost_price);
      end if;
    end if;

    v_subtotal := v_subtotal + (v_uprice * v_qty);
    v_total_cost := v_total_cost + (v_ucost * v_qty);
  end loop;

  v_tax := round(v_subtotal * (coalesce(v_shop.tax_percent, 0) / 100.0), 2);
  v_total := v_subtotal + v_tax;

  insert into public.orders (
    shop_id, order_type, payment_method, status,
    customer_name, customer_phone, delivery_address, table_number, notes,
    subtotal, discount, delivery_fee, tax_amount, total, total_cost, net_profit
  )
  values (
    p_shop_id, p_order_type, 'cash', 'pending',
    left(coalesce(trim(p_customer_name), ''), 120),
    left(coalesce(trim(p_customer_phone), ''), 40),
    left(coalesce(trim(p_delivery_address), ''), 250),
    left(coalesce(trim(p_table_number), ''), 20),
    left(coalesce(trim(p_notes), ''), 250),
    v_subtotal, 0, 0, v_tax, v_total, v_total_cost, (v_total - v_total_cost)
  )
  returning id, order_number into v_order_id, v_order_num;

  -- Second pass: insert verified order_items
  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := greatest(1, least(50, coalesce((v_item->>'qty')::integer, 1)));
    v_vname := coalesce(trim(v_item->>'variant_name'), '');
    v_note := left(coalesce(trim(v_item->>'item_note'), ''), 140);

    select id, name, price, cost_price, variants
      into v_prod
      from public.products
     where id = (v_item->>'product_id')::uuid
       and shop_id = p_shop_id
       and is_active = true
     limit 1;

    v_uprice := v_prod.price;
    v_ucost := v_prod.cost_price;

    if v_vname <> '' and jsonb_array_length(coalesce(v_prod.variants, '[]'::jsonb)) > 0 then
      select elem into v_vobj
        from jsonb_array_elements(v_prod.variants) elem
       where elem->>'name' = v_vname
       limit 1;
      if v_vobj is not null then
        v_uprice := coalesce((v_vobj->>'price')::numeric, v_prod.price);
        v_ucost := coalesce((v_vobj->>'cost_price')::numeric, v_prod.cost_price);
      end if;
    end if;

    insert into public.order_items (
      shop_id, order_id, product_id, product_name, variant_name,
      unit_price, unit_cost, qty, line_total, cost_total, profit, item_note
    )
    values (
      p_shop_id, v_order_id, v_prod.id, v_prod.name, v_vname,
      v_uprice, v_ucost, v_qty, (v_uprice * v_qty), (v_ucost * v_qty),
      ((v_uprice - v_ucost) * v_qty), v_note
    );
  end loop;

  return jsonb_build_object(
    'order_id', v_order_id,
    'order_number', v_order_num,
    'total', v_total
  );
end;
$$;

grant execute on function public.get_public_menu(uuid) to anon, authenticated;
grant execute on function public.place_public_order(uuid, text, text, text, text, text, text, jsonb) to anon, authenticated;
