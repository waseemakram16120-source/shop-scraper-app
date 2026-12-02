/// One variant of a Shopify product, exactly as `/products.json` returns it.
/// No field here is invented: price / compare-at / SKU / availability come
/// from the live JSON; `available` is false when the variant is sold out.
class ProductVariant {
  final String id;
  final String title;
  final double price;
  final double? compareAtPrice;
  final String? sku;
  final bool available;
  final String? option1;
  final String? option2;

  const ProductVariant({
    required this.id,
    required this.title,
    required this.price,
    this.compareAtPrice,
    this.sku,
    required this.available,
    this.option1,
    this.option2,
  });

  factory ProductVariant.fromJson(Map<String, dynamic> json) {
    double parsePrice(Object? v) =>
        double.tryParse((v ?? '0').toString()) ?? 0.0;
    final compareRaw = json['compare_at_price'];
    final compare = compareRaw == null || compareRaw.toString().isEmpty
        ? null
        : double.tryParse(compareRaw.toString());
    return ProductVariant(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      price: parsePrice(json['price']),
      compareAtPrice: compare,
      sku: (json['sku'] as String?)?.trim().isEmpty == true
          ? null
          : json['sku']?.toString(),
      // Shopify products.json uses `available` (bool).
      available: json['available'] == true,
      option1: json['option1']?.toString(),
      option2: json['option2']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'price': price,
        'compare_at_price': compareAtPrice,
        'sku': sku,
        'available': available,
        'option1': option1,
        'option2': option2,
      };

  /// Discount of this variant vs its compare-at price, 0–1.
  /// Null when there is no compare-at price (or it is not above the price).
  double? get discountFraction {
    if (compareAtPrice == null || compareAtPrice! <= price) return null;
    return (compareAtPrice! - price) / compareAtPrice!;
  }
}
