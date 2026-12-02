import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/utils/opportunity_score.dart';
import '../../models/product.dart';
import '../../services/saved_service.dart';
import '../../shared/widgets/widgets.dart';

/// Product detail: gallery, price/discount, variants table, tags and the
/// score breakdown. Shows "no rating / no sales data" explicitly — Shopify's
/// public endpoint does not provide them.
class ProductDetailsScreen extends StatelessWidget {
  final ShopifyProduct product;
  const ProductDetailsScreen({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final score = OpportunityScore.productScore(product);
    final discount = product.discountFraction;
    return Scaffold(
      appBar: AppBar(
        title: Text(product.title,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Open on store',
            icon: const Icon(Icons.open_in_new),
            onPressed: () async {
              final uri = Uri.parse(product.url);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri,
                    mode: LaunchMode.externalApplication);
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (product.imageUrls.isNotEmpty)
              SizedBox(
                height: 280,
                child: PageView.builder(
                  itemCount: product.imageUrls.length,
                  itemBuilder: (context, i) => ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(product.imageUrls[i],
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                            Icons.broken_image_outlined, size: 48)),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(product.title,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800)),
                ),
                ScoreIndicator(score: score, size: 64),
              ],
            ),
            const SizedBox(height: 4),
            Text('${product.vendor}'
                '${product.productType.isNotEmpty ? ' • ${product.productType}' : ''}'
                ' • ${product.shopDomain}'),
            const SizedBox(height: 8),
            Text(
              '\$${product.price.toStringAsFixed(2)}'
              '${product.maxPrice > product.price ? ' – \$${product.maxPrice.toStringAsFixed(2)}' : ''}'
              '${discount != null ? '  •  ${(discount * 100).round()}% off compare-at' : ''}',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'No rating / sales data: Shopify\'s public endpoint does not expose them, so this app does not show them.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 16),
            const Text('Score breakdown (live data only)',
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Text(
                'In-stock variants: ${product.variants.where((v) => v.available).length}/${product.variants.length} • '
                'Discount: ${discount == null ? 'none (no compare-at price)' : '${(discount * 100).round()}%'} • '
                'Variants: ${product.variants.length}'),
            const SizedBox(height: 16),
            const Text('Variants',
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Table(
              border: TableBorder.all(
                  color: Theme.of(context).dividerColor),
              columnWidths: const {
                0: FlexColumnWidth(2),
                1: FlexColumnWidth(1),
                2: FlexColumnWidth(1),
              },
              children: [
                const TableRow(children: [
                  Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Variant',
                          style: TextStyle(fontWeight: FontWeight.w700))),
                  Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Price',
                          style: TextStyle(fontWeight: FontWeight.w700))),
                  Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Stock',
                          style: TextStyle(fontWeight: FontWeight.w700))),
                ]),
                for (final v in product.variants)
                  TableRow(children: [
                    Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                            '${v.title}${v.sku != null ? '\nSKU: ${v.sku}' : ''}')),
                    Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text('\$${v.price.toStringAsFixed(2)}')),
                    Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(v.available ? 'In stock' : 'Out')),
                  ]),
              ],
            ),
            if (product.tags.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Tags',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children:
                      product.tags.map((t) => Chip(label: Text(t))).toList()),
            ],
            if (product.description.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Description',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(product.description),
            ],
            const SizedBox(height: 20),
            AnimatedBuilder(
              animation: SavedService(),
              builder: (context, _) => ElevatedButton.icon(
                onPressed: () => SavedService().toggleProduct(product),
                icon: Icon(SavedService().isProductSaved(product.id)
                    ? Icons.bookmark
                    : Icons.bookmark_border),
                label: Text(SavedService().isProductSaved(product.id)
                    ? 'Saved'
                    : 'Save product'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
