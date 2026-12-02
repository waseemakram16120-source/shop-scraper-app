/// App configuration.
///
/// SECURITY RULE: no secret is ever hardcoded here. Every value comes from
/// `--dart-define` at build/run time, or from values the user types into
/// Settings (stored on-device in SharedPreferences, see SettingsService).
/// If a value is missing, the app runs in local-only / direct mode instead of
/// failing — see [isSupabaseConfigured] and [isBackendConfigured].
class AppConfig {
  AppConfig._();

  /// Supabase project URL, e.g. https://xyzcompany.supabase.co
  /// Pass with: --dart-define=SUPABASE_URL=...
  static const String supabaseUrl =
      String.fromEnvironment('SUPABASE_URL', defaultValue: '');

  /// Supabase publishable (anon) key.
  /// Pass with: --dart-define=SUPABASE_ANON_KEY=...
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

  /// Base URL of the Node backend, e.g. http://localhost:8000/api/v1
  /// Pass with: --dart-define=BACKEND_URL=...
  /// Empty = direct mode (Flutter calls Shopify /products.json itself).
  static const String backendUrl =
      String.fromEnvironment('BACKEND_URL', defaultValue: '');

  /// Bearer token the backend requires on every /api/v1 endpoint.
  /// Pass with: --dart-define=BACKEND_API_TOKEN=...
  /// Must match BACKEND_API_TOKEN in backend/.env. Never commit a real value.
  static const String backendApiToken =
      String.fromEnvironment('BACKEND_API_TOKEN', defaultValue: '');

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static bool get isBackendConfigured =>
      backendUrl.isNotEmpty && backendApiToken.isNotEmpty;
}
