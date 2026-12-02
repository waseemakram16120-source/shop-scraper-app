import 'package:flutter/material.dart';
import '../../core/utils/opportunity_score.dart';
import '../../models/product.dart';

/// Circular 0–100 score badge. The tooltip states what the score is made of,
/// so a number is never shown without its meaning.
class ScoreIndicator extends StatelessWidget {
  final int score;
  final double size;
  const ScoreIndicator({super.key, required this.score, this.size = 56});

  Color get _color =>
      score >= 70 ? const Color(0xFFB7F34A) : score >= 40 ? const Color(0xFFFFB800) : const Color(0xFFFF5C5C);

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message:
          'Opportunity score $score/100 — from live data only: in-stock share, variants, listings, discount. No rating or sales are invented.',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(
                value: score / 100,
                strokeWidth: 5,
                backgroundColor: Theme.of(context).dividerColor,
                valueColor: AlwaysStoppedAnimation(_color),
              ),
            ),
            Text('$score',
                style:
                    TextStyle(fontWeight: FontWeight.w800, fontSize: size * 0.28)),
          ],
        ),
      ),
    );
  }
}

/// Small KPI card for the dashboard / shop summary.
class MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;
  const MetricCard(
      {super.key, required this.label, required this.value, this.sub});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.color
                        ?.withOpacity(0.7))),
            const SizedBox(height: 6),
            Text(value,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            if (sub != null) ...[
              const SizedBox(height: 2),
              Text(sub!, style: const TextStyle(fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}

/// One product row/card used by Analyzer, Research and Saved.
class ProductCard extends StatelessWidget {
  final ShopifyProduct product;
  final VoidCallback? onTap;
  final VoidCallback? onToggleSaved;
  final bool isSaved;
  const ProductCard({
    super.key,
    required this.product,
    this.onTap,
    this.onToggleSaved,
    this.isSaved = false,
  });

  @override
  Widget build(BuildContext context) {
    final score = OpportunityScore.productScore(product);
    final discount = product.discountFraction;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: product.imageUrls.isEmpty
                  ? Container(
                      color: Theme.of(context).dividerColor,
                      child: const Icon(Icons.image_not_supported_outlined,
                          size: 40))
                  : Image.network(product.imageUrls.first,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                          color: Theme.of(context).dividerColor,
                          child: const Icon(Icons.broken_image_outlined))),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(product.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 14)),
                      ),
                      ScoreIndicator(score: score, size: 40),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '\$${product.price.toStringAsFixed(2)}'
                    '${product.maxPrice > product.price ? ' – \$${product.maxPrice.toStringAsFixed(2)}' : ''}'
                    '${discount != null ? '  •  ${(discount * 100).round()}% off' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${product.variants.length} variants • '
                    '${product.inStock ? 'In stock' : 'Out of stock'}'
                    '${product.productType.isNotEmpty ? ' • ${product.productType}' : ''}',
                    style: const TextStyle(fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (onToggleSaved != null)
                        TextButton.icon(
                          onPressed: onToggleSaved,
                          icon: Icon(isSaved
                              ? Icons.bookmark
                              : Icons.bookmark_border),
                          label: Text(isSaved ? 'Saved' : 'Save'),
                        ),
                      const Spacer(),
                      Text(product.vendor,
                          style: const TextStyle(fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
