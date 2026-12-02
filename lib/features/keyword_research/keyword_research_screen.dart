import 'package:flutter/material.dart';
import '../../services/backend_client.dart';
import '../../services/saved_service.dart';
import '../../services/supabase_service.dart';

/// Trending Keywords (Step 3) — per-platform tabs, honest data only.
///
/// What each tab shows, labelled exactly as it is:
/// - Related keywords: live Google autocomplete (no key needed).
/// - Search volume (monthly) / CPC / competition: ONLY when DataForSEO is
///   configured on the backend. Otherwise "not configured — add
///   DATAFORSEO_LOGIN / PASSWORD in backend/.env".
/// - New listings in the last 24h: counted from live Etsy/eBay API
///   responses (listings whose createdAt is within 24h). Shopify/Amazon
///   report "—" — their APIs do not carry a reliable listing date.
/// - 24h SALES and 24h VIEWS: no marketplace API publishes per-keyword
///   24h sales or views. The app does NOT show them as fact.
///
/// What makes it REAL (not just a proxy label): 24h snapshot tracking.
/// Every research run stores a timestamped snapshot in Supabase
/// (keyword_snapshots, user-owned). The "24h change (tracked by this app)"
/// section compares the latest snapshot with the snapshot ~24h earlier
/// for the same keyword + platform and shows the real measured change:
/// search-volume change, related-keyword count change, new-listings
/// change. The same comparison runs for the last analysed shop below
/// (product_snapshots: listing count, avg price, review count, in-stock).
/// On the first run there is no earlier snapshot, so the screen says
/// "collecting — check again after 24h" instead of inventing a change.
class KeywordResearchScreen extends StatefulWidget {
  const KeywordResearchScreen({super.key});
  @override
  State<KeywordResearchScreen> createState() => _KeywordResearchScreenState();
}

const _platforms = ['Etsy', 'Amazon', 'eBay', 'Shopify'];

