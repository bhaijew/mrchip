"use client";

import { useCallback, useEffect, useState } from "react";
import {
  Pizza,
  LayoutDashboard,
  Tags,
  Utensils,
  PlusSquare,
  Flame,
  Receipt,
  Settings,
  LogOut,
  Banknote,
  Sparkles,
  KeyRound,
  Copy,
  Check,
  MoreHorizontal,
  X,
  RefreshCw,
  ExternalLink,
} from "lucide-react";
import { getSupabase, isSupabaseConfigured } from "@/lib/supabase";
import type { CashSession, CashTransaction, Category, Order, Product, Shop } from "@/lib/types";
import { LoginView } from "@/components/LoginView";
import { DashboardTab } from "@/components/DashboardTab";
import { CategoriesTab } from "@/components/CategoriesTab";
import { ProductsTab } from "@/components/ProductsTab";
import { AddProductPage } from "@/components/AddProductPage";
import { DealsPage } from "@/components/DealsPage";
import { OrdersTab } from "@/components/OrdersTab";
import { CashTab } from "@/components/CashTab";
import { ShopSettingsTab } from "@/components/ShopSettingsTab";

type TabKey =
  | "dashboard"
  | "orders"
  | "cash"
  | "products"
  | "add_product"
  | "deals"
  | "add_deal"
  | "categories"
  | "settings";

