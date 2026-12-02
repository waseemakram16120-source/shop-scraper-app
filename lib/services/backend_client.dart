import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/app_config.dart';
import 'settings_service.dart';

/// Thrown when the backend answers with an error payload, so the UI can
/// show the backend's own message (e.g. "Etsy key missing — add
/// ETSY_API_KEY in backend/.env") instead of a generic failure.
class BackendException implements Exception {
  final String message;
  final int? statusCode;
  const BackendException(this.message, [this.statusCode]);
  @override
  String toString() => message;
}

/// Thin client for the Node backend (backend/server.js).
///
/// Auth: every call except [checkHealth] sends
/// `Authorization: Bearer <token>`. The token comes from --dart-define
/// (BACKEND_API_TOKEN) or Settings — it is never hardcoded.
/// CORS is enforced server-side by an allow-list, never `*`.
class BackendClient {
  BackendClient._();
  static final BackendClient instance = BackendClient._();

  String get _baseUrl {
    final s = SettingsService();
    return s.backendUrl.isNotEmpty ? s.backendUrl : AppConfig.backendUrl;
  }

  String get _token {
    final s = SettingsService();
    return s.backendToken.isNotEmpty ? s.backendToken : AppConfig.backendApiToken;
  }

  bool get isConfigured => _baseUrl.isNotEmpty && _token.isNotEmpty;

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $_token',
        'Accept': 'application/json',
      };

  Future<Map<String, dynamic>> _get(String path, Map<String, String> params) async {
    if (!isConfigured) {
      throw const BackendException(
          'Backend is not configured. Set Backend URL + token in Settings (or --dart-define BACKEND_URL / BACKEND_API_TOKEN).');
    }
    final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: params);
    http.Response res;
    try {
      res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 25));
    } catch (e) {
      throw BackendException('Could not reach the backend at $_baseUrl ($e). Start it with: cd backend && node server.js');
    }
    final decoded = jsonDecode(res.body);
    final body = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw const BackendException(
          'Backend rejected the token (401). Check BACKEND_API_TOKEN in Settings and in backend/.env — they must match.');
    }
    if (res.statusCode == 503) {
      throw BackendException((body['error'] ?? 'Backend token is not configured.').toString(), res.statusCode);
    }
    if (res.statusCode != 200) {
      throw BackendException((body['error'] ?? 'Backend error ${res.statusCode}.').toString(), res.statusCode);
    }
    return body;
  }

  /// GET /health — the only endpoint that needs no token.
  Future<Map<String, dynamic>?> checkHealth() async {
    if (_baseUrl.isEmpty) return null;
    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/health'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// GET /shops/analyze?url=&marketplace= — returns the backend's raw
  /// { marketplace, status, shop, products, error? } payload.
  Future<Map<String, dynamic>> analyzeShopUrl(String storeUrl, {String marketplace = ''}) async {
    return _get('/shops/analyze', {
      'url': storeUrl,
      if (marketplace.isNotEmpty) 'marketplace': marketplace,
    });
  }

  /// Back-compat helper used by Settings' test button (Shopify only).
  Future<Map<String, dynamic>?> analyzeShop(String storeUrl) async {
    try {
      return await analyzeShopUrl(storeUrl);
    } catch (_) {
      return null;
    }
  }

  /// GET /products/search?q=&marketplace=&page=&limit=
  Future<Map<String, dynamic>> searchProducts(
    String query, {
    String marketplace = 'All Marketplaces',
    int page = 1,
    int limit = 20,
  }) async {
    return _get('/products/search', {
      'q': query,
      'marketplace': marketplace,
      'page': '$page',
      'limit': '$limit',
    });
  }

  /// GET /keywords/research?q=&marketplace=
  Future<Map<String, dynamic>> researchKeyword(
    String query, {
    String marketplace = 'All Marketplaces',
  }) async {
    return _get('/keywords/research', {'q': query, 'marketplace': marketplace});
  }

  /// GET /competitors?shop_url=&marketplace=&query=
  Future<Map<String, dynamic>> getCompetitors({
    String shopUrl = '',
    String marketplace = '',
    String query = '',
  }) async {
    return _get('/competitors', {
      if (shopUrl.isNotEmpty) 'shop_url': shopUrl,
      if (marketplace.isNotEmpty) 'marketplace': marketplace,
      if (query.isNotEmpty) 'query': query,
    });
  }
}
