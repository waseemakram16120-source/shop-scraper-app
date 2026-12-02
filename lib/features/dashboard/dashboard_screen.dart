import 'package:flutter/material.dart';
import '../../core/constants/app_strings.dart';
import '../../core/routes/app_routes.dart';
import '../../services/providers/registry.dart';
import '../../services/saved_service.dart';
import '../../services/supabase_service.dart';
import '../../shared/widgets/widgets.dart';

/// Home: last analysed shop at a glance, quick analyze box, and the honest
/// scope card (Shopify only, no fake numbers).
class DashboardScreen extends StatelessWidget {
  final void Function(int index) onNavigateTab;
  const DashboardScreen({super.key, required this.onNavigateTab});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SavedService(),
      builder: (context, _) {
        final shop = SavedService().lastShop;
        final signedIn = SupabaseService().isSignedIn;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('4 marketplaces, live only',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text(AppStrings.appTagline),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.verified_outlined,
                              color: Color(0xFF00A878)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              signedIn
                                  ? 'Signed in as ${SupabaseService().currentUser?.email ?? ''}'
                                  : 'Local-only mode — sign in to sync saved shops to Supabase.',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(AppStrings.shopifyOnlyNote,
                          style: TextStyle(
                              color: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.color
                                  ?.withOpacity(0.7))),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: () => onNavigateTab(1),
                        icon: const Icon(Icons.storefront_outlined),
                        label: const Text(AppStrings.analyzeButton),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Marketplaces',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      for (final p in MarketplaceRegistry.all)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            p.isLive
                                ? Icons.check_circle
                                : Icons.hourglass_empty,
                            color: p.isLive
                                ? const Color(0xFF00A878)
                                : null,
                          ),
                          title: Text(p.displayName),
                          subtitle: Text(p.statusLabel),
                        ),
                      const Text(
                        'Shopify needs no key. Etsy, eBay and Amazon go through the backend via official APIs only — add their keys in backend/.env (see Settings → Step 3 section). A marketplace without its key reports "credentials_required" instead of fake data.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (shop == null)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                        'No store analysed yet.\n\nTry the Analyzer with https://www.allbirds.com — live products, prices and variants, no API key needed.'),
                  ),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: Text('Last analysed: ${shop.name}',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                    ),
                    ScoreIndicator(score: shop.opportunityScore),
                  ],
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    final wide = c.maxWidth > 700;
                    final cards = [
                      MetricCard(
                          label: 'Listings (live)',
                          value: '${shop.totalListings}'),
                      MetricCard(
                          label: 'Avg. price',
                          value:
                              '\$${shop.avgPrice.toStringAsFixed(2)}'),
                      MetricCard(
                          label: 'In stock',
                          value:
                              '${shop.inStockCount} / ${shop.totalListings}'),
                      MetricCard(
                          label: 'Opportunity',
                          value: '${shop.opportunityScore}/100',
                          sub: 'Real-data score only'),
                    ];
                    return GridView.count(
                      crossAxisCount: wide ? 4 : 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.6,
                      children: cards,
                    );
                  },
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => onNavigateTab(1),
                  child: const Text('Open full analysis →'),
                ),
                TextButton(
                  onPressed: () => Navigator.pushNamed(
                      context, AppRoutes.settings),
                  child: const Text('Settings — Supabase & backend →'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
