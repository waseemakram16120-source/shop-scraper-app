import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/product.dart';
import '../models/shop.dart';
import 'supabase_service.dart';

/// Saved shops/products.
///
/// Local first (SharedPreferences, works without an account), synced to
/// Supabase when signed in. The in-memory cache holds the last analysed shop
/// so Dashboard / Research can show it without re-fetching.
class SavedService extends ChangeNotifier {
  static final SavedService _instance = SavedService._internal();
  factory SavedService() => _instance;
  SavedService._internal();

  static const _kSavedShops = 'saved_shop_ids';
  static const _kSavedProducts = 'saved_product_ids';

  ShopifyShop? lastShop;
  List<ShopifyProduct> get lastProducts => lastShop?.products ?? [];

  final Set<String> savedShopIds = {};
  final Set<String> savedProductIds = {};
  final Map<String, ShopifyProduct> savedProductsById = {};
  final Map<String, ShopifyShop> savedShopsById = {};

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    savedShopIds
      ..clear()
      ..addAll(prefs.getStringList(_kSavedShops) ?? []);
    savedProductIds
      ..clear()
      ..addAll(prefs.getStringList(_kSavedProducts) ?? []);
    // Pull the Supabase copy too (own rows only, via RLS).
    try {
      savedShopIds.addAll(
          await SupabaseService().fetchSavedIds('shop'));
      savedProductIds.addAll(
          await SupabaseService().fetchSavedIds('product'));
    } catch (_) {}
    notifyListeners();
  }

  void setLastShop(ShopifyShop shop) {
    lastShop = shop;
    notifyListeners();
  }

  Future<void> toggleShop(ShopifyShop shop) async {
    final saved = !savedShopIds.contains(shop.id);
    if (saved) {
      savedShopIds.add(shop.id);
      savedShopsById[shop.id] = shop;
    } else {
      savedShopIds.remove(shop.id);
      savedShopsById.remove(shop.id);
    }
    await _persist();
    await SupabaseService().saveShop(shop);
    await SupabaseService().toggleSaved('shop', shop.id, saved);
    notifyListeners();
  }

  Future<void> toggleProduct(ShopifyProduct product) async {
    final saved = !savedProductIds.contains(product.id);
    if (saved) {
      savedProductIds.add(product.id);
      savedProductsById[product.id] = product;
    } else {
      savedProductIds.remove(product.id);
      savedProductsById.remove(product.id);
    }
    await _persist();
    await SupabaseService().toggleSaved('product', product.id, saved);
    notifyListeners();
  }

  bool isShopSaved(String id) => savedShopIds.contains(id);
  bool isProductSaved(String id) => savedProductIds.contains(id);

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kSavedShops, savedShopIds.toList());
    await prefs.setStringList(_kSavedProducts, savedProductIds.toList());
  }
}
