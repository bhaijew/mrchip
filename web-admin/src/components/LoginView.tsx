"use client";

import { useState } from "react";
import { Pizza, Lock, Mail, AlertCircle, ShieldCheck } from "lucide-react";
import { getSupabase, isSupabaseConfigured } from "@/lib/supabase";

export function LoginView({ onSuccess }: { onSuccess: () => void }) {
  const [mode, setMode] = useState<"signin" | "signup">("signin");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [loading, setLoading] = useState(false);
  const [message, setMessage] = useState<{ type: "err" | "ok"; text: string } | null>(null);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!isSupabaseConfigured) {
      setMessage({
        type: "err",
        text: "Supabase env vars missing. Set NEXT_PUBLIC_SUPABASE_URL & NEXT_PUBLIC_SUPABASE_ANON_KEY.",
      });
      return;
    }
    setLoading(true);
    setMessage(null);
    const supabase = getSupabase();

    try {
      if (mode === "signin") {
        const { error } = await supabase.auth.signInWithPassword({ email, password });
        if (error) throw error;
        onSuccess();
      } else {
        const { data, error } = await supabase.auth.signUp({ email, password });
        if (error) throw error;
        if (data.session) {
          onSuccess();
        } else {
          setMessage({
            type: "ok",
            text: "Account created! Check your email to confirm (or sign in once confirmed).",
          });
        }
      }
    } catch (err: unknown) {
      setMessage({
        type: "err",
        text: err instanceof Error ? err.message : "Authentication failed",
      });
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="flex min-h-screen items-center justify-center bg-gradient-to-br from-slate-50 via-[#f4f6f9] to-orange-50/40 px-4 py-10">
      <div className="w-full max-w-md rounded-[5px] border border-slate-200/80 bg-white p-6 shadow-xl shadow-slate-900/5 sm:p-8">
        <div className="mb-6 flex items-center gap-3.5">
          <div className="flex h-12 w-12 items-center justify-center rounded-[5px] bg-gradient-to-br from-orange-500 to-orange-600 text-white shadow-md shadow-orange-600/20">
            <Pizza className="h-6 w-6" />
          </div>
          <div>
            <h1 className="text-xl font-black tracking-tight text-slate-900">Pizza POS Admin</h1>
            <p className="text-xs font-medium text-slate-500">Menu, Cost/Profit Closing &amp; Thermal POS</p>
          </div>
        </div>

        {!isSupabaseConfigured && (
          <div className="mb-5 flex gap-2.5 rounded-[5px] border border-amber-200 bg-amber-50 p-3.5 text-xs text-amber-900">
            <AlertCircle className="mt-0.5 h-4 w-4 shrink-0 text-amber-600" />
            <div>
              <p className="font-bold">Supabase not configured</p>
              <p className="mt-0.5 text-amber-800">Add your Supabase URL &amp; Publishable Key in .env.local or Vercel.</p>
            </div>
          </div>
        )}

        <div className="mb-6 grid grid-cols-2 rounded-[5px] bg-slate-100 p-1 text-xs font-bold">
          <button
            type="button"
            onClick={() => { setMode("signin"); setMessage(null); }}
            className={`rounded-[5px] py-2.5 transition ${mode === "signin" ? "bg-white text-slate-900 shadow-xs" : "text-slate-500 hover:text-slate-900"}`}
          >
            Owner Sign In
          </button>
          <button
            type="button"
            onClick={() => { setMode("signup"); setMessage(null); }}
            className={`rounded-[5px] py-2.5 transition ${mode === "signup" ? "bg-white text-slate-900 shadow-xs" : "text-slate-500 hover:text-slate-900"}`}
          >
            Create Account
          </button>
        </div>

        <form onSubmit={handleSubmit} className="space-y-4">
          <div>
            <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-slate-500">Email</label>
            <div className="relative">
              <Mail className="pointer-events-none absolute left-3.5 top-3 h-4 w-4 text-slate-400" />
              <input
                type="email"
                required
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="owner@pizzashop.pk"
                className="w-full rounded-[5px] border border-slate-300 bg-white py-2.5 pl-10 pr-3.5 text-sm outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100"
              />
            </div>
          </div>

          <div>
            <label className="mb-1.5 block text-xs font-bold uppercase tracking-wide text-slate-500">Password</label>
            <div className="relative">
              <Lock className="pointer-events-none absolute left-3.5 top-3 h-4 w-4 text-slate-400" />
              <input
                type="password"
                required
                minLength={6}
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder="Min 6 characters"
                className="w-full rounded-[5px] border border-slate-300 bg-white py-2.5 pl-10 pr-3.5 text-sm outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100"
              />
            </div>
          </div>

          {message && (
            <div
              className={`rounded-[5px] px-3.5 py-2.5 text-xs font-semibold ${
                message.type === "err"
                  ? "border border-red-200 bg-red-50 text-red-700"
                  : "border border-emerald-200 bg-emerald-50 text-emerald-700"
              }`}
            >
              {message.text}
            </div>
          )}

          <button
            type="submit"
            disabled={loading}
            className="w-full rounded-[5px] bg-orange-600 py-3 text-sm font-extrabold text-white shadow-sm shadow-orange-600/20 transition hover:bg-orange-700 disabled:opacity-50"
          >
            {loading ? "Please wait..." : mode === "signin" ? "Sign In to Pizza Admin" : "Create Owner Account"}
          </button>
        </form>

        <p className="mt-5 flex items-center justify-center gap-1.5 text-center text-[11px] font-medium text-slate-500">
          <ShieldCheck className="h-3.5 w-3.5 text-emerald-600" />
          Android POS unlocks with your 4-digit PIN only
        </p>
      </div>
    </div>
  );
}
