"use client";

import { useMemo, useState } from "react";
import {
  TrendingUp,
  Wallet,
  Smartphone,
  Package,
  Receipt,
  Calendar,
  ArrowUpRight,
  ChevronLeft,
  ChevronRight,
  Flame,
} from "lucide-react";
import type { CashTransaction, Order } from "@/lib/types";

function localDateKey(isoOrDate: string | Date): string {
  const d = typeof isoOrDate === "string" ? new Date(isoOrDate) : isoOrDate;
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, "0");
  const day = String(d.getDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}

function shiftDate(dateStr: string, deltaDays: number): string {
  const [y, m, d] = dateStr.split("-").map(Number);
  const dt = new Date(y, m - 1, d + deltaDays);
  return localDateKey(dt);
}

export function DashboardTab({
  currency,
  orders,
  transactions,
}: {
  currency: string;
  orders: Order[];
  transactions: CashTransaction[];
}) {
  const todayKey = localDateKey(new Date());
  const [selectedDate, setSelectedDate] = useState<string>(todayKey);

  const report = useMemo(() => {
    const dayOrders = orders.filter(
      (o) => o.status !== "cancelled" && localDateKey(o.created_at) === selectedDate
    );
    const dayExpenses = transactions
      .filter(
        (t) =>
          (t.tx_type === "expense" || t.tx_type === "cash_out") &&
          localDateKey(t.created_at) === selectedDate
      )
      .reduce((s, t) => s + Number(t.amount || 0), 0);

    let totalSale = 0;
    let cashSale = 0;
    let onlineSale = 0;
    let totalCost = 0;

    const itemMap = new Map<
      string,
      { name: string; qty: number; sale: number; cost: number; profit: number }
    >();

    for (const o of dayOrders) {
      const oTotal = Number(o.total || 0);
      totalSale += oTotal;
      if (o.payment_method === "cash") cashSale += oTotal;
      else onlineSale += oTotal;

      const items = o.order_items || [];
      let orderItemCost = 0;
      for (const it of items) {
        const lineSale = Number(it.line_total || 0);
        const lineCost =
          Number(it.cost_total || 0) > 0
            ? Number(it.cost_total)
            : Number(it.unit_cost || 0) * Number(it.qty || 1);
        orderItemCost += lineCost;

        const key = it.variant_name ? `${it.product_name} (${it.variant_name})` : it.product_name;
        const prev = itemMap.get(key) || { name: key, qty: 0, sale: 0, cost: 0, profit: 0 };
        prev.qty += Number(it.qty || 0);
        prev.sale += lineSale;
        prev.cost += lineCost;
        prev.profit += lineSale - lineCost;
        itemMap.set(key, prev);
      }

      const oCost = Number(o.total_cost || 0) > 0 ? Number(o.total_cost) : orderItemCost;
      totalCost += oCost;
    }

    const grossProfit = totalSale - totalCost;
    const netProfit = grossProfit - dayExpenses;
    const marginPct = totalSale > 0 ? Math.round((grossProfit / totalSale) * 100) : 0;
    const cashPct = totalSale > 0 ? Math.round((cashSale / totalSale) * 100) : 0;
    const onlinePct = totalSale > 0 ? 100 - cashPct : 0;
    const itemsList = Array.from(itemMap.values()).sort((a, b) => b.sale - a.sale);

    return {
      orderCount: dayOrders.length,
      totalSale,
      cashSale,
      onlineSale,
      totalCost,
      grossProfit,
      dayExpenses,
      netProfit,
      marginPct,
      cashPct,
      onlinePct,
      itemsList,
    };
  }, [orders, transactions, selectedDate]);

  return (
    <div className="space-y-4 sm:space-y-6">
      {/* Executive Dark Hero Profit Banner (Mobile-First Responsive) */}
      <div className="overflow-hidden rounded-[5px] bg-gradient-to-r from-orange-600 to-orange-500 p-5 text-white sm:p-6">
        <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <span className="inline-flex items-center gap-1.5 rounded-full bg-white/10 px-2.5 py-1 text-[11px] font-bold uppercase tracking-wider text-white">
              <TrendingUp className="h-3.5 w-3.5" /> Day Closing Net Profit
            </span>
            <div className="mt-2 flex flex-wrap items-baseline gap-3">
              <p className="text-3xl font-black tracking-tight text-white sm:text-4xl">
                {currency} {report.netProfit.toLocaleString()}
              </p>
              <span className="inline-flex items-center gap-0.5 rounded-[5px] bg-white/20 px-2 py-0.5 text-xs font-extrabold text-white">
                <ArrowUpRight className="h-3.5 w-3.5" /> {report.marginPct}% Margin
              </span>
            </div>
            <p className="mt-1 text-xs text-orange-100">
              {report.orderCount} orders · Gross {currency} {report.grossProfit.toLocaleString()} − Expenses {currency}{" "}
              {report.dayExpenses.toLocaleString()}
            </p>
          </div>

          {/* Sleek Date Switcher */}
          <div className="flex items-center gap-1.5 self-start rounded-[5px] bg-white/10 p-1.5 backdrop-blur-xs sm:self-auto">
            <button
              type="button"
              onClick={() => setSelectedDate((d) => shiftDate(d, -1))}
              className="rounded-[5px] p-2 text-slate-200 transition hover:bg-white/10"
              aria-label="Previous day"
            >
              <ChevronLeft className="h-4 w-4" />
            </button>
            <div className="relative flex items-center gap-1.5 px-2">
              <Calendar className="h-3.5 w-3.5 text-slate-300" />
              <input
                type="date"
                value={selectedDate}
                onChange={(e) => setSelectedDate(e.target.value)}
                className="bg-transparent text-xs font-bold text-white outline-none [color-scheme:dark]"
              />
            </div>
            <button
              type="button"
              onClick={() => setSelectedDate((d) => shiftDate(d, 1))}
              disabled={selectedDate >= todayKey}
              className="rounded-[5px] p-2 text-slate-200 transition hover:bg-white/10 disabled:opacity-30"
              aria-label="Next day"
            >
              <ChevronRight className="h-4 w-4" />
            </button>
            {selectedDate !== todayKey && (
              <button
                type="button"
                onClick={() => setSelectedDate(todayKey)}
                className="rounded-[5px] bg-orange-600 px-2.5 py-1.5 text-[11px] font-extrabold text-white"
              >
                Today
              </button>
            )}
          </div>
        </div>

        {/* Visual Cash vs Online Split Progress Bar */}
        <div className="mt-5 rounded-[5px] bg-white/5 p-3.5 ring-1 ring-white/10">
          <div className="flex flex-wrap items-center justify-between gap-2 text-xs font-bold">
            <span className="flex items-center gap-1.5 text-white">
              <Wallet className="h-3.5 w-3.5" />
              Cash: {currency} {report.cashSale.toLocaleString()} ({report.cashPct}%)
            </span>
            <span className="flex items-center gap-1.5 text-orange-100">
              <Smartphone className="h-3.5 w-3.5" />
              Online/Card: {currency} {report.onlineSale.toLocaleString()} ({report.onlinePct}%)
            </span>
          </div>
          <div className="mt-2.5 flex h-2.5 w-full overflow-hidden rounded-full bg-white/10">
            <div
              className="h-full bg-white transition-all duration-500"
              style={{ width: `${report.totalSale > 0 ? report.cashPct : 50}%` }}
            />
            <div
              className="h-full bg-orange-950/60 transition-all duration-500"
              style={{ width: `${report.totalSale > 0 ? report.onlinePct : 50}%` }}
            />
          </div>
        </div>
      </div>

      {/* Responsive 2x2 Mobile / 4x1 Desktop KPI Cards */}
      <div className="grid grid-cols-2 gap-3 sm:gap-4 xl:grid-cols-4">
        <div className="rounded-[5px] border border-slate-200/80 bg-white p-4 shadow-[0_1px_3px_rgba(15,23,42,0.04)] sm:p-5">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold uppercase tracking-wide text-slate-500">Total Sale</span>
            <span className="flex h-8 w-8 items-center justify-center rounded-[5px] bg-slate-100 text-slate-700">
              <Receipt className="h-4 w-4" />
            </span>
          </div>
          <p className="mt-2 text-xl font-black text-slate-900 sm:text-2xl">
            {currency} {report.totalSale.toLocaleString()}
          </p>
          <p className="mt-0.5 text-[11px] text-slate-500">{report.orderCount} orders</p>
        </div>

        <div className="rounded-[5px] border border-slate-200/80 bg-white p-4 shadow-[0_1px_3px_rgba(15,23,42,0.04)] sm:p-5">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold uppercase tracking-wide text-slate-500">Product Cost</span>
            <span className="flex h-8 w-8 items-center justify-center rounded-[5px] bg-amber-50 text-amber-700">
              <Package className="h-4 w-4" />
            </span>
          </div>
          <p className="mt-2 text-xl font-black text-amber-700 sm:text-2xl">
            {currency} {report.totalCost.toLocaleString()}
          </p>
          <p className="mt-0.5 text-[11px] text-slate-500">Making cost total</p>
        </div>

        <div className="rounded-[5px] border border-emerald-200/90 bg-emerald-50/70 p-4 shadow-[0_1px_3px_rgba(15,23,42,0.04)] sm:p-5">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold uppercase tracking-wide text-emerald-800">Gross Profit</span>
            <span className="flex h-8 w-8 items-center justify-center rounded-[5px] bg-emerald-600 text-white">
              <TrendingUp className="h-4 w-4" />
            </span>
          </div>
          <p className="mt-2 text-xl font-black text-emerald-700 sm:text-2xl">
            +{currency} {report.grossProfit.toLocaleString()}
          </p>
          <p className="mt-0.5 text-[11px] font-semibold text-emerald-800">Sale − Product Cost</p>
        </div>

        <div className="rounded-[5px] border border-slate-200/80 bg-white p-4 shadow-[0_1px_3px_rgba(15,23,42,0.04)] sm:p-5">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold uppercase tracking-wide text-slate-500">Expenses</span>
            <span className="flex h-8 w-8 items-center justify-center rounded-[5px] bg-red-50 text-orange-600">
              <Flame className="h-4 w-4" />
            </span>
          </div>
          <p className="mt-2 text-xl font-black text-orange-600 sm:text-2xl">
            {currency} {report.dayExpenses.toLocaleString()}
          </p>
          <p className="mt-0.5 text-[11px] text-slate-500">Cash out &amp; bills</p>
        </div>
      </div>

      {/* Item-Wise Day Closing Profit Breakdown (Stacked Cards on Mobile, Pro Table on Desktop!) */}
      <div className="overflow-hidden rounded-[5px] border border-slate-200/80 bg-white shadow-[0_1px_3px_rgba(15,23,42,0.04)]">
        <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-100 px-4 py-4 sm:px-6">
          <div>
            <h3 className="text-base font-extrabold text-slate-900">
              Item-Wise Profit Breakdown
            </h3>
            <p className="text-xs text-slate-500">
              Exact Sale, Cost &amp; Profit per product sold on {selectedDate}.
            </p>
          </div>
          <span className="rounded-full bg-slate-100 px-3 py-1 text-xs font-bold text-slate-700">
            {report.itemsList.length} items sold
          </span>
        </div>

        {report.itemsList.length === 0 ? (
          <div className="px-6 py-12 text-center">
            <p className="text-sm font-bold text-slate-700">No sales recorded on {selectedDate}</p>
            <p className="mt-1 text-xs text-slate-500">
              Punch an order in your Flutter Android POS app and watch live Sale, Cost &amp; Profit appear here!
            </p>
          </div>
        ) : (
          <>
            {/* Mobile Stacked Cards (Zero horizontal scroll!) */}
            <div className="divide-y divide-slate-100 md:hidden">
              {report.itemsList.map((it) => {
                const m = it.sale > 0 ? Math.round((it.profit / it.sale) * 100) : 0;
                return (
                  <div key={it.name} className="p-4">
                    <div className="flex items-start justify-between gap-2">
                      <div>
                        <p className="font-bold text-slate-900">{it.name}</p>
                        <p className="text-xs font-semibold text-slate-500">Qty Sold: {it.qty}</p>
                      </div>
                      <span className="rounded-[5px] bg-emerald-50 px-2.5 py-1 text-xs font-black text-emerald-700">
                        +{currency} {it.profit.toLocaleString()} ({m}%)
                      </span>
                    </div>
                    <div className="mt-2.5 grid grid-cols-2 gap-2 rounded-[5px] bg-slate-50 p-2.5 text-xs">
                      <div>
                        <span className="text-slate-500">Sale: </span>
                        <strong className="text-slate-900">{currency} {it.sale.toLocaleString()}</strong>
                      </div>
                      <div className="text-right">
                        <span className="text-slate-500">Cost: </span>
                        <strong className="text-amber-700">{currency} {it.cost.toLocaleString()}</strong>
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>

            {/* Desktop Clean Table */}
            <div className="hidden overflow-x-auto md:block">
              <table className="w-full text-left text-sm">
                <thead className="bg-slate-50/90 text-[11px] font-extrabold uppercase tracking-wider text-slate-500">
                  <tr>
                    <th className="px-6 py-3.5">Product</th>
                    <th className="px-4 py-3.5 text-center">Qty Sold</th>
                    <th className="px-4 py-3.5 text-right">Total Sale</th>
                    <th className="px-4 py-3.5 text-right">Total Cost</th>
                    <th className="px-4 py-3.5 text-right">Margin</th>
                    <th className="px-6 py-3.5 text-right">Profit</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {report.itemsList.map((it) => {
                    const m = it.sale > 0 ? Math.round((it.profit / it.sale) * 100) : 0;
                    return (
                      <tr key={it.name} className="transition hover:bg-slate-50/70">
                        <td className="px-6 py-3.5 font-bold text-slate-900">{it.name}</td>
                        <td className="px-4 py-3.5 text-center">
                          <span className="rounded-[5px] bg-slate-100 px-2.5 py-1 text-xs font-extrabold text-slate-800">
                            {it.qty}
                          </span>
                        </td>
                        <td className="px-4 py-3.5 text-right font-bold text-slate-900">
                          {currency} {it.sale.toLocaleString()}
                        </td>
                        <td className="px-4 py-3.5 text-right font-semibold text-amber-700">
                          {currency} {it.cost.toLocaleString()}
                        </td>
                        <td className="px-4 py-3.5 text-right text-xs font-bold text-slate-500">{m}%</td>
                        <td className="px-6 py-3.5 text-right font-black text-emerald-600">
                          +{currency} {it.profit.toLocaleString()}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
                <tfoot className="border-t-2 border-slate-200 bg-slate-50 font-black">
                  <tr>
                    <td className="px-6 py-4 text-slate-900">DAY TOTAL</td>
                    <td className="px-4 py-4 text-center text-slate-900">
                      {report.itemsList.reduce((s, i) => s + i.qty, 0)}
                    </td>
                    <td className="px-4 py-4 text-right text-slate-900">
                      {currency} {report.totalSale.toLocaleString()}
                    </td>
                    <td className="px-4 py-4 text-right text-amber-700">
                      {currency} {report.totalCost.toLocaleString()}
                    </td>
                    <td className="px-4 py-4 text-right text-xs text-slate-600">{report.marginPct}%</td>
                    <td className="px-6 py-4 text-right text-emerald-700">
                      +{currency} {report.grossProfit.toLocaleString()}
                    </td>
                  </tr>
                </tfoot>
              </table>
            </div>
          </>
        )}
      </div>
    </div>
  );
}
