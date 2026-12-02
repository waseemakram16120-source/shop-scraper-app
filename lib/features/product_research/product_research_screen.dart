import 'package:flutter/material.dart';
import '../../core/routes/app_routes.dart';
import '../../core/utils/opportunity_score.dart';
import '../../models/product.dart';
import '../../services/backend_client.dart';
import '../../services/saved_service.dart';
import '../../shared/widgets/widgets.dart';

/// Product Research — two modes:
/// 1. Last analysed shop (local, always works): search / filter / sort
///    across the shop's live products.
/// 2. Search all marketplaces (backend, Step 3): type a keyword, pick a
///    marketplace, tap Search. The backend fans out to Shopify (no key)
///    + Etsy / eBay / Amazon (official APIs, keys in backend/.env) and
///    returns a per-provider status — live / credentials_required / error.
///    A provider without its key shows exactly which key is missing;
///    it never returns fake products.
class ProductResearchScreen extends StatefulWidget {
  const ProductResearchScreen({super.key});
  @override
  State<ProductResearchScreen> createState() => _ProductResearchScreenState();
}

class _ProductResearchScreenState extends State<ProductResearchScreen> {
  String _query = '';
  double _minPrice = 0;
  double _maxPrice = 1000;
  String _sort = 'score';
  String _marketplace = 'All Marketplaces';
  List<ShopifyProduct> _backendResults = [];
  List<Map<String, dynamic>> _providerStatuses = [];
  bool _searching = false;
  String? _searchError;
  bool _usedBackendSearch = false;

  List<ShopifyProduct> get _localVisible {
    var list = SavedService().lastProducts.where((p) {
      if (p.price < _minPrice || p.price > _maxPrice) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return p.title.toLowerCase().contains(q) ||
          p.vendor.toLowerCase().contains(q) ||
          p.productType.toLowerCase().contains(q) ||
          p.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();
    switch (_sort) {
      case 'priceAsc':
        list.sort((a, b) => a.price.compareTo(b.price));
      case 'priceDesc':
        list.sort((a, b) => b.price.compareTo(a.price));
      case 'discount':
        list.sort((a, b) =>
            (b.discountFraction ?? 0).compareTo(a.discountFraction ?? 0));
      default:
        list.sort((a, b) => OpportunityScore.productScore(b)
            .compareTo(OpportunityScore.productScore(a)));
    }
    return list;
  }

  List<ShopifyProduct> get _visible {
    if (!_usedBackendSearch) return _localVisible;
    return _backendResults.where((p) {
      if (p.price < _minPrice || p.price > _maxPrice) return false;
      return true;
    }).toList();
  }

  Future<void> _searchBackend() async {
    final q = _query.trim();
    if (q.isEmpty) {
      setState(() => _searchError = 'Type a keyword to search.');
      return;
    }
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final body = await BackendClient.instance.searchProducts(
        q,
        marketplace: _marketplace,
      );
      final products = parseBackendProducts(body);
      final statuses = body['providerStatuses'];
      setState(() {
        _backendResults = products;
        _providerStatuses = statuses is List
            ? statuses.whereType<Map<String, dynamic>>().toList()
            : [];
        _usedBackendSearch = true;
      });
    } on BackendException catch (e) {
      setState(() => _searchError = e.message);
    } catch (e) {
      setState(() => _searchError = 'Search failed: $e');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SavedService(),
      builder: (context, _) {
        final shop = SavedService().lastShop;
        final items = _visible;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  _usedBackendSearch
                      ? 'Search results — $_marketplace'
                      : 'Research${shop == null ? '' : ' — ${shop.name}'}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              Text(
                  _usedBackendSearch
                      ? '${items.length} live products from the backend'
                      : (shop == null
                          ? 'Analyse a store first, or search all marketplaces below.'
                          : '${shop.totalListings} live products in the last analysed shop'),
                  style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(
                    hintText: 'Search products… (keyword)',
                    prefixIcon: Icon(Icons.search)),
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (_) => _searchBackend(),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButton<String>(
                      value: _marketplace,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(
                            value: 'All Marketplaces',
                            child: Text('All Marketplaces')),
                        DropdownMenuItem(
                            value: 'Shopify', child: Text('Shopify')),
                        DropdownMenuItem(value: 'Etsy', child: Text('Etsy')),
                        DropdownMenuItem(value: 'eBay', child: Text('eBay')),
                        DropdownMenuItem(
                            value: 'Amazon', child: Text('Amazon')),
                      ],
                      onChanged: (v) =>
                          setState(() => _marketplace = v ?? 'All Marketplaces'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _searching ? null : _searchBackend,
                    icon: const Icon(Icons.search, size: 18),
                    label: const Text('Search'),
                  ),
                ],
              ),
              if (_searchError != null) ...[
                const SizedBox(height: 8),
                Card(
                  color: Theme.of(context).colorScheme.error.withOpacity(0.12),
                  child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(_searchError!)),
                ),
              ],
              if (_usedBackendSearch && _providerStatuses.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: _providerStatuses
                      .map((s) => Chip(
                            label: Text(
                                '${s['marketplace']}: ${s['status']}${s['count'] != null ? ' (${s['count']})' : ''}'),
                          ))
                      .toList(),
                ),
                const Text(
                    'A provider showing "credentials_required" needs its API key in backend/.env — it returns no products until then.',
                    style: TextStyle(fontSize: 12)),
              ],
              if (_usedBackendSearch) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() => _usedBackendSearch = false),
                  child: const Text('← Back to last analysed shop'),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButton<String>(
                      value: _sort,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(
                            value: 'score',
                            child: Text('Sort: Opportunity score')),
                        DropdownMenuItem(
                            value: 'priceAsc',
                            child: Text('Sort: Price low → high')),
                        DropdownMenuItem(
                            value: 'priceDesc',
                            child: Text('Sort: Price high → low')),
                        DropdownMenuItem(
                            value: 'discount',
                            child: Text('Sort: Biggest discount')),
                      ],
                      onChanged: (v) =>
                          setState(() => _sort = v ?? 'score'),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  const Text('Price '),
                  Expanded(
                    child: RangeSlider(
                      values: RangeValues(_minPrice, _maxPrice),
                      min: 0,
                      max: 1000,
                      divisions: 100,
                      labels: RangeLabels(
                          '\$${_minPrice.round()}', '\$${_maxPrice.round()}'),
                      onChanged: (v) => setState(() {
                        _minPrice = v.start;
                        _maxPrice = v.end;
                      }),
                    ),
                  ),
                  Text(
                      '\$${_minPrice.round()}–\$${_maxPrice.round()}'),
                ],
              ),
              const SizedBox(height: 8),
              Text('${items.length} products',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              if (_searching)
                const Center(child: CircularProgressIndicator())
              else if (items.isEmpty)
                const Card(
                    child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                            'No products match. Analyse a store first, or search a keyword above — a provider without its API key returns nothing.')))
              else
                LayoutBuilder(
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
                        isSaved:
                            SavedService().isProductSaved(items[i].id),
                        onToggleSaved: () =>
                            SavedService().toggleProduct(items[i]),
                        onTap: () => Navigator.pushNamed(
                            context, AppRoutes.productDetails,
                            arguments: items[i]),
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}
