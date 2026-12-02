/// Shopify URL helpers.
///
/// A Shopify store is identified by its domain only — the public endpoint is
/// `https://<domain>/products.json`. Any other marketplace domain is rejected
/// here so the analyzer never pretends to scrape Etsy/Amazon/eBay.
class ShopifyUrl {
  ShopifyUrl._();

  /// Normalises user input to a bare domain, e.g.
  /// `https://www.allbirds.com/products/xyz?x=1` -> `allbirds.com`.
  /// Returns '' when the input has no usable host.
  static String normalizeDomain(String raw) {
    var s = raw.trim().toLowerCase();
    if (s.isEmpty) return '';
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'https://$s';
    }
    final uri = Uri.tryParse(s);
    if (uri == null || uri.host.isEmpty) return '';
    return uri.host.replaceFirst(RegExp(r'^www\.'), '');
  }

  /// Full store URL from any user input, or '' if invalid.
  static String normalizeStoreUrl(String raw) {
    final domain = normalizeDomain(raw);
    if (domain.isEmpty) return '';
    return 'https://$domain';
  }

  /// True when the URL looks like a product page rather than a storefront.
  /// Used only to label results — the analyzer always fetches the whole store.
  static bool isProductUrl(String raw) {
    final lower = raw.toLowerCase();
    return lower.contains('/products/') || lower.contains('/product/');
  }

  /// Detects the marketplace from a URL. Anything that is not a known
  /// Etsy / Amazon / eBay URL is treated as Shopify (the fetch itself is
  /// the proof: a non-Shopify site returns no products.json).
  static String detectMarketplace(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('etsy.com')) return 'Etsy';
    if (lower.contains('amazon.') || lower.contains('amzn.')) return 'Amazon';
    if (lower.contains('ebay.')) return 'eBay';
    return 'Shopify';
  }

  /// Rejects known non-Shopify marketplaces with a helpful message, so the
  /// user is never shown fake results for them. Returns null when the URL is
  /// acceptable (we cannot prove a domain *is* Shopify without fetching it —
  /// the fetch itself is the proof: a non-Shopify site returns no products.json).
  /// NOTE (Step 3): this is now only used as a hint — the Analyzer routes
  /// Etsy/Amazon/eBay URLs to their backend providers instead of rejecting.
  static String? rejectKnownNonShopify(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('etsy.com')) {
      return 'Etsy needs an official Etsy API key in backend/.env (Step 3).';
    }
    if (lower.contains('amazon.') || lower.contains('amzn.')) {
      return 'Amazon needs a Rainforest API key in backend/.env (Step 3).';
    }
    if (lower.contains('ebay.')) {
      return 'eBay needs Browse API keys in backend/.env (Step 3).';
    }
    return null;
  }

  /// The public endpoint for one page of a store's catalog.
  static Uri productsJsonUri(String domain, {int limit = 250, int page = 1}) {
    return Uri.parse('https://$domain/products.json?limit=$limit&page=$page');
  }
}
