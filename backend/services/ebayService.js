// eBay — Browse API (official API only, never HTML scraping).
// Auth: OAuth client-credentials grant, POST
// https://api.ebay.com/identity/v1/oauth2/token with Basic
// base64(client_id:secret), scope `api_scope`. The access token is cached
// until expiry - 120s. Marketplace: X-EBAY-C-MARKETPLACE-ID, default EBAY_US.
// Docs: https://developer.ebay.com

import { cache, fetchJson, isConfigured } from '../utils/httpClient.js';

const TOKEN_URL = 'https://api.ebay.com/identity/v1/oauth2/token';
const BROWSE = 'https://api.ebay.com/buy/browse/v1';

export function isEbayConfigured() {
  return isConfigured(process.env.EBAY_CLIENT_ID) && isConfigured(process.env.EBAY_CLIENT_SECRET);
}

function marketplaceId() {
  return (process.env.EBAY_MARKETPLACE_ID || 'EBAY_US').trim();
}

let tokenCache = null; // { token, expiresAt }

async function getAccessToken() {
  if (tokenCache && tokenCache.expiresAt > Date.now()) return tokenCache.token;
  const basic = Buffer.from(`${process.env.EBAY_CLIENT_ID}:${process.env.EBAY_CLIENT_SECRET}`).toString('base64');
  const res = await fetch(TOKEN_URL, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
      Authorization: `Basic ${basic}`,
    },
    body: new URLSearchParams({
      grant_type: 'client_credentials',
      scope: 'https://api.ebay.com/oauth/api_scope',
    }),
  });
  if (!res.ok) {
    throw new Error(`eBay OAuth failed (HTTP ${res.status}) — check EBAY_CLIENT_ID / EBAY_CLIENT_SECRET in backend/.env`);
  }
  const data = await res.json();
  tokenCache = {
    token: data.access_token,
    expiresAt: Date.now() + Math.max(60, (Number(data.expires_in || 7200) - 120)) * 1000,
  };
  return tokenCache.token;
}

function normalizeItem(raw) {
  const price = raw.price || {};
  const seller = raw.seller || {};
  const categories = Array.isArray(raw.categories) ? raw.categories : [];
  const created = raw.itemCreationDate || null;
  return {
    id: `ebay_${raw.itemId}`,
    listingId: String(raw.itemId || ''),
    marketplace: 'eBay',
    title: raw.title || 'Untitled eBay item',
    handle: String(raw.itemId || ''),
    vendor: seller.username || '',
    brand: raw.brand || seller.username || '',
    category: categories[0]?.categoryName || 'eBay',
    description: (raw.shortDescription || raw.additionalImages ? '' : '') + (raw.condition || ''),
    tags: categories.map((c) => c.categoryName).filter(Boolean).slice(0, 13),
    imageUrls: raw.image?.imageUrl ? [raw.image.imageUrl] : [],
    price: parseFloat(price.value) || 0,
    originalPrice: null, // eBay Browse does not return a compare-at price.
    currency: price.currency || 'USD',
    rating: null, // eBay Browse does not return a product rating.
    reviewCount: null,
    stockStatus: raw.buyingOptions?.includes('FIXED_PRICE') ? 'In Stock' : 'Available',
    createdAt: created,
    updatedAt: null,
    productUrl: raw.itemWebUrl || '',
    variants: [],
    sellerFeedbackPercentage: seller.feedbackPercentage ? Number(seller.feedbackPercentage) : null,
    sellerFeedbackScore: seller.feedbackScore ? Number(seller.feedbackScore) : null,
    isLiveData: true,
  };
}

async function browseSearch({ q = '', filter = '', limit = 20, offset = 0 }) {
  const token = await getAccessToken();
  const params = new URLSearchParams({ limit: String(limit), offset: String(offset) });
  if (q) params.set('q', q);
  if (filter) params.set('filter', filter);
  const data = await fetchJson(`${BROWSE}/item_summary/search?${params}`, {
    headers: {
      Accept: 'application/json',
      Authorization: `Bearer ${token}`,
      'X-EBAY-C-MARKETPLACE-ID': marketplaceId(),
    },
  });
  const items = Array.isArray(data.itemSummaries) ? data.itemSummaries : [];
  return { total: Number(data.total || items.length), items: items.map(normalizeItem) };
}

export async function searchEbayProducts(query, { page = 1, limit = 20 } = {}) {
  if (!isEbayConfigured()) {
    return { marketplace: 'eBay', status: 'credentials_required', error: 'EBAY_CLIENT_ID / EBAY_CLIENT_SECRET are not set in backend/.env', products: [] };
  }
  const { total, items } = await browseSearch({ q: query, limit, offset: (page - 1) * limit });
  return { marketplace: 'eBay', status: 'live', total, page, limit, products: items };
}

export async function analyzeEbayShop(shopUrlOrSeller) {
  if (!isEbayConfigured()) {
    return { marketplace: 'eBay', status: 'credentials_required', error: 'EBAY_CLIENT_ID / EBAY_CLIENT_SECRET are not set in backend/.env', products: [] };
  }
  const cacheKey = `ebay:shop:${shopUrlOrSeller}`;
  const cached = cache.get(cacheKey);
  if (cached) return cached;

  // Accept https://www.ebay.com/usr/<seller>, /sch/<seller>, or a bare seller name.
  const m = String(shopUrlOrSeller).match(/ebay\.[a-z.]+\/(?:usr|sch)\/([^/?#]+)/i);
  const seller = m ? decodeURIComponent(m[1]) : String(shopUrlOrSeller).trim();
  if (!seller) throw new Error('Could not read an eBay seller name from that URL. Use https://www.ebay.com/usr/<seller-name>.');
  const { total, items } = await browseSearch({ filter: `sellers:{${seller}}`, limit: 50, offset: 0 });
  if (items.length === 0) {
    throw new Error(`No live eBay listings found for seller "${seller}" — check the seller name and that the Browse API can see their items.`);
  }
  const first = items[0];
  const result = {
    marketplace: 'eBay',
    status: 'live',
    shop: {
      id: `ebay_${seller}`,
      name: seller,
      marketplace: 'eBay',
      url: `https://www.ebay.com/usr/${seller}`,
      logoUrl: '',
      description: `eBay seller ${seller}`,
      totalListings: total,
      avgPrice: Number((items.reduce((a, p) => a + p.price, 0) / items.length).toFixed(2)),
      currency: first.currency || 'USD',
      rating: null,
      reviewCount: null,
      totalSales: null, // eBay Browse does not publish seller sales totals.
      monthlyRevenueEst: null,
      sellerFeedbackPercentage: first.sellerFeedbackPercentage ?? null,
      sellerFeedbackScore: first.sellerFeedbackScore ?? null,
      isLiveData: true,
    },
    products: items,
  };
  cache.set(cacheKey, result, 5 * 60 * 1000);
  return result;
}
