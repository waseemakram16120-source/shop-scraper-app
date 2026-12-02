import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/config/app_config.dart';
import '../models/product.dart';
import '../models/shop.dart';
import 'settings_service.dart';

/// Supabase access: auth + user-owned shops/products/saved items.
///
/// SECURITY:
/// - URL / anon key come only from --dart-define or Settings. Nothing is
///   hardcoded. If neither is set, [isConfigured] is false and every method
///   below fails soft (empty list / throws a clear message) — the app keeps
///   working in local-only mode and NEVER falls back to demo data.
/// - All tables are protected by RLS policies scoped to `auth.uid()`
///   (see supabase_schema.sql). The anon key alone cannot read another
///   user's rows.
class SupabaseService extends ChangeNotifier {
  static final SupabaseService _instance = SupabaseService._internal();
  factory SupabaseService() => _instance;
  SupabaseService._internal();

  bool _initialized = false;
  bool _connected = false;
  String? lastError;

  bool get isInitialized => _initialized;
  bool get isConnected => _connected;

  bool get isConfigured {
    final s = SettingsService();
    final url = s.supabaseUrl.isNotEmpty ? s.supabaseUrl : AppConfig.supabaseUrl;
    final key =
        s.supabaseAnonKey.isNotEmpty ? s.supabaseAnonKey : AppConfig.supabaseAnonKey;
    return url.isNotEmpty && key.isNotEmpty;
  }

  String get _url {
    final s = SettingsService();
    return s.supabaseUrl.isNotEmpty ? s.supabaseUrl : AppConfig.supabaseUrl;
  }

  String get _anonKey {
    final s = SettingsService();
    return s.supabaseAnonKey.isNotEmpty
        ? s.supabaseAnonKey
        : AppConfig.supabaseAnonKey;
  }

