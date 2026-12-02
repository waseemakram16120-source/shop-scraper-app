import 'product_variant.dart';

/// A Shopify product parsed from `/products.json`.
///
/// Notes on the real payload (verified 2026-12-02 on allbirds.com):
/// - `tags` is a **comma-separated string**, not a list.
/// - `compare_at_price` may be null/empty — that means "no discount", not 0.
/// - There is NO rating, sales count or revenue in this payload. This model
///   has no such fields on purpose: the app must not display what it cannot
///   measure.
class ShopifyProduct {
  final String id;
  final String shopDomain;
  final String shopName;
  final String title;
  final String handle;
  final String vendor;
  final String productType;
  final String description;
  final List<String> tags;
  final List<String> imageUrls;
  final List<ProductVariant> variants;
  final DateTime? createdAt;

  /// Marketplace this product came from ('Shopify' by default).
  /// The class name is historic — the model is now the generic product
  /// model for all four marketplaces.
  final String marketplace;

  /// Rating / review count ONLY when the source API returns them
  /// (Amazon/Rainforest does; Shopify/Etsy/eBay do not). Null means
  /// "not available from this API" — never an invented 4.8.
  final double? rating;
  final int? reviewCount;

  /// Direct listing URL from the backend (Etsy/eBay/Amazon). Empty for
  /// Shopify products, whose URL is built from domain + handle.
  final String externalUrl;

  const ShopifyProduct({
    required this.id,
    required this.shopDomain,
    required this.shopName,
    required this.title,
    required this.handle,
    required this.vendor,
    required this.productType,
    required this.description,
    required this.tags,
    required this.imageUrls,
    required this.variants,
    this.createdAt,
    this.marketplace = 'Shopify',
    this.rating,
    this.reviewCount,
    this.externalUrl = '',
  });

