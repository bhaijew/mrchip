"use client";

import { useEffect, useMemo, useState } from "react";
import {
  Pizza,
  Phone,
  MapPin,
  Search,
  ShoppingCart,
  Plus,
  Minus,
  X,
  Flame,
  CheckCircle2,
  Bike,
  Store,
  UtensilsCrossed,
  MessageCircle,
  CupSoda,
  Utensils,
  LayoutGrid,
  Drumstick,
  ChevronLeft,
  ChevronRight,
} from "lucide-react";
import { getSupabase } from "@/lib/supabase";

interface PublicShop {
  id: string;
  name: string;
  phone: string;
  address: string;
  currency: string;
  footer_text: string;
  tax_percent: number;
}

interface PublicCategory {
  id: string;
  name: string;
  color_hex: string;
  sort_order: number;
}

interface PublicVariant {
  name: string;
  price: number;
}

interface PublicProduct {
  id: string;
  category_id: string;
  name: string;
  description: string;
  price: number;
  image_url?: string;
  variants: PublicVariant[];
}

interface CartLine {
  key: string;
  productId: string;
  name: string;
  variantName: string;
  unitPrice: number;
  itemNote: string;
  qty: number;
}

function toWhatsappPhone(raw: string): string {
  const digits = raw.replace(/\D/g, "");
  if (digits.startsWith("0") && digits.length >= 10) return `92${digits.slice(1)}`;
  return digits;
}

const HERO_BANNERS = [
  {
    id: "fries",
    desktop: "/banners/chatpata-fries-desktop.jpg",
    mobile: "/banners/chatpata-fries-mobile.jpg",
    alt: "Mr Chips Chatpata Flavour Fries — Start Price Rs. 200",
    match: ["chatpata", "fries", "chips"],
  },
  {
    id: "chicken",
    desktop: "/banners/chicken-specials-desktop.jpg",
    mobile: "/banners/chicken-specials-mobile.jpg",
    alt: "Mr Chips Chicken Specials — Strips, Nuggets & Donuts — Start Price Rs. 300",
    match: ["chicken strips", "chicken", "nuggets"],
  },
  {
    id: "samosa",
    desktop: "/banners/samosa-bites-desktop.jpg",
    mobile: "/banners/samosa-bites-mobile.jpg",
    alt: "Mr Chips Samosa Bites — Crispy Chicken & Beef — Start Price Rs. 270",
    match: ["samosa"],
  },
];

function CategoryIcon({ name, active }: { name: string; active: boolean }) {
  const lower = name.toLowerCase();
  const cls = `h-5 w-5 ${active ? "text-[#E31837]" : "text-slate-400"}`;
  if (lower.includes("fries") || lower.includes("chip")) {
    return (
      <svg
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        strokeWidth={2}
        strokeLinecap="round"
        strokeLinejoin="round"
        className={cls}
      >
        <path d="M6 10l1.5 10h9L18 10" />
        <path d="M5 10h14" />
        <path d="M8 10V5" />
        <path d="M11 10V3" />
        <path d="M14 10V4" />
        <path d="M16.5 10V6" />
      </svg>
    );
  }
  if (lower.includes("chicken") || lower.includes("nugget") || lower.includes("strip")) {
    return <Drumstick className={cls} />;
  }
  if (lower.includes("samosa") || lower.includes("bite") || lower.includes("snack")) {
    return (
      <svg
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        strokeWidth={2}
        strokeLinecap="round"
        strokeLinejoin="round"
        className={cls}
      >
        <path d="M12 4L4 19h16L12 4z" />
        <path d="M9.5 14.5c1.5 1 3.5 1 5 0" />
      </svg>
    );
  }
  if (lower.includes("deal") || lower.includes("combo") || lower.includes("box")) {
    return <Flame className={cls} />;
  }
  if (lower.includes("drink") || lower.includes("shake") || lower.includes("beverage")) {
    return <CupSoda className={cls} />;
  }
  if (lower.includes("pizza")) {
    return <Pizza className={cls} />;
  }
  return <Utensils className={cls} />;
}

