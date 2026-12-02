import '../../models/product.dart';
import '../../models/shop.dart';
import '../shopify_service.dart';

/// The four marketplaces this app supports (Step 3).
///
/// Shopify is direct (public /products.json, no key). Etsy / eBay / Amazon
/// are implemented in backend_providers.dart — they call the Node backend,
/// which calls each official API with the key from backend/.env.
enum Marketplace { shopify, etsy, ebay, amazon }

extension MarketplaceLabel on Marketplace {
  String get displayName => switch (this) {
        Marketplace.shopify => 'Shopify',
        Marketplace.etsy => 'Etsy',
        Marketplace.ebay => 'eBay',
        Marketplace.amazon => 'Amazon',
      };
}

/// Thrown when a marketplace needs an official API key that is not configured.
/// The UI shows [message] as-is; it never falls back to demo data.
class ProviderNotConfiguredException implements Exception {
  final String message;
  const ProviderNotConfiguredException(this.message);
  @override
  String toString() => message;
}

/// Contract every marketplace provider must fulfil.
///
/// A provider returns the SAME shapes ([ShopifyShop] / [ShopifyProduct] are
/// generic "shop + product" models despite the name) so Analyzer, Research,
/// Details and Saved work unchanged for every marketplace added later.
/// A provider must NEVER invent data: if its official API cannot supply a
/// field (e.g. Shopify has no rating/sales), it leaves it out.
abstract class MarketplaceProvider {
  Marketplace get marketplace;
  String get displayName => marketplace.displayName;

  /// True when this provider can return live data right now
  /// (Shopify: always; others: only with their API key configured).
  bool get isLive;

  /// One-line status shown in the UI, e.g. "Live — no key needed" or
  /// "Step 3 — needs an Etsy API key".
  String get statusLabel;

  /// Analyse a store URL on this marketplace and return its live products.
  Future<ShopAnalysis> analyzeStore(String url);

  /// Search live products on this marketplace.
  Future<List<ShopifyProduct>> searchProducts(String query,
      {int limit = 20});
}

/// Shopify provider — the only live one in Step 1. Delegates to
/// [ShopifyService], which fetches public /products.json (no key needed).
class ShopifyProvider implements MarketplaceProvider {
  @override
  Marketplace get marketplace => Marketplace.shopify;

  @override
  bool get isLive => true;

  @override
  String get statusLabel => 'Live — no key needed';

  @override
  Future<ShopAnalysis> analyzeStore(String url) =>
      ShopifyService.instance.analyzeStore(url);

  @override
  Future<List<ShopifyProduct>> searchProducts(String query,
      {int limit = 20}) async {
    // Shopify has no global product search endpoint; search runs over the
    // last analysed shop's products (ProductResearch screen). A backend
    // search across known stores can be added in Step 3.
    throw const ProviderNotConfiguredException(
        'Shopify has no global search API — analyse a store first, then search its products in Research.');
  }
}
