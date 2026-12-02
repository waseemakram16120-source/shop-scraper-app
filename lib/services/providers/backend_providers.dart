import '../../models/product.dart';
import '../../models/shop.dart';
import '../backend_client.dart';
import '../shopify_service.dart';
import 'marketplace_provider.dart';

/// Step 3 providers — Etsy / eBay / Amazon via the Node backend.
///
/// These call the backend (official APIs only, keys in backend/.env).
/// They do NOT fetch anything directly and never invent data:
/// - If the backend is not configured, [analyzeStore]/[searchProducts]
///   throw a clear "backend not configured" message.
/// - If the marketplace key is missing on the backend, the backend
///   answers status 'credentials_required' and the provider throws a
///   message naming the exact env var to add (e.g. ETSY_API_KEY).
/// - If a field is absent from the official API (e.g. Etsy rating),
///   the parsed product leaves it null — the UI shows "—".
class BackendMarketplaceProvider implements MarketplaceProvider {
  final Marketplace _marketplace;
  const BackendMarketplaceProvider(this._marketplace);

  @override
  Marketplace get marketplace => _marketplace;

  /// Live when the Flutter app can reach the backend at all. Whether the
  /// marketplace's own key is configured is reported per-call by the
  /// backend (status 'credentials_required'), not guessed here.
  @override
  bool get isLive => BackendClient.instance.isConfigured;

  @override
  String get statusLabel {
    if (!BackendClient.instance.isConfigured) {
      return 'Needs backend — set Backend URL + token in Settings';
    }
    return switch (_marketplace) {
      Marketplace.etsy => 'Live via backend — needs ETSY_API_KEY in backend/.env',
      Marketplace.ebay => 'Live via backend — needs EBAY_CLIENT_ID/SECRET in backend/.env',
      Marketplace.amazon => 'Live via backend — needs RAINFOREST_API_KEY in backend/.env',
      Marketplace.shopify => 'Live — no key needed',
    };
  }

  String get _envVarHint => switch (_marketplace) {
        Marketplace.etsy => 'Add ETSY_API_KEY in backend/.env and restart the backend.',
        Marketplace.ebay => 'Add EBAY_CLIENT_ID and EBAY_CLIENT_SECRET in backend/.env and restart the backend.',
        Marketplace.amazon => 'Add RAINFOREST_API_KEY in backend/.env and restart the backend.',
        Marketplace.shopify => '',
      };

  void _throwIfNotLive(Map<String, dynamic> body) {
    final status = body['status']?.toString();
    if (status == 'credentials_required') {
      throw ProviderNotConfiguredException(
          '${(body['error'] ?? 'API key missing.').toString()} $_envVarHint');
    }
    if (status != null && status != 'live') {
      throw ProviderNotConfiguredException(
          (body['error'] ?? 'This marketplace could not be reached.').toString());
    }
  }

  @override
  Future<ShopAnalysis> analyzeStore(String url) async {
    final body = await BackendClient.instance.analyzeShopUrl(
      url,
      marketplace: displayName,
    );
    _throwIfNotLive(body);
    final products = parseBackendProducts(body);
    if (products.isEmpty) {
      throw const ProviderNotConfiguredException(
          'The backend returned no products for this store. Check the store URL and the marketplace key.');
    }
    final shopJson = body['shop'];
    final shop = shopJson is Map<String, dynamic>
        ? ShopifyShop.fromBackendJson(shopJson, products)
        : ShopifyShop(
            id: '${_marketplace.name}_${DateTime.now().millisecondsSinceEpoch}',
            domain: '',
            name: url,
            url: url,
            products: products,
            analysedAt: DateTime.now(),
            marketplace: displayName,
          );
    return ShopAnalysis(shop: shop, viaBackend: true);
  }

  @override
  Future<List<ShopifyProduct>> searchProducts(String query, {int limit = 20}) async {
    final body = await BackendClient.instance.searchProducts(
      query,
      marketplace: displayName,
      limit: limit,
    );
    // searchProducts returns per-provider statuses; find this provider's.
    final statuses = body['providerStatuses'];
    if (statuses is List) {
      for (final s in statuses) {
        if (s is Map<String, dynamic> &&
            (s['marketplace']?.toString().toLowerCase() == displayName.toLowerCase())) {
          if (s['status'] == 'credentials_required') {
            throw ProviderNotConfiguredException(
                '${(s['error'] ?? 'API key missing.').toString()} $_envVarHint');
          }
          if (s['status'] == 'error') {
            throw ProviderNotConfiguredException(
                (s['error'] ?? 'This marketplace search failed.').toString());
          }
        }
      }
    }
    return parseBackendProducts(body);
  }
}
