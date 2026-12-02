// Shopify — public /products.json, no key needed (Step 1, unchanged logic,
// moved here from server.js so every provider lives in services/).
// Products are returned in the backend's common shape (see normalize below):
// rating / reviewCount / totalSales are null — Shopify does not publish them,
// so they are never invented.

import { cache, fetchJson, stripHtml } from '../utils/httpClient.js';

const DEFAULT_STORES = (process.env.SHOPIFY_DEFAULT_STORES || 'allbirds.com,gymshark.com,ridge.com')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);

export function normalizeDomain(input) {
  let clean = String(input || '').trim().toLowerCase();
  clean = clean.replace(/^https?:\/\//, '').replace(/^www\./, '');
  return clean.split('/')[0].split('?')[0];
}

function normalizeShopifyProduct(raw, domain, shopName, currency = 'USD') {
  const variants = Array.isArray(raw.variants) ? raw.variants : [];
  const first = variants[0] || {};
  const price = parseFloat(first.price) || 0;
  const compareAt = parseFloat(first.compare_at_price);
  const images = Array.isArray(raw.images)
    ? raw.images.map((img) => img.src).filter((s) => typeof s === 'string' && s.startsWith('http'))
    : [];
  const tags = Array.isArray(raw.tags)
    ? raw.tags.map((t) => String(t).trim()).filter(Boolean)
    : typeof raw.tags === 'string'
      ? raw.tags.split(',').map((t) => t.trim()).filter(Boolean)
      : [];
  const available = variants.some((v) => v.available === true);
  return {
    id: `shopify_${domain}_${raw.id}`,
    listingId: String(raw.id),
    marketplace: 'Shopify',
    title: raw.title || 'Untitled Shopify Product',
    handle: raw.handle || '',
    vendor: raw.vendor || shopName,
    brand: raw.vendor || shopName,
    category: raw.product_type || 'General',
    description: stripHtml(raw.body_html) || '',
    tags: tags.slice(0, 13),
    imageUrls: images,
    price,
    originalPrice: Number.isFinite(compareAt) && compareAt > price ? compareAt : null,
    currency,
    rating: null, // Shopify public endpoint does not expose ratings.
    reviewCount: null,
    stockStatus: available ? 'In Stock' : 'Out of Stock',
    createdAt: raw.created_at || raw.published_at || null,
    updatedAt: raw.updated_at || null,
    productUrl: `https://${domain}/products/${raw.handle}`,
    variants: variants.slice(0, 12).map((v) => ({
      id: String(v.id),
      title: v.title || 'Default',
      price: parseFloat(v.price) || price,
      compare_at_price: v.compare_at_price ? parseFloat(v.compare_at_price) : null,
      sku: v.sku || null,
      available: Boolean(v.available),
      option1: v.option1 || null,
      option2: v.option2 || null,
    })),
    isLiveData: true,
  };
}

export async function fetchShopifyStoreProducts(domainOrUrl, { limit = 50, page = 1 } = {}) {
  const domain = normalizeDomain(domainOrUrl);
  if (!domain) throw new Error('Invalid Shopify store domain');
  const cacheKey = `shopify:store:${domain}:p${page}:l${limit}`;
  const cached = cache.get(cacheKey);
  if (cached) return cached;

  const data = await fetchJson(`https://${domain}/products.json?limit=${Math.min(limit, 250)}&page=${page}`);
  const rawProducts = Array.isArray(data.products) ? data.products : [];

  let shopName = domain.split('.')[0];
  let currency = 'USD';
  let shopDescription = '';
  try {
    const meta = await fetchJson(`https://${domain}/meta.json`, {}, { retries: 0, timeoutMs: 4000 });
    if (meta.name) shopName = meta.name;
    if (meta.currency) currency = meta.currency;
    if (meta.description) shopDescription = stripHtml(meta.description);
  } catch (_) {
    // /meta.json is optional; a store without it is still live.
  }

  const products = rawProducts.map((p) => normalizeShopifyProduct(p, domain, shopName, currency));
  const result = {
    shop: {
      id: `shopify_${domain}`,
      name: shopName,
      marketplace: 'Shopify',
      url: `https://${domain}`,
      logoUrl: products[0]?.imageUrls[0] || '',
      description: shopDescription || `Live Shopify storefront at https://${domain}`,
      totalListings: products.length,
      avgPrice: products.length
        ? Number((products.reduce((a, p) => a + p.price, 0) / products.length).toFixed(2))
        : 0,
      currency,
      rating: null,
      reviewCount: null,
      totalSales: null, // Not exposed by public Shopify endpoints.
      monthlyRevenueEst: null,
      isLiveData: true,
    },
    products,
  };
  cache.set(cacheKey, result, 5 * 60 * 1000);
  return result;
}

/** Search real products across the configured public Shopify stores. */
export async function searchShopifyProducts(query, { page = 1, limit = 20 } = {}) {
  const q = String(query || '').trim().toLowerCase();
  const tokens = q.split(/\s+/).filter((t) => t.length >= 2);
  const allMatches = [];
  await Promise.all(
    DEFAULT_STORES.map(async (domain) => {
      try {
        const { products } = await fetchShopifyStoreProducts(domain, { limit: 100, page: 1 });
        for (const p of products) {
          if (!q) {
            allMatches.push(p);
            continue;
          }
          const hay = `${p.title} ${p.category} ${p.brand} ${p.tags.join(' ')}`.toLowerCase();
          if (hay.includes(q) || (tokens.length > 0 && tokens.every((t) => hay.includes(t)))) {
            allMatches.push(p);
          }
        }
      } catch (err) {
        console.warn(`[ShopifyService] Skipping ${domain}: ${err.message}`);
      }
    }),
  );
  const start = (page - 1) * limit;
  return {
    marketplace: 'Shopify',
    status: 'live',
    total: allMatches.length,
    page,
    limit,
    products: allMatches.slice(start, start + limit),
  };
}

export function defaultShopifyStores() {
  return [...DEFAULT_STORES];
}
