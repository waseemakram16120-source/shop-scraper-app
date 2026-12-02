// Amazon — Rainforest API (official API only, never HTML scraping).
// Key: RAINFOREST_API_KEY in backend/.env.
// GET https://api.rainforestapi.com/request?api_key=...&type=search
//     &amazon_domain=amazon.com&search_term=...&page=
// Rainforest returns real rating + ratings_total for products — those ARE
// included (rating/reviewCount). It does NOT return sales or views; those
// stay null, never invented.
//
// PA-API 5.0 is deliberately OUT OF SCOPE: it needs signed requests and an
// Amazon Associates account with sales history. Do not attempt it here.

import { cache, fetchJson, isConfigured, stripHtml } from '../utils/httpClient.js';

const BASE = 'https://api.rainforestapi.com/request';

export function isAmazonConfigured() {
  return isConfigured(process.env.RAINFOREST_API_KEY);
}

function normalizeResult(raw) {
  const price = raw.price || {};
  const priceValue = typeof price.value === 'number' ? price.value : parseFloat(price.raw || price.value) || 0;
  return {
    id: `amazon_${raw.asin}`,
    listingId: String(raw.asin || ''),
    marketplace: 'Amazon',
    title: raw.title || 'Untitled Amazon product',
    handle: String(raw.asin || ''),
    vendor: raw.brand || '',
    brand: raw.brand || '',
    category: raw.category || 'Amazon',
    description: stripHtml(raw.description || ''),
    tags: [],
    imageUrls: raw.image ? [raw.image] : [],
    price: priceValue,
    originalPrice: null,
    currency: price.currency || 'USD',
    rating: typeof raw.rating === 'number' ? raw.rating : raw.rating ? parseFloat(raw.rating) : null,
    reviewCount: typeof raw.ratings_total === 'number' ? raw.ratings_total : raw.ratings_total ? parseInt(raw.ratings_total, 10) : null,
    stockStatus: raw.is_prime ? 'In Stock' : 'Available',
    createdAt: null, // Rainforest search does not return a listing date.
    updatedAt: null,
    productUrl: raw.link || `https://www.amazon.com/dp/${raw.asin}`,
    variants: [],
    bestSellerRank: raw.best_seller_rank ?? null,
    isLiveData: true,
  };
}

async function rainforestSearch(searchTerm, { page = 1 } = {}) {
  const url = `${BASE}?api_key=${encodeURIComponent(process.env.RAINFOREST_API_KEY)}&type=search&amazon_domain=amazon.com&search_term=${encodeURIComponent(searchTerm)}&page=${page}`;
  const data = await fetchJson(url);
  if (data.request_info?.success === false) {
    throw new Error(`Rainforest API error: ${data.request_info?.message || 'request failed'}`);
  }
  const results = Array.isArray(data.search_results) ? data.search_results : [];
  return { total: results.length, results: results.map(normalizeResult), pagination: data.pagination || null };
}

export async function searchAmazonProducts(query, { page = 1, limit = 20 } = {}) {
  if (!isAmazonConfigured()) {
    return { marketplace: 'Amazon', status: 'credentials_required', error: 'RAINFOREST_API_KEY is not set in backend/.env', products: [] };
  }
  const { results } = await rainforestSearch(query, { page });
  return { marketplace: 'Amazon', status: 'live', total: results.length, page, limit, products: results.slice(0, limit) };
}

export async function analyzeAmazonShop(shopUrlOrName) {
  if (!isAmazonConfigured()) {
    return { marketplace: 'Amazon', status: 'credentials_required', error: 'RAINFOREST_API_KEY is not set in backend/.env', products: [] };
  }
  const cacheKey = `amazon:shop:${shopUrlOrName}`;
  const cached = cache.get(cacheKey);
  if (cached) return cached;

  // Accept amazon.com/shops/<name>, amazon.com/stores/<slug>, or a bare name.
  const m = String(shopUrlOrName).match(/amazon\.[a-z.]+\/(?:shops|stores|store)\/([^/?#]+)/i);
  const name = m ? decodeURIComponent(m[1]).replace(/[-+]/g, ' ') : String(shopUrlOrName).trim();
  const { results } = await rainforestSearch(name, { page: 1 });
  if (results.length === 0) {
    throw new Error(`No live Amazon results found for "${name}" via Rainforest — Amazon storefronts are not directly searchable; try a product keyword from that store instead.`);
  }
  const result = {
    marketplace: 'Amazon',
    status: 'live',
    shop: {
      id: `amazon_${name.toLowerCase().replace(/\s+/g, '_')}`,
      name,
      marketplace: 'Amazon',
      url: String(shopUrlOrName).startsWith('http') ? String(shopUrlOrName) : `https://www.amazon.com/s?k=${encodeURIComponent(name)}`,
      logoUrl: results[0]?.imageUrls[0] || '',
      description: `Amazon search results for "${name}" (Rainforest API). Amazon does not expose a storefront product list via API.`,
      totalListings: results.length,
      avgPrice: Number((results.reduce((a, p) => a + p.price, 0) / results.length).toFixed(2)),
      currency: 'USD',
      rating: null,
      reviewCount: null,
      totalSales: null,
      monthlyRevenueEst: null,
      isLiveData: true,
    },
    products: results,
  };
  cache.set(cacheKey, result, 5 * 60 * 1000);
  return result;
}
