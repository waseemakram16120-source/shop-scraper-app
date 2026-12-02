import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// On-device settings, stored in SharedPreferences.
///
/// These are values the USER types in (or that come from --dart-define via
/// AppConfig). No secret is ever written into source code. Settings values
/// override --dart-define when present, so Waseem can change them in the app
/// without rebuilding.
class SettingsService extends ChangeNotifier {
  static final SettingsService _instance = SettingsService._internal();
  factory SettingsService() => _instance;
  SettingsService._internal();

  static const _kSupabaseUrl = 'supabase_url';
  static const _kSupabaseKey = 'supabase_anon_key';
  static const _kBackendUrl = 'backend_url';
  static const _kBackendToken = 'backend_api_token';
  static const _kLightTheme = 'light_theme';
  // Step 3 provider keys — empty by design. These are placeholders so the
  // Settings screen already has the fields; no provider reads them yet.
  // Their real home is backend/.env (see backend/.env.example).
  static const _kEtsyApiKey = 'etsy_api_key';
  static const _kEbayClientId = 'ebay_client_id';
  static const _kEbayClientSecret = 'ebay_client_secret';
  static const _kAmazonKey = 'amazon_rainforest_key';
  static const _kDataForSeoLogin = 'dataforseo_login';

  String supabaseUrl = '';
  String supabaseAnonKey = '';
  String backendUrl = '';
  String backendToken = '';
  bool lightTheme = false;

  String etsyApiKey = '';
  String ebayClientId = '';
  String ebayClientSecret = '';
  String amazonRainforestKey = '';
  String dataForSeoLogin = '';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    supabaseUrl = prefs.getString(_kSupabaseUrl) ?? '';
    supabaseAnonKey = prefs.getString(_kSupabaseKey) ?? '';
    backendUrl = prefs.getString(_kBackendUrl) ?? '';
    backendToken = prefs.getString(_kBackendToken) ?? '';
    lightTheme = prefs.getBool(_kLightTheme) ?? false;
    etsyApiKey = prefs.getString(_kEtsyApiKey) ?? '';
    ebayClientId = prefs.getString(_kEbayClientId) ?? '';
    ebayClientSecret = prefs.getString(_kEbayClientSecret) ?? '';
    amazonRainforestKey = prefs.getString(_kAmazonKey) ?? '';
    dataForSeoLogin = prefs.getString(_kDataForSeoLogin) ?? '';
    notifyListeners();
  }

  Future<void> save({
    String? supabaseUrl,
    String? supabaseAnonKey,
    String? backendUrl,
    String? backendToken,
    String? etsyApiKey,
    String? ebayClientId,
    String? ebayClientSecret,
    String? amazonRainforestKey,
    String? dataForSeoLogin,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (supabaseUrl != null) {
      this.supabaseUrl = supabaseUrl.trim();
      await prefs.setString(_kSupabaseUrl, this.supabaseUrl);
    }
    if (supabaseAnonKey != null) {
      this.supabaseAnonKey = supabaseAnonKey.trim();
      await prefs.setString(_kSupabaseKey, this.supabaseAnonKey);
    }
    if (backendUrl != null) {
      this.backendUrl = backendUrl.trim().replaceAll(RegExp(r'/+$'), '');
      await prefs.setString(_kBackendUrl, this.backendUrl);
    }
    if (backendToken != null) {
      this.backendToken = backendToken.trim();
      await prefs.setString(_kBackendToken, this.backendToken);
    }
    if (etsyApiKey != null) {
      this.etsyApiKey = etsyApiKey.trim();
      await prefs.setString(_kEtsyApiKey, this.etsyApiKey);
    }
    if (ebayClientId != null) {
      this.ebayClientId = ebayClientId.trim();
      await prefs.setString(_kEbayClientId, this.ebayClientId);
    }
    if (ebayClientSecret != null) {
      this.ebayClientSecret = ebayClientSecret.trim();
      await prefs.setString(_kEbayClientSecret, this.ebayClientSecret);
    }
    if (amazonRainforestKey != null) {
      this.amazonRainforestKey = amazonRainforestKey.trim();
      await prefs.setString(_kAmazonKey, this.amazonRainforestKey);
    }
    if (dataForSeoLogin != null) {
      this.dataForSeoLogin = dataForSeoLogin.trim();
      await prefs.setString(_kDataForSeoLogin, this.dataForSeoLogin);
    }
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    lightTheme = !lightTheme;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kLightTheme, lightTheme);
    notifyListeners();
  }
}
