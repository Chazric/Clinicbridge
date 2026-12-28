import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

const clinicBridgeProMonthlyId = 'com.redreishi.clinicbridge.pro.monthly';
const clinicBridgeProAnnualId = 'com.redreishi.clinicbridge.pro.annual';
const clinicBridgeSubscriptionIds = {
  clinicBridgeProMonthlyId,
  clinicBridgeProAnnualId,
};

/// StoreKit 2 / App Store & Google Play subscription manager.
class IapService extends ChangeNotifier {
  IapService({
    required this.onEntitled,
    InAppPurchase? iap,
  }) : _iap = iap; // ignore: prefer_initializing_formals

  final Future<void> Function(String productId) onEntitled;
  final InAppPurchase? _iap;

  StreamSubscription<List<PurchaseDetails>>? _sub;
  bool available = false;
  bool loading = false;
  bool purchasePending = false;
  String? errorMessage;
  String? statusMessage;
  List<ProductDetails> products = const [];

  InAppPurchase get _store => _iap ?? InAppPurchase.instance;

  ProductDetails? productById(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> initialize() async {
    loading = true;
    errorMessage = null;
    notifyListeners();
    try {
      available = await _store.isAvailable();
      if (!available) {
        loading = false;
        notifyListeners();
        return;
      }
      _sub ??= _store.purchaseStream.listen(
        _onPurchaseUpdated,
        onDone: () => _sub?.cancel(),
        onError: (Object err) {
          purchasePending = false;
          errorMessage = 'Store error: $err';
          notifyListeners();
        },
      );
      final response = await _store.queryProductDetails(clinicBridgeSubscriptionIds);
      products = List<ProductDetails>.from(response.productDetails)
        ..sort((a, b) => a.rawPrice.compareTo(b.rawPrice));
    } catch (_) {
      // Keep silent during background init; user-initiated buy/restore surfaces store errors.
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> buy(String productId) async {
    errorMessage = null;
    statusMessage = null;
    if (!available) {
      await initialize();
    }
    final product = productById(productId);
    if (product == null) {
      errorMessage = 'Subscription plan is not yet available from the store. Please try again.';
      notifyListeners();
      return;
    }
    purchasePending = true;
    notifyListeners();
    try {
      final param = PurchaseParam(productDetails: product);
      await _store.buyNonConsumable(purchaseParam: param);
    } catch (e) {
      purchasePending = false;
      errorMessage = 'Purchase failed: $e';
      notifyListeners();
    }
  }

  Future<void> restorePurchases() async {
    errorMessage = null;
    statusMessage = 'Checking previous purchases…';
    if (!available) {
      await initialize();
    }
    if (!available) {
      statusMessage = null;
      errorMessage = 'Store is currently unavailable.';
      notifyListeners();
      return;
    }
    purchasePending = true;
    notifyListeners();
    try {
      await _store.restorePurchases();
      purchasePending = false;
      statusMessage = 'Restore request sent. Active subscriptions will unlock automatically.';
      notifyListeners();
    } catch (e) {
      purchasePending = false;
      statusMessage = null;
      errorMessage = 'Restore failed: $e';
      notifyListeners();
    }
  }

  Future<void> _onPurchaseUpdated(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      switch (p.status) {
        case PurchaseStatus.pending:
          purchasePending = true;
          statusMessage = 'Processing purchase…';
          notifyListeners();
        case PurchaseStatus.error:
          purchasePending = false;
          statusMessage = null;
          errorMessage = p.error?.message ?? 'Purchase could not be completed.';
          notifyListeners();
        case PurchaseStatus.canceled:
          purchasePending = false;
          statusMessage = null;
          notifyListeners();
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (clinicBridgeSubscriptionIds.contains(p.productID)) {
            await onEntitled(p.productID);
            statusMessage = p.status == PurchaseStatus.restored
                ? 'Subscription restored.'
                : 'ClinicBridge Pro subscription activated.';
          }
          purchasePending = false;
          errorMessage = null;
          notifyListeners();
      }
      if (p.pendingCompletePurchase) {
        await _store.completePurchase(p);
      }
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
