"use client";

import { useState } from "react";
import { Banknote, PlusCircle, MinusCircle, Lock, Unlock, Clock } from "lucide-react";
import { getSupabase } from "@/lib/supabase";
import type { CashSession, CashTransaction, Order } from "@/lib/types";

export function CashTab({
  shopId,
  currency,
  orders,
  sessions,
  transactions,
  onChanged,
}: {
  shopId: string;
  currency: string;
  orders: Order[];
  sessions: CashSession[];
  transactions: CashTransaction[];
  onChanged: () => void;
}) {
  const openSession = sessions.find((s) => s.status === "open") || null;

  const [openingCash, setOpeningCash] = useState("5000");
  const [closingCash, setClosingCash] = useState("");
  const [closeNotes, setCloseNotes] = useState("");
  const [txType, setTxType] = useState<"cash_in" | "cash_out" | "expense">("expense");
  const [txAmount, setTxAmount] = useState("");
  const [txReason, setTxReason] = useState("");
  const [busy, setBusy] = useState(false);

  const sessionStartMs = openSession ? new Date(openSession.opened_at).getTime() : 0;
  const shiftOrders = openSession
    ? orders.filter(
        (o) => o.status !== "cancelled" && new Date(o.created_at).getTime() >= sessionStartMs
      )
    : [];

  const shiftCashSales = shiftOrders
    .filter((o) => o.payment_method === "cash")
    .reduce((s, o) => s + Number(o.total || 0), 0);
  const shiftOnlineSales = shiftOrders
    .filter((o) => o.payment_method !== "cash")
    .reduce((s, o) => s + Number(o.total || 0), 0);
  const shiftTotalSales = shiftCashSales + shiftOnlineSales;
  const shiftTotalCost = shiftOrders.reduce((s, o) => s + Number(o.total_cost || 0), 0);
  const shiftGrossProfit = shiftTotalSales - shiftTotalCost;

  const sessionTxs = openSession
    ? transactions.filter((t) => t.session_id === openSession.id)
    : [];
  const cashIn = sessionTxs
    .filter((t) => t.tx_type === "cash_in")
    .reduce((s, t) => s + Number(t.amount), 0);
  const cashOut = sessionTxs
    .filter((t) => t.tx_type === "cash_out" || t.tx_type === "expense")
    .reduce((s, t) => s + Number(t.amount), 0);
  const shiftNetProfit = shiftGrossProfit - cashOut;
  const expectedNow = openSession
    ? Number(openSession.opening_cash) + shiftCashSales + cashIn - cashOut
    : 0;

  async function handleOpenShift(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    await getSupabase().from("cash_sessions").insert({
      shop_id: shopId,
      opening_cash: Number(openingCash) || 0,
      status: "open",
    });
    setBusy(false);
    onChanged();
  }

  async function handleAddTx(e: React.FormEvent) {
    e.preventDefault();
    const amt = Number(txAmount);
    if (!amt || amt <= 0) return;
    setBusy(true);
    await getSupabase().from("cash_transactions").insert({
      shop_id: shopId,
      session_id: openSession?.id ?? null,
      tx_type: txType,
      amount: amt,
      reason: txReason.trim() || txType.replace("_", " "),
    });
    setTxAmount("");
    setTxReason("");
    setBusy(false);
    onChanged();
  }

  async function handleCloseShift(e: React.FormEvent) {
    e.preventDefault();
    if (!openSession) return;
    const counted = Number(closingCash);
    if (Number.isNaN(counted)) return;
    setBusy(true);
    await getSupabase()
      .from("cash_sessions")
      .update({
        status: "closed",
        expected_cash: expectedNow,
        closing_cash: counted,
        difference: counted - expectedNow,
        total_sales: shiftTotalSales,
        cash_sales: shiftCashSales,
        online_sales: shiftOnlineSales,
        total_cost: shiftTotalCost,
        gross_profit: shiftGrossProfit,
        total_expenses: cashOut,
        net_profit: shiftNetProfit,
        notes: closeNotes.trim(),
        closed_at: new Date().toISOString(),
      })
      .eq("id", openSession.id);
    setClosingCash("");
    setCloseNotes("");
    setBusy(false);
    onChanged();
  }

  return (
    <div className="space-y-6">
      {openSession ? (
        <>
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <div className="rounded-[5px] border border-slate-200 bg-white p-5 shadow-xs">
              <p className="text-xs font-bold uppercase text-slate-500">Shift Total Sale</p>
              <p className="mt-1 text-2xl font-black text-slate-900">
                {currency} {shiftTotalSales.toLocaleString()}
              </p>
              <p className="mt-1 text-xs text-slate-500">
                Cash: {currency} {shiftCashSales.toLocaleString()} · Online: {currency} {shiftOnlineSales.toLocaleString()}
              </p>
            </div>
            <div className="rounded-[5px] border border-slate-200 bg-white p-5 shadow-xs">
              <p className="text-xs font-bold uppercase text-slate-500">Product Cost / Expenses</p>
              <p className="mt-1 text-2xl font-black text-amber-700">
                {currency} {shiftTotalCost.toLocaleString()}
              </p>
              <p className="mt-1 text-xs text-orange-600">Expenses: -{currency} {cashOut.toLocaleString()}</p>
            </div>
            <div className="rounded-[5px] border border-emerald-200 bg-emerald-50 p-5 shadow-xs">
              <p className="text-xs font-bold uppercase text-emerald-800">Shift Net Profit</p>
              <p className="mt-1 text-2xl font-black text-emerald-700">
                {currency} {shiftNetProfit.toLocaleString()}
              </p>
              <p className="mt-1 text-xs text-emerald-800">Gross: {currency} {shiftGrossProfit.toLocaleString()}</p>
            </div>
            <div className="rounded-[5px] border border-orange-600 bg-orange-600 p-5 text-white shadow-xs">
              <p className="text-xs font-bold uppercase text-orange-100">Expected Cash in Drawer</p>
              <p className="mt-1 text-2xl font-black text-white">
                {currency} {expectedNow.toLocaleString()}
              </p>
              <p className="mt-1 text-xs text-slate-400">
                Opening: {currency} {Number(openSession.opening_cash).toLocaleString()}
              </p>
            </div>
          </div>

          <div className="grid gap-6 lg:grid-cols-12">
            <form
              onSubmit={handleAddTx}
              className="space-y-4 rounded-[5px] border border-slate-200 bg-white p-6 shadow-xs lg:col-span-6"
            >
              <h3 className="flex items-center gap-2 text-base font-bold text-slate-900">
                <Banknote className="h-4 w-4 text-orange-600" /> Record Cash In / Shop Expense
              </h3>
              <div className="grid grid-cols-3 gap-2">
                {(["expense", "cash_out", "cash_in"] as const).map((t) => (
                  <button
                    key={t}
                    type="button"
                    onClick={() => setTxType(t)}
                    className={`rounded-[5px] border py-2 text-xs font-semibold capitalize transition ${
                      txType === t
                        ? "border-orange-600 bg-red-50 text-red-700"
                        : "border-slate-200 bg-white text-slate-600 hover:bg-slate-50"
                    }`}
                  >
                    {t.replace("_", " ")}
                  </button>
                ))}
              </div>
              <div className="grid gap-3 sm:grid-cols-2">
                <input
                  type="number"
                  required
                  min={1}
                  value={txAmount}
                  onChange={(e) => setTxAmount(e.target.value)}
                  placeholder={`Amount (${currency})`}
                  className="rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
                />
                <input
                  type="text"
                  required
                  value={txReason}
                  onChange={(e) => setTxReason(e.target.value)}
                  placeholder="Reason (e.g. Cheese, Gas, Petrol)"
                  className="rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
                />
              </div>
              <button
                type="submit"
                disabled={busy}
                className="w-full rounded-[5px] bg-slate-900 py-2.5 text-sm font-semibold text-white hover:bg-slate-800 disabled:opacity-50"
              >
                Save Cash Entry
              </button>
            </form>

            <form
              onSubmit={handleCloseShift}
              className="space-y-4 rounded-[5px] border border-slate-200 bg-white p-6 shadow-xs lg:col-span-6"
            >
              <h3 className="flex items-center gap-2 text-base font-bold text-slate-900">
                <Lock className="h-4 w-4 text-amber-600" /> Close Day &amp; Lock Profit Z-Report
              </h3>
              <p className="text-xs text-slate-500">
                Saves today&apos;s Total Sale, Cash vs Online, Product Cost, Expenses &amp; Net Profit permanently.
              </p>
              <div className="grid gap-3 sm:grid-cols-2">
                <input
                  type="number"
                  required
                  min={0}
                  value={closingCash}
                  onChange={(e) => setClosingCash(e.target.value)}
                  placeholder={`Counted Cash (${currency})`}
                  className="rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
                />
                <input
                  type="text"
                  value={closeNotes}
                  onChange={(e) => setCloseNotes(e.target.value)}
                  placeholder="Closing note (optional)"
                  className="rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
                />
              </div>
              <button
                type="submit"
                disabled={busy}
                className="w-full rounded-[5px] bg-orange-600 py-2.5 text-sm font-semibold text-white hover:bg-orange-700 disabled:opacity-50"
              >
                Close Day &amp; Save Profit Closing
              </button>
            </form>
          </div>
        </>
      ) : (
        <form
          onSubmit={handleOpenShift}
          className="flex flex-col gap-4 rounded-[5px] border border-slate-200 bg-white p-6 shadow-xs sm:flex-row sm:items-end sm:justify-between"
        >
          <div>
            <h2 className="flex items-center gap-2 text-base font-bold text-slate-900">
              <Unlock className="h-4 w-4 text-emerald-600" /> Open Today&apos;s Shift &amp; Cash Drawer
            </h2>
            <p className="mt-1 text-xs text-slate-500">
              Enter starting float in your cash drawer. Every Cash &amp; Online order auto-calculates Sale, Cost &amp; Profit.
            </p>
          </div>
          <div className="flex gap-2">
            <input
              type="number"
              min={0}
              required
              value={openingCash}
              onChange={(e) => setOpeningCash(e.target.value)}
              placeholder="Opening Cash"
              className="w-40 rounded-[5px] border border-slate-300 px-3.5 py-2.5 text-sm outline-none focus:border-orange-500"
            />
            <button
              type="submit"
              disabled={busy}
              className="rounded-[5px] bg-emerald-600 px-5 py-2.5 text-sm font-semibold text-white hover:bg-emerald-700 disabled:opacity-50"
            >
              Open Day Shift
            </button>
          </div>
        </form>
      )}

      <div className="grid gap-6 lg:grid-cols-12">
        <div className="rounded-[5px] border border-slate-200 bg-white shadow-xs lg:col-span-6">
          <div className="border-b border-slate-100 px-6 py-4">
            <h3 className="text-base font-bold text-slate-900">Cash Transactions ({transactions.length})</h3>
          </div>
          {transactions.length === 0 ? (
            <div className="p-8 text-center text-sm text-slate-500">No cash transactions yet.</div>
          ) : (
            <div className="divide-y divide-slate-100">
              {transactions.slice(0, 20).map((t) => {
                const isPlus = t.tx_type === "cash_sale" || t.tx_type === "cash_in";
                return (
                  <div key={t.id} className="flex items-center justify-between px-6 py-3 text-sm">
                    <div className="flex items-center gap-3">
                      {isPlus ? (
                        <PlusCircle className="h-4 w-4 text-emerald-600" />
                      ) : (
                        <MinusCircle className="h-4 w-4 text-orange-600" />
                      )}
                      <div>
                        <p className="font-semibold text-slate-900">{t.reason || t.tx_type}</p>
                        <p className="text-xs text-slate-500">
                          {t.tx_type.replace("_", " ").toUpperCase()} · {new Date(t.created_at).toLocaleString()}
                        </p>
                      </div>
                    </div>
                    <span className={`font-bold ${isPlus ? "text-emerald-600" : "text-orange-600"}`}>
                      {isPlus ? "+" : "-"}
                      {currency} {Number(t.amount).toLocaleString()}
                    </span>
                  </div>
                );
              })}
            </div>
          )}
        </div>

        <div className="rounded-[5px] border border-slate-200 bg-white shadow-xs lg:col-span-6">
          <div className="border-b border-slate-100 px-6 py-4">
            <h3 className="text-base font-bold text-slate-900">Day Closing History ({sessions.length})</h3>
          </div>
          {sessions.length === 0 ? (
            <div className="p-8 text-center text-sm text-slate-500">No closed shifts yet.</div>
          ) : (
            <div className="divide-y divide-slate-100">
              {sessions.slice(0, 12).map((s) => (
                <div key={s.id} className="space-y-1 px-6 py-3.5 text-xs">
                  <div className="flex items-center justify-between">
                    <span
                      className={`rounded-full px-2.5 py-0.5 font-bold uppercase ${
                        s.status === "open"
                          ? "bg-emerald-50 text-emerald-700"
                          : "bg-slate-100 text-slate-700"
                      }`}
                    >
                      {s.status}
                    </span>
                    <span className="inline-flex items-center gap-1 text-slate-500">
                      <Clock className="h-3 w-3" /> {new Date(s.opened_at).toLocaleString()}
                    </span>
                  </div>
                  <div className="flex flex-wrap gap-x-4 gap-y-1 text-slate-700">
                    <span>Sale: <strong>{currency} {Number(s.total_sales || 0).toLocaleString()}</strong></span>
                    <span>Cash: <strong>{currency} {Number(s.cash_sales || 0).toLocaleString()}</strong></span>
                    <span>Online: <strong>{currency} {Number(s.online_sales || 0).toLocaleString()}</strong></span>
                    <span className="text-amber-700">Cost: <strong>{currency} {Number(s.total_cost || 0).toLocaleString()}</strong></span>
                    <span className="text-emerald-700">Net Profit: <strong>{currency} {Number(s.net_profit || 0).toLocaleString()}</strong></span>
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
