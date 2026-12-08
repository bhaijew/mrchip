-- ============================================================================
-- Pizza POS Suite — Migration 011:
-- Link Products & Deals to Raw Material Stock Items (auto-deduct on sale)
-- ============================================================================

alter table public.products
  add column if not exists stock_links jsonb not null default '[]'::jsonb;
