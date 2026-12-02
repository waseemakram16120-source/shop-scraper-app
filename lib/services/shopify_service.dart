import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/app_config.dart';
import '../core/utils/shopify_url.dart';
import '../models/product.dart';
import '../models/shop.dart';
import 'settings_service.dart';

/// Thrown when a live fetch fails. The UI shows [message] as-is — never a
/// fake product list. No demo fallback exists anywhere in this app.
class ShopifyFetchException implements Exception {
  final String message;
  const ShopifyFetchException(this.message);
  @override
  String toString() => message;
}

/// Result of one store analysis: the shop plus every live product fetched.
class ShopAnalysis {
  final ShopifyShop shop;
  final bool viaBackend;
  const ShopAnalysis({required this.shop, required this.viaBackend});
}

/// Fetches a Shopify store's live catalog.
///
/// Two paths, in order:
/// 1. Backend proxy (only when BACKEND_URL + BACKEND_API_TOKEN are set, via
///    --dart-define or Settings). The backend adds caching + rate limiting.
/// 2. Direct: Flutter calls `https://<domain>/products.json` itself.
///    This needs no key and no backend — it is the default.
///
/// Both paths return the same [ShopAnalysis]. Both throw
/// [ShopifyFetchException] on failure; callers must show the error.
class ShopifyService {
  ShopifyService._();
  static final ShopifyService instance = ShopifyService._();

  static const int _pageLimit = 250;
  static const int _maxPages = 5; // 1,250 products max per analysis.

  Future<ShopAnalysis> analyzeStore(String rawUrl) async {
    final rejected = ShopifyUrl.rejectKnownNonShopify(rawUrl);
    if (rejected != null) throw ShopifyFetchException(rejected);
    final domain = ShopifyUrl.normalizeDomain(rawUrl);
    if (domain.isEmpty) {
      throw const ShopifyFetchException(
          'That does not look like a store URL. Try https://www.allbirds.com');
    }

    final settings = SettingsService();
    final backendUrl = settings.backendUrl.isNotEmpty
        ? settings.backendUrl
        : AppConfig.backendUrl;
    final backendToken = settings.backendToken.isNotEmpty
        ? settings.backendToken
        : AppConfig.backendApiToken;

    if (backendUrl.isNotEmpty && backendToken.isNotEmpty) {
      return _analyzeViaBackend(backendUrl, backendToken, domain);
    }
    return ShopAnalysis(
        shop: await _analyzeDirect(domain), viaBackend: false);
  }

  Future<ShopAnalysis> _analyzeViaBackend(
      String backendUrl, String token, String domain) async {
    final uri = Uri.parse('$backendUrl/shops/analyze')
        .replace(queryParameters: {'url': 'https://$domain'});
    http.Response res;
    try {
      res = await http.get(uri, headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 20));
    } catch (e) {
      throw ShopifyFetchException(
          'Could not reach the backend at $backendUrl ($e). Check Settings, or clear the backend URL to fetch directly.');
    }
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw const ShopifyFetchException(
          'Backend rejected the token (401/403). Check BACKEND_API_TOKEN in Settings and in backend/.env — they must match.');
    }
    if (res.statusCode != 200) {
      throw ShopifyFetchException(
          'Backend error ${res.statusCode}: ${res.body.length > 200 ? res.body.substring(0, 200) : res.body}');
    }
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) {
      throw const ShopifyFetchException('Backend returned an unexpected response.');
    }
    if (decoded['status'] != null && decoded['status'] != 'live') {
      throw ShopifyFetchException(
          (decoded['error'] ?? 'Backend could not analyze this store.').toString());
    }
    final products = parseProductsJson(decoded,
        shopDomain: domain, shopName: _shopName(decoded, domain));
    if (products.isEmpty) {
      throw ShopifyFetchException(
          'No products found for $domain. It may not be a Shopify store (Shopify stores expose /products.json).');
    }
    return ShopAnalysis(
        shop: _buildShop(domain, products), viaBackend: true);
  }

  Future<ShopifyShop> _analyzeDirect(String domain) async {
    final all = <ShopifyProduct>[];
    String shopName = _prettyDomain(domain);
    for (var page = 1; page <= _maxPages; page++) {
      final uri = ShopifyUrl.productsJsonUri(domain, limit: _pageLimit, page: page);
      http.Response res;
      try {
        res = await http.get(uri, headers: {
          'Accept': 'application/json',
          'User-Agent': 'ShopScraperApp/1.0',
        }).timeout(const Duration(seconds: 15));
      } catch (e) {
        throw ShopifyFetchException(
            'Could not reach $domain ($e). Check your internet connection and the store URL.');
      }
      if (res.statusCode == 404) {
        throw ShopifyFetchException(
            '$domain does not expose /products.json — it is probably not a Shopify store.');
      }
      if (res.statusCode != 200) {
        throw ShopifyFetchException(
            '$domain returned HTTP ${res.statusCode}. It may block automated requests or not be a Shopify store.');
      }
      final decoded = jsonDecode(res.body);
      if (decoded is! Map<String, dynamic>) {
        throw ShopifyFetchException(
            '$domain returned data that is not a Shopify product list.');
      }
      final pageProducts = parseProductsJson(decoded,
          shopDomain: domain, shopName: shopName);
      if (page == 1 && pageProducts.isEmpty) {
        throw ShopifyFetchException(
            'No products found for $domain. It may not be a Shopify store.');
      }
      all.addAll(pageProducts);
      if (pageProducts.length < _pageLimit) break;
    }
    return _buildShop(domain, all);
  }

  ShopifyShop _buildShop(String domain, List<ShopifyProduct> products) {
    return ShopifyShop(
      id: 'shopify_$domain',
      domain: domain,
      name: _prettyDomain(domain),
      url: 'https://$domain',
      products: products,
      analysedAt: DateTime.now(),
    );
  }

  String _prettyDomain(String domain) {
    final first = domain.split('.').first;
    if (first.isEmpty) return domain;
    return first[0].toUpperCase() + first.substring(1);
  }

  String _shopName(Map<String, dynamic> decoded, String domain) {
    final shop = decoded['shop'];
    if (shop is Map && (shop['name'] ?? '').toString().isNotEmpty) {
      return shop['name'].toString();
    }
    return _prettyDomain(domain);
  }
}
