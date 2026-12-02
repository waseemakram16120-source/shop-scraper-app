import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app.dart';
import 'services/saved_service.dart';
import 'services/settings_service.dart';
import 'services/supabase_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF171717),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Load on-device settings first (theme + user-entered URLs/tokens).
  await SettingsService().load();
  await SavedService().load();

  // Launch immediately; Supabase initialises in the background and never
  // blocks the UI. Without credentials the app runs local-only.
  runApp(const ShopScraperApp());
  unawaited(SupabaseService().init());
}
