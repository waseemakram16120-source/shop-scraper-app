import 'package:flutter/material.dart';
import '../../core/constants/app_strings.dart';
import '../../core/routes/app_routes.dart';
import '../../core/utils/shopify_url.dart';
import '../../models/product.dart';
import '../../models/shop.dart';
import '../../services/providers/marketplace_provider.dart';
import '../../services/providers/registry.dart';
import '../../services/saved_service.dart';
import '../../services/shopify_service.dart';
import '../../services/supabase_service.dart';
import '../../shared/widgets/widgets.dart';

enum _Sort { relevance, priceAsc, priceDesc, newest, discount }

/// Shop Analyzer (Step 3): paste a store URL from ANY of the four
/// marketplaces → live fetch via that marketplace's provider → shop
/// summary + products. Shopify goes direct (/products.json, no key);
/// Etsy / eBay / Amazon go through the backend (official APIs, keys in
/// backend/.env). On failure it shows the exact reason — e.g. which key
/// is missing — and nothing else. There is no demo fallback.
/// Every successful run stores a timestamped product snapshot so the
/// Trending screen can show the real 24h change for this shop.
class ShopAnalyzerScreen extends StatefulWidget {
  const ShopAnalyzerScreen({super.key});
  @override
  State<ShopAnalyzerScreen> createState() => _ShopAnalyzerScreenState();
}

