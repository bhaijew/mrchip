-- ============================================================================
-- Pizza POS Suite — Migration 010:
-- 1) Solewhat AI WhatsApp Automation fields (per-shop, no hardcoded keys)
-- 2) Google Review Link for post-order customer feedback
-- 3) Public Menu Order Verification toggle (order_verify_enabled)
-- ============================================================================

alter table public.shops
  add column if not exists order_verify_enabled boolean not null default false,
  add column if not exists wa_enabled boolean not null default false,
  add column if not exists wa_session_id text not null default '',
  add column if not exists wa_api_key text not null default '',
  add column if not exists google_review_link text not null default '';
