"use client";

import { useState } from "react";
import { Save, Printer, CheckCircle2, KeyRound } from "lucide-react";
import { getSupabase } from "@/lib/supabase";
import type { Shop } from "@/lib/types";

export function ShopSettingsTab({
  shop,
  onSaved,
}: {
  shop: Shop;
  onSaved: () => void;
}) {
  const [name, setName] = useState(shop.name);
  const [phone, setPhone] = useState(shop.phone);
  const [address, setAddress] = useState(shop.address);
  const [currency, setCurrency] = useState(shop.currency || "Rs.");
  const [footerText, setFooterText] = useState(shop.footer_text);
  const [paperWidth, setPaperWidth] = useState<58 | 80>(shop.paper_width === 80 ? 80 : 58);
  const [taxPercent, setTaxPercent] = useState(String(shop.tax_percent || 0));
  const [posPin, setPosPin] = useState(shop.pos_pin || "1234");
  const [pinLockEnabled, setPinLockEnabled] = useState(shop.pin_lock_enabled !== false);
  const [saving, setSaving] = useState(false);
  const [savedOk, setSavedOk] = useState(false);

  const [newPassword, setNewPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [pwSaving, setPwSaving] = useState(false);
  const [pwMsg, setPwMsg] = useState<{ type: "err" | "ok"; text: string } | null>(null);

  async function handleChangePassword(e: React.FormEvent) {
    e.preventDefault();
    setPwMsg(null);
    if (newPassword.length < 6) {
      setPwMsg({ type: "err", text: "Password must be at least 6 characters." });
      return;
    }
    if (newPassword !== confirmPassword) {
      setPwMsg({ type: "err", text: "Passwords do not match." });
      return;
    }
    setPwSaving(true);
    const { error } = await getSupabase().auth.updateUser({ password: newPassword });
    setPwSaving(false);
    if (error) {
      setPwMsg({ type: "err", text: error.message });
      return;
    }
    setNewPassword("");
    setConfirmPassword("");
    setPwMsg({ type: "ok", text: "Admin password updated successfully!" });
    setTimeout(() => setPwMsg(null), 4000);
  }

  async function handleSave(e: React.FormEvent) {
    e.preventDefault();
    const cleanPin = posPin.replace(/\D/g, "").slice(0, 6);
    if (cleanPin.length < 4) {
      alert("Mobile POS PIN must be 4 to 6 digits (e.g. 1234).");
      return;
    }
    setSaving(true);
    setSavedOk(false);
    const { error } = await getSupabase()
      .from("shops")
      .update({
        name: name.trim() || "PIZZA HOUSE",
        phone: phone.trim(),
        address: address.trim(),
        currency: currency.trim() || "Rs.",
        footer_text: footerText.trim(),
        paper_width: paperWidth,
        tax_percent: Number(taxPercent) || 0,
        pos_pin: cleanPin,
        pin_lock_enabled: pinLockEnabled,
      })
      .eq("id", shop.id);
    setSaving(false);
    if (!error) {
      setSavedOk(true);
      onSaved();
      setTimeout(() => setSavedOk(false), 3000);
    }
  }

  return (
    <div className="grid gap-6 lg:grid-cols-12">
      <form
        onSubmit={handleSave}
        className="space-y-4 rounded-[5px] border border-slate-200 bg-white p-6 shadow-xs lg:col-span-7"
      >
        <h2 className="text-base font-bold text-slate-900">Shop &amp; Thermal Receipt Settings</h2>
        <p className="text-xs text-slate-500">
          This header, phone, address, and paper width sync directly to your Flutter Bluetooth printer slip.
        </p>

        <div className="grid gap-4 sm:grid-cols-2">
          <div>
            <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
              Shop Name
            </label>
            <input
              type="text"
              required
              value={name}
              onChange={(e) => setName(e.target.value)}
              className="w-full rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
            />
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
              Phone Number
            </label>
            <input
              type="text"
              value={phone}
              onChange={(e) => setPhone(e.target.value)}
              placeholder="0300-1234567"
              className="w-full rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
            />
          </div>
        </div>

        <div>
          <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
            Shop Address
          </label>
          <input
            type="text"
            value={address}
            onChange={(e) => setAddress(e.target.value)}
            placeholder="Main Boulevard, Lahore"
            className="w-full rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
          />
        </div>

        <div className="grid gap-4 sm:grid-cols-3">
          <div>
            <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
              Currency
            </label>
            <input
              type="text"
              value={currency}
              onChange={(e) => setCurrency(e.target.value)}
              className="w-full rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
            />
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
              Tax %
            </label>
            <input
              type="number"
              min={0}
              max={100}
              step="0.5"
              value={taxPercent}
              onChange={(e) => setTaxPercent(e.target.value)}
              className="w-full rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
            />
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
              Thermal Paper
            </label>
            <select
              value={paperWidth}
              onChange={(e) => setPaperWidth(Number(e.target.value) as 58 | 80)}
              className="w-full rounded-[5px] border border-slate-300 bg-white px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
            >
              <option value={58}>58 mm (Standard Portable)</option>
              <option value={80}>80 mm (Wide Counter)</option>
            </select>
          </div>
        </div>

        <div>
          <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
            Receipt Footer Message
          </label>
          <input
            type="text"
            value={footerText}
            onChange={(e) => setFooterText(e.target.value)}
            className="w-full rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
          />
        </div>

        <div className="rounded-[5px] border border-slate-200 bg-slate-50 p-4">
          <div className="grid gap-4 sm:grid-cols-2">
            <div>
              <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-600">
                Mobile POS PIN (4-6 Digits)
              </label>
              <input
                type="text"
                inputMode="numeric"
                maxLength={6}
                value={posPin}
                onChange={(e) => setPosPin(e.target.value.replace(/\D/g, ""))}
                placeholder="1234"
                className="w-full rounded-[5px] border border-slate-300 bg-white px-3.5 py-2 text-sm font-bold tracking-widest outline-none focus:border-orange-500"
              />
            </div>
            <div className="flex items-end">
              <label className="flex cursor-pointer items-center gap-2.5 text-sm font-medium text-slate-700">
                <input
                  type="checkbox"
                  checked={pinLockEnabled}
                  onChange={(e) => setPinLockEnabled(e.target.checked)}
                  className="h-4 w-4 rounded border-slate-300 text-orange-600"
                />
                Require PIN on Mobile POS
              </label>
            </div>
          </div>
          <p className="mt-2 text-xs text-slate-500">
            After one-time device login on your Android phone, cashiers unlock POS instantly using this PIN.
          </p>
        </div>

        <div className="flex items-center gap-3 pt-2">
          <button
            type="submit"
            disabled={saving}
            className="inline-flex items-center gap-2 rounded-[5px] bg-orange-600 px-5 py-2.5 text-sm font-semibold text-white transition hover:bg-orange-700 disabled:opacity-50"
          >
            <Save className="h-4 w-4" />
            {saving ? "Saving..." : "Save Shop Settings"}
          </button>
          {savedOk && (
            <span className="inline-flex items-center gap-1 text-sm font-medium text-emerald-600">
              <CheckCircle2 className="h-4 w-4" /> Saved &amp; synced!
            </span>
          )}
        </div>
      </form>

      <div className="space-y-6 lg:col-span-5">
        <div className="rounded-[5px] border border-slate-200 bg-white p-6 shadow-xs">
          <p className="mb-4 flex items-center gap-2 text-xs font-bold uppercase tracking-wide text-slate-500">
            <Printer className="h-4 w-4 text-slate-700" />
            Live Thermal Slip Preview ({paperWidth}mm)
          </p>
          <div className="mx-auto max-w-[270px] rounded-[5px] border border-dashed border-slate-300 bg-amber-50/40 p-4 font-mono text-xs text-slate-900">
            <div className="text-center">
              <p className="text-base font-bold uppercase">{name || "PIZZA HOUSE"}</p>
              {address && <p className="text-[11px]">{address}</p>}
              {phone && <p className="text-[11px]">Tel: {phone}</p>}
            </div>
            <p className="my-2 border-t border-dashed border-slate-400" />
            <div className="flex justify-between">
              <span>Order #1001</span>
              <span>TAKEAWAY</span>
            </div>
            <p className="my-2 border-t border-dashed border-slate-400" />
            <div className="space-y-1">
              <div className="flex justify-between">
                <span>1x Chicken Tikka (L)</span>
                <span>1,650</span>
              </div>
              <div className="flex justify-between">
                <span>1x Cold Drink (1.5L)</span>
                <span>260</span>
              </div>
            </div>
            <p className="my-2 border-t border-dashed border-slate-400" />
            <div className="flex justify-between text-sm font-bold">
              <span>TOTAL</span>
              <span>
                {currency} 1,910
              </span>
            </div>
            <p className="my-2 border-t border-dashed border-slate-400" />
            <p className="text-center text-[11px]">{footerText || "Thank you!"}</p>
          </div>
        </div>

        <form
          onSubmit={handleChangePassword}
          className="space-y-4 rounded-[5px] border border-slate-200 bg-white p-6 shadow-xs"
        >
          <div className="flex items-center gap-2">
            <KeyRound className="h-4 w-4 text-orange-600" />
            <h3 className="text-sm font-bold text-slate-900">Change Admin Password</h3>
          </div>
          <p className="text-xs text-slate-500">
            Update your web admin login password. Minimum 6 characters required.
          </p>
          <div>
            <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
              New Password
            </label>
            <input
              type="password"
              required
              minLength={6}
              value={newPassword}
              onChange={(e) => setNewPassword(e.target.value)}
              placeholder="Min 6 characters"
              className="w-full rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
            />
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold uppercase tracking-wide text-slate-500">
              Confirm New Password
            </label>
            <input
              type="password"
              required
              minLength={6}
              value={confirmPassword}
              onChange={(e) => setConfirmPassword(e.target.value)}
              placeholder="Re-enter new password"
              className="w-full rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
            />
          </div>
          {pwMsg && (
            <div
              className={`rounded-[5px] px-3.5 py-2 text-xs font-semibold ${
                pwMsg.type === "err"
                  ? "border border-red-200 bg-red-50 text-red-700"
                  : "border border-emerald-200 bg-emerald-50 text-emerald-700"
              }`}
            >
              {pwMsg.text}
            </div>
          )}
          <button
            type="submit"
            disabled={pwSaving}
            className="inline-flex w-full items-center justify-center gap-2 rounded-[5px] bg-slate-900 px-4 py-2.5 text-sm font-semibold text-white transition hover:bg-slate-800 disabled:opacity-50"
          >
            <KeyRound className="h-4 w-4" />
            {pwSaving ? "Updating..." : "Update Admin Password"}
          </button>
        </form>
      </div>
    </div>
  );
}
