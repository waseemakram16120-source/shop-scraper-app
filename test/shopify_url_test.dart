import 'package:flutter_test/flutter_test.dart';
import 'package:shop_scraper_app/core/utils/shopify_url.dart';

void main() {
  group('Shopify URL normalisation', () {
    test('strips scheme, www, path and query', () {
      expect(ShopifyUrl.normalizeDomain(
          'https://www.allbirds.com/products/xyz?x=1'), 'allbirds.com');
      expect(ShopifyUrl.normalizeDomain('allbirds.com'), 'allbirds.com');
      expect(ShopifyUrl.normalizeDomain('  HTTP://Gymshark.COM/ '),
          'gymshark.com');
    });

    test('returns empty for unusable input', () {
      expect(ShopifyUrl.normalizeDomain(''), '');
      expect(ShopifyUrl.normalizeDomain('not a url !!!'), '');
    });

    test('normalizes to a full store URL', () {
      expect(ShopifyUrl.normalizeStoreUrl('allbirds.com'),
          'https://allbirds.com');
    });

    test('detects product URLs', () {
      expect(
          ShopifyUrl.isProductUrl(
              'https://allbirds.com/products/wool-runner'),
          isTrue);
      expect(ShopifyUrl.isProductUrl('https://allbirds.com'), isFalse);
    });

    test('rejects known non-Shopify marketplaces with a clear message', () {
      expect(ShopifyUrl.rejectKnownNonShopify('https://www.etsy.com/shop/x'),
          contains('Etsy'));
      expect(
          ShopifyUrl.rejectKnownNonShopify(
              'https://www.amazon.com/dp/B08N5WRWNW'),
          contains('Amazon'));
      expect(ShopifyUrl.rejectKnownNonShopify('https://www.ebay.com/itm/1'),
          contains('eBay'));
      expect(ShopifyUrl.rejectKnownNonShopify('https://www.allbirds.com'),
          isNull);
    });

    test('builds the products.json URI with limit and page', () {
      final uri = ShopifyUrl.productsJsonUri('allbirds.com',
          limit: 250, page: 2);
      expect(uri.toString(),
          'https://allbirds.com/products.json?limit=250&page=2');
    });
  });
}
