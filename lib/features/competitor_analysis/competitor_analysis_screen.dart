import 'package:flutter/material.dart';
import '../../services/backend_client.dart';
import '../../services/saved_service.dart';

/// Competitor analysis (Step 3): baseline shop vs 3–5 same-category shops
/// from the same provider, all from live API data.
///
/// - Baseline: paste a shop URL (or use the last analysed shop).
/// - Competitors come from the backend's /competitors endpoint, which
///   groups live search results by shop/vendor.
/// - Fields an API does not return are shown as "—", never invented:
///   Shopify/Etsy/eBay give no rating, Amazon/Rainforest does.
class CompetitorAnalysisScreen extends StatefulWidget {
  const CompetitorAnalysisScreen({super.key});
  @override
  State<CompetitorAnalysisScreen> createState() => _CompetitorAnalysisScreenState();
}

class _CompetitorAnalysisScreenState extends State<CompetitorAnalysisScreen> {
  final _shopUrl = TextEditingController();
  final _query = TextEditingController();
  String _marketplace = 'Shopify';
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _baseline;
  List<Map<String, dynamic>> _competitors = [];
  String? _usedQuery;

  @override
  void dispose() {
    _shopUrl.dispose();
    _query.dispose();
    super.dispose();
  }

  String _dash(Object? v) => v == null ? '—' : v.toString();

  Future<void> _compare() async {
    final shopUrl = _shopUrl.text.trim();
    if (shopUrl.isEmpty && _query.text.trim().isEmpty) {
      setState(() => _error = 'Paste a shop URL, or type a comparison keyword.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _competitors = [];
      _baseline = null;
    });
    try {
      final body = await BackendClient.instance.getCompetitors(
        shopUrl: shopUrl,
        marketplace: _marketplace,
        query: _query.text.trim(),
      );
      if (body['status'] == 'credentials_required') {
        setState(() => _error = (body['error'] ?? 'API key missing.').toString());
        return;
      }
      setState(() {
        _baseline = body['baseline'] is Map<String, dynamic> ? body['baseline'] as Map<String, dynamic> : null;
        final list = body['competitors'];
        _competitors = list is List ? list.whereType<Map<String, dynamic>>().toList() : [];
        _usedQuery = body['query']?.toString();
      });
    } on BackendException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Comparison failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lastShop = SavedService().lastShop;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Competitor Analysis',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const Text(
              'Baseline shop vs same-category shops on the same marketplace. All numbers come from live API data — a field an API does not return is shown as —.',
              style: TextStyle(fontSize: 12)),
          const SizedBox(height: 12),
          TextField(
            controller: _shopUrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
                labelText: 'Baseline shop URL',
                hintText: 'https://www.allbirds.com (or an Etsy / eBay / Amazon store)'),
          ),
          if (lastShop != null) ...[
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => setState(() {
                _shopUrl.text = lastShop.url;
                _marketplace = lastShop.marketplace;
              }),
              child: Text('Use last analysed shop: ${lastShop.name}'),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButton<String>(
                  value: _marketplace,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: 'Shopify', child: Text('Shopify')),
                    DropdownMenuItem(value: 'Etsy', child: Text('Etsy')),
                    DropdownMenuItem(value: 'eBay', child: Text('eBay')),
                    DropdownMenuItem(value: 'Amazon', child: Text('Amazon')),
                  ],
                  onChanged: (v) => setState(() => _marketplace = v ?? 'Shopify'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _query,
                  decoration: const InputDecoration(
                      labelText: 'Keyword (optional)',
                      hintText: 'e.g. leather wallet'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _busy ? null : _compare,
            icon: const Icon(Icons.compare_arrows),
            label: const Text('Compare competitors'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Card(
              color: Theme.of(context).colorScheme.error.withOpacity(0.12),
              child: Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
            ),
          ],
          if (_busy) ...[
            const SizedBox(height: 24),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_baseline != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Baseline shop',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    Text('${_baseline!['name']} • ${_baseline!['marketplace']}',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                    Text(
                        'Listings: ${_dash(_baseline!['totalListings'])} • Avg price: \$${_baseline!['avgPrice'] ?? '—'}'),
                    if (_usedQuery != null && _usedQuery!.isNotEmpty)
                      Text('Compared on keyword: "$_usedQuery"',
                          style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ),
          ],
          if (_competitors.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('Competitors',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Shop')),
                  DataColumn(label: Text('Listings')),
                  DataColumn(label: Text('Avg price')),
                  DataColumn(label: Text('Rating')),
                  DataColumn(label: Text('Reviews')),
                  DataColumn(label: Text('Price advantage')),
                ],
                rows: _competitors.map((c) {
                  final adv = c['priceAdvantagePct'];
                  return DataRow(cells: [
                    DataCell(Text(c['name']?.toString() ?? '—')),
                    DataCell(Text(_dash(c['listingCount']))),
                    DataCell(Text(c['avgPrice'] == null ? '—' : '\$${c['avgPrice']}')),
                    DataCell(Text(_dash(c['rating']))),
                    DataCell(Text(_dash(c['reviewCount']))),
                    DataCell(Text(adv == null ? '—' : '${adv > 0 ? '+' : ''}$adv%')),
                  ]);
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
                'Rating / Reviews show — where the API does not return them (Shopify, Etsy, eBay). Price advantage is baseline avg price vs competitor avg price.',
                style: TextStyle(fontSize: 12)),
          ] else if (!_busy && _baseline != null) ...[
            const SizedBox(height: 16),
            const Card(
                child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                        'No other shops found for this comparison keyword on this marketplace. Try a broader keyword.'))),
          ],
        ],
      ),
    );
  }
}
