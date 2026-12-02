-- ============================================================
-- Shop Scraper App — Supabase schema (Step 1 + Step 2)
-- Run in the Supabase SQL Editor (Dashboard > SQL Editor).
-- ============================================================
-- SECURITY (Step 2): every table has Row Level Security enabled and
-- every policy is scoped to auth.uid(). There is NO `USING (true)`
-- policy in this file — a user can only read/write their own rows.
-- The reference app used public read/insert/update policies; do NOT
-- copy those here.

create extension if not exists "uuid-ossp";

-- 1. SHOPS (one row per analysed store, per user)
create table if not exists public.shops (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  domain text not null,
  name text not null,
  url text not null,
  total_listings integer not null default 0,
  avg_price numeric(10, 2) not null default 0,
  opportunity_score integer not null default 0,
  analysed_at timestamptz not null default now(),
  unique (user_id, domain)
);

-- 2. PRODUCTS (live Shopify products, per user)
-- NOTE: no rating / sales / revenue columns — Shopify's public endpoint
-- does not expose them, so they are not stored or shown anywhere.
create table if not exists public.products (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  shop_id text not null,
  shop_domain text not null,
  title text not null,
  handle text not null default '',
  vendor text not null default '',
  product_type text not null default '',
  price numeric(10, 2) not null default 0,
  compare_at_price numeric(10, 2),
  tags text[] not null default '{}',
  image_urls text[] not null default '{}',
  variants jsonb not null default '[]',
  analysed_at timestamptz not null default now()
);

-- 3. SAVED ITEMS (bookmarks: a shop or a product, per user)
create table if not exists public.saved_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  item_type text not null check (item_type in ('shop', 'product')),
  item_id text not null,
  created_at timestamptz not null default now(),
  unique (user_id, item_type, item_id)
);

-- 4. KEYWORD SNAPSHOTS (Step 3 — 24h trend comparison, per user)
-- One row per keyword-research run. The app stores ONLY what the backend
-- actually returned (related keywords, monthly search volume / CPC when
-- DataForSEO is configured, new listings in last 24h). There are NO
-- sales_last_24h / views_last_24h columns on purpose: no official API
-- publishes per-keyword 24h sales or views, so the app must not store
-- or show them as fact. Comparing two snapshots of the same keyword
-- (same marketplace, different days) is how trends are seen.
create table if not exists public.keyword_snapshots (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  keyword text not null,
  marketplace text not null default 'All Marketplaces',
  related_keywords text[] not null default '{}',
  search_volume_monthly integer,
  cpc numeric(10, 2),
  competition_index numeric(5, 2),
  new_listings_last_24h jsonb not null default '{}',
  created_at timestamptz not null default now()
);

-- 5. PRODUCT SNAPSHOTS (Step 3 — 24h change tracking, per user)
-- One row per analysed shop/product set, taken on every Analyzer run.
-- The Trending screen compares the latest snapshot with the snapshot
-- ~24h earlier for the same shop + marketplace and shows the REAL
-- measured change: listing count, avg price, review count, in-stock
-- count. No sales/views columns: no API publishes them, and this app
-- measures change itself instead of inventing them.
create table if not exists public.product_snapshots (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  shop_id text not null,
  shop_name text not null default '',
  marketplace text not null default 'Shopify',
  listing_count integer not null default 0,
  avg_price numeric(10, 2) not null default 0,
  review_count integer,
  in_stock_count integer not null default 0,
  search_volume_monthly integer,
  created_at timestamptz not null default now()
);

-- 6. ROW LEVEL SECURITY — user-owned rows only
alter table public.shops enable row level security;
alter table public.products enable row level security;
alter table public.saved_items enable row level security;
alter table public.keyword_snapshots enable row level security;
alter table public.product_snapshots enable row level security;

-- Shops: users manage only their own rows.
create policy "Users manage own shops"
  on public.shops for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Products: users manage only their own rows.
create policy "Users manage own products"
  on public.products for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Saved items: users manage only their own rows.
create policy "Users manage own saved items"
  on public.saved_items for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Keyword snapshots: users manage only their own rows.
create policy "Users manage own keyword snapshots"
  on public.keyword_snapshots for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Product snapshots: users manage only their own rows.
create policy "Users manage own product snapshots"
  on public.product_snapshots for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
