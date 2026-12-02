import '../../models/product.dart';

/// Opportunity scores computed ONLY from data Shopify's public endpoint
/// actually returns. There is deliberately no input for rating, sales count
/// or revenue — that data is not public, so this app never shows it.
///
/// Shop score (0–100):
///   40 pts  in-stock variant share   (in-stock variants / all variants)
///   20 pts  variant breadth          (avg variants per product, capped at 10)
///   20 pts  listing count            (products fetched, capped at 50)
///   20 pts  average discount         (mean discount vs compare-at, capped at 30%)
///
/// Product score (0–100):
///   50 pts  in-stock variant share
///   30 pts  discount vs compare-at   (capped at 30%; 0 when no compare-at price)
///   20 pts  variant count            (capped at 10 variants)
///
/// A missing compare-at price scores 0 on discount — it is never invented.
class OpportunityScore {
  OpportunityScore._();

  static int shopScore(List<ShopifyProduct> products) {
    if (products.isEmpty) return 0;
    var totalVariants = 0;
    var inStockVariants = 0;
    var discountSum = 0.0;
    var discountCount = 0;

    for (final p in products) {
      totalVariants += p.variants.length;
      inStockVariants += p.variants.where((v) => v.available).length;
      final d = p.discountFraction;
      if (d != null) {
        discountSum += d;
        discountCount++;
      }
    }

    final inStockShare =
        totalVariants == 0 ? 0.0 : inStockVariants / totalVariants;
    final avgVariants = totalVariants / products.length;
    final avgDiscount =
        discountCount == 0 ? 0.0 : discountSum / discountCount;

    final score = inStockShare * 40 +
        (avgVariants.clamp(0, 10) / 10) * 20 +
        (products.length.clamp(0, 50) / 50) * 20 +
        (avgDiscount.clamp(0, 0.30) / 0.30) * 20;
    return score.round().clamp(0, 100);
  }

  static int productScore(ShopifyProduct product) {
    if (product.variants.isEmpty) return 0;
    final inStockShare = product.variants.where((v) => v.available).length /
        product.variants.length;
    final discount = (product.discountFraction ?? 0).clamp(0, 0.30);
    final score = inStockShare * 50 +
        (discount / 0.30) * 30 +
        (product.variants.length.clamp(0, 10) / 10) * 20;
    return score.round().clamp(0, 100);
  }
}
