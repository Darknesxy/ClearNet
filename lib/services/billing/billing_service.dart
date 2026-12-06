import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

class BillingService {
  static const Set<String> productIds = {
    'adshield_premium_monthly',
    'adshield_premium_yearly',
  };

  final InAppPurchase _iap;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  BillingService({InAppPurchase? iap}) : _iap = iap ?? InAppPurchase.instance;

  /// Generates a consistent opaque account identifier for Google Play account binding.
  static String obfuscatedAccountId(String userId) {
    return sha256.convert(utf8.encode(userId)).toString();
  }

  Future<bool> isAvailable() => _iap.isAvailable();

  Future<List<ProductDetails>> loadProducts() async {
    final available = await _iap.isAvailable();
    if (!available) return [];
    final response = await _iap.queryProductDetails(productIds);
    return response.productDetails;
  }

  void listenToPurchases(void Function(List<PurchaseDetails>) onData) {
    _purchaseSub?.cancel();
    _purchaseSub = _iap.purchaseStream.listen(onData);
  }

  Future<bool> purchaseSubscription({
    required ProductDetails product,
    required String userId,
  }) {
    final param = PurchaseParam(
      productDetails: product,
      applicationUserName: obfuscatedAccountId(userId),
    );
    return _iap.buyNonConsumable(purchaseParam: param);
  }

  Future<void> restorePurchases() => _iap.restorePurchases();

  Future<void> completePurchase(PurchaseDetails details) {
    return _iap.completePurchase(details);
  }

  void dispose() {
    _purchaseSub?.cancel();
  }
}
