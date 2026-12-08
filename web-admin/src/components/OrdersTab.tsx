"use client";

import { useEffect, useState } from "react";
import {
  Receipt,
  RefreshCw,
  Clock,
  Bike,
  Store,
  UtensilsCrossed,
  LayoutGrid,
  Rows3,
} from "lucide-react";
import { getSupabase } from "@/lib/supabase";
import type { Order } from "@/lib/types";

const STATUSES: Order["status"][] = ["pending", "preparing", "ready", "completed", "cancelled"];

const STATUS_STYLE: Record<Order["status"], string> = {
  pending: "bg-orange-50 text-orange-800 border-orange-300",
  preparing: "bg-blue-50 text-blue-800 border-blue-200",
  ready: "bg-emerald-50 text-emerald-800 border-emerald-200",
  completed: "bg-slate-100 text-slate-700 border-slate-300",
  cancelled: "bg-red-50 text-red-700 border-red-200",
};

type ViewMode = "grid" | "row";

export function OrdersTab({
  currency,
  orders,
  onRefresh,
}: {
  currency: string;
  orders: Order[];
  onRefresh: () => void;
}) {
  const [filterStatus, setFilterStatus] = useState<string>("all");
  const [viewMode, setViewMode] = useState<ViewMode>("grid");

  useEffect(() => {
    try {
      const saved = window.localStorage.getItem("pizza_orders_view");
      if (saved === "grid" || saved === "row") setViewMode(saved);
    } catch {}
  }, []);

  function changeView(next: ViewMode) {
    setViewMode(next);
    try {
      window.localStorage.setItem("pizza_orders_view", next);
    } catch {}
  }

  const visibleOrders =
    filterStatus === "all" ? orders : orders.filter((o) => o.status === filterStatus);

  async function updateStatus(orderId: string, status: Order["status"]) {
    await getSupabase().from("orders").update({ status }).eq("id", orderId);
    onRefresh();
  }

  return (
    <div className="space-y-4">
      {/* Toolbar: Title, Status Filter, View Mode Switcher (Square Cards vs Row Columns) */}
      <div className="space-y-3 rounded-[5px] border border-slate-200 bg-white p-4 sm:p-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="flex items-center gap-2 text-base font-bold text-slate-900">
              <Receipt className="h-4 w-4 text-orange-600" />
              Live Orders ({visibleOrders.length})
            </h2>
            <p className="text-xs text-slate-500">Switch between Square Cards &amp; Row Columns anytime</p>
          </div>

          <div className="flex items-center gap-2">
            {/* View Mode Toggle */}
            <div className="inline-flex rounded-[5px] border border-slate-200 bg-slate-50 p-0.5">
              <button
                type="button"
                onClick={() => changeView("grid")}
                className={`inline-flex items-center gap-1.5 rounded-[4px] px-2.5 py-1.5 text-xs font-semibold transition ${
                  viewMode === "grid"
                    ? "bg-orange-600 text-white"
                    : "text-slate-600 hover:text-orange-600"
                }`}
                title="Square Cards View"
              >
                <LayoutGrid className="h-3.5 w-3.5" />
                <span>Cards</span>
              </button>
              <button
                type="button"
                onClick={() => changeView("row")}
                className={`inline-flex items-center gap-1.5 rounded-[4px] px-2.5 py-1.5 text-xs font-semibold transition ${
                  viewMode === "row"
                    ? "bg-orange-600 text-white"
                    : "text-slate-600 hover:text-orange-600"
                }`}
                title="Row Columns View"
              >
                <Rows3 className="h-3.5 w-3.5" />
                <span>Rows</span>
              </button>
            </div>

            <button
              type="button"
              onClick={onRefresh}
              className="inline-flex items-center gap-1.5 rounded-[5px] border border-slate-200 bg-white px-3 py-2 text-xs font-semibold text-slate-700 hover:border-orange-300 hover:text-orange-600"
            >
              <RefreshCw className="h-3.5 w-3.5" />
              <span className="hidden sm:inline">Refresh</span>
            </button>
          </div>
        </div>

        <div className="no-scrollbar flex gap-1.5 overflow-x-auto pb-0.5">
          {["all", ...STATUSES].map((st) => (
            <button
              key={st}
              type="button"
              onClick={() => setFilterStatus(st)}
              className={`shrink-0 rounded-[5px] border px-3 py-1.5 text-xs font-semibold capitalize transition ${
                filterStatus === st
                  ? "border-orange-600 bg-orange-600 text-white"
                  : "border-slate-200 bg-white text-slate-600 hover:border-orange-300 hover:text-orange-600"
              }`}
            >
              {st}
            </button>
          ))}
        </div>
      </div>

      {visibleOrders.length === 0 ? (
        <div className="rounded-[5px] border border-slate-200 bg-white p-12 text-center text-sm text-slate-500">
          No orders yet. Punch an order on your Android POS app and it appears live here.
        </div>
      ) : viewMode === "grid" ? (
        /* ==================== SQUARE CARDS GRID VIEW ==================== */
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
          {visibleOrders.map((o) => {
            const TypeIcon =
              o.order_type === "delivery"
                ? Bike
                : o.order_type === "dine_in"
                ? UtensilsCrossed
                : Store;
            return (
              <div
                key={o.id}
                className="flex min-h-[260px] flex-col justify-between overflow-hidden rounded-[5px] border border-slate-200 bg-white transition hover:border-orange-400"
              >
                {/* Top Card Header */}
                <div>
                  <div className="flex items-center justify-between border-b border-orange-100 bg-orange-50/70 px-4 py-3">
                    <div className="flex items-center gap-2">
                      <span className="rounded-[5px] bg-orange-600 px-2.5 py-1 text-sm font-bold text-white">
                        #{o.order_number}
                      </span>
                      <span
                        className={`rounded-[5px] px-2 py-0.5 text-[10px] font-bold uppercase ${
                          o.payment_method === "cash"
                            ? "bg-emerald-100 text-emerald-800"
                            : "bg-sky-100 text-sky-800"
                        }`}
                      >
                        {o.payment_method}
                      </span>
                    </div>
                    <span className="inline-flex items-center gap-1 text-[11px] font-semibold text-slate-600">
                      <Clock className="h-3 w-3 text-orange-600" />
                      {new Date(o.created_at).toLocaleTimeString([], {
                        hour: "2-digit",
                        minute: "2-digit",
                      })}
                    </span>
                  </div>

                  {/* Type + Customer / Table */}
                  <div className="flex flex-wrap items-center justify-between gap-1 border-b border-slate-100 px-4 py-2 text-[11px]">
                    <span className="inline-flex items-center gap-1 font-semibold capitalize text-slate-700">
                      <TypeIcon className="h-3.5 w-3.5 text-orange-600" />
                      {o.order_type.replace("_", " ")}
                    </span>
                    {o.table_number && (
                      <span className="font-bold text-slate-900">Table {o.table_number}</span>
                    )}
                    {o.customer_name && (
                      <span className="truncate font-medium text-slate-600">{o.customer_name}</span>
                    )}
                  </div>

                  {/* Items Body */}
                  <div className="max-h-40 space-y-1.5 overflow-y-auto px-4 py-3 text-xs">
                    {o.order_items && o.order_items.length > 0 ? (
                      o.order_items.map((it) => (
                        <div key={it.id} className="flex items-start justify-between gap-2">
                          <span className="min-w-0 text-slate-700">
                            <strong className="text-orange-600">{it.qty}x</strong> {it.product_name}
                            {it.variant_name ? ` (${it.variant_name})` : ""}
                            {it.item_note ? (
                              <span className="block text-[10px] italic text-slate-500">
                                {it.item_note}
                              </span>
                            ) : null}
                          </span>
                          <span className="shrink-0 font-bold text-slate-900">
                            {Number(it.line_total).toLocaleString()}
                          </span>
                        </div>
                      ))
                    ) : (
                      <p className="text-slate-400">No items</p>
                    )}
                  </div>
                </div>

                {/* Card Footer: Total & Status */}
                <div className="flex items-center justify-between gap-2 border-t border-slate-100 bg-slate-50/70 px-4 py-3">
                  <div>
                    <p className="text-[10px] font-semibold uppercase text-slate-500">Total</p>
                    <p className="text-sm font-extrabold text-slate-900">
                      {currency} {Number(o.total).toLocaleString()}
                    </p>
                  </div>
                  <select
                    value={o.status}
                    onChange={(e) => updateStatus(o.id, e.target.value as Order["status"])}
                    className={`rounded-[5px] border px-2.5 py-1.5 text-xs font-semibold capitalize outline-none ${STATUS_STYLE[o.status]}`}
                  >
                    {STATUSES.map((st) => (
                      <option key={st} value={st}>
                        {st}
                      </option>
                    ))}
                  </select>
                </div>
              </div>
            );
          })}
        </div>
      ) : (
        /* ==================== SQUARE COLUMN ROW VIEW ==================== */
        <div className="overflow-x-auto rounded-[5px] border border-slate-200 bg-white">
          <table className="w-full min-w-[760px] border-collapse text-left text-xs">
            <thead>
              <tr className="border-b border-slate-200 bg-orange-50/80 text-[11px] font-bold uppercase tracking-wide text-slate-700">
                <th className="border-r border-slate-200 px-3.5 py-3">Order #</th>
                <th className="border-r border-slate-200 px-3.5 py-3">Type &amp; Pay</th>
                <th className="border-r border-slate-200 px-3.5 py-3">Time</th>
                <th className="border-r border-slate-200 px-3.5 py-3">Items</th>
                <th className="border-r border-slate-200 px-3.5 py-3 text-right">Total</th>
                <th className="px-3.5 py-3 text-center">Status</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-200">
              {visibleOrders.map((o) => {
                const TypeIcon =
                  o.order_type === "delivery"
                    ? Bike
                    : o.order_type === "dine_in"
                    ? UtensilsCrossed
                    : Store;
                return (
                  <tr key={o.id} className="align-top transition hover:bg-orange-50/30">
                    <td className="border-r border-slate-200 px-3.5 py-3">
                      <span className="inline-block rounded-[5px] bg-orange-600 px-2.5 py-1 text-xs font-bold text-white">
                        #{o.order_number}
                      </span>
                      {o.table_number && (
                        <p className="mt-1 text-[11px] font-bold text-slate-700">Table {o.table_number}</p>
                      )}
                    </td>

                    <td className="border-r border-slate-200 px-3.5 py-3">
                      <div className="flex flex-col gap-1">
                        <span className="inline-flex items-center gap-1 font-semibold capitalize text-slate-800">
                          <TypeIcon className="h-3.5 w-3.5 text-orange-600" />
                          {o.order_type.replace("_", " ")}
                        </span>
                        <span
                          className={`w-fit rounded-[5px] px-2 py-0.5 text-[10px] font-bold uppercase ${
                            o.payment_method === "cash"
                              ? "bg-emerald-50 text-emerald-700"
                              : "bg-sky-50 text-sky-700"
                          }`}
                        >
                          {o.payment_method}
                        </span>
                      </div>
                    </td>

                    <td className="border-r border-slate-200 px-3.5 py-3 whitespace-nowrap text-slate-600">
                      <p className="font-semibold text-slate-800">
                        {new Date(o.created_at).toLocaleTimeString([], {
                          hour: "2-digit",
                          minute: "2-digit",
                        })}
                      </p>
                      <p className="text-[10px] text-slate-400">
                        {new Date(o.created_at).toLocaleDateString()}
                      </p>
                    </td>

                    <td className="border-r border-slate-200 px-3.5 py-3">
                      <div className="space-y-1">
                        {(o.order_items || []).map((it) => (
                          <div key={it.id} className="flex justify-between gap-3">
                            <span className="text-slate-800">
                              <strong className="text-orange-600">{it.qty}x</strong> {it.product_name}
                              {it.variant_name ? ` (${it.variant_name})` : ""}
                              {it.item_note ? (
                                <em className="ml-1 text-slate-500">— {it.item_note}</em>
                              ) : null}
                            </span>
                            <span className="font-semibold text-slate-600">
                              {Number(it.line_total).toLocaleString()}
                            </span>
                          </div>
                        ))}
                        {(o.customer_name || o.customer_phone || o.delivery_address) && (
                          <p className="pt-1 text-[11px] text-slate-500">
                            {o.customer_name} {o.customer_phone ? `(${o.customer_phone})` : ""}{" "}
                            {o.delivery_address ? `· ${o.delivery_address}` : ""}
                          </p>
                        )}
                      </div>
                    </td>

                    <td className="border-r border-slate-200 px-3.5 py-3 text-right whitespace-nowrap">
                      <span className="text-sm font-extrabold text-slate-900">
                        {currency} {Number(o.total).toLocaleString()}
                      </span>
                    </td>

                    <td className="px-3.5 py-3 text-center">
                      <select
                        value={o.status}
                        onChange={(e) => updateStatus(o.id, e.target.value as Order["status"])}
                        className={`rounded-[5px] border px-2.5 py-1.5 text-xs font-semibold capitalize outline-none ${STATUS_STYLE[o.status]}`}
                      >
                        {STATUSES.map((st) => (
                          <option key={st} value={st}>
                            {st}
                          </option>
                        ))}
                      </select>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