export default function PublicMenuWebsitePage() {
  const [loading, setLoading] = useState(true);
  const [shop, setShop] = useState<PublicShop | null>(null);
  const [categories, setCategories] = useState<PublicCategory[]>([]);
  const [products, setProducts] = useState<PublicProduct[]>([]);
  const [activeCat, setActiveCat] = useState<string>("all");
  const [searchOpen, setSearchOpen] = useState(false);
  const [search, setSearch] = useState("");
  const [storeInfoOpen, setStoreInfoOpen] = useState(false);
  const [bannerIdx, setBannerIdx] = useState(0);

  useEffect(() => {
    const timer = setInterval(() => {
      setBannerIdx((prev) => (prev + 1) % HERO_BANNERS.length);
    }, 4000);
    return () => clearInterval(timer);
  }, []);

  // Domino's Product Detail Modal State
  const [modalProduct, setModalProduct] = useState<PublicProduct | null>(null);
  const [modalVariant, setModalVariant] = useState<string>("");
  const [modalQty, setModalQty] = useState<number>(1);
  const [modalNote, setModalNote] = useState<string>("");

  // Cart & Checkout State
  const [cart, setCart] = useState<CartLine[]>([]);
  const [cartOpen, setCartOpen] = useState(false);
  const [orderType, setOrderType] = useState<"delivery" | "takeaway" | "dine_in">("delivery");
  const [custName, setCustName] = useState("");
  const [custPhone, setCustPhone] = useState("");
  const [custAddr, setCustAddr] = useState("");
  const [tableNo, setTableNo] = useState("");
  const [notes, setNotes] = useState("");
  const [placing, setPlacing] = useState(false);
  const [orderErr, setOrderErr] = useState<string | null>(null);
  const [confirmedOrder, setConfirmedOrder] = useState<{
    order_number: number;
    total: number;
  } | null>(null);

  useEffect(() => {
    async function loadMenu() {
      const { data, error } = await getSupabase().rpc("get_public_menu");
      if (!error && data) {
        const d = data as {
          shop: PublicShop;
          categories: PublicCategory[];
          products: PublicProduct[];
        };
        setShop(d.shop);
        setCategories(d.categories || []);
        setProducts(d.products || []);
      }
      setLoading(false);
    }
    loadMenu();

    // Real-time menu sync: auto-refresh public menu when products, categories, or shop change
    const supabase = getSupabase();
    const channel = supabase
      .channel("public-live-menu")
      .on("postgres_changes", { event: "*", schema: "public", table: "products" }, () => loadMenu())
      .on("postgres_changes", { event: "*", schema: "public", table: "categories" }, () => loadMenu())
      .on("postgres_changes", { event: "*", schema: "public", table: "shops" }, () => loadMenu())
      .subscribe();

    return () => {
      supabase.removeChannel(channel);
    };
  }, []);

  const currency = shop?.currency || "Rs.";

  const dealsCat = useMemo(
    () => categories.find((c) => c.name.trim().toLowerCase() === "deals") || null,
    [categories]
  );

  const featuredProduct = useMemo(() => {
    if (dealsCat) {
      const deal = products.find((p) => p.category_id === dealsCat.id);
      if (deal) return deal;
    }
    return products[0] || null;
  }, [products, dealsCat]);

  const filteredProducts = useMemo(() => {
    return products.filter((p) => {
      if (activeCat !== "all" && p.category_id !== activeCat) return false;
      if (search.trim()) {
        const q = search.trim().toLowerCase();
        return (
          p.name.toLowerCase().includes(q) ||
          (p.description || "").toLowerCase().includes(q)
        );
      }
      return true;
    });
  }, [products, activeCat, search]);

  const groupedSections = useMemo(() => {
    const catsToShow =
      activeCat === "all" ? categories : categories.filter((c) => c.id === activeCat);
    return catsToShow
      .map((cat) => ({
        cat,
        items: filteredProducts.filter((p) => p.category_id === cat.id),
      }))
      .filter((sec) => sec.items.length > 0);
  }, [categories, filteredProducts, activeCat]);

  function openProductModal(p: PublicProduct) {
    setModalProduct(p);
    setModalVariant(
      Array.isArray(p.variants) && p.variants.length > 0 ? p.variants[0].name : ""
    );
    setModalQty(1);
    setModalNote("");
  }

  function getModalUnitPrice(): number {
    if (!modalProduct) return 0;
    if (Array.isArray(modalProduct.variants) && modalProduct.variants.length > 0) {
      const v =
        modalProduct.variants.find((x) => x.name === modalVariant) ||
        modalProduct.variants[0];
      return Number(v?.price || modalProduct.price || 0);
    }
    return Number(modalProduct.price || 0);
  }

  function addModalToCart() {
    if (!modalProduct) return;
    const unitPrice = getModalUnitPrice();
    const cleanNote = modalNote.trim();
    const key = `${modalProduct.id}__${modalVariant}__${cleanNote}`;
    setCart((prev) => {
      const idx = prev.findIndex((c) => c.key === key);
      if (idx >= 0) {
        return prev.map((c, i) => (i === idx ? { ...c, qty: c.qty + modalQty } : c));
      }
      return [
        ...prev,
        {
          key,
          productId: modalProduct.id,
          name: modalProduct.name,
          variantName: modalVariant,
          unitPrice,
          itemNote: cleanNote,
          qty: modalQty,
        },
      ];
    });
    setModalProduct(null);
  }

  function changeQty(key: string, delta: number) {
    setCart((prev) =>
      prev
        .map((c) => (c.key === key ? { ...c, qty: c.qty + delta } : c))
        .filter((c) => c.qty > 0)
    );
  }

  const cartCount = cart.reduce((s, c) => s + c.qty, 0);
  const cartSubtotal = cart.reduce((s, c) => s + c.unitPrice * c.qty, 0);
  const taxAmt = Math.round(cartSubtotal * ((shop?.tax_percent || 0) / 100));
  const cartTotal = cartSubtotal + taxAmt;

  async function placeLiveOrder(e: React.FormEvent) {
    e.preventDefault();
    if (!shop || cart.length === 0) return;
    setPlacing(true);
    setOrderErr(null);

    const { data, error } = await getSupabase().rpc("place_public_order", {
      p_shop_id: shop.id,
      p_order_type: orderType,
      p_customer_name: custName,
      p_customer_phone: custPhone,
      p_delivery_address: custAddr,
      p_table_number: tableNo,
      p_notes: notes,
      p_items: cart.map((c) => ({
        product_id: c.productId,
        variant_name: c.variantName,
        qty: c.qty,
        item_note: c.itemNote,
      })),
    });

    setPlacing(false);
    if (error || !data) {
      setOrderErr(error?.message || "Could not place order. Please try again.");
      return;
    }

    const res = data as { order_number: number; total: number };
    setConfirmedOrder(res);
    setCart([]);
  }

  function sendOnWhatsapp() {
    if (!shop || cart.length === 0) return;
    const phone = toWhatsappPhone(shop.phone || "");
    const lines = [
      `*New Order — ${shop.name}*`,
      `Type: ${orderType.replace("_", " ").toUpperCase()}`,
      tableNo ? `Table: ${tableNo}` : "",
      custName ? `Name: ${custName}` : "",
      custPhone ? `Phone: ${custPhone}` : "",
      custAddr ? `Address: ${custAddr}` : "",
      "",
      "*Items:*",
      ...cart.map(
        (c) =>
          `• ${c.qty}x ${c.name}${c.variantName ? ` (${c.variantName})` : ""}${
            c.itemNote ? ` [${c.itemNote}]` : ""
          } — ${currency} ${(c.unitPrice * c.qty).toLocaleString()}`
      ),
      "",
      `*Total: ${currency} ${cartTotal.toLocaleString()}*`,
      notes ? `Note: ${notes}` : "",
    ]
      .filter(Boolean)
      .join("\n");
    window.open(
      `https://wa.me/${phone}?text=${encodeURIComponent(lines)}`,
      "_blank",
      "noopener,noreferrer"
    );
  }

  if (loading) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-white">
        <div className="text-center">
          <img
            src="/logo.png"
            alt="Loading"
            className="mx-auto mb-3 h-16 w-auto animate-pulse object-contain"
          />
          <p className="text-sm font-bold uppercase tracking-wide text-slate-600">
            Loading Menu...
          </p>
        </div>
      </div>
    );
  }

  if (!shop) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-slate-50 p-6 text-center">
        <div className="max-w-md rounded-xl border border-slate-200 bg-white p-8 shadow-sm">
          <Pizza className="mx-auto mb-3 h-10 w-10 text-[#006491]" />
          <h1 className="text-lg font-black uppercase text-slate-900">Menu Not Ready</h1>
          <p className="mt-1 text-sm text-slate-500">
            Run Supabase setup and add products in Admin first.
          </p>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-[#F8FAFC] text-slate-900">
      {/* 1. Domino's-Style Mobile-Responsive Top Navbar */}
      <header className="sticky top-0 z-30 border-b border-slate-200 bg-white shadow-xs">
        <div className="mx-auto flex max-w-6xl items-center justify-between gap-2 px-3 py-2.5 sm:px-4 sm:py-3">
          {/* Left Nav Links */}
          <div className="flex items-center gap-2.5 sm:gap-4">
            <button
              type="button"
              onClick={() => {
                setActiveCat("all");
                window.scrollTo({ top: 0, behavior: "smooth" });
              }}
              className="text-[11px] font-black tracking-wider text-slate-900 hover:text-[#006491] sm:text-xs"
            >
              MENU
            </button>
            <button
              type="button"
              onClick={() => setStoreInfoOpen((v) => !v)}
              className="inline-flex items-center gap-1 text-[11px] font-black tracking-wider text-slate-700 hover:text-[#006491] sm:text-xs"
            >
              <MapPin className="h-3.5 w-3.5 text-[#E31837] sm:hidden" />
              <span className="hidden sm:inline">STORE INFO</span>
              <span className="sm:hidden">INFO</span>
            </button>
          </div>

          {/* Center Real Shop Logo */}
          <div className="flex min-w-0 items-center gap-1.5 sm:gap-2">
            <img
              src="/logo.png"
              alt={shop.name}
              className="h-9 w-auto shrink-0 object-contain sm:h-10"
            />
            <span className="hidden max-w-[140px] truncate text-sm font-black uppercase tracking-tight text-zinc-900 sm:inline sm:max-w-none sm:text-base">
              {shop.name}
            </span>
          </div>

          {/* Right Search + Cart Pill */}
          <div className="flex shrink-0 items-center gap-1.5 sm:gap-2">
            <button
              type="button"
              aria-label="Search menu"
              onClick={() => setSearchOpen((v) => !v)}
              className="flex h-8 w-8 items-center justify-center rounded-lg text-slate-700 hover:bg-slate-100 sm:h-9 sm:w-9"
            >
              <Search className="h-4 w-4" />
            </button>
            <button
              type="button"
              onClick={() => {
                setConfirmedOrder(null);
                setCartOpen(true);
              }}
              className="inline-flex items-center gap-1.5 rounded-lg bg-[#FEF08A] px-2.5 py-1.5 text-[11px] font-extrabold text-zinc-900 transition hover:bg-[#FDE047] sm:gap-2 sm:px-3 sm:py-2 sm:text-xs"
            >
              <ShoppingCart className="h-4 w-4" />
              <span>
                {cartCount} <span className="hidden sm:inline">{cartCount === 1 ? "Item" : "Items"}</span>
              </span>
            </button>
          </div>
        </div>

        {/* Expandable Search Bar */}
        {searchOpen && (
          <div className="border-t border-slate-100 bg-white px-4 py-2.5">
            <div className="mx-auto flex max-w-2xl items-center gap-2 rounded-lg border border-slate-300 bg-slate-50 px-3 py-2">
              <Search className="h-4 w-4 text-slate-400" />
              <input
                type="text"
                autoFocus
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Search pizzas, deals, drinks..."
                className="w-full bg-transparent text-sm outline-none"
              />
              {search && (
                <button
                  type="button"
                  onClick={() => setSearch("")}
                  className="text-xs font-bold text-slate-500"
                >
                  Clear
                </button>
              )}
            </div>
          </div>
        )}

        {/* Store Info Dropdown */}
        {storeInfoOpen && (
          <div className="border-t border-slate-100 bg-[#F0F8FC] px-4 py-3 text-xs text-slate-700">
            <div className="mx-auto flex max-w-6xl flex-wrap items-center justify-between gap-2">
              <div className="flex flex-wrap items-center gap-4">
                {shop.address && (
                  <span className="inline-flex items-center gap-1.5 font-semibold">
                    <MapPin className="h-3.5 w-3.5 text-[#E31837]" /> {shop.address}
                  </span>
                )}
                {shop.phone && (
                  <a
                    href={`tel:${shop.phone}`}
                    className="inline-flex items-center gap-1.5 font-bold text-[#006491]"
                  >
                    <Phone className="h-3.5 w-3.5" /> {shop.phone}
                  </a>
                )}
              </div>
              <button
                type="button"
                onClick={() => setStoreInfoOpen(false)}
                className="font-bold text-slate-500 hover:text-slate-800"
              >
                Close
              </button>
            </div>
          </div>
        )}
      </header>

      {/* 2. Full-Width Edge-to-Edge Auto-Scrolling Hero Ad Banner Carousel */}
      <section className="relative w-full overflow-hidden bg-[#991B1B]">
        <div
          className="flex transition-transform duration-700 ease-out"
          style={{ transform: `translateX(-${bannerIdx * 100}%)` }}
        >
          {HERO_BANNERS.map((b, idx) => (
            <button
              key={b.id}
              type="button"
              onClick={() => {
                const target =
                  products.find((p) =>
                    b.match.some((kw) => p.name.toLowerCase().includes(kw))
                  ) || featuredProduct;
                if (target) openProductModal(target);
              }}
              className="block w-full shrink-0"
            >
              <img
                src={b.desktop}
                alt={b.alt}
                fetchPriority={idx === 0 ? "high" : "auto"}
                decoding="async"
                className="hidden w-full h-auto sm:block"
              />
              <img
                src={b.mobile}
                alt={b.alt}
                fetchPriority={idx === 0 ? "high" : "auto"}
                decoding="async"
                className="block w-full h-auto sm:hidden"
              />
            </button>
          ))}
        </div>

        {/* Prev / Next Arrows */}
        <button
          type="button"
          aria-label="Previous banner"
          onClick={() =>
            setBannerIdx((prev) => (prev - 1 + HERO_BANNERS.length) % HERO_BANNERS.length)
          }
          className="absolute left-2 top-1/2 -translate-y-1/2 rounded-full bg-black/40 p-1.5 text-white backdrop-blur-xs transition hover:bg-black/65 sm:left-4 sm:p-2"
        >
          <ChevronLeft className="h-4 w-4 sm:h-5 sm:w-5" />
        </button>
        <button
          type="button"
          aria-label="Next banner"
          onClick={() => setBannerIdx((prev) => (prev + 1) % HERO_BANNERS.length)}
          className="absolute right-2 top-1/2 -translate-y-1/2 rounded-full bg-black/40 p-1.5 text-white backdrop-blur-xs transition hover:bg-black/65 sm:right-4 sm:p-2"
        >
          <ChevronRight className="h-4 w-4 sm:h-5 sm:w-5" />
        </button>

        {/* Dot Indicators */}
        <div className="absolute bottom-2.5 left-1/2 flex -translate-x-1/2 items-center gap-1.5 rounded-full bg-black/35 px-2.5 py-1 backdrop-blur-xs">
          {HERO_BANNERS.map((b, idx) => (
            <button
              key={b.id}
              type="button"
              aria-label={`Go to banner ${idx + 1}`}
              onClick={() => setBannerIdx(idx)}
              className={`h-2 rounded-full transition-all ${
                bannerIdx === idx ? "w-5 bg-[#FEF08A]" : "w-2 bg-white/60 hover:bg-white"
              }`}
            />
          ))}
        </div>
      </section>

      {/* 3. Domino's-Style Horizontal Category Bar */}
      <div className="sticky top-[53px] z-20 border-b border-slate-200 bg-white shadow-xs sm:top-[61px]">
        <div className="no-scrollbar mx-auto flex max-w-6xl items-center gap-6 overflow-x-auto px-4 py-3">
          <button
            type="button"
            onClick={() => setActiveCat("all")}
            className={`inline-flex shrink-0 items-center gap-2 border-b-2 pb-1 text-xs font-black uppercase tracking-wider transition ${
              activeCat === "all"
                ? "border-[#E31837] text-[#E31837]"
                : "border-transparent text-slate-500 hover:text-slate-900"
            }`}
          >
            <LayoutGrid className={`h-5 w-5 ${activeCat === "all" ? "text-[#E31837]" : "text-slate-400"}`} />
            ALL MENU
          </button>
          {categories.map((c) => {
            const active = activeCat === c.id;
            return (
              <button
                key={c.id}
                type="button"
                onClick={() => setActiveCat(c.id)}
                className={`inline-flex shrink-0 items-center gap-2 border-b-2 pb-1 text-xs font-black uppercase tracking-wider transition ${
                  active
                    ? "border-[#E31837] text-[#E31837]"
                    : "border-transparent text-slate-500 hover:text-slate-900"
                }`}
              >
                <CategoryIcon name={c.name} active={active} />
                {c.name}
              </button>
            );
          })}
        </div>
      </div>

      {/* 4. Domino's-Style Product Cards Grid */}
      <main className="mx-auto max-w-6xl space-y-8 px-4 py-6 pb-8">
        {groupedSections.length === 0 ? (
          <div className="rounded-2xl border border-slate-200 bg-white p-12 text-center">
            <p className="text-sm font-bold text-slate-600">No menu items found.</p>
          </div>
        ) : (
          groupedSections.map(({ cat, items }) => (
            <section key={cat.id}>
              <h2 className="mb-3 text-sm font-black uppercase tracking-wider text-slate-900 sm:text-base">
                {cat.name}
              </h2>
              <div className="grid grid-cols-2 gap-3 sm:gap-4 md:grid-cols-3 lg:grid-cols-4">
                {items.map((p) => {
                  const minPrice =
                    Array.isArray(p.variants) && p.variants.length > 0
                      ? Math.min(...p.variants.map((v) => Number(v.price || 0)))
                      : Number(p.price || 0);
                  return (
                    <button
                      key={p.id}
                      type="button"
                      onClick={() => openProductModal(p)}
                      className="group flex flex-col overflow-hidden rounded-2xl border border-slate-100 bg-white text-left shadow-sm transition hover:-translate-y-0.5 hover:border-[#006491]/40 hover:shadow-md"
                    >
                      <div className="aspect-square w-full overflow-hidden bg-slate-50">
                        {p.image_url ? (
                          <img
                            src={p.image_url}
                            alt={p.name}
                            loading="lazy"
                            decoding="async"
                            className="h-full w-full object-cover transition group-hover:scale-105"
                          />
                        ) : (
                          <img
                            src="/logo.png"
                            alt={p.name}
                            loading="lazy"
                            decoding="async"
                            className="h-full w-full object-cover opacity-85"
                          />
                        )}
                      </div>
                      <div className="flex flex-1 flex-col justify-between p-2.5 sm:p-3.5">
                        <div>
                          <h3 className="line-clamp-2 text-xs font-black uppercase tracking-tight text-slate-900 sm:text-sm">
                            {p.name}
                          </h3>
                          <p className="mt-1 hidden line-clamp-2 text-xs text-slate-500 sm:block">
                            {p.description || "Freshly prepared to order."}
                          </p>
                        </div>
                        <div className="mt-2 flex items-center justify-between gap-1">
                          <span className="text-xs font-black text-[#DC2626] sm:text-sm">
                            {currency} {minPrice.toLocaleString()}
                          </span>
                          {Array.isArray(p.variants) && p.variants.length > 0 && (
                            <span className="rounded-md bg-[#FEF08A] px-1.5 py-0.5 text-[10px] font-extrabold text-zinc-900">
                              {p.variants.length} Sizes
                            </span>
                          )}
                        </div>
                      </div>
                    </button>
                  );
                })}
              </div>
            </section>
          ))
        )}
      </main>

      <footer className="border-t border-slate-200/80 bg-white/70 py-5 pb-24 text-center">
        <p className="text-xs font-semibold tracking-wide text-slate-500">
          Powered by <span className="font-black text-slate-800">Solewhat</span>
        </p>
      </footer>

      {/* 5. Domino's-Style Mobile-Responsive Product Detail & Size Modal */}
      {modalProduct && (
        <div className="fixed inset-0 z-50 flex items-end justify-center bg-slate-900/60 p-0 sm:items-center sm:p-6">
          <div className="relative grid max-h-[92dvh] w-full max-w-3xl overflow-hidden rounded-t-2xl bg-white shadow-2xl sm:rounded-2xl md:grid-cols-12">
            <button
              type="button"
              aria-label="Close"
              onClick={() => setModalProduct(null)}
              className="absolute right-3 top-3 z-10 flex h-8 w-8 items-center justify-center rounded-full bg-[#E31837] text-white shadow-sm hover:bg-red-700"
            >
              <X className="h-4 w-4" />
            </button>

            {/* Left Product Visual */}
            <div className="flex items-center justify-center bg-slate-50 p-4 sm:p-6 md:col-span-5">
              <img
                src={modalProduct.image_url || "/logo.png"}
                alt={modalProduct.name}
                className="aspect-square w-48 rounded-xl object-cover shadow-md sm:w-56 md:w-full md:max-w-[260px]"
              />
            </div>

            {/* Right Configuration Panel */}
            <div className="flex flex-col justify-between overflow-y-auto p-5 md:col-span-7 md:p-6">
              <div>
                <h2 className="pr-8 text-lg font-black uppercase text-slate-900 sm:text-xl">
                  {modalProduct.name}
                </h2>
                <p className="mt-1 text-base font-black text-[#DC2626]">
                  {currency} {getModalUnitPrice().toLocaleString()}
                </p>
                {modalProduct.description && (
                  <p className="mt-2 text-xs text-slate-500">{modalProduct.description}</p>
                )}

                {Array.isArray(modalProduct.variants) && modalProduct.variants.length > 0 && (
                  <div className="mt-5">
                    <div className="mb-2.5 flex items-center justify-between">
                      <span className="text-xs font-black uppercase tracking-wide text-slate-800">
                        <span className="text-[#E31837]">STEP 1 :</span> CHOOSE SIZE
                      </span>
                      <span className="rounded-full bg-red-50 px-2.5 py-0.5 text-[10px] font-bold text-[#E31837]">
                        Required
                      </span>
                    </div>
                    <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-3">
                      {modalProduct.variants.map((v) => {
                        const active = modalVariant === v.name;
                        return (
                          <button
                            key={v.name}
                            type="button"
                            onClick={() => setModalVariant(v.name)}
                            className={`rounded-xl border p-3 text-center transition ${
                              active
                                ? "border-[#DC2626] bg-[#FEF9C3] ring-1 ring-[#DC2626]"
                                : "border-slate-200 bg-white hover:border-slate-300"
                            }`}
                          >
                            <div className="text-xs font-black uppercase text-slate-900">
                              {v.name}
                            </div>
                            <div className="mt-1 text-xs font-bold text-[#DC2626]">
                              {currency} {Number(v.price).toLocaleString()}
                            </div>
                          </button>
                        );
                      })}
                    </div>
                  </div>
                )}

                <div className="mt-4">
                  <label className="mb-1 block text-[11px] font-bold uppercase text-slate-500">
                    Kitchen Note (Optional)
                  </label>
                  <input
                    type="text"
                    value={modalNote}
                    onChange={(e) => setModalNote(e.target.value)}
                    placeholder="e.g. Extra spicy, no onion..."
                    className="w-full rounded-lg border border-slate-200 px-3 py-2 text-xs outline-none focus:border-[#006491]"
                  />
                </div>
              </div>

              {/* Mr Chips Dark + Yellow Bottom Action Bar */}
              <div className="mt-6 flex items-center justify-between rounded-xl bg-[#18181B] px-4 py-3 text-white shadow-md">
                <button
                  type="button"
                  onClick={() => setModalQty((q) => Math.max(1, q - 1))}
                  className="flex h-8 w-8 items-center justify-center rounded-lg bg-white/15 hover:bg-white/25"
                >
                  <Minus className="h-4 w-4" />
                </button>
                <button
                  type="button"
                  onClick={addModalToCart}
                  className="flex-1 text-center text-sm font-black uppercase tracking-wide text-[#FACC15]"
                >
                  ADD · {currency} {(getModalUnitPrice() * modalQty).toLocaleString()} ({modalQty})
                </button>
                <button
                  type="button"
                  onClick={() => setModalQty((q) => q + 1)}
                  className="flex h-8 w-8 items-center justify-center rounded-lg bg-white/15 hover:bg-white/25"
                >
                  <Plus className="h-4 w-4" />
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Floating Bottom Cart Bar (when items in cart) */}
      {cartCount > 0 && !cartOpen && !modalProduct && (
        <div className="fixed bottom-4 left-1/2 z-30 w-[92%] max-w-md -translate-x-1/2">
          <button
            type="button"
            onClick={() => {
              setConfirmedOrder(null);
              setCartOpen(true);
            }}
            className="flex w-full items-center justify-between rounded-2xl bg-[#18181B] px-5 py-3.5 text-white shadow-xl transition hover:bg-zinc-800"
          >
            <span className="inline-flex items-center gap-2 text-sm font-extrabold text-[#FACC15]">
              <ShoppingCart className="h-4 w-4" />
              {cartCount} {cartCount === 1 ? "Item" : "Items"}
            </span>
            <span className="text-sm font-black">
              View Cart · {currency} {cartTotal.toLocaleString()}
            </span>
          </button>
        </div>
      )}

      {/* 6. Cart & Checkout Drawer */}
      {cartOpen && (
        <div className="fixed inset-0 z-50 flex justify-end bg-slate-900/50">
          <div className="flex h-[100dvh] w-full max-w-md flex-col bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-200 px-5 py-4">
              <h2 className="text-base font-black uppercase text-slate-900">
                {confirmedOrder ? "Order Confirmed" : "Your Order"}
              </h2>
              <button
                type="button"
                onClick={() => setCartOpen(false)}
                className="rounded-lg p-1.5 text-slate-500 hover:bg-slate-100"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            <div className="flex-1 overflow-y-auto p-5">
              {confirmedOrder ? (
                <div className="py-8 text-center">
                  <CheckCircle2 className="mx-auto h-14 w-14 text-emerald-600" />
                  <h3 className="mt-3 text-xl font-black text-slate-900">
                    Order #{confirmedOrder.order_number} Placed!
                  </h3>
                  <p className="mt-1 text-sm text-slate-500">
                    Total: {currency} {Number(confirmedOrder.total).toLocaleString()}
                  </p>
                  <button
                    type="button"
                    onClick={() => {
                      setConfirmedOrder(null);
                      setCartOpen(false);
                    }}
                    className="mt-6 w-full rounded-xl bg-[#006491] py-3 text-sm font-bold text-white"
                  >
                    Back to Menu
                  </button>
                </div>
              ) : cart.length === 0 ? (
                <p className="py-12 text-center text-sm text-slate-500">
                  Your cart is empty. Tap any item to add!
                </p>
              ) : (
                <form id="checkout-form" onSubmit={placeLiveOrder} className="space-y-4">
                  <div className="space-y-2">
                    {cart.map((c) => (
                      <div
                        key={c.key}
                        className="flex items-center justify-between rounded-xl border border-slate-200 p-3"
                      >
                        <div className="min-w-0 flex-1">
                          <p className="truncate text-xs font-black uppercase text-slate-900">
                            {c.name}
                            {c.variantName ? ` (${c.variantName})` : ""}
                          </p>
                          {c.itemNote && (
                            <p className="text-[11px] text-slate-500">Note: {c.itemNote}</p>
                          )}
                          <p className="text-xs font-bold text-[#006491]">
                            {currency} {(c.unitPrice * c.qty).toLocaleString()}
                          </p>
                        </div>
                        <div className="flex items-center gap-2">
                          <button
                            type="button"
                            onClick={() => changeQty(c.key, -1)}
                            className="rounded-lg border border-slate-200 p-1"
                          >
                            <Minus className="h-3.5 w-3.5" />
                          </button>
                          <span className="text-xs font-black">{c.qty}</span>
                          <button
                            type="button"
                            onClick={() => changeQty(c.key, 1)}
                            className="rounded-lg border border-slate-200 p-1"
                          >
                            <Plus className="h-3.5 w-3.5" />
                          </button>
                        </div>
                      </div>
                    ))}
                  </div>

                  {/* Order Type */}
                  <div className="grid grid-cols-3 gap-2">
                    {[
                      { k: "delivery" as const, label: "Delivery", Icon: Bike },
                      { k: "takeaway" as const, label: "Takeaway", Icon: Store },
                      { k: "dine_in" as const, label: "Dine-In", Icon: UtensilsCrossed },
                    ].map(({ k, label, Icon }) => (
                      <button
                        key={k}
                        type="button"
                        onClick={() => setOrderType(k)}
                        className={`flex flex-col items-center gap-1 rounded-xl border py-2.5 text-xs font-bold ${
                          orderType === k
                            ? "border-[#006491] bg-[#E6F4FA] text-[#006491]"
                            : "border-slate-200 text-slate-600"
                        }`}
                      >
                        <Icon className="h-4 w-4" />
                        {label}
                      </button>
                    ))}
                  </div>

                  <input
                    type="text"
                    required
                    value={custName}
                    onChange={(e) => setCustName(e.target.value)}
                    placeholder="Your Name *"
                    className="w-full rounded-xl border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-[#006491]"
                  />
                  <input
                    type="tel"
                    required
                    value={custPhone}
                    onChange={(e) => setCustPhone(e.target.value)}
                    placeholder="WhatsApp / Phone Number *"
                    className="w-full rounded-xl border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-[#006491]"
                  />
                  {orderType === "delivery" && (
                    <input
                      type="text"
                      required
                      value={custAddr}
                      onChange={(e) => setCustAddr(e.target.value)}
                      placeholder="Delivery Address *"
                      className="w-full rounded-xl border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-[#006491]"
                    />
                  )}
                  {orderType === "dine_in" && (
                    <input
                      type="text"
                      value={tableNo}
                      onChange={(e) => setTableNo(e.target.value)}
                      placeholder="Table Number"
                      className="w-full rounded-xl border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-[#006491]"
                    />
                  )}
                  <input
                    type="text"
                    value={notes}
                    onChange={(e) => setNotes(e.target.value)}
                    placeholder="Order Note (Optional)"
                    className="w-full rounded-xl border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-[#006491]"
                  />

                  {orderErr && (
                    <p className="rounded-lg bg-red-50 p-2.5 text-xs font-semibold text-red-700">
                      {orderErr}
                    </p>
                  )}

                  <div className="rounded-xl bg-slate-50 p-3 text-xs">
                    <div className="flex justify-between text-slate-600">
                      <span>Subtotal</span>
                      <span>
                        {currency} {cartSubtotal.toLocaleString()}
                      </span>
                    </div>
                    {taxAmt > 0 && (
                      <div className="mt-1 flex justify-between text-slate-600">
                        <span>Tax ({shop.tax_percent}%)</span>
                        <span>
                          {currency} {taxAmt.toLocaleString()}
                        </span>
                      </div>
                    )}
                    <div className="mt-2 flex justify-between border-t border-slate-200 pt-2 text-sm font-black text-slate-900">
                      <span>Total</span>
                      <span>
                        {currency} {cartTotal.toLocaleString()}
                      </span>
                    </div>
                  </div>
                </form>
              )}
            </div>

            {!confirmedOrder && cart.length > 0 && (
              <div className="space-y-2 border-t border-slate-200 p-4">
                <button
                  type="submit"
                  form="checkout-form"
                  disabled={placing}
                  className="w-full rounded-xl bg-[#DC2626] py-3 text-sm font-black uppercase text-white hover:bg-red-700 disabled:opacity-50"
                >
                  {placing ? "Placing Order..." : `Place Order · ${currency} ${cartTotal.toLocaleString()}`}
                </button>
                {shop.phone && (
                  <button
                    type="button"
                    onClick={sendOnWhatsapp}
                    className="flex w-full items-center justify-center gap-2 rounded-xl border border-emerald-600 py-2.5 text-xs font-bold text-emerald-700 hover:bg-emerald-50"
                  >
                    <MessageCircle className="h-4 w-4" /> Send on WhatsApp
                  </button>
                )}
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
