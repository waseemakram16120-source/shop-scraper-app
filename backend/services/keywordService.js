// Keyword intelligence — honest data only.
//
// 1. Google Suggest (no key): GET
//    https://suggestqueries.google.com/complete/search?client=firefox&q=...
//    Returns live related keywords. Always available.
// 2. DataForSEO (only when DATAFORSEO_LOGIN + DATAFORSEO_PASSWORD are set):
//    POST https://api.dataforseo.com/v3/keywords_data/google_ads/search_volume/live
//    with Basic login:password. Returns search_volume (monthly), CPC,
//    competition_index and monthly_searches. Those are MONTHLY figures —
//    never present them as 24h figures.
//
// WARNING — read before showing any "trending" number in the UI:
// No official marketplace API publishes per-keyword sales or views for the
// last 24 hours. This service therefore NEVER returns 24h sales or 24h
// views. The only 24h figures in this app are counts computed from live
// API responses: listings created in the last 24h (Etsy/eBay createdAt),
// which the Flutter screen labels exactly as that.

import { cache, fetchJson, isConfigured } from '../utils/httpClient.js';

export function isKeywordProviderConfigured() {
  return isConfigured(process.env.DATAFORSEO_LOGIN) && isConfigured(process.env.DATAFORSEO_PASSWORD);
}

function countNewIn24h(products) {
  const cutoff = Date.now() - 24 * 60 * 60 * 1000;
  let count = 0;
  for (const p of products || []) {
    if (!p.createdAt) continue;
    const t = Date.parse(p.createdAt);
    if (!Number.isNaN(t) && t >= cutoff) count += 1;
  }
  return count;
}

export async function researchKeyword(query, { marketplace = 'All Marketplaces', etsySearch, ebaySearch } = {}) {
  const q = String(query || '').trim();
  if (!q) throw new Error('Query parameter "q" is required.');
  const cacheKey = `keyword:${marketplace}:${q}`;
  const cached = cache.get(cacheKey);
  if (cached) return cached;

  // 1. Live related keywords — Google Suggest, no key needed.
  let relatedKeywords = [];
  try {
    const data = await fetchJson(
      `https://suggestqueries.google.com/complete/search?client=firefox&q=${encodeURIComponent(q)}`,
      {},
      { retries: 1, timeoutMs: 6000 },
    );
    if (Array.isArray(data) && Array.isArray(data[1])) {
      relatedKeywords = data[1].map((s) => ({ keyword: String(s), source: 'autocomplete' }));
    }
  } catch (_) {
    relatedKeywords = [];
  }

  // 2. DataForSEO search volume / CPC / competition — only when configured.
  let searchVolume = null;
  let cpc = null;
  let competitionIndex = null;
  let monthlySearches = null;
  let dataForSeoStatus = 'not_configured';
  if (isKeywordProviderConfigured()) {
    try {
      const basic = Buffer.from(`${process.env.DATAFORSEO_LOGIN}:${process.env.DATAFORSEO_PASSWORD}`).toString('base64');
      const data = await fetchJson(
        'https://api.dataforseo.com/v3/keywords_data/google_ads/search_volume/live',
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', Authorization: `Basic ${basic}` },
          body: JSON.stringify([{ keywords: [q], location_code: 2840, language_code: 'en' }]),
        },
        { timeoutMs: 15000 },
      );
      const task = Array.isArray(data.tasks) ? data.tasks[0] : null;
      const item = task && Array.isArray(task.result) ? task.result[0] : null;
      if (item) {
        searchVolume = item.search_volume ?? null;
        cpc = item.cpc ?? null;
        competitionIndex = item.competition_index ?? null;
        monthlySearches = Array.isArray(item.monthly_searches) ? item.monthly_searches : null;
        dataForSeoStatus = 'live';
      } else {
        dataForSeoStatus = 'error';
      }
    } catch (err) {
      dataForSeoStatus = 'error';
      console.warn(`[KeywordService] DataForSEO failed: ${err.message}`);
    }
  }

  // 3. New listings in the last 24h, per marketplace — counted from live
  // API responses only (Etsy/eBay return createdAt). Shopify/Amazon
  // responses do not carry a reliable listing date, so they report null.
  const newIn24h = {};
  if (marketplace === 'All Marketplaces' || marketplace === 'All' || marketplace === 'Etsy') {
    if (typeof etsySearch === 'function') {
      try {
        const r = await etsySearch(q, { page: 1, limit: 20 });
        newIn24h.Etsy = r.status === 'live' ? countNewIn24h(r.products) : null;
      } catch (_) {
        newIn24h.Etsy = null;
      }
    } else {
      newIn24h.Etsy = null;
    }
  }
  if (marketplace === 'All Marketplaces' || marketplace === 'All' || marketplace === 'eBay') {
    if (typeof ebaySearch === 'function') {
      try {
        const r = await ebaySearch(q, { page: 1, limit: 20 });
        newIn24h.eBay = r.status === 'live' ? countNewIn24h(r.products) : null;
      } catch (_) {
        newIn24h.eBay = null;
      }
    } else {
      newIn24h.eBay = null;
    }
  }
  if (marketplace === 'All Marketplaces' || marketplace === 'All' || marketplace === 'Shopify') {
    newIn24h.Shopify = null; // /products.json has created_at, but a search across stores is not a keyword listing count.
  }
  if (marketplace === 'All Marketplaces' || marketplace === 'All' || marketplace === 'Amazon') {
    newIn24h.Amazon = null; // Rainforest search results carry no listing date.
  }

  const result = {
    query: q,
    marketplace,
    relatedKeywords,
    // Monthly figures from DataForSEO — labelled monthly in the UI.
    searchVolumeMonthly: searchVolume,
    cpc,
    competitionIndex,
    monthlySearches,
    dataForSeoStatus,
    // Counts of listings created in the last 24h, per marketplace (null =
    // that provider cannot supply a listing date). NOT sales, NOT views.
    newListingsLast24h: newIn24h,
    salesLast24h: null, // No official API publishes this. Never fabricate it.
    viewsLast24h: null, // No official API publishes this. Never fabricate it.
    generatedAt: new Date().toISOString(),
  };
  cache.set(cacheKey, result, 5 * 60 * 1000);
  return result;
}
