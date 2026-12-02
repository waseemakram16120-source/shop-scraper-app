import 'package:flutter/material.dart';
import 'core/constants/app_strings.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/competitor_analysis/competitor_analysis_screen.dart';
import 'features/keyword_research/keyword_research_screen.dart';
import 'features/product_details/product_details_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/splash/splash_screen.dart';
import 'models/product.dart';
import 'services/settings_service.dart';
import 'shared/navigation/main_shell.dart';

class ShopScraperApp extends StatelessWidget {
  const ShopScraperApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SettingsService(),
      builder: (context, _) {
        final light = SettingsService().lightTheme;
        return MaterialApp(
          title: AppStrings.appName,
          debugShowCheckedModeBanner: false,
          theme: light ? AppTheme.light : AppTheme.dark,
          initialRoute: AppRoutes.splash,
          routes: {
            AppRoutes.splash: (context) => const SplashScreen(),
            AppRoutes.login: (context) => const LoginScreen(),
            AppRoutes.register: (context) => const RegisterScreen(),
            AppRoutes.mainShell: (context) => const MainShell(),
            AppRoutes.dashboard: (context) => const MainShell(initialIndex: 0),
            AppRoutes.shopAnalyzer: (context) =>
                const MainShell(initialIndex: 1),
            AppRoutes.productResearch: (context) =>
                const MainShell(initialIndex: 2),
            AppRoutes.saved: (context) => const MainShell(initialIndex: 3),
            AppRoutes.competitors: (context) =>
                const MainShell(initialIndex: 4),
            AppRoutes.trending: (context) =>
                const MainShell(initialIndex: 5),
            AppRoutes.settings: (context) => const SettingsScreen(),
          },
          onGenerateRoute: (settings) {
            if (settings.name == AppRoutes.productDetails &&
                settings.arguments is ShopifyProduct) {
              return MaterialPageRoute(
                builder: (context) => ProductDetailsScreen(
                    product: settings.arguments as ShopifyProduct),
              );
            }
            return null;
          },
        );
      },
    );
  }
}