class _ShopAnalyzerScreenState extends State<ShopAnalyzerScreen> {
  final _url = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _marketplaceUsed;
  ShopAnalysis? _analysis;
  String _query = '';
  _Sort _sort = _Sort.relevance;
  bool _grid = true;
  double _maxPrice = 1000;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _analyze([String? preset]) async {
    final input = (preset ?? _url.text).trim();
    if (input.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _analysis = null;
      _marketplaceUsed = null;
    });
    try {
      // Route by detected marketplace — this was the reported bug:
      // the old analyzer only knew Shopify, so Etsy/Amazon/eBay links
      // never returned real data.
      final detected = ShopifyUrl.detectMarketplace(input);
      final marketplace = switch (detected) {
        'Etsy' => Marketplace.etsy,
        'eBay' => Marketplace.ebay,
        'Amazon' => Marketplace.amazon,
        _ => Marketplace.shopify,
      };
      final provider = MarketplaceRegistry.provider(marketplace);
      final result = await provider.analyzeStore(input);
      SavedService().setLastShop(result.shop);
      // 24h snapshot: listing count, avg price, review count, in-stock.
      final shop = result.shop;
      final reviewTotal = shop.products
          .where((p) => p.reviewCount != null)
          .fold<int>(0, (s, p) => s + (p.reviewCount ?? 0));
      await SupabaseService().saveProductSnapshot(
        shopId: shop.id,
        shopName: shop.name,
        marketplace: shop.marketplace,
        listingCount: shop.totalListings,
        avgPrice: shop.avgPrice,
        reviewCount: reviewTotal > 0 ? reviewTotal : null,
        inStockCount: shop.inStockCount,
      );
      setState(() {
        _analysis = result;
        _marketplaceUsed = detected;
      });
    } on ProviderNotConfiguredException catch (e) {
      setState(() => _error = e.message);
    } on ShopifyFetchException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Unexpected error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<ShopifyProduct> get _visible {
    final shop = _analysis?.shop;
    if (shop == null) return [];
    var list = shop.products.where((p) {
      if (p.price > _maxPrice) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return p.title.toLowerCase().contains(q) ||
          p.vendor.toLowerCase().contains(q) ||
          p.productType.toLowerCase().contains(q) ||
          p.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();
    switch (_sort) {
      case _Sort.priceAsc:
        list.sort((a, b) => a.price.compareTo(b.price));
      case _Sort.priceDesc:
        list.sort((a, b) => b.price.compareTo(a.price));
      case _Sort.newest:
        list.sort((a, b) => (b.createdAt ?? DateTime(1970))
            .compareTo(a.createdAt ?? DateTime(1970)));
      case _Sort.discount:
        list.sort((a, b) => (b.discountFraction ?? 0)
            .compareTo(a.discountFraction ?? 0));
      case _Sort.relevance:
        break;
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final shop = _analysis?.shop;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.go,
            onSubmitted: (_) => _analyze(),
            decoration: InputDecoration(
              hintText: AppStrings.analyzeExample,
              labelText: AppStrings.analyzeHint,
              prefixIcon: const Icon(Icons.link),
              suffixIcon: _busy
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : IconButton(
                      tooltip: 'Analyze',
                      icon: const Icon(Icons.search),
                      onPressed: () => _analyze(),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.verified, size: 16),
                label: const Text('Try: allbirds.com (Shopify)'),
                onPressed: _busy
                    ? null
                    : () => _analyze('https://www.allbirds.com'),
              ),
              ActionChip(
                label: const Text('Try: gymshark.com (Shopify)'),
                onPressed:
                    _busy ? null : () => _analyze('https://www.gymshark.com'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
              'All 4 marketplaces: paste a Shopify, Etsy shop, eBay seller (ebay.com/usr/<name>) or Amazon store URL. Etsy / eBay / Amazon need their API key in backend/.env — without it you will see exactly which key is missing, never fake products.',
              style: TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          const Text(AppStrings.noFakeDataNote,
              style: TextStyle(fontSize: 12)),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Card(
              color: Theme.of(context).colorScheme.error.withOpacity(0.12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_error!)),
                  ],
                ),
              ),
            ),
          ],
          if (_busy) ...[
            const SizedBox(height: 24),
            const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 8),
            const Center(
                child: Text('Fetching live data from the marketplace API …')),
          ],
          if (shop != null) ...[
            const SizedBox(height: 16),
            _shopSummary(context, shop),
            const SizedBox(height: 16),
            _controls(context),
            const SizedBox(height: 12),
            Text(
                '${_visible.length} of ${shop.totalListings} products'
                '${_marketplaceUsed != null ? ' • $_marketplaceUsed' : ''}'
                '${_analysis!.viaBackend ? ' • via backend' : ' • direct'}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            AnimatedBuilder(
              animation: SavedService(),
              builder: (context, _) {
                final items = _visible;
                if (items.isEmpty) {
                  return const Card(
                      child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                              'No products match this filter. Loosen the price limit or clear the search.')));
                }
                if (_grid) {
                  return LayoutBuilder(
                    builder: (context, c) {
                      final cols = c.maxWidth > 1000
                          ? 4
                          : c.maxWidth > 700
                              ? 3
                              : 2;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.72,
                        ),
                        itemCount: items.length,
                        itemBuilder: (context, i) => ProductCard(
                          product: items[i],
                          isSaved: SavedService()
                              .isProductSaved(items[i].id),
                          onToggleSaved: () =>
                              SavedService().toggleProduct(items[i]),
                          onTap: () => Navigator.pushNamed(
                              context, AppRoutes.productDetails,
                              arguments: items[i]),
                        ),
                      );
                    },
                  );
                }
                return Column(
                  children: items
                      .map((p) => ProductCard(
                            product: p,
                            isSaved:
                                SavedService().isProductSaved(p.id),
                            onToggleSaved: () =>
                                SavedService().toggleProduct(p),
                            onTap: () => Navigator.pushNamed(
                                context, AppRoutes.productDetails,
                                arguments: p),
                          ))
                      .toList(),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _shopSummary(BuildContext context, ShopifyShop shop) {
    return AnimatedBuilder(
      animation: SavedService(),
      builder: (context, _) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(shop.name,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w800)),
                      Text(shop.url,
                          style: TextStyle(
                              color: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.color
                                  ?.withOpacity(0.7))),
                      const SizedBox(height: 4),
                      Text(
                          'Analysed ${shop.analysedAt.toLocal()} • ${shop.totalListings} live listings',
                          style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                ScoreIndicator(score: shop.opportunityScore, size: 64),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(label: Text('${shop.totalListings} listings')),
                Chip(
                    label: Text(
                        'Avg \$${shop.avgPrice.toStringAsFixed(2)}')),
                Chip(
                    label: Text(
                        'In stock ${shop.inStockCount}/${shop.totalListings}')),
                Chip(
                    label: Text(
                        'Score ${shop.opportunityScore}/100')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: () => SavedService().toggleShop(shop),
                  icon: Icon(SavedService().isShopSaved(shop.id)
                      ? Icons.bookmark
                      : Icons.bookmark_border),
                  label: Text(SavedService().isShopSaved(shop.id)
                      ? 'Saved'
                      : 'Save shop'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.productResearch),
                  child: const Text('Research these products'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    );
  }

  Widget _controls(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                    hintText: 'Search title, vendor, tag…',
                    prefixIcon: Icon(Icons.search)),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: _grid ? 'List view' : 'Grid view',
              icon: Icon(_grid ? Icons.view_list : Icons.grid_view),
              onPressed: () => setState(() => _grid = !_grid),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: DropdownButton<_Sort>(
                value: _sort,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(
                      value: _Sort.relevance, child: Text('Sort: Relevance')),
                  DropdownMenuItem(
                      value: _Sort.priceAsc,
                      child: Text('Sort: Price low → high')),
                  DropdownMenuItem(
                      value: _Sort.priceDesc,
                      child: Text('Sort: Price high → low')),
                  DropdownMenuItem(
                      value: _Sort.newest, child: Text('Sort: Newest')),
                  DropdownMenuItem(
                      value: _Sort.discount,
                      child: Text('Sort: Biggest discount')),
                ],
                onChanged: (v) =>
                    setState(() => _sort = v ?? _Sort.relevance),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Row(
                children: [
                  const Text('Max \$'),
                  Expanded(
                    child: Slider(
                      value: _maxPrice,
                      min: 10,
                      max: 1000,
                      divisions: 99,
                      label: '\$${_maxPrice.round()}',
                      onChanged: (v) =>
                          setState(() => _maxPrice = v),
                    ),
                  ),
                  Text('\$${_maxPrice.round()}'),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
