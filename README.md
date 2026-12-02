# Shop Scraper App — 4-marketplace analyzer (Step 1 + Step 2 + Step 3)

A clean Flutter app that analyzes **real storefronts on Shopify, Etsy, eBay
and Amazon**, using official APIs only. No demo data, no invented ratings,
sales or revenue — if a number is shown, it came from a live API or it is a
score / change computed from live data (formulas below).

## What it does

- Paste any store URL — Shopify, Etsy shop, eBay seller
  (`ebay.com/usr/<name>`) or Amazon store — and fetch its **live** catalog:
  title, price, variants (size / SKU / availability where the API returns
  them), images, tags, vendor, category, created date.
- Shopify: public `/products.json` (no key, paginates `limit=250&page=N`,
  up to 5 pages). Etsy: Open API v3. eBay: Browse API. Amazon: Rainforest API.
- Product search across all four marketplaces via the backend, with a
  per-provider status (live / credentials_required / error).
- Competitor analysis: baseline shop vs 3–5 same-category shops on the same
  marketplace (price, listing count, rating/review count where the API
  returns them — otherwise "—").
- Trending Keywords: per-platform tabs (Etsy / Amazon / eBay / Shopify),
  live related keywords, monthly search volume / CPC (DataForSEO, when
  configured), new listings in the last 24h, and the real 24h change
  measured from the app's own snapshots (see below).
- Shop summary + product grid/list with search, price filter and sorting.
- Product detail screen with variants table, discount and a real-data
  opportunity score.
- Save shops / products locally and to Supabase (per-user, see below).
- Auth with Supabase email/password (clear error messages, session
  persistence). Works without an account too, in local-only mode
  (nothing is synced).
- Dark theme (black `#000000`, card `#171717`, green `#00A878`, lime `#B7F34A`)
  with a light-theme toggle. Desktop sidebar at width >= 900px, mobile bottom nav.

## What it does NOT do (deliberately)

- **No fake data.** There is no `demo_data.dart`. If the live fetch fails you get
  a clear error / offline state, never invented products.
- **No invented metrics.** A field an API does not return (e.g. Etsy rating,
  Shopify sales) is shown as "—", never as 4.8 or a made-up sales count.
- **No per-keyword 24h sales/views as fact.** No official API publishes them
  (see "Trending — 24h change" below). The app measures change itself instead.

## API keys — what works without keys, what needs which key

| Marketplace | Works without a key? | Key (backend/.env only) | Where to get it |
|---|---|---|---|
| Shopify | Yes — public `/products.json` | none | — |
| Etsy | No | `ETSY_API_KEY` | https://www.etsy.com/developers — create an app, copy its keystring |
| eBay | No | `EBAY_CLIENT_ID` + `EBAY_CLIENT_SECRET` (+ `EBAY_MARKETPLACE_ID=EBAY_US`) | https://developer.ebay.com — create an app keyset |
| Amazon | No | `RAINFOREST_API_KEY` | https://www.rainforestapi.com — sign up, copy the API key |
| Keywords volume/CPC | Partially (autocomplete works) | `DATAFORSEO_LOGIN` + `DATAFORSEO_PASSWORD` | https://dataforseo.com — account login + password |
| Backend auth | — | `BACKEND_API_TOKEN` (you generate it) | `node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"` |

PA-API 5.0 is out of scope (needs signed requests + an Amazon Associates
account with sales history). A marketplace without its key returns status
`credentials_required` and names the exact env var — it never returns fake
products.

## Trending — 24h change (tracked by this app, not by an API)

No marketplace API publishes per-keyword 24h sales or views, so the app
does not pretend one does. Instead, every Analyzer run and every Keyword
research run stores a timestamped snapshot in Supabase, in the user's own
rows (`product_snapshots` / `keyword_snapshots`, RLS `auth.uid()`):

