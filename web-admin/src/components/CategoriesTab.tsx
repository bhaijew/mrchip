"use client";

import { useState } from "react";
import { Plus, Pencil, Trash2, Check, X } from "lucide-react";
import { getSupabase } from "@/lib/supabase";
import type { Category } from "@/lib/types";

const SWATCHES = ["#dc2626", "#ea580c", "#d97706", "#16a34a", "#0284c7", "#7c3aed", "#db2777", "#334155"];

export function CategoriesTab({
  shopId,
  categories,
  productCounts,
  onChanged,
}: {
  shopId: string;
  categories: Category[];
  productCounts: Record<string, number>;
  onChanged: () => void;
}) {
  const [name, setName] = useState("");
  const [color, setColor] = useState(SWATCHES[0]);
  const [sortOrder, setSortOrder] = useState(categories.length + 1);
  const [editingId, setEditingId] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  function startEdit(c: Category) {
    setEditingId(c.id);
    setName(c.name);
    setColor(c.color_hex || SWATCHES[0]);
    setSortOrder(c.sort_order);
    setErr(null);
  }

  function resetForm() {
    setEditingId(null);
    setName("");
    setColor(SWATCHES[0]);
    setSortOrder(categories.length + 1);
    setErr(null);
  }

  async function handleSave(e: React.FormEvent) {
    e.preventDefault();
    if (!name.trim()) return;
    setSaving(true);
    setErr(null);
    const supabase = getSupabase();
    try {
      if (editingId) {
        const { error } = await supabase
          .from("categories")
          .update({ name: name.trim(), color_hex: color, sort_order: Number(sortOrder) || 0 })
          .eq("id", editingId);
        if (error) throw error;
      } else {
        const { error } = await supabase.from("categories").insert({
          shop_id: shopId,
          name: name.trim(),
          color_hex: color,
          sort_order: Number(sortOrder) || 0,
          is_active: true,
        });
        if (error) throw error;
      }
      resetForm();
      onChanged();
    } catch (e: unknown) {
      setErr(e instanceof Error ? e.message : "Failed to save category");
    } finally {
      setSaving(false);
    }
  }

  async function toggleActive(c: Category) {
    await getSupabase().from("categories").update({ is_active: !c.is_active }).eq("id", c.id);
    onChanged();
  }

  async function handleDelete(c: Category) {
    const count = productCounts[c.id] || 0;
    const msg = count > 0
      ? `Delete "${c.name}" and its ${count} product(s)?`
      : `Delete category "${c.name}"?`;
    if (!window.confirm(msg)) return;
    await getSupabase().from("categories").delete().eq("id", c.id);
    onChanged();
  }

  return (
    <div className="grid gap-6 lg:grid-cols-12">
      <div className="lg:col-span-4">
        <form onSubmit={handleSave} className="rounded-[5px] border border-slate-200 bg-white p-6 shadow-xs">
          <div className="mb-4 flex items-center justify-between">
            <h2 className="text-base font-bold text-slate-900">
              {editingId ? "Edit Category" : "Add Category"}
            </h2>
            {editingId && (
              <button type="button" onClick={resetForm} className="text-xs text-slate-500 hover:text-slate-900">
                Cancel
              </button>
            )}
          </div>

          <div className="space-y-4">
            <div>
              <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
                Category Name
              </label>
              <input
                type="text"
                required
                value={name}
                onChange={(e) => setName(e.target.value)}
                placeholder="e.g. Pizzas, Deals, Drinks"
                className="w-full rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100"
              />
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
                Tab Color (Mobile POS)
              </label>
              <div className="flex flex-wrap gap-2">
                {SWATCHES.map((hex) => (
                  <button
                    key={hex}
                    type="button"
                    onClick={() => setColor(hex)}
                    style={{ backgroundColor: hex }}
                    className={`flex h-8 w-8 items-center justify-center rounded-full text-white transition ${
                      color === hex ? "ring-2 ring-slate-900 ring-offset-2" : "opacity-80 hover:opacity-100"
                    }`}
                  >
                    {color === hex && <Check className="h-4 w-4" />}
                  </button>
                ))}
              </div>
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
                Sort Order
              </label>
              <input
                type="number"
                value={sortOrder}
                onChange={(e) => setSortOrder(Number(e.target.value))}
                className="w-full rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100"
              />
            </div>

            {err && <p className="rounded-[5px] bg-red-50 px-3 py-2 text-xs text-red-700">{err}</p>}

            <button
              type="submit"
              disabled={saving}
              className="flex w-full items-center justify-center gap-2 rounded-[5px] bg-orange-600 py-2.5 text-sm font-semibold text-white transition hover:bg-orange-700 disabled:opacity-50"
            >
              <Plus className="h-4 w-4" />
              {saving ? "Saving..." : editingId ? "Update Category" : "Add Category"}
            </button>
          </div>
        </form>
      </div>

      <div className="lg:col-span-8">
        <div className="rounded-[5px] border border-slate-200 bg-white shadow-xs">
          <div className="border-b border-slate-100 px-6 py-4">
            <h2 className="text-base font-bold text-slate-900">
              All Categories ({categories.length})
            </h2>
            <p className="text-xs text-slate-500">
              Changes sync live to your Flutter Android POS app immediately.
            </p>
          </div>

          {categories.length === 0 ? (
            <div className="p-10 text-center text-sm text-slate-500">
              No categories yet. Add your first category (like <strong>Pizzas</strong> or <strong>Deals</strong>) on the left.
            </div>
          ) : (
            <div className="divide-y divide-slate-100">
              {categories.map((c) => (
                <div key={c.id} className="flex items-center justify-between gap-4 px-6 py-4">
                  <div className="flex items-center gap-3.5">
                    <span
                      className="h-4 w-4 rounded-full"
                      style={{ backgroundColor: c.color_hex || "#dc2626" }}
                    />
                    <div>
                      <p className="font-semibold text-slate-900">{c.name}</p>
                      <p className="text-xs text-slate-500">
                        {productCounts[c.id] || 0} products · Order #{c.sort_order}
                      </p>
                    </div>
                  </div>

                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() => toggleActive(c)}
                      className={`rounded-full px-3 py-1 text-xs font-semibold transition ${
                        c.is_active
                          ? "bg-emerald-50 text-emerald-700 hover:bg-emerald-100"
                          : "bg-slate-100 text-slate-500 hover:bg-slate-200"
                      }`}
                    >
                      {c.is_active ? "Visible" : "Hidden"}
                    </button>
                    <button
                      type="button"
                      onClick={() => startEdit(c)}
                      className="rounded-[5px] p-2 text-slate-500 hover:bg-slate-100 hover:text-slate-900"
                      title="Edit"
                    >
                      <Pencil className="h-4 w-4" />
                    </button>
                    <button
                      type="button"
                      onClick={() => handleDelete(c)}
                      className="rounded-[5px] p-2 text-slate-400 hover:bg-red-50 hover:text-orange-600"
                      title="Delete"
                    >
                      <Trash2 className="h-4 w-4" />
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
