import 'package:flutter/material.dart';
import '../../core/routes/app_routes.dart';
import '../../services/saved_service.dart';
import '../../shared/widgets/widgets.dart';

/// Saved shops + products (local + Supabase when signed in).
class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SavedService(),
      builder: (context, _) {
        final saved = SavedService();
        final products = saved.savedProductsById.values.toList();
        final shops = saved.savedShopsById.values.toList();
        if (products.isEmpty && shops.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Nothing saved yet.\n\nAnalyse a store, then tap Save on a shop or a product.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (shops.isNotEmpty) ...[
                const Text('Saved shops',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (final shop in shops)
                  Card(
                    child: ListTile(
                      leading: ScoreIndicator(
                          score: shop.opportunityScore, size: 44),
                      title: Text(shop.name),
                      subtitle: Text(
                          '${shop.totalListings} listings • \$${shop.avgPrice.toStringAsFixed(2)} avg'),
                      trailing: IconButton(
                        icon: const Icon(Icons.bookmark),
                        onPressed: () => saved.toggleShop(shop),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
              ],
              if (products.isNotEmpty) ...[
                const Text('Saved products',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = c.maxWidth > 1000
                        ? 4
                        : c.maxWidth > 700
                            ? 3
                            : 2;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.72,
                      ),
                      itemCount: products.length,
                      itemBuilder: (context, i) => ProductCard(
                        product: products[i],
                        isSaved: true,
                        onToggleSaved: () =>
                            saved.toggleProduct(products[i]),
                        onTap: () => Navigator.pushNamed(
                            context, AppRoutes.productDetails,
                            arguments: products[i]),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
