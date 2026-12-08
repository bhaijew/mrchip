"use client";

import { useState } from "react";
import { Plus, Pencil, Trash2, Search, Pizza } from "lucide-react";
import { getSupabase } from "@/lib/supabase";
import type { Category, Product } from "@/lib/types";

export function ProductsTab({
  currency,
  categories,
  products,
  onAddNew,
  onEditProduct,
  onChanged,
}: {
  currency: string;
  categories: Category[];
  products: Product[];
  onAddNew: () => void;
  onEditProduct: (product: Product) => void;
  onChanged: () => void;
}) {
  const [filterCat, setFilterCat] = useState<string>("all");
  const [search, setSearch] = useState("");

  const catMap = Object.fromEntries(categories.map((c) => [c.id, c]));

  // Exclude pure Deals category items here if user manages Deals on the dedicated Deals page (still visible via "Deals" filter if chosen!)
  const visibleProducts = products.filter((p) => {
    if (filterCat !== "all" && p.category_id !== filterCat) return false;
    if (search.trim() && !p.name.toLowerCase().includes(search.trim().toLowerCase())) return false;
    return true;
  });

  async function toggleActive(p: Product) {
    await getSupabase().from("products").update({ is_active: !p.is_active }).eq("id", p.id);
    onChanged();
  }

  async function handleDelete(p: Product) {
    if (!window.confirm(`Delete product "${p.name}"?`)) return;
    await getSupabase().from("products").delete().eq("id", p.id);
    onChanged();
  }

  return (
    <div className="space-y-4">
      {/* Top Toolbar */}
      <div className="flex flex-col gap-3 rounded-[5px] border border-slate-200 bg-white p-4 sm:flex-row sm:items-center sm:justify-between sm:px-5">
        <div>
          <h2 className="text-base font-extrabold text-slate-900">
            Menu Products ({visibleProducts.length})
          </h2>
          <p className="text-xs text-slate-500">
            Manage Cost Price, Sale Price &amp; live POS stock status.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <div className="relative flex-1 sm:w-56 sm:flex-none">
            <Search className="pointer-events-none absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search products..."
              className="w-full rounded-[5px] border border-slate-300 bg-white py-2 pl-9 pr-3 text-xs font-medium outline-none focus:border-orange-500"
            />
          </div>
          <button
            type="button"
            onClick={onAddNew}
            className="inline-flex items-center gap-1.5 rounded-[5px] bg-orange-600 px-4 py-2 text-xs font-extrabold text-white transition hover:bg-orange-700"
          >
            <Plus className="h-4 w-4" /> Add Product
          </button>
        </div>
      </div>

      {/* Category Filter Strip */}
      <div className="no-scrollbar flex gap-1.5 overflow-x-auto pb-0.5">
        <button
          type="button"
          onClick={() => setFilterCat("all")}
          className={`shrink-0 rounded-[5px] border px-3 py-1.5 text-xs font-bold transition ${
            filterCat === "all"
              ? "border-orange-600 bg-orange-600 text-white"
              : "border-slate-200 bg-white text-slate-600 hover:border-orange-300 hover:text-orange-600"
          }`}
        >
          All ({products.length})
        </button>
        {categories.map((c) => {
          const active = filterCat === c.id;
          return (
            <button
              key={c.id}
              type="button"
              onClick={() => setFilterCat(c.id)}
              className={`shrink-0 rounded-[5px] border px-3 py-1.5 text-xs font-bold transition ${
                active
                  ? "border-orange-600 bg-orange-600 text-white"
                  : "border-slate-200 bg-white text-slate-600 hover:border-orange-300 hover:text-orange-600"
              }`}
            >
              {c.name}
            </button>
          );
        })}
      </div>

      {/* Products List / Table */}
      <div className="overflow-hidden rounded-[5px] border border-slate-200 bg-white">
        {visibleProducts.length === 0 ? (
          <div className="p-12 text-center">
            <p className="text-sm font-bold text-slate-700">No products found</p>
            <p className="mt-1 text-xs text-slate-500">
              Click <strong>+ Add Product</strong> to add items with Cost &amp; Sale prices.
            </p>
            <button
              type="button"
              onClick={onAddNew}
              className="mt-4 inline-flex items-center gap-1.5 rounded-[5px] bg-orange-600 px-4 py-2 text-xs font-bold text-white hover:bg-orange-700"
            >
              <Plus className="h-4 w-4" /> Add First Product
            </button>
          </div>
        ) : (
          <div className="divide-y divide-slate-100">
            {visibleProducts.map((p) => {
              const cat = catMap[p.category_id];
              const hasVars = Array.isArray(p.variants) && p.variants.length > 0;
              const unitProfit = Number(p.price || 0) - Number(p.cost_price || 0);
              return (
                <div
                  key={p.id}
                  className="flex flex-col gap-3 p-4 transition hover:bg-orange-50/30 sm:flex-row sm:items-center sm:justify-between sm:px-5"
                >
                  <div className="flex min-w-0 flex-1 items-start gap-3.5">
                    {p.image_url ? (
                      // eslint-disable-next-line @next/next/no-img-element
                      <img
                        src={p.image_url}
                        alt={p.name}
                        className="h-16 w-16 shrink-0 rounded-[5px] border border-slate-200 object-cover"
                      />
                    ) : (
                      <div className="flex h-16 w-16 shrink-0 items-center justify-center rounded-[5px] border border-orange-100 bg-orange-50 text-orange-400">
                        <Pizza className="h-6 w-6" />
                      </div>
                    )}
                    <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <p className="font-extrabold text-slate-900">{p.name}</p>
                      {cat && (
                        <span className="rounded-[5px] border border-orange-200 bg-orange-50 px-2 py-0.5 text-[10px] font-extrabold text-orange-700">
                          {cat.name}
                        </span>
                      )}
                    </div>
                    {p.description && <p className="mt-0.5 text-xs text-slate-500">{p.description}</p>}

                    <div className="mt-2 flex flex-wrap gap-1.5">
                      {hasVars ? (
                        p.variants.map((v, i) => {
                          const vp = Number(v.price || 0) - Number(v.cost_price || 0);
                          return (
                            <span
                              key={i}
                              className="rounded-[5px] border border-slate-200 bg-slate-50 px-2.5 py-1 text-[11px] font-bold text-slate-700"
                            >
                              {v.name}: Cost {Number(v.cost_price || 0)} ·{" "}
                              <span className="text-orange-700">Sale {Number(v.price)}</span> ·{" "}
                              <span className="text-emerald-700">+{vp}</span>
                            </span>
                          );
                        })
                      ) : (
                        <>
                          <span className="rounded-[5px] border border-slate-200 bg-slate-50 px-2.5 py-1 text-xs font-semibold text-slate-700">
                            Cost: {currency} {Number(p.cost_price || 0).toLocaleString()}
                          </span>
                          <span className="rounded-[5px] border border-orange-200 bg-orange-50 px-2.5 py-1 text-xs font-extrabold text-orange-700">
                            Sale: {currency} {Number(p.price).toLocaleString()}
                          </span>
                          <span className="rounded-[5px] border border-emerald-200 bg-emerald-50 px-2.5 py-1 text-xs font-extrabold text-emerald-700">
                            Profit: +{currency} {unitProfit.toLocaleString()}
                          </span>
                        </>
                      )}
                    </div>
                  </div>
                  </div>

                  <div className="flex items-center justify-end gap-1.5 border-t border-slate-100 pt-2.5 sm:border-t-0 sm:pt-0">
                    <button
                      type="button"
                      onClick={() => toggleActive(p)}
                      className={`rounded-[5px] border px-3 py-1.5 text-xs font-bold transition ${
                        p.is_active
                          ? "border-emerald-200 bg-emerald-50 text-emerald-700 hover:bg-emerald-100"
                          : "border-slate-200 bg-slate-100 text-slate-500 hover:bg-slate-200"
                      }`}
                    >
                      {p.is_active ? "In Stock" : "Hidden"}
                    </button>
                    <button
                      type="button"
                      onClick={() => onEditProduct(p)}
                      className="inline-flex items-center gap-1 rounded-[5px] border border-slate-200 bg-white px-2.5 py-1.5 text-xs font-bold text-slate-700 hover:border-orange-300 hover:text-orange-600"
                    >
                      <Pencil className="h-3.5 w-3.5" /> Edit
                    </button>
                    <button
                      type="button"
                      onClick={() => handleDelete(p)}
                      className="rounded-[5px] border border-slate-200 bg-white p-1.5 text-slate-400 hover:border-red-200 hover:bg-red-50 hover:text-red-600"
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
    </div>
  );
}
