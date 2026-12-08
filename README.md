# Pizza POS Suite (Next.js Vercel Web Admin + Flutter Android Bluetooth POS)

A complete live Pizza Shop POS suite backed by a single **Supabase** database:
- **`supabase/`** — Postgres schema (`001_schema.sql`) with Row-Level Security (RLS), indexes, Realtime sync, and starter pizza menu seed (`002_seed_pizza_shop.sql`).
- **`web-admin/`** — Clean White-Theme **Next.js (App Router)** admin dashboard ready to deploy on **Vercel** for managing Shop Settings, Categories, Products/Sizes, and Live Orders.
- **`mobile-pos/`** — **Flutter Android POS App** with live Supabase sync, fast touch cart, and **Bluetooth Thermal Printer (58mm / 80mm ESC/POS)** receipt + Kitchen KOT slip printing.

## Quick Setup
1. Create a free project at https://supabase.com and run `supabase/001_schema.sql` in the SQL Editor.
2. Create an owner email/password user in **Authentication -> Users** (or sign up via Web Admin), then optionally run `supabase/002_seed_pizza_shop.sql`.
3. Add your `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` to `web-admin/.env.local` (and Vercel Project Environment Variables).
4. Enter the same Supabase URL & Anon Key in `mobile-pos` (either in `lib/config.dart` or directly from the Login screen Settings), connect your Bluetooth thermal printer, and start punching live orders!

# mrchip
