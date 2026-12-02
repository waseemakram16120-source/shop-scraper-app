// Etsy — Open API v3 (official API only, never HTML scraping).
// Key: ETSY_API_KEY in backend/.env, sent as header `x-api-key`.
// Docs: https://www.etsy.com/developers
// When the key is missing every function returns status
// 'credentials_required' (never fake products).

import { cache, fetchJson, isConfigured, stripHtml } from '../utils/httpClient.js';

const BASE = 'https://api.etsy.com/v3';

export function isEtsyConfigured() {
  return isConfigured(process.env.ETSY_API_KEY);
}

function headers() {
  return { Accept: 'application/json', 'x-api-key': process.env.ETSY_API_KEY };
}

function normalizeListing(raw, shopName = '') {
  const price = raw.price || {};
  const amount = Number(price.amount ?? 0);
  const divisor = Number(price.divisor || 100);
  const images = Array.isArray(raw.images)
    ? raw.images
        .map((im) => im.url_fullxfull || im.url_570xN || im.url_170x135 || '')
        .filter((s) => typeof s === 'string' && s.startsWith('http'))
    : [];
  return {
    id: `etsy_${raw.listing_id}`,
    listingId: String(raw.listing_id),
    marketplace: 'Etsy',
    title: raw.title || 'Untitled Etsy listing',
    handle: String(raw.listing_id),
    vendor: shopName || raw.shop_name || '',
    brand: shopName || raw.shop_name || '',
    category: Array.isArray(raw.tags) && raw.tags.length > 0 ? raw.tags[0] : 'Etsy',
    description: stripHtml(raw.description || ''),
    tags: Array.isArray(raw.tags) ? raw.tags.slice(0, 13) : [],
    imageUrls: images,
    price: divisor > 0 ? amount / divisor : amount,
    originalPrice: null, // Etsy API does not return a compare-at price.
    currency: price.currency_code || 'USD',
    rating: null, // Etsy API v3 does not return a listing rating.
    reviewCount: null,
    stockStatus: raw.quantity != null && raw.quantity > 0 ? 'In Stock' : 'Out of Stock',
    createdAt: raw.created_timestamp ? new Date(raw.created_timestamp * 1000).toISOString() : null,
    updatedAt: raw.updated_timestamp ? new Date(raw.updated_timestamp * 1000).toISOString() : null,
    productUrl: raw.url || `https://www.etsy.com/listing/${raw.listing_id}`,
    variants: [],
    isLiveData: true,
  };
}

export async function searchEtsyProducts(query, { page = 1, limit = 20 } = {}) {
  if (!isEtsyConfigured()) {
    return { marketplace: 'Etsy', status: 'credentials_required', error: 'ETSY_API_KEY is not set in backend/.env', products: [] };
  }
  const offset = (page - 1) * limit;
  const url = `${BASE}/application/listings/active?keywords=${encodeURIComponent(query)}&limit=${limit}&offset=${offset}&includes=Images,Shop`;
  const data = await fetchJson(url, { headers: headers() });
  const results = Array.isArray(data.results) ? data.results : [];
  return {
    marketplace: 'Etsy',
    status: 'live',
    total: Number(data.count || results.length),
    page,
    limit,
    products: results.map((r) => normalizeListing(r, r.shop?.shop_name || '')),
  };
}

async function fetchShopByName(shopName) {
  const data = await fetchJson(`${BASE}/application/shops?shop_name=${encodeURIComponent(shopName)}`, {
    headers: headers(),
  });
  const shop = Array.isArray(data.results) ? data.results[0] : null;
  if (!shop) throw new Error(`Etsy shop "${shopName}" not found via the Etsy API.`);
  return shop;
}

export async function analyzeEtsyShop(shopUrlOrName) {
  if (!isEtsyConfigured()) {
    return { marketplace: 'Etsy', status: 'credentials_required', error: 'ETSY_API_KEY is not set in backend/.env', products: [] };
  }
  const cacheKey = `etsy:shop:${shopUrlOrName}`;
  const cached = cache.get(cacheKey);
  if (cached) return cached;

  // Accept https://www.etsy.com/shop/<name>, a listing URL, or a bare shop name.
  const m = String(shopUrlOrName).match(/etsy\.com\/shop\/([^/?#]+)/i);
  const listingMatch = String(shopUrlOrName).match(/etsy\.com\/listing\/(\d+)/i);
  let shop;
  if (listingMatch) {
    const data = await fetchJson(`${BASE}/application/listings/${listingMatch[1]}?includes=Shop`, {
      headers: headers(),
    });
    shop = data.shop || (await fetchShopByName(data.shop_id ? String(data.shop_id) : ''));
  } else {
    const name = m ? decodeURIComponent(m[1]) : String(shopUrlOrName).trim();
    shop = await fetchShopByName(name);
  }
  const shopId = shop.shop_id;
  const listings = await fetchJson(
    `${BASE}/application/shops/${shopId}/listings/active?limit=50&includes=Images`,
    { headers: headers() },
  );
  const results = Array.isArray(listings.results) ? listings.results : [];
  const products = results.map((r) => normalizeListing(r, shop.shop_name));
  const result = {
    marketplace: 'Etsy',
    status: 'live',
    shop: {
      id: `etsy_${shopId}`,
      name: shop.shop_name || String(shopId),
      marketplace: 'Etsy',
      url: shop.url || `https://www.etsy.com/shop/${shop.shop_name}`,
      logoUrl: shop.icon_url_fullxfull || '',
      description: shop.title || '',
      totalListings: Number(shop.listing_active_count ?? products.length),
      avgPrice: products.length
        ? Number((products.reduce((a, p) => a + p.price, 0) / products.length).toFixed(2))
        : 0,
      currency: 'USD',
      rating: null,
      reviewCount: Number(shop.review_count ?? 0) || null,
      totalSales: Number(shop.transaction_sold_count ?? 0) || null,
      monthlyRevenueEst: null, // Etsy does not publish revenue.
      isLiveData: true,
    },
    products,
  };
  cache.set(cacheKey, result, 5 * 60 * 1000);
  return result;
}

/** Official listing images for one Etsy listing (proxy endpoint). */
export async function getEtsyListingImages(listingId) {
  if (!isEtsyConfigured()) {
    return { status: 'credentials_required', error: 'ETSY_API_KEY is not set in backend/.env', images: [] };
  }
  const data = await fetchJson(`${BASE}/application/listings/${listingId}/images`, { headers: headers() });
  const results = Array.isArray(data.results) ? data.results : [];
  return {
    status: 'live',
    listingId: String(listingId),
    images: results.map((im) => ({
      listingImageId: String(im.listing_image_id),
      url: im.url_fullxfull || im.url_570xN || '',
    })),
  };
}

export async function getEtsyListingImage(listingId, listingImageId) {
  const all = await getEtsyListingImages(listingId);
  const found = (all.images || []).find((im) => im.listingImageId === String(listingImageId));
  if (!found) return { status: 'error', error: 'Listing image not found.', images: [] };
  return { status: 'live', listingId: String(listingId), images: [found] };
}
