"use client";

import { useMemo, useState } from "react";
import {
  Flame,
  Plus,
  Minus,
  Pencil,
  Trash2,
  Save,
  TrendingUp,
  Tag,
  ArrowLeft,
  CheckCircle2,
} from "lucide-react";
import { getSupabase } from "@/lib/supabase";
import type { Category, Product } from "@/lib/types";
import { ImageUploadField } from "@/components/ImageUploadField";

interface DealPick {
  key: string;
  label: string;
  unitSale: number;
  unitCost: number;
  qty: number;
}

export function DealsPage({
  shopId,
  currency,
  categories,
  products,
  startInAddMode = false,
  onChanged,
}: {
  shopId: string;
  currency: string;
  categories: Category[];
  products: Product[];
  startInAddMode?: boolean;
  onChanged: () => void;
}) {
  const dealsCat = useMemo(
    () => categories.find((c) => c.name.trim().toLowerCase() === "deals") || null,
    [categories]
  );

  const existingDeals = useMemo(
    () => (dealsCat ? products.filter((p) => p.category_id === dealsCat.id) : []),
    [products, dealsCat]
  );

  const [pickSearch, setPickSearch] = useState("");
  const [pickCatId, setPickCatId] = useState<string>("all");

  const nonDealCategories = useMemo(
    () =>
      categories.filter(
        (c) => c.is_active && (!dealsCat || c.id !== dealsCat.id)
      ),
    [categories, dealsCat]
  );

  // Flattened pickable LIVE active menu items (only active items currently in your live menu!)
  const menuOptions = useMemo(() => {
    const list: { key: string; categoryId: string; catName: string; label: string; unitSale: number; unitCost: number }[] = [];
    const catNameMap = Object.fromEntries(categories.map((c) => [c.id, c.name]));
    for (const p of products) {
      if (!p.is_active) continue;
      if (dealsCat && p.category_id === dealsCat.id) continue;
      const catName = catNameMap[p.category_id] || "Menu";
      if (Array.isArray(p.variants) && p.variants.length > 0) {
        for (const v of p.variants) {
          list.push({
            key: `${p.id}__${v.name}`,
            categoryId: p.category_id,
            catName,
            label: `${p.name} (${v.name})`,
            unitSale: Number(v.price || 0),
            unitCost: Number(v.cost_price ?? p.cost_price ?? 0),
          });
        }
      } else {
        list.push({
          key: p.id,
          categoryId: p.category_id,
          catName,
          label: p.name,
          unitSale: Number(p.price || 0),
          unitCost: Number(p.cost_price || 0),
        });
      }
    }
    return list;
  }, [products, categories, dealsCat]);

  const filteredMenuOptions = useMemo(() => {
    return menuOptions.filter((opt) => {
      if (pickCatId !== "all" && opt.categoryId !== pickCatId) return false;
      if (pickSearch.trim() && !opt.label.toLowerCase().includes(pickSearch.trim().toLowerCase())) {
        return false;
      }
      return true;
    });
  }, [menuOptions, pickCatId, pickSearch]);

  const [mode, setMode] = useState<"list" | "form">(startInAddMode ? "form" : "list");
  const [editingDeal, setEditingDeal] = useState<Product | null>(null);
  const [dealName, setDealName] = useState("");
  const [dealDesc, setDealDesc] = useState("");
  const [dealImage, setDealImage] = useState("");
  const [dealCost, setDealCost] = useState("");
  const [dealSale, setDealSale] = useState("");
  const [picks, setPicks] = useState<DealPick[]>([]);
  const [saving, setSaving] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [okMsg, setOkMsg] = useState<string | null>(null);

  function resetForm() {
    setEditingDeal(null);
    setDealName("");
    setDealDesc("");
    setDealImage("");
    setDealCost("");
    setDealSale("");
    setPicks([]);
    setErr(null);
  }

  function openAddDeal() {
    resetForm();
    setMode("form");
  }

  function openEditDeal(d: Product) {
    setEditingDeal(d);
    setDealName(d.name);
    setDealDesc(d.description || "");
    setDealImage(d.image_url || "");
    setDealCost(String(d.cost_price ?? 0));
    setDealSale(String(d.price ?? 0));
    setPicks([]);
    setErr(null);
    setMode("form");
  }

  function syncFromPicks(nextPicks: DealPick[]) {
    setPicks(nextPicks);
    if (nextPicks.length > 0) {
      const desc = nextPicks.map((p) => `${p.qty}x ${p.label}`).join(" + ");
      const sumCost = nextPicks.reduce((s, p) => s + p.unitCost * p.qty, 0);
      const sumReg = nextPicks.reduce((s, p) => s + p.unitSale * p.qty, 0);
      setDealDesc(desc);
      setDealCost(String(Math.round(sumCost)));
      if (!dealSale || !editingDeal) {
        // Suggest ~12% discounted bundle price rounded to nearest 10
        const suggested = Math.max(0, Math.round((sumReg * 0.88) / 10) * 10);
        setDealSale(String(suggested));
      }
    }
  }

  function addOptionToDeal(opt: { key: string; label: string; unitSale: number; unitCost: number }) {
    const idx = picks.findIndex((p) => p.key === opt.key);
    const next =
      idx >= 0
        ? picks.map((p, i) => (i === idx ? { ...p, qty: p.qty + 1 } : p))
        : [...picks, { ...opt, qty: 1 }];
    syncFromPicks(next);
  }

  function changePickQty(key: string, delta: number) {
    const next = picks
      .map((p) => (p.key === key ? { ...p, qty: p.qty + delta } : p))
      .filter((p) => p.qty > 0);
    syncFromPicks(next);
  }

  async function handleSaveDeal(e: React.FormEvent) {
    e.preventDefault();
    if (!dealName.trim()) {
      setErr("Enter a Deal Name (e.g. Family Deal 1).");
      return;
    }
    setSaving(true);
    setErr(null);
    const supabase = getSupabase();

    try {
      let targetCatId = dealsCat?.id;
      if (!targetCatId) {
        const { data: createdCat, error: catErr } = await supabase
          .from("categories")
          .insert({
            shop_id: shopId,
            name: "Deals",
            color_hex: "#ea580c",
            sort_order: 0,
            is_active: true,
          })
          .select("id")
          .single();
        if (catErr || !createdCat) throw catErr || new Error("Could not create Deals category");
        targetCatId = createdCat.id;
      }

      const payload = {
        shop_id: shopId,
        category_id: targetCatId,
        name: dealName.trim(),
        description: dealDesc.trim(),
        image_url: dealImage.trim(),
        cost_price: Number(dealCost) || 0,
        price: Number(dealSale) || 0,
        variants: [],
      };

      if (editingDeal) {
        const { error } = await supabase.from("products").update(payload).eq("id", editingDeal.id);
        if (error) throw error;
      } else {
        const { error } = await supabase.from("products").insert({
          ...payload,
          sort_order: existingDeals.length + 1,
          is_active: true,
        });
        if (error) throw error;
      }

      setOkMsg(`Deal "${dealName.trim()}" saved & synced live to Android POS!`);
      resetForm();
      setMode("list");
      onChanged();
      setTimeout(() => setOkMsg(null), 3500);
    } catch (e: unknown) {
      setErr(e instanceof Error ? e.message : "Failed to save deal");
    } finally {
      setSaving(false);
    }
  }

  async function toggleDeal(d: Product) {
    await getSupabase().from("products").update({ is_active: !d.is_active }).eq("id", d.id);
    onChanged();
  }

  async function deleteDeal(d: Product) {
    if (!window.confirm(`Delete deal "${d.name}"?`)) return;
    await getSupabase().from("products").delete().eq("id", d.id);
    onChanged();
  }

  const regularValue = picks.reduce((s, p) => s + p.unitSale * p.qty, 0);
  const saleNum = Number(dealSale) || 0;
  const costNum = Number(dealCost) || 0;
  const dealProfit = saleNum - costNum;
  const customerSavings = Math.max(0, regularValue - saleNum);
  const marginPct = saleNum > 0 ? Math.round((dealProfit / saleNum) * 100) : 0;

  // ---------------- ADD / EDIT DEAL PAGE VIEW ----------------
  if (mode === "form") {
    return (
      <div className="mx-auto max-w-5xl space-y-5">
        <div className="flex flex-wrap items-center justify-between gap-3 rounded-[5px] border border-slate-200 bg-white px-5 py-4">
          <div className="flex items-center gap-3">
            <button
              type="button"
              onClick={() => { resetForm(); setMode("list"); }}
              className="inline-flex h-9 w-9 items-center justify-center rounded-[5px] border border-slate-200 bg-white text-slate-700 hover:border-orange-300 hover:bg-orange-50 hover:text-orange-600"
            >
              <ArrowLeft className="h-4 w-4" />
            </button>
            <div>
              <h2 className="text-base font-extrabold text-slate-900 sm:text-lg">
                {editingDeal ? `Edit Deal — ${editingDeal.name}` : "Create New Pizza Deal"}
              </h2>
              <p className="text-xs text-slate-500">
                Bundle items from your menu, auto-calculate Cost &amp; Profit, and publish live to POS.
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={() => { resetForm(); setMode("list"); }}
            className="rounded-[5px] border border-slate-200 px-3.5 py-2 text-xs font-bold text-slate-600 hover:bg-slate-50"
          >
            All Deals ({existingDeals.length})
          </button>
        </div>

        {err && (
          <div className="rounded-[5px] border border-red-200 bg-red-50 px-4 py-3 text-xs font-semibold text-red-700">
            {err}
          </div>
        )}

        <form onSubmit={handleSaveDeal} className="grid gap-5 lg:grid-cols-12">
          {/* Left: Deal Details + Interactive Item Picker */}
          <div className="space-y-5 lg:col-span-7">
            <div className="rounded-[5px] border border-slate-200 bg-white p-5 sm:p-6">
              <h3 className="mb-4 border-b border-slate-100 pb-3 text-sm font-extrabold uppercase tracking-wide text-slate-800">
                1. Deal Name &amp; Items Included
              </h3>
              <div className="space-y-4">
                <div>
                  <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-slate-600">
                    Deal Title *
                  </label>
                  <input
                    type="text"
                    required
                    value={dealName}
                    onChange={(e) => setDealName(e.target.value)}
                    placeholder="e.g. Family Deal 1, Midnight Pizza Deal, Student Combo"
                    className="w-full rounded-[5px] border border-slate-300 bg-white px-3.5 py-2.5 text-sm font-semibold outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100"
                  />
                </div>

                <div>
                  <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-slate-600">
                    What&apos;s Inside This Deal *
                  </label>
                  <textarea
                    rows={2}
                    required
                    value={dealDesc}
                    onChange={(e) => setDealDesc(e.target.value)}
                    placeholder="e.g. 2x Large Pizza + 1x 1.5L Drink + 4pc Garlic Bread"
                    className="w-full rounded-[5px] border border-slate-300 bg-white px-3.5 py-2.5 text-sm outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100"
                  />
                </div>
              </div>
            </div>

            {/* Interactive Real-Time Live Menu Item Picker */}
            <div className="rounded-[5px] border border-slate-200 bg-white p-5 sm:p-6">
              <div className="mb-3 flex flex-wrap items-center justify-between gap-2 border-b border-slate-100 pb-3">
                <div>
                  <h3 className="text-sm font-extrabold uppercase tracking-wide text-slate-800">
                    2. Quick-Add From Live Menu ({menuOptions.length} Active Items)
                  </h3>
                  <p className="text-xs text-slate-500">
                    Synced in real time — every active product in your menu appears here instantly.
                  </p>
                </div>
                <span className="inline-flex items-center gap-1.5 rounded-[5px] border border-emerald-200 bg-emerald-50 px-2.5 py-1 text-[11px] font-bold text-emerald-700">
                  <span className="h-2 w-2 rounded-full bg-emerald-500" /> Live Menu
                </span>
              </div>

              {picks.length > 0 && (
                <div className="mb-4 space-y-2 rounded-[5px] border border-orange-200 bg-orange-50/60 p-3">
                  <p className="text-[11px] font-extrabold uppercase text-orange-800">Selected Combo Items</p>
                  {picks.map((pk) => (
                    <div key={pk.key} className="flex items-center justify-between gap-2 rounded-[5px] bg-white px-3 py-2 text-xs border border-orange-100">
                      <div className="min-w-0">
                        <p className="truncate font-bold text-slate-900">{pk.label}</p>
                        <p className="text-[11px] text-slate-500">
                          Cost {currency} {pk.unitCost * pk.qty} · Regular {currency} {pk.unitSale * pk.qty}
                        </p>
                      </div>
                      <div className="flex items-center gap-1.5">
                        <button
                          type="button"
                          onClick={() => changePickQty(pk.key, -1)}
                          className="rounded-[5px] border border-slate-200 p-1 text-slate-600 hover:bg-slate-100"
                        >
                          <Minus className="h-3.5 w-3.5" />
                        </button>
                        <span className="w-5 text-center font-extrabold">{pk.qty}</span>
                        <button
                          type="button"
                          onClick={() => changePickQty(pk.key, 1)}
                          className="rounded-[5px] bg-orange-600 p-1 text-white hover:bg-orange-700"
                        >
                          <Plus className="h-3.5 w-3.5" />
                        </button>
                      </div>
                    </div>
                  ))}
                </div>
              )}

              {/* Search + Category filter for Live Menu Quick-Add */}
              {menuOptions.length > 0 && (
                <div className="mb-3 space-y-2">
                  <input
                    type="text"
                    value={pickSearch}
                    onChange={(e) => setPickSearch(e.target.value)}
                    placeholder="Search live menu items (e.g. Tikka, Burger, Drink)..."
                    className="w-full rounded-[5px] border border-slate-300 bg-white px-3 py-2 text-xs outline-none focus:border-orange-500"
                  />
                  <div className="no-scrollbar flex gap-1.5 overflow-x-auto pb-0.5">
                    <button
                      type="button"
                      onClick={() => setPickCatId("all")}
                      className={`shrink-0 rounded-[5px] border px-2.5 py-1 text-[11px] font-bold ${
                        pickCatId === "all"
                          ? "border-orange-600 bg-orange-600 text-white"
                          : "border-slate-200 bg-white text-slate-600 hover:border-orange-300"
                      }`}
                    >
                      All ({menuOptions.length})
                    </button>
                    {nonDealCategories.map((c) => (
                      <button
                        key={c.id}
                        type="button"
                        onClick={() => setPickCatId(c.id)}
                        className={`shrink-0 rounded-[5px] border px-2.5 py-1 text-[11px] font-bold ${
                          pickCatId === c.id
                            ? "border-orange-600 bg-orange-600 text-white"
                            : "border-slate-200 bg-white text-slate-600 hover:border-orange-300"
                        }`}
                      >
                        {c.name}
                      </button>
                    ))}
                  </div>
                </div>
              )}

              {filteredMenuOptions.length === 0 ? (
                <p className="rounded-[5px] border border-dashed border-slate-200 bg-slate-50 p-4 text-center text-xs text-slate-500">
                  {menuOptions.length === 0
                    ? "No active menu products yet. Add products in Add Product page and they show up here in real time!"
                    : "No matching items in this category."}
                </p>
              ) : (
                <div className="grid max-h-64 grid-cols-1 gap-2 overflow-y-auto sm:grid-cols-2">
                  {filteredMenuOptions.map((opt) => (
                    <button
                      key={opt.key}
                      type="button"
                      onClick={() => addOptionToDeal(opt)}
                      className="flex items-center justify-between rounded-[5px] border border-slate-200 bg-white px-3 py-2.5 text-left text-xs transition hover:border-orange-500 hover:bg-orange-50/40"
                    >
                      <div className="min-w-0 pr-2">
                        <p className="truncate font-bold text-slate-900">{opt.label}</p>
                        <p className="text-[10px] text-slate-500">
                          {opt.catName} · Cost {currency} {opt.unitCost}
                        </p>
                      </div>
                      <span className="shrink-0 rounded-[5px] bg-orange-50 px-2 py-1 font-extrabold text-orange-600">
                        +{currency} {opt.unitSale}
                      </span>
                    </button>
                  ))}
                </div>
              )}
            </div>
          </div>

          {/* Right: Deal Image + Pricing & Profit Calculator */}
          <div className="space-y-5 lg:col-span-5">
            <div className="rounded-[5px] border border-slate-200 bg-white p-5 sm:p-6">
              <h3 className="mb-4 border-b border-slate-100 pb-3 text-sm font-extrabold uppercase tracking-wide text-slate-800">
                Deal Photo
              </h3>
              <ImageUploadField value={dealImage} onChange={setDealImage} label="Upload Deal Banner Photo" />
            </div>

            <div className="rounded-[5px] border border-slate-200 bg-white p-5 sm:p-6">
              <h3 className="mb-4 border-b border-slate-100 pb-3 text-sm font-extrabold uppercase tracking-wide text-slate-800">
                3. Deal Cost &amp; Sale Price
              </h3>

              <div className="space-y-4">
                <div>
                  <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-slate-600">
                    Total Deal Cost Price ({currency}) *
                  </label>
                  <input
                    type="number"
                    min={0}
                    required
                    value={dealCost}
                    onChange={(e) => setDealCost(e.target.value)}
                    placeholder="e.g. 1800"
                    className="w-full rounded-[5px] border border-slate-300 bg-white px-3.5 py-2.5 text-sm font-bold outline-none focus:border-orange-500"
                  />
                </div>

                <div>
                  <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-orange-700">
                    Deal Sale Price ({currency}) *
                  </label>
                  <input
                    type="number"
                    min={0}
                    required
                    value={dealSale}
                    onChange={(e) => setDealSale(e.target.value)}
                    placeholder="e.g. 2490"
                    className="w-full rounded-[5px] border border-orange-400 bg-orange-50/30 px-3.5 py-2.5 text-base font-black outline-none focus:border-orange-600"
                  />
                </div>

                <div className="space-y-2 rounded-[5px] border border-orange-200 bg-orange-50 p-4 text-xs">
                  {regularValue > 0 && (
                    <div className="flex justify-between text-slate-600">
                      <span>Regular Menu Value</span>
                      <span className="font-bold line-through">
                        {currency} {regularValue.toLocaleString()}
                      </span>
                    </div>
                  )}
                  {customerSavings > 0 && (
                    <div className="flex justify-between font-bold text-orange-700">
                      <span className="flex items-center gap-1">
                        <Tag className="h-3.5 w-3.5" /> Customer Saves
                      </span>
                      <span>
                        {currency} {customerSavings.toLocaleString()}
                      </span>
                    </div>
                  )}
                  <div className="flex items-center justify-between border-t border-orange-200 pt-2">
                    <span className="flex items-center gap-1 font-extrabold text-slate-800">
                      <TrendingUp className="h-4 w-4 text-emerald-600" /> Deal Net Profit ({marginPct}%)
                    </span>
                    <span className="text-base font-black text-emerald-700">
                      {dealProfit >= 0 ? "+" : ""}
                      {currency} {dealProfit.toLocaleString()}
                    </span>
                  </div>
                </div>

                <button
                  type="submit"
                  disabled={saving}
                  className="flex w-full items-center justify-center gap-2 rounded-[5px] bg-orange-600 py-3 text-sm font-extrabold text-white transition hover:bg-orange-700 disabled:opacity-50"
                >
                  <Save className="h-4 w-4" />
                  {saving ? "Publishing Deal..." : editingDeal ? "Update Deal" : "Publish Deal Live"}
                </button>
              </div>
            </div>
          </div>
        </form>
      </div>
    );
  }

  // ---------------- DEALS LIST PAGE VIEW ----------------
  return (
    <div className="space-y-4">
      <div className="flex flex-col gap-3 rounded-[5px] border border-slate-200 bg-white p-4 sm:flex-row sm:items-center sm:justify-between sm:px-5">
        <div>
          <h2 className="flex items-center gap-2 text-base font-extrabold text-slate-900">
            <Flame className="h-4 w-4 text-orange-600" />
            Pizza Deals &amp; Combos ({existingDeals.length})
          </h2>
          <p className="text-xs text-slate-500">
            Deals appear under the Deals tab in your Android Bluetooth POS automatically.
          </p>
        </div>
        <button
          type="button"
          onClick={openAddDeal}
          className="inline-flex items-center justify-center gap-1.5 rounded-[5px] bg-orange-600 px-4 py-2.5 text-xs font-extrabold text-white transition hover:bg-orange-700"
        >
          <Plus className="h-4 w-4" /> Add New Deal
        </button>
      </div>

      {okMsg && (
        <div className="flex items-center gap-2 rounded-[5px] border border-emerald-200 bg-emerald-50 px-4 py-3 text-xs font-bold text-emerald-800">
          <CheckCircle2 className="h-4 w-4 text-emerald-600" />
          {okMsg}
        </div>
      )}

      {existingDeals.length === 0 ? (
        <div className="rounded-[5px] border border-slate-200 bg-white p-12 text-center">
          <div className="mx-auto mb-3 flex h-12 w-12 items-center justify-center rounded-[5px] bg-orange-50 text-orange-600">
            <Flame className="h-6 w-6" />
          </div>
          <p className="text-sm font-extrabold text-slate-900">No Deals Created Yet</p>
          <p className="mt-1 text-xs text-slate-500">
            Create combo deals (e.g. Family Deal, Student Deal) with auto Cost &amp; Profit tracking.
          </p>
          <button
            type="button"
            onClick={openAddDeal}
            className="mt-4 inline-flex items-center gap-1.5 rounded-[5px] bg-orange-600 px-4 py-2 text-xs font-extrabold text-white hover:bg-orange-700"
          >
            <Plus className="h-4 w-4" /> Create First Deal
          </button>
        </div>
      ) : (
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {existingDeals.map((d) => {
            const profit = Number(d.price || 0) - Number(d.cost_price || 0);
            const margin = Number(d.price) > 0 ? Math.round((profit / Number(d.price)) * 100) : 0;
            return (
              <div
                key={d.id}
                className="flex flex-col justify-between overflow-hidden rounded-[5px] border border-slate-200 bg-white transition hover:border-orange-300"
              >
                <div>
                  {d.image_url && (
                    // eslint-disable-next-line @next/next/no-img-element
                    <img
                      src={d.image_url}
                      alt={d.name}
                      className="h-36 w-full border-b border-slate-100 object-cover"
                    />
                  )}
                  <div className="p-5 pb-0">
                    <div className="flex items-start justify-between gap-2">
                    <span className="inline-flex items-center gap-1 rounded-[5px] bg-orange-600 px-2 py-0.5 text-[10px] font-extrabold uppercase text-white">
                      <Flame className="h-3 w-3" /> Deal
                    </span>
                    <button
                      type="button"
                      onClick={() => toggleDeal(d)}
                      className={`rounded-[5px] border px-2 py-0.5 text-[11px] font-bold ${
                        d.is_active
                          ? "border-emerald-200 bg-emerald-50 text-emerald-700"
                          : "border-slate-200 bg-slate-100 text-slate-500"
                      }`}
                    >
                      {d.is_active ? "Active" : "Paused"}
                    </button>
                  </div>

                  <h3 className="mt-3 text-base font-black text-slate-900">{d.name}</h3>
                  <p className="mt-1 text-xs leading-relaxed text-slate-600">
                    {d.description || "Custom combo bundle"}
                  </p>

                  <div className="mt-4 grid grid-cols-3 gap-2 rounded-[5px] border border-slate-100 bg-slate-50 p-2.5 text-center">
                    <div>
                      <p className="text-[10px] font-bold uppercase text-slate-500">Cost</p>
                      <p className="text-xs font-extrabold text-slate-700">
                        {currency} {Number(d.cost_price || 0).toLocaleString()}
                      </p>
                    </div>
                    <div>
                      <p className="text-[10px] font-bold uppercase text-orange-700">Deal Sale</p>
                      <p className="text-xs font-black text-orange-600">
                        {currency} {Number(d.price).toLocaleString()}
                      </p>
                    </div>
                    <div>
                      <p className="text-[10px] font-bold uppercase text-emerald-700">Profit ({margin}%)</p>
                      <p className="text-xs font-black text-emerald-700">
                        +{currency} {profit.toLocaleString()}
                      </p>
                    </div>
                  </div>
                  </div>
                </div>

                <div className="mt-4 flex gap-2 border-t border-slate-100 px-5 pb-5 pt-3">
                  <button
                    type="button"
                    onClick={() => openEditDeal(d)}
                    className="flex flex-1 items-center justify-center gap-1.5 rounded-[5px] border border-slate-200 bg-white py-2 text-xs font-bold text-slate-700 hover:border-orange-300 hover:text-orange-600"
                  >
                    <Pencil className="h-3.5 w-3.5" /> Edit Deal
                  </button>
                  <button
                    type="button"
                    onClick={() => deleteDeal(d)}
                    className="rounded-[5px] border border-slate-200 bg-white px-3 py-2 text-slate-400 hover:border-red-200 hover:bg-red-50 hover:text-red-600"
                    title="Delete"
                  >
                    <Trash2 className="h-4 w-4" />
                  </button>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
