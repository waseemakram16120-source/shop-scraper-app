import 'package:flutter_test/flutter_test.dart';
import 'package:shop_scraper_app/core/utils/opportunity_score.dart';
import 'package:shop_scraper_app/models/product.dart';
import 'package:shop_scraper_app/models/product_variant.dart';

ShopifyProduct product({
  required List<ProductVariant> variants,
}) {
  return ShopifyProduct(
    id: 'p1',
    shopDomain: 'test.com',
    shopName: 'Test',
    title: 'Test product',
    handle: 'test',
    vendor: 'Test',
    productType: 'General',
    description: '',
    tags: const [],
    imageUrls: const [],
    variants: variants,
  );
}

ProductVariant variant(
        {double price = 10, double? compareAt, bool available = true}) =>
    ProductVariant(
      id: 'v',
      title: 'Default',
      price: price,
      compareAtPrice: compareAt,
      available: available,
    );

void main() {
  group('opportunity score — product', () {
    test('perfect product scores 100', () {
      // 10 in-stock variants, 30% discount: 50 + 30 + 20 = 100.
      final p = product(
          variants: List.generate(
              10, (_) => variant(price: 70, compareAt: 100)));
      expect(OpportunityScore.productScore(p), 100);
    });

    test('no compare-at price scores 0 on discount, never invented', () {
      final p = product(
          variants: [variant(price: 10, compareAt: null)]);
      // in-stock 50 + discount 0 + variants 2 = 52.
      expect(OpportunityScore.productScore(p), 52);
    });

    test('all variants out of stock scores low', () {
      final p = product(variants: [
        variant(price: 10, available: false),
        variant(price: 10, available: false),
      ]);
      // in-stock 0 + discount 0 + variants 4 = 4.
      expect(OpportunityScore.productScore(p), 4);
    });

    test('empty variants score 0', () {
      expect(OpportunityScore.productScore(product(variants: [])), 0);
    });
  });

  group('opportunity score — shop', () {
    test('empty shop scores 0', () {
      expect(OpportunityScore.shopScore([]), 0);
    });

    test('score uses only real inputs and is capped at 100', () {
      final products = List.generate(
        60,
        (i) => product(
            variants: List.generate(
                10, (_) => variant(price: 70, compareAt: 100))),
      );
      expect(OpportunityScore.shopScore(products), 100);
    });

    test('a shop with no discounts and few listings scores below max', () {
      final products = [
        product(variants: [variant(price: 10, compareAt: null)]),
      ];
      // in-stock 40 + variants 2 + listings 0.4 + discount 0 = ~42.
      final score = OpportunityScore.shopScore(products);
      expect(score, greaterThanOrEqualTo(40));
      expect(score, lessThan(60));
    });
  });
}
