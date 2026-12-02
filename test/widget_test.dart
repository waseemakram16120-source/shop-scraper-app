import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_scraper_app/models/product.dart';
import 'package:shop_scraper_app/models/product_variant.dart';
import 'package:shop_scraper_app/shared/widgets/widgets.dart';

void main() {
  testWidgets('ProductCard shows live title, price and score — no fake data',
      (tester) async {
    const product = ShopifyProduct(
      id: 'shopify_allbirds.com_123',
      shopDomain: 'allbirds.com',
      shopName: 'Allbirds',
      title: "Women's Recycled Tee - Logo",
      handle: 'womens-recycled-tee-logo',
      vendor: 'Allbirds',
      productType: 'Tops',
      description: 'Soft recycled tee.',
      tags: ['tee', 'recycled'],
      imageUrls: [],
      variants: [
        ProductVariant(
            id: '1',
            title: 'S',
            price: 22.0,
            compareAtPrice: 25.0,
            available: true),
        ProductVariant(
            id: '2',
            title: 'M',
            price: 22.0,
            compareAtPrice: null,
            available: false),
      ],
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProductCard(product: product),
        ),
      ),
    );

    expect(find.text("Women's Recycled Tee - Logo"), findsOneWidget);
    expect(find.textContaining('\$22.00'), findsOneWidget);
    // 12% off comes from the real compare-at price (25 -> 22).
    expect(find.textContaining('12% off'), findsOneWidget);
    expect(find.textContaining('2 variants'), findsOneWidget);
    // The card must never show an invented rating or sales figure.
    expect(find.textContaining('4.8'), findsNothing);
    expect(find.textContaining('sales'), findsNothing);
  });
}