  factory ShopifyProduct.fromJson(
    Map<String, dynamic> json, {
    required String shopDomain,
    required String shopName,
  }) {
    // Tags: string "a, b, c" in products.json; tolerate a list too.
    final rawTags = json['tags'];
    final List<String> tags;
    if (rawTags is List) {
      tags = rawTags.map((t) => t.toString().trim()).where((t) => t.isNotEmpty).toList();
    } else if (rawTags is String) {
      tags = rawTags.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
    } else {
      tags = const [];
    }

    final rawImages = json['images'];
    final imageUrls = <String>[];
    if (rawImages is List) {
      for (final im in rawImages) {
        if (im is Map && (im['src'] ?? '').toString().startsWith('http')) {
          imageUrls.add(im['src'].toString());
        }
      }
    }

    final rawVariants = json['variants'];
    final variants = <ProductVariant>[];
    if (rawVariants is List) {
      for (final v in rawVariants) {
        if (v is Map<String, dynamic>) {
          variants.add(ProductVariant.fromJson(v));
        } else if (v is Map) {
          variants.add(
              ProductVariant.fromJson(Map<String, dynamic>.from(v)));
        }
      }
    }

    final bodyHtml = (json['body_html'] ?? '').toString();
    final description = bodyHtml
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return ShopifyProduct(
      id: 'shopify_${shopDomain}_${json['id']}',
      shopDomain: shopDomain,
      shopName: shopName,
      title: (json['title'] ?? 'Untitled product').toString(),
      handle: (json['handle'] ?? '').toString(),
      vendor: (json['vendor'] ?? '').toString(),
      productType: (json['product_type'] ?? '').toString(),
      description: description,
      tags: tags,
      imageUrls: imageUrls,
      variants: variants,
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()),
    );
  }

  /// Parses one product in the backend's common shape
  /// (backend/services/*.js): fields are imageUrls / category / price /
  /// originalPrice / rating / reviewCount, with variants in the same
  /// shape as Shopify's. Used for Etsy / eBay / Amazon results and for
  /// backend Shopify results. Null rating/reviewCount stay null.
  factory ShopifyProduct.fromBackendJson(Map<String, dynamic> json) {
    final rawImages = json['imageUrls'];
    final imageUrls = <String>[];
    if (rawImages is List) {
      for (final im in rawImages) {
        if (im.toString().startsWith('http')) imageUrls.add(im.toString());
      }
    }
    final rawVariants = json['variants'];
    final variants = <ProductVariant>[];
    if (rawVariants is List) {
      for (final v in rawVariants) {
        if (v is Map<String, dynamic>) {
          variants.add(ProductVariant(
            id: (v['id'] ?? '').toString(),
            title: (v['title'] ?? '').toString(),
            price: double.tryParse((v['price'] ?? '0').toString()) ?? 0.0,
            compareAtPrice: v['compare_at_price'] == null
                ? null
                : double.tryParse(v['compare_at_price'].toString()),
            sku: v['sku']?.toString(),
            available: v['available'] == true,
            option1: v['option1']?.toString(),
            option2: v['option2']?.toString(),
          ));
        }
      }
    }
    // A backend product with no variants still needs one variant so the
    // price getters work: use the top-level price as a single variant.
    if (variants.isEmpty) {
      final price = double.tryParse((json['price'] ?? '0').toString()) ?? 0.0;
      variants.add(ProductVariant(
        id: (json['listingId'] ?? json['id'] ?? '').toString(),
        title: 'Default',
        price: price,
        compareAtPrice: json['originalPrice'] == null
            ? null
            : double.tryParse(json['originalPrice'].toString()),
        available: (json['stockStatus'] ?? '').toString() != 'Out of Stock',
      ));
    }
    final marketplace = (json['marketplace'] ?? 'Shopify').toString();
    final domain = marketplace == 'Shopify'
        ? (json['shopDomain'] ?? '').toString()
        : '';
    return ShopifyProduct(
      id: (json['id'] ?? '').toString(),
      shopDomain: domain,
      shopName: (json['shopName'] ?? json['vendor'] ?? json['brand'] ?? '').toString(),
      title: (json['title'] ?? 'Untitled product').toString(),
      handle: (json['handle'] ?? '').toString(),
      vendor: (json['vendor'] ?? json['brand'] ?? '').toString(),
      productType: (json['category'] ?? json['product_type'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      tags: (json['tags'] is List)
          ? (json['tags'] as List).map((t) => t.toString()).toList()
          : const [],
      imageUrls: imageUrls,
      variants: variants,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()),
      marketplace: marketplace,
      externalUrl: (json['productUrl'] ?? '').toString(),
      rating: json['rating'] == null
          ? null
          : double.tryParse(json['rating'].toString()),
      reviewCount: json['reviewCount'] == null
          ? null
          : int.tryParse(json['reviewCount'].toString()),
    );
  }

  /// Lowest variant price (the price shown in lists).
  double get price =>
      variants.isEmpty ? 0.0 : variants.map((v) => v.price).reduce((a, b) => a < b ? a : b);

  /// Highest variant price.
  double get maxPrice =>
      variants.isEmpty ? 0.0 : variants.map((v) => v.price).reduce((a, b) => a > b ? a : b);

  /// Discount of the cheapest variant vs its compare-at price, 0–1, or null.
  double? get discountFraction {
    ProductVariant? cheapest;
    for (final v in variants) {
      if (cheapest == null || v.price < cheapest.price) cheapest = v;
    }
    return cheapest?.discountFraction;
  }

  bool get inStock => variants.any((v) => v.available);

  /// Link to open the listing: the backend's productUrl for Etsy/eBay/
  /// Amazon, otherwise the Shopify storefront URL.
  String get url => externalUrl.isNotEmpty
      ? externalUrl
      : (marketplace == 'Shopify' && shopDomain.isNotEmpty
          ? 'https://$shopDomain/products/$handle'
          : '');

  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_domain': shopDomain,
        'shop_name': shopName,
        'title': title,
        'handle': handle,
        'vendor': vendor,
        'product_type': productType,
        'description': description,
        'tags': tags,
        'image_urls': imageUrls,
        'variants': variants.map((v) => v.toJson()).toList(),
        'created_at': createdAt?.toIso8601String(),
        'marketplace': marketplace,
        'rating': rating,
        'review_count': reviewCount,
      };
}

/// Parses the top level of a `/products.json` response.
/// Returns an empty list (never throws) when the payload is not a product list.
List<ShopifyProduct> parseProductsJson(
  Map<String, dynamic> decoded, {
  required String shopDomain,
  required String shopName,
}) {
  final raw = decoded['products'];
  if (raw is! List) return [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map((p) => ShopifyProduct.fromJson(p,
          shopDomain: shopDomain, shopName: shopName))
      .toList();
}

/// Parses a backend `/products/search` or `/shops/analyze` product list
/// (common shape from backend/services/*.js). Returns empty, never throws.
List<ShopifyProduct> parseBackendProducts(Map<String, dynamic> decoded) {
  final raw = decoded['products'];
  if (raw is! List) return [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(ShopifyProduct.fromBackendJson)
      .toList();
}