export default function AdminDashboardPage() {
  const [checkingAuth, setCheckingAuth] = useState(true);
  const [userId, setUserId] = useState<string | null>(null);
  const [userEmail, setUserEmail] = useState<string>("");
  const [tab, setTab] = useState<TabKey>("dashboard");
  const [editingProduct, setEditingProduct] = useState<Product | null>(null);
  const [moreOpen, setMoreOpen] = useState(false);
  const [copiedPin, setCopiedPin] = useState(false);
  const [shop, setShop] = useState<Shop | null>(null);
  const [categories, setCategories] = useState<Category[]>([]);
  const [products, setProducts] = useState<Product[]>([]);
  const [orders, setOrders] = useState<Order[]>([]);
  const [cashSessions, setCashSessions] = useState<CashSession[]>([]);
  const [cashTransactions, setCashTransactions] = useState<CashTransaction[]>([]);
  const [loadingData, setLoadingData] = useState(false);
  const [seeding, setSeeding] = useState(false);

  const loadShopAndData = useCallback(async (uid: string) => {
    setLoadingData(true);
    const supabase = getSupabase();

    let { data: shopRow } = await supabase
      .from("shops")
      .select("*")
      .eq("owner_id", uid)
      .order("created_at", { ascending: true })
      .limit(1)
      .maybeSingle();

    if (!shopRow) {
      const { data: created } = await supabase
        .from("shops")
        .insert({
          owner_id: uid,
          name: "MY PIZZA SHOP",
          phone: "0300-0000000",
          address: "Main Market, Pakistan",
          currency: "Rs.",
          footer_text: "Fresh & Hot! Thank you for ordering.",
          paper_width: 58,
          pos_pin: "1234",
          pin_lock_enabled: true,
        })
        .select("*")
        .single();
      shopRow = created;
    }

    if (!shopRow) {
      setLoadingData(false);
      return;
    }
    setShop(shopRow as Shop);

    const [catRes, prodRes, ordRes, sessRes, txRes] = await Promise.all([
      supabase
        .from("categories")
        .select("*")
        .eq("shop_id", shopRow.id)
        .order("sort_order", { ascending: true })
        .order("name", { ascending: true }),
      supabase
        .from("products")
        .select("*")
        .eq("shop_id", shopRow.id)
        .order("sort_order", { ascending: true })
        .order("name", { ascending: true }),
      supabase
        .from("orders")
        .select("*, order_items(*)")
        .eq("shop_id", shopRow.id)
        .order("created_at", { ascending: false })
        .limit(150),
      supabase
        .from("cash_sessions")
        .select("*")
        .eq("shop_id", shopRow.id)
        .order("opened_at", { ascending: false })
        .limit(30),
      supabase
        .from("cash_transactions")
        .select("*")
        .eq("shop_id", shopRow.id)
        .order("created_at", { ascending: false })
        .limit(100),
    ]);

    setCategories((catRes.data as Category[]) || []);
    setProducts((prodRes.data as Product[]) || []);
    setOrders((ordRes.data as Order[]) || []);
    setCashSessions((sessRes.data as CashSession[]) || []);
    setCashTransactions((txRes.data as CashTransaction[]) || []);
    setLoadingData(false);
  }, []);

  async function seedStarterPizzaMenu() {
    if (!shop || !userId) return;
    setSeeding(true);
    const supabase = getSupabase();
    try {
      const { data: cPizza } = await supabase
        .from("categories")
        .insert({ shop_id: shop.id, name: "Pizzas", color_hex: "#ea580c", sort_order: 1 })
        .select("id")
        .single();
      const { data: cBurgers } = await supabase
        .from("categories")
        .insert({ shop_id: shop.id, name: "Burgers", color_hex: "#f97316", sort_order: 2 })
        .select("id")
        .single();
      const { data: cDeals } = await supabase
        .from("categories")
        .insert({ shop_id: shop.id, name: "Deals", color_hex: "#c2410c", sort_order: 3 })
        .select("id")
        .single();
      const { data: cDrinks } = await supabase
        .from("categories")
        .insert({ shop_id: shop.id, name: "Drinks", color_hex: "#0284c7", sort_order: 4 })
        .select("id")
        .single();

      if (cPizza && cBurgers && cDeals && cDrinks) {
        await supabase.from("products").insert([
          {
            shop_id: shop.id,
            category_id: cPizza.id,
            name: "Chicken Tikka",
            description: "Desi tikka chunks, onions & mozzarella",
            cost_price: 400,
            price: 650,
            variants: [
              { name: "Small", cost_price: 400, price: 650 },
              { name: "Medium", cost_price: 700, price: 1150 },
              { name: "Large", cost_price: 1000, price: 1650 },
            ],
            sort_order: 1,
          },
          {
            shop_id: shop.id,
            category_id: cBurgers.id,
            name: "Zinger Burger",
            description: "Crispy chicken fillet & mayo",
            cost_price: 200,
            price: 300,
            variants: [],
            sort_order: 1,
          },
          {
            shop_id: shop.id,
            category_id: cDeals.id,
            name: "Family Deal 1",
            description: "2x Chicken Tikka (Large) + 1x Cold Drink (1.5L)",
            cost_price: 2180,
            price: 3190,
            variants: [],
            sort_order: 1,
          },
          {
            shop_id: shop.id,
            category_id: cDrinks.id,
            name: "Cold Drink",
            description: "Chilled soft drink",
            cost_price: 80,
            price: 120,
            variants: [
              { name: "345ml", cost_price: 80, price: 120 },
              { name: "1.5L", cost_price: 180, price: 260 },
            ],
            sort_order: 1,
          },
        ]);
      }
      await loadShopAndData(userId);
    } finally {
      setSeeding(false);
    }
  }

  useEffect(() => {
    if (!isSupabaseConfigured) {
      setCheckingAuth(false);
      return;
    }
    const supabase = getSupabase();
    supabase.auth.getUser().then(({ data }) => {
      if (data.user) {
        setUserId(data.user.id);
        setUserEmail(data.user.email || "");
        loadShopAndData(data.user.id);
      }
      setCheckingAuth(false);
    });

    const { data: sub } = supabase.auth.onAuthStateChange((_event, session) => {
      if (session?.user) {
        setUserId(session.user.id);
        setUserEmail(session.user.email || "");
        loadShopAndData(session.user.id);
      } else {
        setUserId(null);
        setShop(null);
      }
    });
    return () => sub.subscription.unsubscribe();
  }, [loadShopAndData]);

  useEffect(() => {
    if (!shop || !userId) return;
    const supabase = getSupabase();
    const channel = supabase
      .channel(`shop-live-${shop.id}`)
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "categories", filter: `shop_id=eq.${shop.id}` },
        () => loadShopAndData(userId)
      )
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "products", filter: `shop_id=eq.${shop.id}` },
        () => loadShopAndData(userId)
      )
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "orders", filter: `shop_id=eq.${shop.id}` },
        () => loadShopAndData(userId)
      )
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "cash_sessions", filter: `shop_id=eq.${shop.id}` },
        () => loadShopAndData(userId)
      )
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "cash_transactions", filter: `shop_id=eq.${shop.id}` },
        () => loadShopAndData(userId)
      )
      .subscribe();

    return () => {
      supabase.removeChannel(channel);
    };
  }, [shop, userId, loadShopAndData]);

  function copyPin() {
    const pin = shop?.pos_pin || "1234";
    navigator.clipboard?.writeText(pin);
    setCopiedPin(true);
    setTimeout(() => setCopiedPin(false), 1800);
  }

  function goTab(next: TabKey) {
    if (next === "add_product") setEditingProduct(null);
    setTab(next);
    setMoreOpen(false);
  }

  async function handleSignOut() {
    await getSupabase().auth.signOut();
    setUserId(null);
    setShop(null);
  }

  if (checkingAuth) {
    return (
      <div className="flex min-h-screen flex-col items-center justify-center gap-3 bg-[#fafafa]">
        <div className="flex h-11 w-11 animate-pulse items-center justify-center rounded-[5px] bg-orange-600 text-white">
          <Pizza className="h-6 w-6" />
        </div>
        <p className="text-sm font-semibold text-slate-500">Loading Pizza Admin...</p>
      </div>
    );
  }

  if (!userId) {
    return (
      <LoginView
        onSuccess={async () => {
          const { data } = await getSupabase().auth.getUser();
          if (data.user) {
            setUserId(data.user.id);
            setUserEmail(data.user.email || "");
            loadShopAndData(data.user.id);
          }
        }}
      />
    );
  }

  const productCounts: Record<string, number> = {};
  for (const p of products) {
    productCounts[p.category_id] = (productCounts[p.category_id] || 0) + 1;
  }
  const activeOrdersCount = orders.filter(
    (o) => o.status === "pending" || o.status === "preparing"
  ).length;
  const dealsCat = categories.find((c) => c.name.trim().toLowerCase() === "deals");
  const dealsCount = dealsCat ? productCounts[dealsCat.id] || 0 : 0;

  const opsNav: { key: TabKey; label: string; icon: typeof Pizza; badge?: number }[] = [
    { key: "dashboard", label: "Day Closing & Profit", icon: LayoutDashboard },
    { key: "orders", label: "Live Orders", icon: Receipt, badge: activeOrdersCount || undefined },
    { key: "cash", label: "Cash & Expenses", icon: Banknote },
  ];

  const menuNav: { key: TabKey; label: string; icon: typeof Pizza; badge?: number }[] = [
    { key: "products", label: "All Products", icon: Utensils, badge: products.length },
    { key: "add_product", label: "Add Product", icon: PlusSquare },
    { key: "deals", label: "All Deals", icon: Flame, badge: dealsCount },
    { key: "add_deal", label: "Add Deal", icon: Sparkles },
    { key: "categories", label: "Categories", icon: Tags, badge: categories.length },
    { key: "settings", label: "Shop & Mobile PIN", icon: Settings },
  ];

  const allNav = [...opsNav, ...menuNav];
  const activeNav = allNav.find((n) => n.key === tab) || opsNav[0];

  return (
    <div className="flex min-h-screen bg-[#fafafa]">
      {/* Desktop Orange & White Pro Sidebar (5px border radius everywhere) */}
      <aside className="sticky top-0 hidden h-screen w-[264px] shrink-0 flex-col border-r border-slate-200 bg-white lg:flex">
        <div className="flex items-center gap-3 border-b border-slate-200 px-5 py-4">
          <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-[5px] bg-orange-600 text-white">
            <Pizza className="h-5 w-5" />
          </div>
          <div className="min-w-0">
            <p className="truncate text-[15px] font-black tracking-tight text-slate-900">
              {shop?.name || "Pizza Admin"}
            </p>
            <div className="mt-0.5 flex items-center gap-1.5 text-[11px] font-bold text-orange-600">
              <span className="h-2 w-2 rounded-full bg-emerald-500" />
              Live POS Sync
            </div>
          </div>
        </div>

        <div className="flex-1 overflow-y-auto px-3 py-4">
          <p className="mb-1.5 px-2.5 text-[10px] font-extrabold uppercase tracking-wider text-slate-400">
            Operations
          </p>
          <div className="space-y-1">
            {opsNav.map(({ key, label, icon: Icon, badge }) => {
              const active = tab === key;
              return (
                <button
                  key={key}
                  type="button"
                  onClick={() => goTab(key)}
                  className={`flex w-full items-center justify-between rounded-[5px] px-3 py-2.5 text-sm font-bold transition ${
                    active
                      ? "bg-orange-600 text-white"
                      : "text-slate-700 hover:bg-orange-50 hover:text-orange-700"
                  }`}
                >
                  <span className="flex items-center gap-2.5">
                    <Icon className={`h-4 w-4 ${active ? "text-white" : "text-slate-400"}`} />
                    <span>{label}</span>
                  </span>
                  {badge !== undefined && (
                    <span
                      className={`rounded-[5px] px-1.5 py-0.5 text-[10px] font-extrabold ${
                        active ? "bg-white/20 text-white" : "bg-orange-100 text-orange-700"
                      }`}
                    >
                      {badge}
                    </span>
                  )}
                </button>
              );
            })}
          </div>

          <p className="mb-1.5 mt-5 px-2.5 text-[10px] font-extrabold uppercase tracking-wider text-slate-400">
            Menu, Deals &amp; Setup
          </p>
          <div className="space-y-1">
            {menuNav.map(({ key, label, icon: Icon, badge }) => {
              const active = tab === key;
              return (
                <button
                  key={key}
                  type="button"
                  onClick={() => goTab(key)}
                  className={`flex w-full items-center justify-between rounded-[5px] px-3 py-2.5 text-sm font-bold transition ${
                    active
                      ? "bg-orange-600 text-white"
                      : "text-slate-700 hover:bg-orange-50 hover:text-orange-700"
                  }`}
                >
                  <span className="flex items-center gap-2.5">
                    <Icon className={`h-4 w-4 ${active ? "text-white" : "text-slate-400"}`} />
                    <span>{label}</span>
                  </span>
                  {badge !== undefined && (
                    <span
                      className={`rounded-[5px] px-1.5 py-0.5 text-[10px] font-extrabold ${
                        active ? "bg-white/20 text-white" : "bg-slate-100 text-slate-600"
                      }`}
                    >
                      {badge}
                    </span>
                  )}
                </button>
              );
            })}
          </div>
        </div>

        {/* Bottom PIN Card + Owner Signout */}
        <div className="border-t border-slate-200 p-3.5">
          <a
            href="/menu"
            target="_blank"
            rel="noopener noreferrer"
            className="mb-2.5 flex w-full items-center justify-between rounded-[5px] border border-orange-600 bg-white px-3 py-2 text-xs font-bold text-orange-600 transition hover:bg-orange-50"
          >
            <span>Open Public Menu Website</span>
            <ExternalLink className="h-3.5 w-3.5" />
          </a>

          <button
            type="button"
            onClick={copyPin}
            className="mb-3 flex w-full items-center justify-between rounded-[5px] border border-orange-200 bg-orange-50 px-3 py-2.5 text-left transition hover:bg-orange-100"
          >
            <div>
              <p className="flex items-center gap-1 text-[10px] font-extrabold uppercase tracking-wider text-orange-700">
                <KeyRound className="h-3.5 w-3.5" /> Mobile POS PIN
              </p>
              <p className="mt-0.5 font-mono text-base font-black tracking-[0.2em] text-slate-900">
                {shop?.pos_pin || "1234"}
              </p>
            </div>
            <span className="rounded-[5px] border border-orange-200 bg-white p-1.5 text-orange-600">
              {copiedPin ? <Check className="h-4 w-4 text-emerald-600" /> : <Copy className="h-4 w-4" />}
            </span>
          </button>

          <div className="flex items-center justify-between gap-2 px-1">
            <div className="min-w-0">
              <p className="truncate text-xs font-bold text-slate-700">{userEmail}</p>
              <p className="text-[11px] text-slate-400">Owner Account</p>
            </div>
            <button
              type="button"
              onClick={handleSignOut}
              className="rounded-[5px] border border-slate-200 p-2 text-slate-500 transition hover:border-orange-300 hover:bg-orange-50 hover:text-orange-600"
              title="Sign Out"
            >
              <LogOut className="h-4 w-4" />
            </button>
          </div>
        </div>
      </aside>

      {/* Main Content */}
      <div className="flex min-w-0 flex-1 flex-col pb-24 lg:pb-8">
        <header className="sticky top-0 z-20 border-b border-slate-200 bg-white px-4 py-3 sm:px-6">
          <div className="mx-auto flex max-w-7xl items-center justify-between gap-3">
            <div className="flex min-w-0 items-center gap-3">
              <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-[5px] bg-orange-600 text-white lg:hidden">
                <Pizza className="h-5 w-5" />
              </div>
              <div className="min-w-0">
                <h1 className="truncate text-base font-black text-slate-900 sm:text-lg">
                  {tab === "add_product" && editingProduct ? "Edit Product" : activeNav.label}
                </h1>
                <p className="truncate text-[11px] font-medium text-slate-500">
                  {shop?.name || "Pizza Shop"} · Orange POS OS
                </p>
              </div>
            </div>

            <div className="flex shrink-0 items-center gap-2">
              <button
                type="button"
                onClick={() => goTab("add_product")}
                className="hidden items-center gap-1.5 rounded-[5px] bg-orange-600 px-3 py-1.5 text-xs font-extrabold text-white transition hover:bg-orange-700 sm:inline-flex"
              >
                <PlusSquare className="h-3.5 w-3.5" /> Add Product
              </button>
              <button
                type="button"
                onClick={() => goTab("add_deal")}
                className="hidden items-center gap-1.5 rounded-[5px] border border-orange-600 bg-white px-3 py-1.5 text-xs font-extrabold text-orange-600 transition hover:bg-orange-50 md:inline-flex"
              >
                <Flame className="h-3.5 w-3.5" /> Add Deal
              </button>
              <button
                type="button"
                onClick={copyPin}
                className="inline-flex items-center gap-1.5 rounded-[5px] border border-orange-200 bg-orange-50 px-2.5 py-1.5 text-xs font-extrabold text-orange-700 hover:bg-orange-100"
              >
                <KeyRound className="h-3.5 w-3.5" />
                <span>{copiedPin ? "Copied" : `PIN ${shop?.pos_pin || "1234"}`}</span>
              </button>
              <button
                type="button"
                onClick={() => userId && loadShopAndData(userId)}
                className="inline-flex h-8 w-8 items-center justify-center rounded-[5px] border border-slate-200 bg-white text-slate-600 hover:border-orange-300 hover:text-orange-600"
                title="Refresh"
              >
                <RefreshCw className={`h-4 w-4 ${loadingData ? "animate-spin text-orange-600" : ""}`} />
              </button>
            </div>
          </div>
        </header>

        <main className="mx-auto w-full max-w-7xl flex-1 px-3.5 py-4 sm:px-6 sm:py-6">
          {shop && categories.length === 0 && !loadingData && (
            <div className="mb-5 flex flex-col gap-3 rounded-[5px] border border-orange-200 bg-orange-50 p-4 sm:flex-row sm:items-center sm:justify-between">
              <div className="flex items-start gap-3">
                <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-[5px] bg-orange-600 text-white">
                  <Sparkles className="h-5 w-5" />
                </div>
                <div>
                  <p className="text-sm font-extrabold text-slate-900">Start fast with a sample Pizza &amp; Deals menu?</p>
                  <p className="text-xs text-slate-600">
                    Loads Pizzas (S/M/L), Zinger Burger, Deals &amp; Drinks with Cost &amp; Sale prices.
                  </p>
                </div>
              </div>
              <button
                type="button"
                disabled={seeding}
                onClick={seedStarterPizzaMenu}
                className="w-full shrink-0 rounded-[5px] bg-orange-600 px-4 py-2 text-xs font-extrabold text-white hover:bg-orange-700 disabled:opacity-50 sm:w-auto"
              >
                {seeding ? "Loading..." : "Load Starter Menu"}
              </button>
            </div>
          )}

          {loadingData && !shop ? (
            <div className="rounded-[5px] border border-slate-200 bg-white p-12 text-center text-sm text-slate-500">
              Loading your Pizza Admin...
            </div>
          ) : shop ? (
            <div key={tab} className="animate-fade-up">
              {tab === "dashboard" && (
                <DashboardTab
                  currency={shop.currency || "Rs."}
                  orders={orders}
                  transactions={cashTransactions}
                />
              )}
              {tab === "products" && (
                <ProductsTab
                  currency={shop.currency || "Rs."}
                  categories={categories}
                  products={products}
                  onAddNew={() => {
                    setEditingProduct(null);
                    setTab("add_product");
                  }}
                  onEditProduct={(p) => {
                    setEditingProduct(p);
                    setTab("add_product");
                  }}
                  onChanged={() => loadShopAndData(userId)}
                />
              )}
              {tab === "add_product" && (
                <AddProductPage
                  shopId={shop.id}
                  currency={shop.currency || "Rs."}
                  categories={categories}
                  productCount={products.length}
                  editingProduct={editingProduct}
                  onBack={() => {
                    setEditingProduct(null);
                    setTab("products");
                  }}
                  onSaved={(stay) => {
                    loadShopAndData(userId);
                    if (!stay) {
                      setEditingProduct(null);
                      setTab("products");
                    }
                  }}
                />
              )}
              {tab === "deals" && (
                <DealsPage
                  key="deals-list"
                  shopId={shop.id}
                  currency={shop.currency || "Rs."}
                  categories={categories}
                  products={products}
                  startInAddMode={false}
                  onChanged={() => loadShopAndData(userId)}
                />
              )}
              {tab === "add_deal" && (
                <DealsPage
                  key="deals-add"
                  shopId={shop.id}
                  currency={shop.currency || "Rs."}
                  categories={categories}
                  products={products}
                  startInAddMode={true}
                  onChanged={() => loadShopAndData(userId)}
                />
              )}
              {tab === "categories" && (
                <CategoriesTab
                  shopId={shop.id}
                  categories={categories}
                  productCounts={productCounts}
                  onChanged={() => loadShopAndData(userId)}
                />
              )}
              {tab === "orders" && (
                <OrdersTab
                  currency={shop.currency || "Rs."}
                  orders={orders}
                  onRefresh={() => loadShopAndData(userId)}
                />
              )}
              {tab === "cash" && (
                <CashTab
                  shopId={shop.id}
                  currency={shop.currency || "Rs."}
                  orders={orders}
                  sessions={cashSessions}
                  transactions={cashTransactions}
                  onChanged={() => loadShopAndData(userId)}
                />
              )}
              {tab === "settings" && (
                <ShopSettingsTab
                  shop={shop}
                  onSaved={() => loadShopAndData(userId)}
                />
              )}
            </div>
          ) : null}
        </main>
      </div>

      {/* Mobile Bottom Navigation Bar (5px Radius Orange & White) */}
      <nav className="fixed inset-x-0 bottom-0 z-30 border-t border-slate-200 bg-white px-2 pb-[max(0.5rem,env(safe-area-inset-bottom))] pt-1.5 lg:hidden">
        <div className="mx-auto grid max-w-md grid-cols-5 gap-1">
          {[
            { key: "dashboard" as TabKey, label: "Closing", icon: LayoutDashboard },
            { key: "products" as TabKey, label: "Products", icon: Utensils },
            { key: "deals" as TabKey, label: "Deals", icon: Flame },
            { key: "orders" as TabKey, label: "Orders", icon: Receipt, badge: activeOrdersCount },
          ].map(({ key, label, icon: Icon, badge }) => {
            const active =
              tab === key ||
              (key === "products" && tab === "add_product") ||
              (key === "deals" && tab === "add_deal");
            return (
              <button
                key={key}
                type="button"
                onClick={() => goTab(key)}
                className={`relative flex flex-col items-center justify-center rounded-[5px] py-1.5 text-[11px] font-bold transition ${
                  active ? "bg-orange-600 text-white" : "text-slate-500"
                }`}
              >
                <div className="relative">
                  <Icon className="h-5 w-5" />
                  {badge ? (
                    <span className="absolute -right-2 -top-1 flex h-4 min-w-[16px] items-center justify-center rounded-[5px] bg-slate-900 px-1 text-[9px] font-black text-white">
                      {badge}
                    </span>
                  ) : null}
                </div>
                <span className="mt-0.5">{label}</span>
              </button>
            );
          })}

          <button
            type="button"
            onClick={() => setMoreOpen(!moreOpen)}
            className={`flex flex-col items-center justify-center rounded-[5px] py-1.5 text-[11px] font-bold transition ${
              moreOpen || tab === "cash" || tab === "categories" || tab === "settings"
                ? "bg-slate-900 text-white"
                : "text-slate-500"
            }`}
          >
            {moreOpen ? <X className="h-5 w-5" /> : <MoreHorizontal className="h-5 w-5" />}
            <span className="mt-0.5">More</span>
          </button>
        </div>
      </nav>

      {/* Mobile More Sheet */}
      {moreOpen && (
        <div
          className="fixed inset-0 z-40 flex items-end bg-slate-900/40 lg:hidden"
          onClick={() => setMoreOpen(false)}
        >
          <div
            className="w-full rounded-t-[5px] border-t border-slate-200 bg-white p-4 pb-8 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <p className="mb-3 text-[11px] font-extrabold uppercase tracking-wider text-slate-400">
              Quick Actions &amp; Pages
            </p>
            <div className="grid grid-cols-2 gap-2">
              <button
                type="button"
                onClick={() => goTab("add_product")}
                className="flex items-center gap-2 rounded-[5px] bg-orange-600 px-3.5 py-3 text-xs font-extrabold text-white"
              >
                <PlusSquare className="h-4 w-4" /> Add Product
              </button>
              <button
                type="button"
                onClick={() => goTab("add_deal")}
                className="flex items-center gap-2 rounded-[5px] border border-orange-600 bg-orange-50 px-3.5 py-3 text-xs font-extrabold text-orange-700"
              >
                <Flame className="h-4 w-4" /> Add Deal
              </button>
              <button
                type="button"
                onClick={() => goTab("cash")}
                className="flex items-center gap-2 rounded-[5px] border border-slate-200 px-3.5 py-3 text-xs font-bold text-slate-800"
              >
                <Banknote className="h-4 w-4 text-orange-600" /> Cash &amp; Expenses
              </button>
              <button
                type="button"
                onClick={() => goTab("categories")}
                className="flex items-center gap-2 rounded-[5px] border border-slate-200 px-3.5 py-3 text-xs font-bold text-slate-800"
              >
                <Tags className="h-4 w-4 text-orange-600" /> Categories ({categories.length})
              </button>
              <a
                href="/menu"
                target="_blank"
                rel="noopener noreferrer"
                className="col-span-2 flex items-center justify-between rounded-[5px] border border-orange-600 bg-white px-3.5 py-3 text-xs font-extrabold text-orange-600"
              >
                <span>Open Public Menu Website (/menu)</span>
                <ExternalLink className="h-4 w-4" />
              </a>
              <button
                type="button"
                onClick={() => goTab("settings")}
                className="col-span-2 flex items-center justify-between rounded-[5px] border border-slate-200 px-3.5 py-3 text-xs font-bold text-slate-800"
              >
                <span className="flex items-center gap-2">
                  <Settings className="h-4 w-4 text-orange-600" /> Shop, Slip &amp; Mobile PIN
                </span>
                <span className="font-mono font-black text-orange-600">PIN {shop?.pos_pin || "1234"}</span>
              </button>
              <button
                type="button"
                onClick={handleSignOut}
                className="col-span-2 flex items-center justify-center gap-2 rounded-[5px] border border-red-200 bg-red-50 py-2.5 text-xs font-bold text-red-700"
              >
                <LogOut className="h-4 w-4" /> Sign Out ({userEmail})
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
