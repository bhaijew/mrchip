export interface ProductVariant {
  name: string;
  price: number;
  cost_price?: number;
}

export interface Shop {
  id: string;
  owner_id: string;
  name: string;
  phone: string;
  address: string;
  currency: string;
  footer_text: string;
  paper_width: 58 | 80;
  tax_percent: number;
  pos_pin: string;
  pin_lock_enabled: boolean;
}

export interface Category {
  id: string;
  shop_id: string;
  name: string;
  color_hex: string;
  sort_order: number;
  is_active: boolean;
}

export interface Product {
  id: string;
  shop_id: string;
  category_id: string;
  name: string;
  description: string;
  price: number;
  cost_price: number;
  variants: ProductVariant[];
  image_url: string;
  sort_order: number;
  is_active: boolean;
}

export interface OrderItem {
  id: string;
  order_id: string;
  product_name: string;
  variant_name: string;
  unit_price: number;
  unit_cost: number;
  qty: number;
  line_total: number;
  cost_total: number;
  profit: number;
  item_note: string;
}

export interface Order {
  id: string;
  shop_id: string;
  order_number: number;
  order_type: "dine_in" | "takeaway" | "delivery";
  payment_method: "cash" | "card" | "online";
  status: "pending" | "preparing" | "ready" | "completed" | "cancelled";
  customer_name: string;
  customer_phone: string;
  delivery_address: string;
  table_number: string;
  notes: string;
  subtotal: number;
  discount: number;
  delivery_fee: number;
  tax_amount: number;
  total: number;
  total_cost: number;
  net_profit: number;
  created_at: string;
  order_items?: OrderItem[];
}

export interface CashSession {
  id: string;
  shop_id: string;
  opening_cash: number;
  closing_cash: number | null;
  expected_cash: number | null;
  difference: number | null;
  total_sales: number;
  cash_sales: number;
  online_sales: number;
  total_cost: number;
  gross_profit: number;
  total_expenses: number;
  net_profit: number;
  status: "open" | "closed";
  notes: string;
  opened_at: string;
  closed_at: string | null;
}

export interface CashTransaction {
  id: string;
  shop_id: string;
  session_id: string | null;
  order_id: string | null;
  tx_type: "cash_sale" | "cash_in" | "cash_out" | "expense";
  amount: number;
  reason: string;
  created_at: string;
}
