import 'package:flutter_test/flutter_test.dart';
import 'package:shop_scraper_app/models/product.dart';

/// Fixture shaped like the real allbirds.com/products.json payload
/// (verified 2026-12-02): tags as a comma string, variants with
/// compare_at_price, availability flags, cdn.shopify.com images.
const _fixture = {
  'products': [
    {
      'id': 123,
      'title': "Women's Recycled Tee - Logo",
      'handle': 'womens-recycled-tee-logo',
      'body_html': '<p>Soft <b>recycled</b> tee.</p>',
      'vendor': 'Allbirds',
      'product_type': 'Tops',
      'tags': 'tee, recycled, women',
      'created_at': '2026-12-01T10:00:00Z',
      'images': [
        {'src': 'https://cdn.shopify.com/s/files/tee.jpg'}
      ],
      'variants': [
        {
          'id': 1,
          'title': 'S',
          'price': '22.00',
          'compare_at_price': '25.00',
          'sku': 'TEE-S',
          'available': true
        },
        {
          'id': 2,
          'title': 'M',
          'price': '22.00',
          'compare_at_price': null,
          'sku': 'TEE-M',
          'available': false
        },
      ],
    },
    {
      'id': 456,
      'title': "Women's Wool Runner Mizzles",
      'handle': 'wool-runner-mizzles',
      'body_html': '',
      'vendor': 'Allbirds',
      'product_type': 'Shoes',
      'tags': '',
      'created_at': '2026-11-15T10:00:00Z',
      'images': [],
      'variants': [
        {
          'id': 3,
          'title': '8',
          'price': '109.00',
          'compare_at_price': '125.00',
          'sku': null,
          'available': true
        },
      ],
    },
  ],
};

void main() {
  group('products.json parsing', () {
    test('parses two products with titles, prices and variants', () {
      final products = parseProductsJson(_fixture,
          shopDomain: 'allbirds.com', shopName: 'Allbirds');
      expect(products.length, 2);
      expect(products[0].title, "Women's Recycled Tee - Logo");
      expect(products[0].price, 22.0);
      expect(products[1].price, 109.0);
      expect(products[0].variants.length, 2);
      expect(products[0].shopDomain, 'allbirds.com');
    });

    test('tags arrive as a comma string and are split', () {
      final products = parseProductsJson(_fixture,
          shopDomain: 'allbirds.com', shopName: 'Allbirds');
      expect(products[0].tags, ['tee', 'recycled', 'women']);
      expect(products[1].tags, isEmpty);
    });

    test('missing compare-at price means null discount, not zero price', () {
      final products = parseProductsJson(_fixture,
          shopDomain: 'allbirds.com', shopName: 'Allbirds');
      // Variant M has no compare-at price.
      expect(products[0].variants[1].compareAtPrice, isNull);
      expect(products[0].variants[1].discountFraction, isNull);
      // Variant S: (25-22)/25 = 0.12
      expect(products[0].variants[0].discountFraction, closeTo(0.12, 0.001));
      // Cheapest variant drives the product discount.
      expect(products[0].discountFraction, closeTo(0.12, 0.001));
    });

    test('availability is read from the live flag', () {
      final products = parseProductsJson(_fixture,
          shopDomain: 'allbirds.com', shopName: 'Allbirds');
      expect(products[0].variants[0].available, isTrue);
      expect(products[0].variants[1].available, isFalse);
      expect(products[0].inStock, isTrue);
    });

    test('HTML is stripped from the description', () {
      final products = parseProductsJson(_fixture,
          shopDomain: 'allbirds.com', shopName: 'Allbirds');
      expect(products[0].description, 'Soft recycled tee.');
      expect(products[0].description.contains('<'), isFalse);
    });

    test('a payload without a products list returns empty, never throws', () {
      expect(
          parseProductsJson({'error': 'not found'},
              shopDomain: 'x.com', shopName: 'X'),
          isEmpty);
      expect(parseProductsJson({}, shopDomain: 'x.com', shopName: 'X'),
          isEmpty);
    });

    test('product URL is built from domain + handle', () {
      final products = parseProductsJson(_fixture,
          shopDomain: 'allbirds.com', shopName: 'Allbirds');
      expect(products[0].url,
          'https://allbirds.com/products/womens-recycled-tee-logo');
    });
  });
}
