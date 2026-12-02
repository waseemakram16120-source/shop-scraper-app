// Shop Scraper backend — Step 3: all four marketplaces via official APIs.
// Built-in node:http only. No npm dependencies, no framework.
//
// SECURITY (Step 2, kept):
//  - Every /api/v1 endpoint EXCEPT /health requires
//    `Authorization: Bearer <BACKEND_API_TOKEN>` (from .env).
//    Without a token configured, protected endpoints return 503.
//  - CORS is an allow-list from ALLOWED_ORIGINS (comma-separated),
//    default http://localhost:8080. Never `*`.
//  - IP rate limit: 60 requests / minute. 5-minute in-memory cache.
//  - Marketplace API keys live ONLY in backend/.env (git-ignored).
//    They are never sent to Flutter and never logged.
//
// PROVIDERS (Step 3):
//  - Shopify: public /products.json, no key (live).
//  - Etsy: Open API v3, ETSY_API_KEY. Missing key -> status
//    'credentials_required', never fake products.
//  - eBay: Browse API, OAuth client-credentials (EBAY_CLIENT_ID/SECRET).
//  - Amazon: Rainforest API, RAINFOREST_API_KEY. PA-API 5.0 is out of scope.
//  - Keywords: Google Suggest (no key) + DataForSEO (optional, monthly
//    search volume / CPC only). No API publishes per-keyword 24h sales or
//    views — the keyword endpoint returns null for those, always.
//
// Endpoints (all GET, Bearer token except /health):
//  /api/v1/health
//  /api/v1/products/search?q=&marketplace=&page=&limit=
//  /api/v1/shops/analyze?url=&marketplace=
//  /api/v1/keywords/research?q=&marketplace=
//  /api/v1/competitors?shop_url=&marketplace=&query=
//  /api/v1/etsy/listings/:listingId/images
//  /api/v1/etsy/listings/:listingId/images/:listingImageId
//
// Run:  cp .env.example .env   (fill in BACKEND_API_TOKEN + any keys)
//       node server.js          (listens on PORT, default 8000)

import http from 'node:http';
import { URL } from 'node:url';
import { checkRateLimit, loadEnv } from './utils/httpClient.js';
import { fetchShopifyStoreProducts, searchShopifyProducts } from './services/shopifyService.js';
import {
  analyzeEtsyShop,
  getEtsyListingImage,
  getEtsyListingImages,
  isEtsyConfigured,
  searchEtsyProducts,
} from './services/etsyService.js';
import { analyzeEbayShop, isEbayConfigured, searchEbayProducts } from './services/ebayService.js';
import { analyzeAmazonShop, isAmazonConfigured, searchAmazonProducts } from './services/amazonService.js';
import { isKeywordProviderConfigured, researchKeyword } from './services/keywordService.js';

loadEnv();

const PORT = Number(process.env.PORT || 8000);
const BACKEND_API_TOKEN = (process.env.BACKEND_API_TOKEN || '').trim();
const ALLOWED_ORIGINS = (process.env.ALLOWED_ORIGINS || 'http://localhost:8080')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);

function corsHeaders(req) {
  const origin = req.headers.origin || '';
  if (origin && ALLOWED_ORIGINS.includes(origin)) {
    return {
      'Access-Control-Allow-Origin': origin,
      Vary: 'Origin',
      'Access-Control-Allow-Methods': 'GET, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    };
  }
  return { Vary: 'Origin' };
}

function sendJson(res, req, status, payload) {
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    ...corsHeaders(req),
  });
  res.end(JSON.stringify(payload, null, 2));
}

function requireAuth(req, res) {
  if (!BACKEND_API_TOKEN) {
    sendJson(res, req, 503, {
      error: 'Backend token is not configured. Set BACKEND_API_TOKEN in backend/.env and restart.',
    });
    return false;
  }
  const auth = req.headers.authorization || '';
  if (auth !== `Bearer ${BACKEND_API_TOKEN}`) {
    sendJson(res, req, 401, { error: 'Missing or invalid Bearer token.' });
    return false;
  }
  return true;
}

