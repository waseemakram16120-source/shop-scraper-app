import 'package:flutter_test/flutter_test.dart';
import 'package:shop_scraper_app/core/utils/shopify_url.dart';
import 'package:shop_scraper_app/models/product.dart';

/// Step 3: backend common-shape parsing (backend/services/*.js).
/// Fixtures are shaped like the backend's normalized products:
/// Etsy (no rating), eBay (no rating), Amazon/Rainforest (real rating).

const _etsyPayload = {
  'products': [
    {
      'id': 'etsy_123',
      'listingId': '123',
      'marketplace': 'Etsy',
      'title': 'Handmade Leather Wallet',
      'handle': '123',
      'vendor': 'Artisan Leather Co.',
      'brand': 'Artisan Leather Co.',
      'category': 'leather',
      'description': 'Handcrafted wallet.',
      'tags': ['leather', 'wallet'],
      'imageUrls': ['https://i.etsystatic.com/123.jpg'],
      'price': 38.5,
      'originalPrice': null,
      'currency': 'USD',
      'rating': null,
      'reviewCount': null,
      'stockStatus': 'In Stock',
      'createdAt': '2026-12-01T10:00:00Z',
      'productUrl': 'https://www.etsy.com/listing/123',
      'variants': [],
    },
  ],
};

const _amazonPayload = {
  'products': [
    {
      'id': 'amazon_B08N5WRWNW',
      'listingId': 'B08N5WRWNW',
      'marketplace': 'Amazon',
      'title': 'Echo Dot',
      'handle': 'B08N5WRWNW',
      'vendor': 'Amazon',
      'brand': 'Amazon',
      'category': 'Electronics',
      'description': '',
      'tags': [],
      'imageUrls': ['https://m.media-amazon.com/images/echo.jpg'],
      'price': 49.99,
      'originalPrice': null,
      'currency': 'USD',
      'rating': 4.7,
      'reviewCount': 123456,
      'stockStatus': 'In Stock',
      'createdAt': null,
      'productUrl': 'https://www.amazon.com/dp/B08N5WRWNW',
      'variants': [],
    },
  ],
};

void main() {
  group('backend product parsing', () {
    test('Etsy product: price, tags, images; rating stays null (not invented)', () {
      final products = parseBackendProducts(_etsyPayload);
      expect(products.length, 1);
      expect(products[0].title, 'Handmade Leather Wallet');
      expect(products[0].price, 38.5);
      expect(products[0].marketplace, 'Etsy');
      expect(products[0].tags, ['leather', 'wallet']);
      expect(products[0].imageUrls, ['https://i.etsystatic.com/123.jpg']);
      expect(products[0].rating, isNull);
      expect(products[0].reviewCount, isNull);
      expect(products[0].url, 'https://www.etsy.com/listing/123');
    });

    test('Amazon product: real rating + review count from Rainforest are kept', () {
      final products = parseBackendProducts(_amazonPayload);
      expect(products.length, 1);
      expect(products[0].rating, 4.7);
      expect(products[0].reviewCount, 123456);
      expect(products[0].marketplace, 'Amazon');
    });

    test('a product with no variants gets one variant from its top-level price', () {
      final products = parseBackendProducts(_etsyPayload);
      expect(products[0].variants.length, 1);
      expect(products[0].variants[0].price, 38.5);
      expect(products[0].inStock, isTrue);
    });

    test('a payload without a products list returns empty, never throws', () {
      expect(parseBackendProducts({'error': 'no key'}), isEmpty);
      expect(parseBackendProducts({}), isEmpty);
    });

    test('marketplace detection routes URLs to the right provider', () {
      expect(ShopifyUrl.detectMarketplace('https://www.etsy.com/shop/artisan'), 'Etsy');
      expect(ShopifyUrl.detectMarketplace('https://www.ebay.com/usr/vintagevault'), 'eBay');
      expect(ShopifyUrl.detectMarketplace('https://www.amazon.com/shops/ergocraft'), 'Amazon');
      expect(ShopifyUrl.detectMarketplace('https://www.allbirds.com'), 'Shopify');
      expect(ShopifyUrl.detectMarketplace('https://gymshark.com'), 'Shopify');
    });
  });
}