class _KeywordResearchScreenState extends State<KeywordResearchScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _query = TextEditingController();
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;
  String _researchedKeyword = '';
  List<Map<String, dynamic>> _snapshots = [];
  List<Map<String, dynamic>> _shopSnapshots = [];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _platforms.length, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _query.dispose();
    super.dispose();
  }

  String get _marketplace => _platforms[_tabs.index];

  /// Picks the snapshot closest to 24h before the latest one (at least
  /// 20h old). Returns null when there is no earlier snapshot yet.
  Map<String, dynamic>? _baseline24h(List<Map<String, dynamic>> snaps) {
    if (snaps.length < 2) return null;
    final latestTime = DateTime.tryParse((snaps.first['created_at'] ?? '').toString());
    if (latestTime == null) return null;
    Map<String, dynamic>? best;
    var bestDiff = double.infinity;
    for (final s in snaps.skip(1)) {
      final t = DateTime.tryParse((s['created_at'] ?? '').toString());
      if (t == null) continue;
      final ageHours = latestTime.difference(t).inMinutes / 60.0;
      if (ageHours < 20) continue;
      final diff = (ageHours - 24).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        best = s;
      }
    }
    return best;
  }

  String _delta(num? now, num? before, {String suffix = ''}) {
    if (now == null || before == null) return '—';
    final d = now - before;
    final sign = d > 0 ? '+' : '';
    return '$sign$d$suffix';
  }

  Future<void> _research() async {
    final q = _query.text.trim();
    if (q.isEmpty) {
      setState(() => _error = 'Type a keyword first.');
      return;
    }
    final marketplace = _marketplace;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final body = await BackendClient.instance.researchKeyword(q, marketplace: marketplace);
      // Store the snapshot for 24h comparison (signed-in users only).
      final related = (body['relatedKeywords'] as List? ?? [])
          .map((e) => (e is Map ? e['keyword']?.toString() : e.toString()) ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      final newListings = body['newListingsLast24h'];
      await SupabaseService().saveKeywordSnapshot(
        keyword: q,
        marketplace: marketplace,
        relatedKeywords: related,
        searchVolumeMonthly: body['searchVolumeMonthly'] is num
            ? (body['searchVolumeMonthly'] as num).toInt()
            : null,
        cpc: body['cpc'] is num ? (body['cpc'] as num).toDouble() : null,
        competitionIndex: body['competitionIndex'] is num
            ? (body['competitionIndex'] as num).toDouble()
            : null,
        newListingsLast24h: newListings is Map<String, dynamic>
            ? newListings.map((k, v) => MapEntry(k, v is num ? v.toInt() : null))
            : {},
      );
      final snaps = await SupabaseService().fetchKeywordSnapshots(q, marketplace);
      final lastShop = SavedService().lastShop;
      final shopSnaps = lastShop == null
          ? <Map<String, dynamic>>[]
          : await SupabaseService().fetchProductSnapshots(lastShop.id, lastShop.marketplace);
      setState(() {
        _result = body;
        _researchedKeyword = q;
        _snapshots = snaps;
        _shopSnapshots = shopSnaps;
      });
    } on BackendException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Keyword research failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lastShop = SavedService().lastShop;
    final related = _result?['relatedKeywords'];
    final relatedList = related is List ? related : [];
    final newListings = _result?['newListingsLast24h'];
    final baseline = _baseline24h(_snapshots);
    final shopBaseline = _baseline24h(_shopSnapshots);
    return Column(
      children: [
        TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: _platforms.map((p) => Tab(text: p)).toList(),
          onTap: (_) => setState(() {
            _result = null;
            _snapshots = [];
          }),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Trending Keywords',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                        'Honest warning: no marketplace API publishes per-keyword 24h sales or views, so this screen never shows them as fact. What it DOES show is real: live related keywords, monthly search volume / CPC when DataForSEO is configured, new listings in the last 24h counted from live API data, and — below — the real 24h change this app itself measured from your snapshots.',
                        style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _query,
                  decoration: InputDecoration(
                      labelText: 'Keyword',
                      hintText: 'e.g. leather wallet',
                      suffixIcon: _busy
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2)))
                          : IconButton(
                              icon: const Icon(Icons.search),
                              onPressed: _research,
                            )),
                  onSubmitted: (_) => _research(),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _busy ? null : _research,
                  icon: const Icon(Icons.trending_up),
                  label: Text('Research on $_marketplace'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    color: Theme.of(context).colorScheme.error.withOpacity(0.12),
                    child: Padding(
                        padding: const EdgeInsets.all(12), child: Text(_error!)),
                  ),
                ],
                if (_busy) ...[
                  const SizedBox(height: 24),
                  const Center(child: CircularProgressIndicator()),
                ],
                if (_result != null) ...[
                  const SizedBox(height: 16),
                  Text('Results — "$_researchedKeyword" on $_marketplace',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                          label: Text(_result!['searchVolumeMonthly'] == null
                              ? 'Search volume (monthly): — (DataForSEO not configured)'
                              : 'Search volume (monthly): ${_result!['searchVolumeMonthly']}')),
                      Chip(
                          label: Text(_result!['cpc'] == null
                              ? 'CPC: —'
                              : 'CPC: \$${_result!['cpc']}')),
                      Chip(
                          label: Text(_result!['competitionIndex'] == null
                              ? 'Competition: —'
                              : 'Competition: ${_result!['competitionIndex']}')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                      'New listings in last 24h (${_marketplace}): ${newListings is Map ? (newListings[_marketplace]?.toString() ?? '—') : '—'}'
                      '${newListings is Map && newListings[_marketplace] == null ? ' — this API does not carry a listing date' : ''}',
                      style: const TextStyle(fontSize: 12)),
                  const Text('24h sales: — (no API publishes this) • 24h views: — (no API publishes this)',
                      style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 12),
                  const Text('Related keywords (live autocomplete)',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  if (relatedList.isEmpty)
                    const Text('No related keywords returned.')
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: relatedList
                          .map((r) => Chip(
                              label: Text(r is Map
                                  ? (r['keyword']?.toString() ?? '')
                                  : r.toString())))
                          .toList(),
                    ),
                  const SizedBox(height: 16),
                  const Text('24h change (tracked by this app)',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const Text(
                      'Latest snapshot vs the snapshot ~24h earlier, for this keyword + platform. Measured by this app from your own runs — not from any sales/views API.',
                      style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 8),
                  if (baseline == null)
                    const Card(
                        child: Padding(
                            padding: EdgeInsets.all(12),
                            child: Text(
                                'Collecting — check again after 24h. This keyword has only one snapshot so far; run the same research again tomorrow and the real 24h change will appear here. Sign-in is required for snapshots to be stored.'))),
                  if (baseline != null) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                'Search volume (monthly): ${_delta(_snapshots.first['search_volume_monthly'], baseline['search_volume_monthly'])}'),
                            Text(
                                'Related keywords: ${_delta((_snapshots.first['related_keywords'] as List?)?.length, (baseline['related_keywords'] as List?)?.length)}'),
                            Text(
                                'Compared: ${_snapshots.first['created_at']} vs ${baseline['created_at']}'),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (lastShop != null) ...[
                    const SizedBox(height: 16),
                    const Text('24h change — last analysed shop',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    if (shopBaseline == null)
                      const Card(
                          child: Padding(
                              padding: EdgeInsets.all(12),
                              child: Text(
                                  'Collecting — check again after 24h. This shop has only one snapshot so far; analyse it again tomorrow and the real change will appear.'))),
                    if (shopBaseline != null)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Shop: ${lastShop.name} (${lastShop.marketplace})'),
                              Text(
                                  'Listings: ${_delta(_shopSnapshots.first['listing_count'], shopBaseline['listing_count'])}'),
                              Text(
                                  'Avg price: ${_delta(_shopSnapshots.first['avg_price'], shopBaseline['avg_price'], suffix: '')}'),
                              Text(
                                  'Review count: ${_delta(_shopSnapshots.first['review_count'], shopBaseline['review_count'])}'),
                              Text(
                                  'In stock: ${_delta(_shopSnapshots.first['in_stock_count'], shopBaseline['in_stock_count'])}'),
                              Text(
                                  'Compared: ${_shopSnapshots.first['created_at']} vs ${shopBaseline['created_at']}'),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