function detectMarketplace(urlOrInput, fallback = '') {
  const s = String(urlOrInput || '').toLowerCase();
  if (s.includes('etsy.com')) return 'Etsy';
  if (s.includes('amazon.') || s.includes('amzn.')) return 'Amazon';
  if (s.includes('ebay.')) return 'eBay';
  if (s.includes('shopify') || s.includes('.com') || s.includes('.co') || s.includes('.store')) return 'Shopify';
  return fallback || 'Shopify';
}

function providerStatus() {
  return {
    shopify: 'live (public /products.json, no key)',
    etsy: isEtsyConfigured() ? 'live' : 'credentials_required (ETSY_API_KEY)',
    ebay: isEbayConfigured() ? 'live' : 'credentials_required (EBAY_CLIENT_ID, EBAY_CLIENT_SECRET)',
    amazon: isAmazonConfigured() ? 'live' : 'credentials_required (RAINFOREST_API_KEY)',
    keywords: isKeywordProviderConfigured()
      ? 'live (DataForSEO + Autocomplete)'
      : 'partial_live (live Autocomplete; DataForSEO credentials optional for volume/CPC)',
  };
}

const server = http.createServer(async (req, res) => {
  if (req.method === 'OPTIONS') {
    res.writeHead(204, corsHeaders(req));
    res.end();
    return;
  }

  const ip = req.socket.remoteAddress || 'unknown';
  const rl = checkRateLimit(ip);
  if (!rl.allowed) {
    sendJson(res, req, 429, { error: 'Rate limit exceeded (60/min). Please retry shortly.' });
    return;
  }

  const reqUrl = new URL(req.url, `http://localhost:${PORT}`);
  const pathname = reqUrl.pathname;
  const start = Date.now();

  try {
    // 1. Health & provider status (no auth).
    if (pathname === '/api/v1/health' && req.method === 'GET') {
      sendJson(res, req, 200, {
        status: 'ok',
        service: 'ShopScraper Marketplace API Gateway',
        providers: providerStatus(),
        authConfigured: BACKEND_API_TOKEN.length > 0,
        allowedOrigins: ALLOWED_ORIGINS,
        timestamp: new Date().toISOString(),
      });
      return;
    }

    // All remaining endpoints need auth.
    if (!requireAuth(req, res)) return;

    // 2. Product search — fan-out to configured providers.
    if (pathname === '/api/v1/products/search' && req.method === 'GET') {
      const q = (reqUrl.searchParams.get('q') || '').trim();
      const marketplace = (reqUrl.searchParams.get('marketplace') || 'All Marketplaces').trim();
      const page = Math.max(1, parseInt(reqUrl.searchParams.get('page') || '1', 10));
      const limit = Math.min(50, Math.max(1, parseInt(reqUrl.searchParams.get('limit') || '20', 10)));
      const minPrice = parseFloat(reqUrl.searchParams.get('minPrice') || '0');
      const maxPrice = parseFloat(reqUrl.searchParams.get('maxPrice') || '999999');
      const sort = reqUrl.searchParams.get('sort') || 'relevance';

      const targets =
        marketplace === 'All Marketplaces' || marketplace === 'All'
          ? ['Shopify', 'Etsy', 'eBay', 'Amazon']
          : [marketplace];

      const results = await Promise.all(
        targets.map(async (m) => {
          try {
            if (m.toLowerCase() === 'shopify') return await searchShopifyProducts(q, { page, limit });
            if (m.toLowerCase() === 'etsy') return await searchEtsyProducts(q, { page, limit });
            if (m.toLowerCase() === 'ebay') return await searchEbayProducts(q, { page, limit });
            if (m.toLowerCase() === 'amazon') return await searchAmazonProducts(q, { page, limit });
            return { marketplace: m, status: 'unsupported', products: [] };
          } catch (err) {
            return { marketplace: m, status: 'error', error: err.message, products: [] };
          }
        }),
      );

      let products = results.flatMap((r) => r.products || []);
      products = products.filter((p) => (p.price ?? 0) >= minPrice && (p.price ?? 0) <= maxPrice);
      if (sort === 'price_asc') products.sort((a, b) => a.price - b.price);
      if (sort === 'price_desc') products.sort((a, b) => b.price - a.price);

      const providerStatuses = results.map((r) => ({
        marketplace: r.marketplace,
        status: r.status,
        count: (r.products || []).length,
        error: r.error || null,
      }));
      console.log(`[Products] q="${q}" m="${marketplace}" -> ${products.length} live items (${Date.now() - start}ms)`);
      sendJson(res, req, 200, { query: q, marketplace, page, limit, total: products.length, providerStatuses, products });
      return;
    }

    // 3. Keyword research.
    if (pathname === '/api/v1/keywords/research' && req.method === 'GET') {
      const q = (reqUrl.searchParams.get('q') || '').trim();
      const marketplace = (reqUrl.searchParams.get('marketplace') || 'All Marketplaces').trim();
      if (!q) {
        sendJson(res, req, 400, { error: 'Query parameter "q" is required.' });
        return;
      }
      const data = await researchKeyword(q, {
        marketplace,
        etsySearch: searchEtsyProducts,
        ebaySearch: searchEbayProducts,
      });
      console.log(`[Keywords] q="${q}" -> ${data.relatedKeywords.length} live related (${Date.now() - start}ms)`);
      sendJson(res, req, 200, data);
      return;
    }

    // 4. Shop analyzer — dispatch by detected marketplace.
    if (pathname === '/api/v1/shops/analyze' && req.method === 'GET') {
      const targetUrl = (reqUrl.searchParams.get('url') || '').trim();
      const explicitMarketplace = (reqUrl.searchParams.get('marketplace') || '').trim();
      if (!targetUrl) {
        sendJson(res, req, 400, { error: 'Query parameter "url" is required.' });
        return;
      }
      const detected = detectMarketplace(targetUrl, explicitMarketplace);
      let payload;
      if (detected === 'Shopify') {
        const shopRes = await fetchShopifyStoreProducts(targetUrl, { limit: 50, page: 1 });
        payload = { marketplace: 'Shopify', status: 'live', ...shopRes };
      } else if (detected === 'Etsy') {
        payload = await analyzeEtsyShop(targetUrl);
      } else if (detected === 'eBay') {
        payload = await analyzeEbayShop(targetUrl);
      } else if (detected === 'Amazon') {
        payload = await analyzeAmazonShop(targetUrl);
      } else {
        sendJson(res, req, 400, { error: `Unsupported marketplace: ${detected}` });
        return;
      }
      console.log(`[ShopAnalyze] url="${targetUrl}" platform=${detected} status=${payload.status} (${Date.now() - start}ms)`);
      sendJson(res, req, 200, payload);
      return;
    }

    // 5. Competitor comparison — baseline shop vs same-category shops
    // from the same provider. Fields an API does not return stay null.
    if (pathname === '/api/v1/competitors' && req.method === 'GET') {
      const shopUrl = (reqUrl.searchParams.get('shop_url') || '').trim();
      const marketplace = (reqUrl.searchParams.get('marketplace') || '').trim();
      const query = (reqUrl.searchParams.get('query') || '').trim();
      if (!shopUrl && !query) {
        sendJson(res, req, 400, { error: 'Query parameter "shop_url" or "query" is required.' });
        return;
      }
      const detected = shopUrl ? detectMarketplace(shopUrl, marketplace) : marketplace || 'Shopify';
      let baseline = null;
      let searchQuery = query;
      if (shopUrl) {
        const analysed =
          detected === 'Shopify'
            ? { status: 'live', ...(await fetchShopifyStoreProducts(shopUrl, { limit: 50, page: 1 })) }
            : detected === 'Etsy'
              ? await analyzeEtsyShop(shopUrl)
              : detected === 'eBay'
                ? await analyzeEbayShop(shopUrl)
                : await analyzeAmazonShop(shopUrl);
        if (analysed.status !== 'live') {
          sendJson(res, req, 200, { marketplace: detected, status: analysed.status, error: analysed.error || null, baseline: null, competitors: [] });
          return;
        }
        baseline = analysed.shop;
        const first = (analysed.products || [])[0];
        searchQuery = query || first?.category || first?.tags?.[0] || first?.title || '';
      }
      if (!searchQuery) {
        sendJson(res, req, 400, { error: 'Could not derive a comparison keyword from this shop. Pass query= as well.' });
        return;
      }
      const search =
        detected === 'Shopify'
          ? await searchShopifyProducts(searchQuery, { page: 1, limit: 50 })
          : detected === 'Etsy'
            ? await searchEtsyProducts(searchQuery, { page: 1, limit: 50 })
            : detected === 'eBay'
              ? await searchEbayProducts(searchQuery, { page: 1, limit: 50 })
              : await searchAmazonProducts(searchQuery, { page: 1, limit: 50 });
      if (search.status !== 'live') {
        sendJson(res, req, 200, { marketplace: detected, status: search.status, error: search.error || null, baseline, competitors: [] });
        return;
      }
      // Group search results by shop/vendor, excluding the baseline shop.
      const byShop = new Map();
      for (const p of search.products || []) {
        const key = (p.vendor || p.shopName || p.brand || 'Unknown').toString();
        if (baseline && key.toLowerCase() === String(baseline.name).toLowerCase()) continue;
        if (!byShop.has(key)) byShop.set(key, []);
        byShop.get(key).push(p);
      }
      const baselineAvg = baseline?.avgPrice ?? null;
      const competitors = [...byShop.entries()]
        .map(([name, items]) => {
          const avgPrice = Number((items.reduce((a, p) => a + (p.price || 0), 0) / items.length).toFixed(2));
          const rated = items.filter((p) => typeof p.rating === 'number');
          const reviewed = items.filter((p) => typeof p.reviewCount === 'number');
          return {
            name,
            marketplace: detected,
            url: items[0]?.productUrl || '',
            listingCount: items.length,
            avgPrice,
            rating: rated.length > 0 ? Number((rated.reduce((a, p) => a + p.rating, 0) / rated.length).toFixed(2)) : null,
            reviewCount: reviewed.length > 0 ? reviewed.reduce((a, p) => a + p.reviewCount, 0) : null,
            priceAdvantagePct:
              baselineAvg != null && avgPrice > 0
                ? Number((((baselineAvg - avgPrice) / avgPrice) * 100).toFixed(1))
                : null,
          };
        })
        .sort((a, b) => b.listingCount - a.listingCount)
        .slice(0, 5);
      sendJson(res, req, 200, { marketplace: detected, status: 'live', query: searchQuery, baseline, competitors });
      return;
    }

    // 6. Official Etsy listing images (proxy).
    const singleImgMatch = pathname.match(/^\/api\/v1\/etsy\/listings\/(\d+)\/images\/(\d+)$/);
    if (singleImgMatch && req.method === 'GET') {
      sendJson(res, req, 200, await getEtsyListingImage(singleImgMatch[1], singleImgMatch[2]));
      return;
    }
    const allImgsMatch = pathname.match(/^\/api\/v1\/etsy\/listings\/(\d+)\/images$/);
    if (allImgsMatch && req.method === 'GET') {
      sendJson(res, req, 200, await getEtsyListingImages(allImgsMatch[1]));
      return;
    }

    sendJson(res, req, 404, {
      error: 'Endpoint not found. Use /api/v1/health, /api/v1/products/search, /api/v1/keywords/research, /api/v1/shops/analyze, /api/v1/competitors, or /api/v1/etsy/listings/{listing_id}/images.',
    });
  } catch (err) {
    console.error(`[API Error] ${pathname}:`, err.message);
    sendJson(res, req, 502, { error: err.message || 'Upstream marketplace API failure' });
  }
});

server.listen(PORT, () => {
  console.log(`ShopScraper Backend API listening on http://localhost:${PORT}/api/v1`);
  console.log(`Providers: ${JSON.stringify(providerStatus())}`);
  console.log(`Auth: ${BACKEND_API_TOKEN ? 'token configured' : 'NO TOKEN — protected endpoints will return 503 until BACKEND_API_TOKEN is set in .env'}`);
  console.log(`CORS allow-list: ${ALLOWED_ORIGINS.join(', ')}`);
});
