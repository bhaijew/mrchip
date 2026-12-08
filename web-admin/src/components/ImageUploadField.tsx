"use client";

import { useRef, useState } from "react";
import { Upload, X, Image as ImageIcon, Link2, Loader2, Check, Sparkles } from "lucide-react";
import { getSupabase } from "@/lib/supabase";
import { PRESET_FOOD_IMAGES, type PresetFoodImage } from "@/lib/presetImages";

const GROUPS: ("All" | PresetFoodImage["group"])[] = [
  "All",
  "Pizzas",
  "Burgers",
  "Sides",
  "Drinks",
  "Deals",
];

export function ImageUploadField({
  value,
  onChange,
  label = "Product Photo",
}: {
  value: string;
  onChange: (url: string) => void;
  label?: string;
}) {
  const inputRef = useRef<HTMLInputElement | null>(null);
  const [sourceTab, setSourceTab] = useState<"builtin" | "upload">("builtin");
  const [group, setGroup] = useState<"All" | PresetFoodImage["group"]>("All");
  const [uploading, setUploading] = useState(false);
  const [showUrlInput, setShowUrlInput] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  const visiblePresets =
    group === "All"
      ? PRESET_FOOD_IMAGES
      : PRESET_FOOD_IMAGES.filter((img) => img.group === group);

  async function handleFileChange(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;

    if (!file.type.startsWith("image/")) {
      setErr("Please choose an image file (JPG, PNG, or WebP).");
      return;
    }
    if (file.size > 5 * 1024 * 1024) {
      setErr("Image must be under 5 MB.");
      return;
    }

    setUploading(true);
    setErr(null);
    try {
      const supabase = getSupabase();
      const { data: userData } = await supabase.auth.getUser();
      const uid = userData.user?.id;
      if (!uid) throw new Error("Please sign in again to upload images.");

      const ext = (file.name.split(".").pop() || "jpg").toLowerCase().replace(/[^a-z0-9]/g, "");
      const path = `${uid}/${Date.now()}-${Math.random().toString(36).slice(2, 7)}.${ext || "jpg"}`;

      const { error: upErr } = await supabase.storage
        .from("product-images")
        .upload(path, file, { upsert: true, contentType: file.type });

      if (upErr) throw upErr;

      const { data: pub } = supabase.storage.from("product-images").getPublicUrl(path);
      onChange(pub.publicUrl);
    } catch (e: unknown) {
      setErr(e instanceof Error ? e.message : "Upload failed");
    } finally {
      setUploading(false);
      if (inputRef.current) inputRef.current.value = "";
    }
  }

  return (
    <div className="space-y-3">
      <div className="flex items-center justify-between">
        <label className="text-xs font-bold uppercase tracking-wide text-slate-600">{label}</label>
        {value && (
          <button
            type="button"
            onClick={() => onChange("")}
            className="inline-flex items-center gap-1 text-[11px] font-bold text-red-600 hover:underline"
          >
            <X className="h-3 w-3" /> Clear Photo
          </button>
        )}
      </div>

      {/* Selected Photo Preview */}
      {value && (
        <div className="relative overflow-hidden rounded-[5px] border border-orange-300 bg-slate-50">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={value} alt="Selected preview" className="h-40 w-full object-cover" />
          <span className="absolute bottom-2 left-2 rounded-[5px] bg-orange-600/95 px-2 py-0.5 text-[10px] font-bold text-white">
            Selected Photo
          </span>
        </div>
      )}

      {/* Mode Switcher: Built-in Gallery vs Upload Custom */}
      <div className="grid grid-cols-2 gap-1 rounded-[5px] border border-slate-200 bg-slate-50 p-1">
        <button
          type="button"
          onClick={() => setSourceTab("builtin")}
          className={`inline-flex items-center justify-center gap-1.5 rounded-[4px] py-2 text-xs font-bold transition ${
            sourceTab === "builtin"
              ? "bg-orange-600 text-white"
              : "text-slate-600 hover:text-orange-600"
          }`}
        >
          <Sparkles className="h-3.5 w-3.5" /> Built-in Photos
        </button>
        <button
          type="button"
          onClick={() => setSourceTab("upload")}
          className={`inline-flex items-center justify-center gap-1.5 rounded-[4px] py-2 text-xs font-bold transition ${
            sourceTab === "upload"
              ? "bg-orange-600 text-white"
              : "text-slate-600 hover:text-orange-600"
          }`}
        >
          <Upload className="h-3.5 w-3.5" /> Upload Own
        </button>
      </div>

      <input
        ref={inputRef}
        type="file"
        accept="image/jpeg,image/png,image/webp,image/gif"
        onChange={handleFileChange}
        className="hidden"
      />

      {sourceTab === "builtin" ? (
        <div className="space-y-2.5">
          {/* Group Filter Pills */}
          <div className="no-scrollbar flex gap-1 overflow-x-auto pb-0.5">
            {GROUPS.map((g) => (
              <button
                key={g}
                type="button"
                onClick={() => setGroup(g)}
                className={`shrink-0 rounded-[5px] border px-2.5 py-1 text-[11px] font-bold transition ${
                  group === g
                    ? "border-orange-600 bg-orange-600 text-white"
                    : "border-slate-200 bg-white text-slate-600 hover:border-orange-300"
                }`}
              >
                {g}
              </button>
            ))}
          </div>

          {/* Built-in Studio Food Photo Grid */}
          <div className="grid max-h-64 grid-cols-3 gap-2 overflow-y-auto pr-0.5">
            {visiblePresets.map((img) => {
              const selected = value === img.url;
              return (
                <button
                  key={img.id}
                  type="button"
                  onClick={() => onChange(img.url)}
                  className={`group relative overflow-hidden rounded-[5px] border text-left transition ${
                    selected
                      ? "border-2 border-orange-600 ring-2 ring-orange-200"
                      : "border-slate-200 hover:border-orange-400"
                  }`}
                >
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img
                    src={img.url}
                    alt={img.label}
                    className="h-20 w-full object-cover transition group-hover:scale-105"
                  />
                  {selected && (
                    <span className="absolute right-1 top-1 flex h-5 w-5 items-center justify-center rounded-[4px] bg-orange-600 text-white shadow">
                      <Check className="h-3.5 w-3.5" />
                    </span>
                  )}
                  <div className="bg-white px-1.5 py-1">
                    <p className="truncate text-[10px] font-bold text-slate-800">{img.label}</p>
                  </div>
                </button>
              );
            })}
          </div>
        </div>
      ) : (
        <div className="space-y-2.5">
          <button
            type="button"
            disabled={uploading}
            onClick={() => inputRef.current?.click()}
            className="flex w-full flex-col items-center justify-center gap-2 rounded-[5px] border-2 border-dashed border-slate-300 bg-slate-50 px-4 py-6 text-center transition hover:border-orange-500 hover:bg-orange-50/40 disabled:opacity-60"
          >
            {uploading ? (
              <>
                <Loader2 className="h-6 w-6 animate-spin text-orange-600" />
                <span className="text-xs font-bold text-orange-700">Uploading photo...</span>
              </>
            ) : (
              <>
                <div className="flex h-10 w-10 items-center justify-center rounded-[5px] bg-orange-100 text-orange-600">
                  <ImageIcon className="h-5 w-5" />
                </div>
                <div>
                  <p className="text-xs font-bold text-slate-800">Upload From Phone or Laptop</p>
                  <p className="mt-0.5 text-[11px] text-slate-500">JPG, PNG or WebP (max 5 MB)</p>
                </div>
              </>
            )}
          </button>

          <button
            type="button"
            onClick={() => setShowUrlInput(!showUrlInput)}
            className="inline-flex items-center gap-1 text-[11px] font-semibold text-orange-600 hover:underline"
          >
            <Link2 className="h-3 w-3" /> {showUrlInput ? "Hide Image URL box" : "Or paste an image URL"}
          </button>

          {showUrlInput && (
            <input
              type="url"
              value={value}
              onChange={(e) => onChange(e.target.value)}
              placeholder="https://example.com/pizza.jpg"
              className="w-full rounded-[5px] border border-slate-300 bg-white px-3 py-2 text-xs outline-none focus:border-orange-500"
            />
          )}
        </div>
      )}

      {err && (
        <p className="rounded-[5px] border border-red-200 bg-red-50 px-3 py-1.5 text-xs font-semibold text-red-700">
          {err}
        </p>
      )}
    </div>
  );
}
