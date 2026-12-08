"use client";

import { useState } from "react";
import { ArrowLeft, Plus, Layers, X, TrendingUp, Save, CheckCircle2 } from "lucide-react";
import { getSupabase } from "@/lib/supabase";
import type { Category, Product, ProductVariant } from "@/lib/types";
import { ImageUploadField } from "@/components/ImageUploadField";

export function AddProductPage({
  shopId,
  currency,
  categories,
  productCount,
  editingProduct,
  onBack,
  onSaved,
}: {
  shopId: string;
  currency: string;
  categories: Category[];
  productCount: number;
  editingProduct: Product | null;
  onBack: () => void;
  onSaved: (stayOnPage: boolean) => void;
}) {
  const [name, setName] = useState(editingProduct?.name ?? "");
  const [categoryId, setCategoryId] = useState(
    editingProduct?.category_id ?? categories[0]?.id ?? ""
  );
  const [description, setDescription] = useState(editingProduct?.description ?? "");
  const [imageUrl, setImageUrl] = useState(editingProduct?.image_url ?? "");
  const [costPrice, setCostPrice] = useState(
    editingProduct ? String(editingProduct.cost_price ?? 0) : ""
  );
  const [salePrice, setSalePrice] = useState(
    editingProduct ? String(editingProduct.price ?? 0) : ""
  );
  const [isActive, setIsActive] = useState(editingProduct?.is_active ?? true);
  const [variants, setVariants] = useState<ProductVariant[]>(
    editingProduct && Array.isArray(editingProduct.variants)
      ? editingProduct.variants.map((v) => ({
          name: v.name,
          cost_price: Number(v.cost_price ?? 0),
          price: Number(v.price ?? 0),
        }))
      : []
  );
  const [saving, setSaving] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [flashOk, setFlashOk] = useState<string | null>(null);

  function addPizzaSizesPreset() {
    setVariants([
      { name: "Small", cost_price: 400, price: 650 },
      { name: "Medium", cost_price: 700, price: 1150 },
      { name: "Large", cost_price: 1000, price: 1650 },
    ]);
    if (!costPrice) setCostPrice("400");
    if (!salePrice) setSalePrice("650");
  }

  function addEmptyVariant() {
    setVariants([...variants, { name: "", cost_price: 0, price: 0 }]);
  }

  function updateVariant(idx: number, field: "name" | "price" | "cost_price", val: string) {
    setVariants(
      variants.map((v, i) =>
        i === idx ? { ...v, [field]: field === "name" ? val : Number(val) || 0 } : v
      )
    );
  }

  function removeVariant(idx: number) {
    setVariants(variants.filter((_, i) => i !== idx));
  }

  function clearForNext() {
    setName("");
    setDescription("");
    setImageUrl("");
    setCostPrice("");
    setSalePrice("");
    setVariants([]);
    setIsActive(true);
    setErr(null);
  }

  async function saveProduct(stayOnPage: boolean) {
    const chosenCat = categoryId || categories[0]?.id;
    if (!name.trim() || !chosenCat) {
      setErr("Please select a category and enter a product name.");
      return;
    }

    const cleanVariants = variants
      .map((v) => ({
        name: v.name.trim(),
        cost_price: Number(v.cost_price) || 0,
        price: Number(v.price) || 0,
      }))
      .filter((v) => v.name.length > 0);

    const finalSale =
      cleanVariants.length > 0
        ? Math.min(...cleanVariants.map((v) => v.price))
        : Number(salePrice) || 0;
    const finalCost =
      cleanVariants.length > 0
        ? Math.min(...cleanVariants.map((v) => v.cost_price))
        : Number(costPrice) || 0;

    setSaving(true);
    setErr(null);
    const supabase = getSupabase();

    try {
      const payload = {
        shop_id: shopId,
        category_id: chosenCat,
        name: name.trim(),
        description: description.trim(),
        image_url: imageUrl.trim(),
        price: finalSale,
        cost_price: finalCost,
        variants: cleanVariants,
        is_active: isActive,
      };
      if (editingProduct) {
        const { error } = await supabase
          .from("products")
          .update(payload)
          .eq("id", editingProduct.id);
        if (error) throw error;
      } else {
        const { error } = await supabase.from("products").insert({
          ...payload,
          sort_order: productCount + 1,
        });
        if (error) throw error;
      }

      if (stayOnPage && !editingProduct) {
        setFlashOk(`"${name.trim()}" saved & synced live!`);
        clearForNext();
        onSaved(true);
        setTimeout(() => setFlashOk(null), 3000);
      } else {
        onSaved(false);
      }
    } catch (e: unknown) {
      setErr(e instanceof Error ? e.message : "Failed to save product");
    } finally {
      setSaving(false);
    }
  }

  const singleProfit = (Number(salePrice) || 0) - (Number(costPrice) || 0);
  const singleMargin =
    Number(salePrice) > 0 ? Math.round((singleProfit / Number(salePrice)) * 100) : 0;

  return (
    <div className="mx-auto max-w-4xl space-y-5">
      {/* Top Action Header */}
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-[5px] border border-slate-200 bg-white px-5 py-4">
        <div className="flex items-center gap-3">
          <button
            type="button"
            onClick={onBack}
            className="inline-flex h-9 w-9 items-center justify-center rounded-[5px] border border-slate-200 bg-white text-slate-700 transition hover:border-orange-300 hover:bg-orange-50 hover:text-orange-600"
            title="Back to Products"
          >
            <ArrowLeft className="h-4 w-4" />
          </button>
          <div>
            <h2 className="text-base font-extrabold text-slate-900 sm:text-lg">
              {editingProduct ? `Edit Product — ${editingProduct.name}` : "Add New Menu Product"}
            </h2>
            <p className="text-xs text-slate-500">
              Changes sync live to your Android Bluetooth POS &amp; Day Closing profit reports.
            </p>
          </div>
        </div>
        <button
          type="button"
          onClick={onBack}
          className="rounded-[5px] border border-slate-200 px-3.5 py-2 text-xs font-bold text-slate-600 hover:bg-slate-50"
        >
          View All Products
        </button>
      </div>

      {flashOk && (
        <div className="flex items-center gap-2 rounded-[5px] border border-emerald-200 bg-emerald-50 px-4 py-3 text-xs font-bold text-emerald-800">
          <CheckCircle2 className="h-4 w-4 text-emerald-600" />
          {flashOk}
        </div>
      )}

      {err && (
        <div className="rounded-[5px] border border-red-200 bg-red-50 px-4 py-3 text-xs font-semibold text-red-700">
          {err}
        </div>
      )}

      <form
        onSubmit={(e) => {
          e.preventDefault();
          saveProduct(false);
        }}
        className="grid gap-5 lg:grid-cols-12"
      >
        {/* Left: Core Product Info */}
        <div className="space-y-5 lg:col-span-7">
          <div className="rounded-[5px] border border-slate-200 bg-white p-5 sm:p-6">
            <h3 className="mb-4 border-b border-slate-100 pb-3 text-sm font-extrabold uppercase tracking-wide text-slate-800">
              1. Basic Information
            </h3>

            <div className="space-y-4">
              <div className="grid gap-4 sm:grid-cols-2">
                <div>
                  <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-slate-600">
                    Category *
                  </label>
                  <select
                    required
                    value={categoryId || categories[0]?.id || ""}
                    onChange={(e) => setCategoryId(e.target.value)}
                    className="w-full rounded-[5px] border border-slate-300 bg-white px-3.5 py-2.5 text-sm font-medium outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100"
                  >
                    {categories.length === 0 ? (
                      <option value="">Create a category first...</option>
                    ) : (
                      categories.map((c) => (
                        <option key={c.id} value={c.id}>
                          {c.name}
                        </option>
                      ))
                    )}
                  </select>
                </div>

                <div>
                  <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-slate-600">
                    Availability
                  </label>
                  <button
                    type="button"
                    onClick={() => setIsActive(!isActive)}
                    className={`flex w-full items-center justify-between rounded-[5px] border px-3.5 py-2.5 text-sm font-bold transition ${
                      isActive
                        ? "border-orange-300 bg-orange-50 text-orange-700"
                        : "border-slate-300 bg-slate-50 text-slate-500"
                    }`}
                  >
                    <span>{isActive ? "In Stock (Visible on POS)" : "Hidden / Out of Stock"}</span>
                    <span
                      className={`h-2.5 w-2.5 rounded-full ${
                        isActive ? "bg-orange-500" : "bg-slate-400"
                      }`}
                    />
                  </button>
                </div>
              </div>

              <div>
                <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-slate-600">
                  Product Name *
                </label>
                <input
                  type="text"
                  required
                  value={name}
                  onChange={(e) => setName(e.target.value)}
                  placeholder="e.g. Chicken Tikka Pizza, Zinger Burger"
                  className="w-full rounded-[5px] border border-slate-300 bg-white px-3.5 py-2.5 text-sm outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100"
                />
              </div>

              <div>
                <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-slate-600">
                  Description / Ingredients (Optional)
                </label>
                <textarea
                  rows={2}
                  value={description}
                  onChange={(e) => setDescription(e.target.value)}
                  placeholder="e.g. Desi tikka chunks, onion, jalapeno & mozzarella cheese"
                  className="w-full rounded-[5px] border border-slate-300 bg-white px-3.5 py-2.5 text-sm outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100"
                />
              </div>
            </div>
          </div>

          {/* Multi-Size Variants Card */}
          <div className="rounded-[5px] border border-slate-200 bg-white p-5 sm:p-6">
            <div className="mb-4 flex flex-wrap items-center justify-between gap-2 border-b border-slate-100 pb-3">
              <div>
                <h3 className="flex items-center gap-1.5 text-sm font-extrabold uppercase tracking-wide text-slate-800">
                  <Layers className="h-4 w-4 text-orange-600" /> 2. Sizes / Variants (Optional)
                </h3>
                <p className="text-xs text-slate-500">Use for Small / Medium / Large pizzas or drink sizes.</p>
              </div>
              <div className="flex gap-1.5">
                <button
                  type="button"
                  onClick={addPizzaSizesPreset}
                  className="rounded-[5px] bg-orange-600 px-3 py-1.5 text-xs font-bold text-white hover:bg-orange-700"
                >
                  + S / M / L Preset
                </button>
                <button
                  type="button"
                  onClick={addEmptyVariant}
                  className="rounded-[5px] border border-slate-300 bg-white px-3 py-1.5 text-xs font-bold text-slate-700 hover:bg-slate-50"
                >
                  + Add Size
                </button>
              </div>
            </div>

            {variants.length === 0 ? (
              <p className="rounded-[5px] border border-dashed border-slate-200 bg-slate-50 p-4 text-center text-xs text-slate-500">
                Single-price item mode active. Click <strong>+ S / M / L Preset</strong> if this item has multiple sizes.
              </p>
            ) : (
              <div className="space-y-2.5">
                <div className="grid grid-cols-12 gap-2 px-1 text-[10px] font-extrabold uppercase text-slate-500">
                  <span className="col-span-4">Size Name</span>
                  <span className="col-span-3">Cost ({currency})</span>
                  <span className="col-span-3">Sale ({currency})</span>
                  <span className="col-span-1 text-right">Profit</span>
                  <span className="col-span-1" />
                </div>
                {variants.map((v, idx) => {
                  const vp = Number(v.price || 0) - Number(v.cost_price || 0);
                  return (
                    <div key={idx} className="grid grid-cols-12 items-center gap-2">
                      <input
                        type="text"
                        placeholder="Large"
                        value={v.name}
                        onChange={(e) => updateVariant(idx, "name", e.target.value)}
                        className="col-span-4 rounded-[5px] border border-slate-300 bg-white px-2.5 py-2 text-xs font-bold outline-none focus:border-orange-500"
                      />
                      <input
                        type="number"
                        min={0}
                        placeholder="Cost"
                        value={v.cost_price ?? 0}
                        onChange={(e) => updateVariant(idx, "cost_price", e.target.value)}
                        className="col-span-3 rounded-[5px] border border-slate-300 bg-white px-2.5 py-2 text-xs font-semibold outline-none focus:border-orange-500"
                      />
                      <input
                        type="number"
                        min={0}
                        placeholder="Sale"
                        value={v.price}
                        onChange={(e) => updateVariant(idx, "price", e.target.value)}
                        className="col-span-3 rounded-[5px] border border-orange-300 bg-orange-50/30 px-2.5 py-2 text-xs font-bold outline-none focus:border-orange-500"
                      />
                      <span className="col-span-1 text-right text-[11px] font-extrabold text-emerald-600">
                        +{vp}
                      </span>
                      <button
                        type="button"
                        onClick={() => removeVariant(idx)}
                        className="col-span-1 flex justify-center rounded-[5px] p-1.5 text-slate-400 hover:bg-red-50 hover:text-red-600"
                      >
                        <X className="h-4 w-4" />
                      </button>
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        </div>

        {/* Right: Product Photo + Pricing & Profit Summary + Save */}
        <div className="space-y-5 lg:col-span-5">
          <div className="rounded-[5px] border border-slate-200 bg-white p-5 sm:p-6">
            <h3 className="mb-4 border-b border-slate-100 pb-3 text-sm font-extrabold uppercase tracking-wide text-slate-800">
              Product Image
            </h3>
            <ImageUploadField value={imageUrl} onChange={setImageUrl} label="Upload Menu Photo" />
          </div>

          <div className="rounded-[5px] border border-slate-200 bg-white p-5 sm:p-6">
            <h3 className="mb-4 border-b border-slate-100 pb-3 text-sm font-extrabold uppercase tracking-wide text-slate-800">
              3. Cost &amp; Sale Pricing
            </h3>

            {variants.length === 0 ? (
              <div className="space-y-4">
                <div>
                  <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-slate-600">
                    Making / Cost Price ({currency}) *
                  </label>
                  <input
                    type="number"
                    min={0}
                    step="1"
                    required
                    value={costPrice}
                    onChange={(e) => setCostPrice(e.target.value)}
                    placeholder="e.g. 200"
                    className="w-full rounded-[5px] border border-slate-300 bg-white px-3.5 py-2.5 text-sm font-bold outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100"
                  />
                </div>
                <div>
                  <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-orange-700">
                    Customer Sale Price ({currency}) *
                  </label>
                  <input
                    type="number"
                    min={0}
                    step="1"
                    required
                    value={salePrice}
                    onChange={(e) => setSalePrice(e.target.value)}
                    placeholder="e.g. 300"
                    className="w-full rounded-[5px] border border-orange-300 bg-orange-50/30 px-3.5 py-2.5 text-sm font-extrabold outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100"
                  />
                </div>

                <div className="rounded-[5px] border border-orange-200 bg-orange-50 p-4">
                  <div className="flex items-center justify-between text-xs font-bold text-slate-700">
                    <span className="flex items-center gap-1.5">
                      <TrendingUp className="h-4 w-4 text-orange-600" /> Profit per Unit
                    </span>
                    <span className="text-base font-black text-emerald-700">
                      {singleProfit >= 0 ? "+" : ""}
                      {currency} {singleProfit.toLocaleString()}
                    </span>
                  </div>
                  <p className="mt-1 text-[11px] text-slate-600">
                    Margin: <strong>{singleMargin}%</strong> · 10 units sold ={" "}
                    <strong>
                      {currency} {(singleProfit * 10).toLocaleString()}
                    </strong>{" "}
                    profit
                  </p>
                </div>
              </div>
            ) : (
              <div className="rounded-[5px] border border-orange-200 bg-orange-50 p-4 text-xs text-slate-700">
                <p className="font-extrabold text-orange-800">Multi-Size Pricing Active</p>
                <p className="mt-1">
                  Each size ({variants.map((v) => v.name || "Size").join(", ")}) tracks its own exact Cost Price &amp; Sale Price during Day Closing!
                </p>
              </div>
            )}

            <div className="mt-6 space-y-2.5">
              <button
                type="submit"
                disabled={saving || categories.length === 0}
                className="flex w-full items-center justify-center gap-2 rounded-[5px] bg-orange-600 py-3 text-sm font-extrabold text-white transition hover:bg-orange-700 disabled:opacity-50"
              >
                <Save className="h-4 w-4" />
                {saving ? "Saving..." : editingProduct ? "Update Product" : "Save Product"}
              </button>

              {!editingProduct && (
                <button
                  type="button"
                  disabled={saving || categories.length === 0}
                  onClick={() => saveProduct(true)}
                  className="flex w-full items-center justify-center gap-2 rounded-[5px] border border-orange-600 bg-white py-2.5 text-sm font-bold text-orange-600 transition hover:bg-orange-50 disabled:opacity-50"
                >
                  <Plus className="h-4 w-4" /> Save &amp; Add Another Product
                </button>
              )}
            </div>
          </div>
        </div>
      </form>
    </div>
  );
}
