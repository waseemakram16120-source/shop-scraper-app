import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../services/backend_client.dart';
import '../../services/settings_service.dart';
import '../../services/supabase_service.dart';

/// Settings: Supabase URL/key, backend URL/token, connection tests, theme.
///
/// Values typed here are stored on-device only (SharedPreferences). Nothing
/// typed here is ever written into source code or committed.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _supabaseUrl;
  late final TextEditingController _supabaseKey;
  late final TextEditingController _backendUrl;
  late final TextEditingController _backendToken;
  // Step 3 provider keys — empty placeholders, no provider reads them yet.
  late final TextEditingController _etsyApiKey;
  late final TextEditingController _ebayClientId;
  late final TextEditingController _ebayClientSecret;
  late final TextEditingController _amazonKey;
  late final TextEditingController _dataForSeoLogin;
  String? _status;

  @override
  void initState() {
    super.initState();
    final s = SettingsService();
    _supabaseUrl = TextEditingController(
        text: s.supabaseUrl.isNotEmpty ? s.supabaseUrl : AppConfig.supabaseUrl);
    _supabaseKey = TextEditingController(
        text: s.supabaseAnonKey.isNotEmpty
            ? s.supabaseAnonKey
            : AppConfig.supabaseAnonKey);
    _backendUrl = TextEditingController(
        text: s.backendUrl.isNotEmpty ? s.backendUrl : AppConfig.backendUrl);
    _backendToken = TextEditingController(
        text: s.backendToken.isNotEmpty
            ? s.backendToken
            : AppConfig.backendApiToken);
    _etsyApiKey = TextEditingController(text: s.etsyApiKey);
    _ebayClientId = TextEditingController(text: s.ebayClientId);
    _ebayClientSecret = TextEditingController(text: s.ebayClientSecret);
    _amazonKey = TextEditingController(text: s.amazonRainforestKey);
    _dataForSeoLogin = TextEditingController(text: s.dataForSeoLogin);
  }

  @override
  void dispose() {
    _supabaseUrl.dispose();
    _supabaseKey.dispose();
    _backendUrl.dispose();
    _backendToken.dispose();
    _etsyApiKey.dispose();
    _ebayClientId.dispose();
    _ebayClientSecret.dispose();
    _amazonKey.dispose();
    _dataForSeoLogin.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await SettingsService().save(
      supabaseUrl: _supabaseUrl.text,
      supabaseAnonKey: _supabaseKey.text,
      backendUrl: _backendUrl.text,
      backendToken: _backendToken.text,
      etsyApiKey: _etsyApiKey.text,
      ebayClientId: _ebayClientId.text,
      ebayClientSecret: _ebayClientSecret.text,
      amazonRainforestKey: _amazonKey.text,
      dataForSeoLogin: _dataForSeoLogin.text,
    );
    setState(() => _status =
        'Saved on this device. Restart the app for a changed Supabase URL/key to take effect.');
  }

  Future<void> _testSupabase() async {
    await _save();
    final ok = await SupabaseService().ping();
    setState(() => _status = ok
        ? 'Supabase OK — connected and the shops table is reachable.'
        : 'Supabase FAILED: ${SupabaseService().lastError ?? 'not configured or unreachable. Check the URL/key and that supabase_schema.sql was run.'}');
  }

  Future<void> _testBackend() async {
    await _save();
    final health = await BackendClient.instance.checkHealth();
    if (health == null) {
      setState(() => _status =
          'Backend FAILED: no /health response at ${BackendClient.instance.isConfigured ? 'the configured URL' : '(no backend URL set)'}. Start it with: cd backend && node server.js');
      return;
    }
    final probe = await BackendClient.instance
        .analyzeShop('https://www.allbirds.com');
    setState(() => _status = probe != null
        ? 'Backend OK — /health + authenticated /shops/analyze both work.'
        : 'Backend /health OK, but authenticated /shops/analyze failed. Check that BACKEND_API_TOKEN matches backend/.env.');
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SettingsService(),
      builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Supabase',
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const Text(
                'From your Supabase project: Settings → API. Leave empty for local-only mode.'),
            const SizedBox(height: 8),
            TextField(
                controller: _supabaseUrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                    labelText: 'Supabase URL',
                    hintText: 'https://YOUR-PROJECT.supabase.co')),
            const SizedBox(height: 8),
            TextField(
                controller: _supabaseKey,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'Supabase anon key',
                    hintText: 'sb_publishable_… (never share it)')),
            const SizedBox(height: 16),
            const Text('Backend (optional)',
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const Text(
                'Node backend in backend/. Without it the app fetches Shopify directly.'),
            const SizedBox(height: 8),
            TextField(
                controller: _backendUrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                    labelText: 'Backend URL',
                    hintText: 'http://localhost:8000/api/v1')),
            const SizedBox(height: 8),
            TextField(
                controller: _backendToken,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'Backend API token',
                    hintText: 'Must match BACKEND_API_TOKEN in backend/.env')),
            const SizedBox(height: 16),
            ElevatedButton(
                onPressed: _save, child: const Text('Save settings')),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                      onPressed: _testSupabase,
                      child: const Text('Test Supabase')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                      onPressed: _testBackend,
                      child: const Text('Test backend')),
                ),
              ],
            ),
            if (_status != null) ...[
              const SizedBox(height: 12),
              Card(
                  child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(_status!))),
            ],
            const SizedBox(height: 16),
            const Text('Step 3 — other marketplaces (live via backend)',
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const Text(
                'Etsy, eBay and Amazon work through the Node backend via official APIs only. Their keys belong in backend/.env (see backend/.env.example) — saving a key here does NOT connect anything; these fields are only a reminder of which key is missing. The backend reports "credentials_required" until its .env has the key.'),
            const SizedBox(height: 8),
            TextField(
                controller: _etsyApiKey,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'Etsy API key (Step 3)',
                    hintText: 'Etsy Open API v3 key')),
            const SizedBox(height: 8),
            TextField(
                controller: _ebayClientId,
                decoration: const InputDecoration(
                    labelText: 'eBay client ID (Step 3)',
                    hintText: 'eBay Browse API client ID')),
            const SizedBox(height: 8),
            TextField(
                controller: _ebayClientSecret,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'eBay client secret (Step 3)',
                    hintText: 'eBay Browse API client secret')),
            const SizedBox(height: 8),
            TextField(
                controller: _amazonKey,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'Amazon / Rainforest API key (Step 3)',
                    hintText: 'RAINFOREST_API_KEY or PA-API 5.0')),
            const SizedBox(height: 8),
            TextField(
                controller: _dataForSeoLogin,
                decoration: const InputDecoration(
                    labelText: 'DataForSEO login (Step 3, keywords)',
                    hintText: 'DataForSEO account login')),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Light theme'),
              value: SettingsService().lightTheme,
              onChanged: (_) => SettingsService().toggleTheme(),
            ),
            const SizedBox(height: 8),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                    'What this app does NOT do:\n• No demo/fake data — a failed fetch shows an error.\n• No invented rating, sales or revenue — a field an API does not return is shown as —.\n• No per-keyword 24h sales/views — no API publishes them. Trending measures the real 24h change from your own snapshots instead.'),
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}