  SupabaseClient? get client {
    if (!_initialized) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  User? get currentUser => client?.auth.currentUser;
  bool get isSignedIn => currentUser != null;

  /// Initialise in the background; never blocks app start (main.dart calls
  /// this without awaiting). A 5s timeout keeps a bad URL from hanging launch.
  Future<void> init() async {
    if (_initialized || !isConfigured) return;
    try {
      await Supabase.initialize(url: _url, anonKey: _anonKey)
          .timeout(const Duration(seconds: 5));
      _initialized = true;
      _connected = true;
      lastError = null;
    } catch (e) {
      _initialized = false;
      _connected = false;
      lastError = 'Supabase init failed: $e';
      debugPrint('[Supabase] $lastError');
    }
    notifyListeners();
  }

  /// Test the connection by reading one row from `shops`. Used by Settings.
  Future<bool> ping() async {
    final c = client;
    if (c == null) return false;
    try {
      await c.from('shops').select('id').limit(1);
      _connected = true;
      lastError = null;
      notifyListeners();
      return true;
    } catch (e) {
      _connected = false;
      lastError = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Turns a raw Supabase/Auth error into a message Waseem can act on.
  /// The reference app's login just showed the raw exception — that was
  /// one of the reported issues ("login does not work").
  static String friendlyAuthError(Object e) {
    final msg = e.toString();
    final lower = msg.toLowerCase();
    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid email or password')) {
      return 'Wrong email or password. Check both and try again — or use "Create one" if you have no account yet.';
    }
    if (lower.contains('email not confirmed') ||
        lower.contains('email link is invalid') ||
        lower.contains('confirmation')) {
      return 'This email is not confirmed yet. Open the confirmation email from Supabase and tap its link — or turn off "Confirm email" in Supabase → Authentication → Providers → Email, then try again.';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already exists')) {
      return 'An account with this email already exists. Sign in instead of creating a new one.';
    }
    if (lower.contains('password') && lower.contains('6')) {
      return 'Password must be at least 6 characters.';
    }
    if (lower.contains('network') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection')) {
      return 'Could not reach Supabase — check your internet connection and the Supabase URL in Settings.';
    }
    if (lower.contains('not configured')) return msg;
    return 'Sign-in failed: $msg';
  }

  Future<AuthResponse> signIn(
      {required String email, required String password}) async {
    final c = client;
    if (c == null) {
      throw Exception(
          'Supabase is not configured. Add your URL + anon key in Settings or via --dart-define.');
    }
    try {
      final res = await c.auth.signInWithPassword(
          email: email.trim(), password: password);
      notifyListeners();
      return res;
    } catch (e) {
      throw Exception(friendlyAuthError(e));
    }
  }

  Future<AuthResponse> signUp(
      {required String email, required String password}) async {
    final c = client;
    if (c == null) {
      throw Exception(
          'Supabase is not configured. Add your URL + anon key in Settings or via --dart-define.');
    }
    try {
      final res = await c.auth.signUp(email: email.trim(), password: password);
      notifyListeners();
      return res;
    } catch (e) {
      throw Exception(friendlyAuthError(e));
    }
  }

  // --- 24h snapshots (Step 3) ---
  //
  // Every Analyzer / Keyword run stores a timestamped snapshot in the
  // user's own rows (RLS: auth.uid() only). The Trending screen compares
  // the latest snapshot with the one ~24h earlier for the same keyword +
  // marketplace (or shop + marketplace) and shows the REAL measured
  // change — new listings, review-count change, price change, in-stock
  // change. That is "24h change (tracked by this app)": measured by the
  // app over time, NOT sales/views from an API (no API publishes those).

  /// Stores one keyword-research snapshot. No-op when signed out
  /// (local-only mode) — snapshots need an account to be user-owned.
  Future<void> saveKeywordSnapshot({
    required String keyword,
    required String marketplace,
    required List<String> relatedKeywords,
    int? searchVolumeMonthly,
    double? cpc,
    double? competitionIndex,
    Map<String, int?> newListingsLast24h = const {},
  }) async {
    final c = client;
    final user = currentUser;
    if (c == null || user == null) return;
    try {
      await c.from('keyword_snapshots').insert({
        'user_id': user.id,
        'keyword': keyword,
        'marketplace': marketplace,
        'related_keywords': relatedKeywords,
        'search_volume_monthly': searchVolumeMonthly,
        'cpc': cpc,
        'competition_index': competitionIndex,
        'new_listings_last_24h': newListingsLast24h,
      });
    } catch (e) {
      debugPrint('[Supabase] keyword snapshot failed: $e');
    }
  }

  /// Stores one product/shop snapshot on every Analyzer run.
  Future<void> saveProductSnapshot({
    required String shopId,
    required String shopName,
    required String marketplace,
    required int listingCount,
    required double avgPrice,
    int? reviewCount,
    required int inStockCount,
    int? searchVolumeMonthly,
  }) async {
    final c = client;
    final user = currentUser;
    if (c == null || user == null) return;
    try {
      await c.from('product_snapshots').insert({
        'user_id': user.id,
        'shop_id': shopId,
        'shop_name': shopName,
        'marketplace': marketplace,
        'listing_count': listingCount,
        'avg_price': avgPrice,
        'review_count': reviewCount,
        'in_stock_count': inStockCount,
        'search_volume_monthly': searchVolumeMonthly,
      });
    } catch (e) {
      debugPrint('[Supabase] product snapshot failed: $e');
    }
  }

  /// All keyword snapshots for one keyword + marketplace, newest first.
  Future<List<Map<String, dynamic>>> fetchKeywordSnapshots(
      String keyword, String marketplace) async {
    final c = client;
    if (c == null || currentUser == null) return [];
    final rows = await c
        .from('keyword_snapshots')
        .select()
        .eq('keyword', keyword)
        .eq('marketplace', marketplace)
        .order('created_at', ascending: false)
        .limit(30);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  /// All product snapshots for one shop + marketplace, newest first.
  Future<List<Map<String, dynamic>>> fetchProductSnapshots(
      String shopId, String marketplace) async {
    final c = client;
    if (c == null || currentUser == null) return [];
    final rows = await c
        .from('product_snapshots')
        .select()
        .eq('shop_id', shopId)
        .eq('marketplace', marketplace)
        .order('created_at', ascending: false)
        .limit(30);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  /// Distinct keywords the user has researched (for the Trending screen).
  Future<List<Map<String, dynamic>>> fetchMyKeywordSnapshotKeys() async {
    final c = client;
    if (c == null || currentUser == null) return [];
    final rows = await c
        .from('keyword_snapshots')
        .select('keyword, marketplace, created_at')
        .order('created_at', ascending: false)
        .limit(100);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> signOut() async {
    await client?.auth.signOut();
    notifyListeners();
  }

  // --- Shops & products (user-owned rows) ---

  Future<void> saveShop(ShopifyShop shop) async {
    final c = client;
    final user = currentUser;
    if (c == null || user == null) return; // local-only mode: nothing to sync
    await c.from('shops').upsert({
      'id': shop.id,
      'user_id': user.id,
      'domain': shop.domain,
      'name': shop.name,
      'url': shop.url,
      'total_listings': shop.totalListings,
      'avg_price': shop.avgPrice,
      'opportunity_score': shop.opportunityScore,
      'analysed_at': shop.analysedAt.toIso8601String(),
    });
    // Products are saved in bulk; a failure here must not lose the shop row.
    try {
      await c.from('products').upsert(shop.products.map((p) => {
            'id': p.id,
            'user_id': user.id,
            'shop_id': shop.id,
            'shop_domain': p.shopDomain,
            'title': p.title,
            'handle': p.handle,
            'vendor': p.vendor,
            'product_type': p.productType,
            'price': p.price,
            'compare_at_price':
                p.variants.isEmpty ? null : p.variants.first.compareAtPrice,
            'tags': p.tags,
            'image_urls': p.imageUrls,
            'variants': p.variants.map((v) => v.toJson()).toList(),
            'analysed_at': shop.analysedAt.toIso8601String(),
          }).toList());
    } catch (e) {
      debugPrint('[Supabase] product upsert failed: $e');
    }
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> fetchMyShops() async {
    final c = client;
    if (c == null || currentUser == null) return [];
    final rows = await c
        .from('shops')
        .select()
        .order('analysed_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  // --- Saved items ---

  Future<void> toggleSaved(String itemType, String itemId, bool saved) async {
    final c = client;
    final user = currentUser;
    if (c == null || user == null) return;
    if (saved) {
      await c.from('saved_items').upsert({
        'user_id': user.id,
        'item_type': itemType, // 'shop' or 'product'
        'item_id': itemId,
      });
    } else {
      await c
          .from('saved_items')
          .delete()
          .eq('user_id', user.id)
          .eq('item_type', itemType)
          .eq('item_id', itemId);
    }
  }

  Future<Set<String>> fetchSavedIds(String itemType) async {
    final c = client;
    if (c == null || currentUser == null) return {};
    final rows = await c
        .from('saved_items')
        .select('item_id')
        .eq('item_type', itemType);
    return (rows as List)
        .map((r) => (r as Map)['item_id'].toString())
        .toSet();
  }
}
