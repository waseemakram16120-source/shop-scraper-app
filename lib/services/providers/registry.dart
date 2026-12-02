import 'backend_providers.dart';
import 'marketplace_provider.dart';

/// Registry of marketplace providers.
///
/// The UI never talks to Shopify/Etsy/eBay/Amazon directly — it asks the
/// registry. Adding a marketplace in Step 3 means: implement its provider,
/// register it here, done. No screen, route or service changes needed.
///
/// NOTE on the requested "trending keywords with 24h sales/views":
/// no official marketplace API publishes per-keyword sales or views for the
/// last 24 hours — not Etsy, eBay, Amazon or Shopify. What CAN be built in
/// Step 3 are proxies only, and they must be labelled as such:
///   - keyword search volume + CPC (DataForSEO),
///   - new listings / new reviews in the last 24h (Etsy/eBay APIs),
///   - Amazon Best Seller Rank movement (Rainforest/PA-API).
/// Any screen that shows "24h sales" as a fact would be inventing data,
/// so this app will not do that.
class MarketplaceRegistry {
  MarketplaceRegistry._();

  static final Map<Marketplace, MarketplaceProvider> _providers = {
    Marketplace.shopify: ShopifyProvider(),
    Marketplace.etsy: const BackendMarketplaceProvider(Marketplace.etsy),
    Marketplace.ebay: const BackendMarketplaceProvider(Marketplace.ebay),
    Marketplace.amazon: const BackendMarketplaceProvider(Marketplace.amazon),
  };

  static List<MarketplaceProvider> get all => _providers.values.toList();

  static List<MarketplaceProvider> get live =>
      _providers.values.where((p) => p.isLive).toList();

  static MarketplaceProvider provider(Marketplace marketplace) =>
      _providers[marketplace]!;

  /// Plug in a real Step 3 provider (e.g. a live Etsy provider) without
  /// touching any screen.
  static void register(MarketplaceProvider provider) {
    _providers[provider.marketplace] = provider;
  }
}
