import 'package:flutter/material.dart';
import '../../core/constants/app_strings.dart';
import '../../core/routes/app_routes.dart';
import '../../features/competitor_analysis/competitor_analysis_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/keyword_research/keyword_research_screen.dart';
import '../../features/product_research/product_research_screen.dart';
import '../../features/saved/saved_screen.dart';
import '../../features/shop_analyzer/shop_analyzer_screen.dart';
import '../../services/settings_service.dart';
import '../../services/supabase_service.dart';

/// Responsive shell: desktop sidebar at width >= 900px, mobile bottom nav
/// (Home / Analyzer / Research / Saved). Settings + auth live in the app bar.
class MainShell extends StatefulWidget {
  final int initialIndex;
  const MainShell({super.key, this.initialIndex = 0});

  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> {
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
  }

  void switchTab(int index) => setState(() => _index = index);

  Widget _page(int index) {
    switch (index) {
      case 0:
        return DashboardScreen(onNavigateTab: switchTab);
      case 1:
        return const ShopAnalyzerScreen();
      case 2:
        return const ProductResearchScreen();
      case 3:
        return const SavedScreen();
      case 4:
        return const CompetitorAnalysisScreen();
      case 5:
        return const KeywordResearchScreen();
      default:
        return DashboardScreen(onNavigateTab: switchTab);
    }
  }

  static const _titles = [
    'Home',
    'Shop Analyzer',
    'Product Research',
    'Saved',
    'Competitors',
    'Trending Keywords',
  ];

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;
    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              extended: true,
              minExtendedWidth: 220,
              selectedIndex: _index,
              onDestinationSelected: switchTab,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('🛍️ Shop Scraper',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              ),
              destinations: const [
                NavigationRailDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard),
                    label: Text(AppStrings.navHome)),
                NavigationRailDestination(
                    icon: Icon(Icons.storefront_outlined),
                    selectedIcon: Icon(Icons.storefront),
                    label: Text(AppStrings.navAnalyzer)),
                NavigationRailDestination(
                    icon: Icon(Icons.search_outlined),
                    selectedIcon: Icon(Icons.search),
                    label: Text(AppStrings.navResearch)),
                NavigationRailDestination(
                    icon: Icon(Icons.bookmark_border),
                    selectedIcon: Icon(Icons.bookmark),
                    label: Text(AppStrings.navSaved)),
                NavigationRailDestination(
                    icon: Icon(Icons.compare_arrows_outlined),
                    selectedIcon: Icon(Icons.compare_arrows),
                    label: Text(AppStrings.navCompetitors)),
                NavigationRailDestination(
                    icon: Icon(Icons.trending_up_outlined),
                    selectedIcon: Icon(Icons.trending_up),
                    label: Text(AppStrings.navTrending)),
              ],
              trailing: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextButton.icon(
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.settings),
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text(AppStrings.navSettings),
                  ),
                  TextButton.icon(
                    onPressed: () => SettingsService().toggleTheme(),
                    icon: Icon(SettingsService().lightTheme
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined),
                    label: Text(SettingsService().lightTheme
                        ? 'Dark theme'
                        : 'Light theme'),
                  ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                children: [
                  AppBar(
                    title: Text(_titles[_index]),
                    actions: [
                      IconButton(
                        tooltip: 'Settings',
                        icon: const Icon(Icons.settings_outlined),
                        onPressed: () => Navigator.pushNamed(
                            context, AppRoutes.settings),
                      ),
                      IconButton(
                        tooltip: SupabaseService().isSignedIn
                            ? 'Sign out'
                            : 'Sign in',
                        icon: Icon(SupabaseService().isSignedIn
                            ? Icons.logout
                            : Icons.login),
                        onPressed: () async {
                          if (SupabaseService().isSignedIn) {
                            await SupabaseService().signOut();
                            setState(() {});
                          } else {
                            if (context.mounted) {
                              Navigator.pushNamed(context, AppRoutes.login);
                            }
                          }
                        },
                      ),
                    ],
                  ),
                  Expanded(child: _page(_index)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          IconButton(
            tooltip: SettingsService().lightTheme
                ? 'Dark theme'
                : 'Light theme',
            icon: Icon(SettingsService().lightTheme
                ? Icons.dark_mode_outlined
                : Icons.light_mode_outlined),
            onPressed: () => SettingsService().toggleTheme(),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.settings),
          ),
        ],
      ),
      body: _page(_index),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _index,
        onTap: switchTab,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: AppStrings.navHome),
          BottomNavigationBarItem(
              icon: Icon(Icons.storefront_outlined),
              activeIcon: Icon(Icons.storefront),
              label: AppStrings.navAnalyzer),
          BottomNavigationBarItem(
              icon: Icon(Icons.search_outlined),
              activeIcon: Icon(Icons.search),
              label: AppStrings.navResearch),
          BottomNavigationBarItem(
              icon: Icon(Icons.bookmark_border),
              activeIcon: Icon(Icons.bookmark),
              label: AppStrings.navSaved),
          BottomNavigationBarItem(
              icon: Icon(Icons.compare_arrows_outlined),
              activeIcon: Icon(Icons.compare_arrows),
              label: AppStrings.navCompetitors),
          BottomNavigationBarItem(
              icon: Icon(Icons.trending_up_outlined),
              activeIcon: Icon(Icons.trending_up),
              label: AppStrings.navTrending),
        ],
      ),
    );
  }
}
