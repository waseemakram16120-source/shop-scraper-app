import '../core/utils/opportunity_score.dart';
import 'product.dart';

/// A Shopify storefront as analysed live.
///
/// Only fields Shopify actually exposes are stored: domain, name, listing
/// count, average price and the opportunity score computed from those.
/// Deliberately NO rating, total sales or monthly revenue — the public
/// endpoint does not expose them and this app does not invent them.
class ShopifyShop {
  final String id;
  final String domain;
  final String name;
  final String url;
  final List<ShopifyProduct> products;
  final DateTime analysedAt;

  /// Marketplace this shop came from ('Shopify' by default).
  final String marketplace;

  /// Shop description when the source API returns one, else ''.
  final String description;

  const ShopifyShop({
    required this.id,
    required this.domain,
    required this.name,
    required this.url,
    required this.products,
    required this.analysedAt,
    this.marketplace = 'Shopify',
    this.description = '',
  });

  int get totalListings => products.length;

  double get avgPrice {
    if (products.isEmpty) return 0.0;
    final sum = products.fold<double>(0, (s, p) => s + p.price);
    return sum / products.length;
  }

  int get inStockCount => products.where((p) => p.inStock).length;

  int get opportunityScore => OpportunityScore.shopScore(products);

  String get logoUrl =>
      products.isEmpty || products.first.imageUrls.isEmpty
          ? ''
          : products.first.imageUrls.first;

  Map<String, dynamic> toJson() => {
        'id': id,
        'domain': domain,
        'name': name,
        'url': url,
        'total_listings': totalListings,
        'avg_price': double.parse(avgPrice.toStringAsFixed(2)),
        'opportunity_score': opportunityScore,
        'analysed_at': analysedAt.toIso8601String(),
        'marketplace': marketplace,
      };

  /// Builds a shop from a backend `/shops/analyze` response
  /// (common shape). Rating/sales stay out — the model does not have them.
  factory ShopifyShop.fromBackendJson(
      Map<String, dynamic> shopJson, List<ShopifyProduct> products) {
    final url = (shopJson['url'] ?? '').toString();
    final host = Uri.tryParse(url)?.host ?? '';
    return ShopifyShop(
      id: (shopJson['id'] ?? '').toString(),
      domain: host,
      name: (shopJson['name'] ?? 'Store').toString(),
      url: url,
      products: products,
      analysedAt: DateTime.now(),
      marketplace: (shopJson['marketplace'] ?? 'Shopify').toString(),
      description: (shopJson['description'] ?? '').toString(),
    );
  }
}