- Product snapshot: listing count, avg price, review count, in-stock count.
- Keyword snapshot: related keywords, monthly search volume, CPC,
  competition, new listings in the last 24h.

The Trending screen compares the latest snapshot with the snapshot ~24h
earlier for the same keyword + platform (or shop + platform) and shows the
**real measured 24h change**: new listings, review-count change, price
change, in-stock change, search-volume change — labelled
"24h change (tracked by this app)". On the first run there is no earlier
snapshot, so it says **"collecting — check again after 24h"** instead of
inventing a change. Snapshots need sign-in (local-only mode stores none).

## Opportunity score — formula (real data only)

Shop score, 0–100 (see `lib/core/utils/opportunity_score.dart`):

| Component | Max | Input (all from live data) |
|---|---|---|
| In-stock share | 40 | in-stock variants / all variants |
| Variant breadth | 20 | avg variants per product, capped at 10 |
| Listing count | 20 | products fetched, capped at 50 |
| Average discount | 20 | mean discount vs compare-at price, capped at 30% |

Product score, 0–100: in-stock share 50 + discount vs compare-at 30 (capped at
30%) + variant count 20 (capped at 10 variants). A product with no compare-at
price simply scores 0 on the discount part — the app never invents a discount.

## Setup

### 1. Flutter

```bash
flutter pub get
```

> The platform folders shipped here are minimal (`web/`, `android/`). If
> `flutter run` complains about a missing platform file, run
> `flutter create --platforms=web,android .` in this folder — it regenerates
> platform scaffolding and does not touch `lib/`.

### 2. Supabase (optional but recommended for saving/sync)

1. Create a project at https://supabase.com (free tier is enough).
2. In the Supabase SQL Editor, run `supabase_schema.sql` from this repo root.
   It creates `shops`, `products`, `saved_items`, `keyword_snapshots` and
   `product_snapshots` with Row Level Security scoped to `auth.uid()` —
   every user only reads/writes their own rows. Re-run the file if you
   already ran the Step 1 version — the new tables are `create table if
   not exists`, so existing data is untouched.
3. Copy your project URL and anon key from Settings → API.

### 3. Backend (required for Etsy / eBay / Amazon / Keywords / Competitors)

The Node backend (`backend/`, built-in `node:http` only, no npm dependencies)
proxies all four marketplaces, adds a 5-minute cache and an IP rate limit,
and requires a Bearer token. Shopify direct mode (Flutter → Shopify) still
works without it — everything else goes through it.

```bash
cd backend
cp .env.example .env   # fill in BACKEND_API_TOKEN + ALLOWED_ORIGINS
                       # + any marketplace keys from the table above
node server.js          # listens on http://localhost:8000
```

Endpoints (Bearer token required except `/health`):
`GET /api/v1/health`, `GET /api/v1/products/search?q=&marketplace=`,
`GET /api/v1/shops/analyze?url=&marketplace=`,
`GET /api/v1/keywords/research?q=&marketplace=`,
`GET /api/v1/competitors?shop_url=&marketplace=&query=`,
`GET /api/v1/etsy/listings/:id/images`.

## Run

```bash
# Web — Supabase + backend values are passed with --dart-define, never hardcoded.
flutter run -d web-server --web-port=8080 --web-hostname=localhost \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR-ANON-KEY \
  --dart-define=BACKEND_URL=http://localhost:8000/api/v1 \
  --dart-define=BACKEND_API_TOKEN=YOUR-BACKEND-TOKEN

# Android (device / emulator connected)
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR-ANON-KEY
```

All four `--dart-define` values are optional:

- Without `SUPABASE_URL` / `SUPABASE_ANON_KEY` the app runs local-only and you
  can enter them later in Settings (stored on-device in SharedPreferences).
- Without `BACKEND_URL` / `BACKEND_API_TOKEN` the app fetches Shopify directly.
  With them, it goes through your backend (which also needs the same token in
  its `.env`).

