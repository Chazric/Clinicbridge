import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

const clinicBridgeProMonthlyId = 'com.redreishi.clinicbridge.pro.monthly';
const clinicBridgeProAnnualId = 'com.redreishi.clinicbridge.pro.annual';
const clinicBridgeSubscriptionIds = {
  clinicBridgeProMonthlyId,
  clinicBridgeProAnnualId,
};

/// A subscription the store says is active right now. On iOS, [proof] is Apple's signed transaction.
class ActiveSubscription {
  const ActiveSubscription(this.productId, this.proof);

  final String productId;
  final String proof;
}

typedef SubscriptionLookup = Future<ActiveSubscription?> Function();

/// Expired, refunded and revoked subscriptions are not in the store's current list.
Future<ActiveSubscription?> lookUpActiveSubscription() async {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    for (final t in await SK2Transaction.currentEntitlements()) {
      if (clinicBridgeSubscriptionIds.contains(t.productId)) return ActiveSubscription(t.productId, t.receiptData ?? '');
    }
    return null;
  }
  final android = InAppPurchase.instance.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
  final response = await android.queryPastPurchases();
  if (response.error != null) throw StateError(response.error!.message);
  for (final p in response.pastPurchases) {
    if (clinicBridgeSubscriptionIds.contains(p.productID) && p.status != PurchaseStatus.pending) {
      return ActiveSubscription(p.productID, p.verificationData.serverVerificationData);
    }
  }
  return null;
}

/// StoreKit 2 / App Store & Google Play subscription manager.
class IapService extends ChangeNotifier {
  IapService({
    required this.onSubscriptionChecked,
    this.lookup = lookUpActiveSubscription,
    this.retryDelay = const Duration(seconds: 2),
    InAppPurchase? iap,
  }) : _iap = iap; // ignore: prefer_initializing_formals

  /// Receives the active product id, or null when no subscription is active.
  final Future<void> Function(String? productId) onSubscriptionChecked;
  final SubscriptionLookup lookup;
  final Duration retryDelay;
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

  /// Matches local access to the store. If the store cannot be read, access is left unchanged.
  Future<ActiveSubscription?> syncSubscription({bool retryIfMissing = false}) async {
    try {
      var active = await lookup();
      if (active == null && retryIfMissing) {
        await Future<void>.delayed(retryDelay);
        active = await lookup();
      }
      await onSubscriptionChecked(active?.productId);
      return active;
    } catch (e) {
      debugPrint('Subscription check failed: $e');
      return null;
    }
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
            // Refunds also arrive as "purchased", so ask the store what is active.
            final active = await syncSubscription(retryIfMissing: true);
            statusMessage = active == null
                ? null
                : p.status == PurchaseStatus.restored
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