## Test it

1. Run the app, open **Shop Analyzer**.
2. Paste `https://www.allbirds.com` and tap **Analyze** (or tap the Allbirds
   preset chip). Verified 2026-12-02: live products such as "Women's Recycled
   Tee - Logo" ($22.00, compare-at $25.00) and "Women's Wool Runner Mizzles"
   ($109.00, compare-at $125.00), with sizes, availability, SKUs and images.
3. Try a non-Shopify URL (e.g. `https://example.com`) — you should get a clear
   error, not fake products. Try with no internet — same: error state, no demo data.
4. With the backend running and no marketplace keys: open **Research**, type
   `leather wallet`, tap Search — Shopify returns live products, Etsy/eBay/
   Amazon show `credentials_required` with the exact key to add.
5. Open **Trending**, pick a platform tab, research a keyword — the first
   run says "collecting — check again after 24h" (no earlier snapshot yet);
   research the same keyword again tomorrow and the real 24h change appears.

## Step 3 — built (this version)

Etsy (API v3), eBay (Browse API), Amazon (Rainforest) providers, competitor
analysis, keyword research and 24h snapshot tracking are all in this
version. The provider registry (`lib/services/providers/`) holds all four
marketplaces; a new one is added by implementing `MarketplaceProvider`
against the backend and registering it with `MarketplaceRegistry.register()`.

## Tests

```bash
flutter test
```

Covers: `products.json` parsing (incl. tags as a comma string and missing
compare-at price), backend common-shape parsing (Etsy null rating, Amazon
real rating, variant fallback), the opportunity-score formula, Shopify URL
normalisation / detection + marketplace detection, and one widget test for
the product card. (Note: these were written without a Flutter toolchain on
the build machine, so run them on your PC and treat the first green run as
the real verification.)

Backend smoke checks (runnable with Node only — see below):

```bash
cd backend
node --check server.js && node --check utils/httpClient.js \
  && node --check services/shopifyService.js && node --check services/etsyService.js \
  && node --check services/ebayService.js && node --check services/amazonService.js \
  && node --check services/keywordService.js
```

## Security notes (Step 2, kept)

- No secret is hardcoded anywhere in `lib/` or `backend/` (search the code for
  `sb_publishable`, API keys or tokens — you will not find one). Secrets come
  from `--dart-define` or `backend/.env`, and `.env` is git-ignored.
- Supabase RLS: every policy is `auth.uid() = user_id`. There is no
  `USING (true)` policy anywhere.
- Backend: every `/api/v1` endpoint except `/health` requires
  `Authorization: Bearer <BACKEND_API_TOKEN>`. CORS is an allow-list from
  `ALLOWED_ORIGINS` (default `http://localhost:8080`), never `*`. IP rate limit:
  60 requests/minute.
- Marketplace API keys live only in `backend/.env` — Flutter never sees them.

## Project layout

```text
lib/
  main.dart                 Entry point; Supabase init in background, never blocks UI
  app.dart                  MaterialApp, routes, theme toggle
  core/                     config (dart-define only), colors, theme, routes, utils
  models/                   shop.dart, product.dart (incl. ProductVariant)
  services/                 shopify_service.dart, backend_client.dart,
                            supabase_service.dart, settings_service.dart, saved_service.dart,
                            providers/ (registry + backend providers)
  features/                 splash, auth, dashboard, shop_analyzer,
                            product_research, product_details, saved, settings,
                            competitor_analysis, keyword_research
  shared/                   main_shell.dart (responsive nav), widgets
backend/                    Node gateway: server.js, .env.example, package.json,
                            utils/httpClient.js,
                            services/ shopifyService, etsyService, ebayService,
                            amazonService, keywordService
test/                       parsing, backend parsing, opportunity score, URL utils, widget test
supabase_schema.sql         Tables (incl. keyword/product snapshots) + auth.uid()-scoped RLS
```
