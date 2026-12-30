import 'dart:async';

import 'package:clinicbridge/core/app_state.dart';
import 'package:clinicbridge/core/iap_service.dart';
import 'package:clinicbridge/core/licence.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

class _FakeStore implements InAppPurchase {
  final purchases = StreamController<List<PurchaseDetails>>.broadcast();

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => purchases.stream;
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(productDetails: const [], notFoundIDs: const []);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppState state;
  ActiveSubscription? active;
  Object? failure;
  late _FakeStore store;
  late IapService iap;

  setUp(() {
    active = null;
    failure = null;
    state = AppState();
    store = _FakeStore();
    iap = IapService(
      onSubscriptionChecked: state.applyStoreSubscription,
      lookup: () async => failure == null ? active : throw failure!,
      retryDelay: Duration.zero,
      iap: store,
    );
  });

  test('unlocks while active and locks after expiry or refund', () async {
    active = const ActiveSubscription(clinicBridgeProAnnualId, 'jws');
    await iap.syncSubscription();
    expect(state.licensed, isTrue);
    active = null;
    await iap.syncSubscription();
    expect(state.licensed, isFalse);
  });

  test('a refund delivered as a purchase event does not unlock', () async {
    await state.applyStoreSubscription(clinicBridgeProMonthlyId);
    await iap.initialize();
    store.purchases.add([
      PurchaseDetails(
        productID: clinicBridgeProMonthlyId,
        verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: ''),
        transactionDate: null,
        status: PurchaseStatus.purchased,
      ),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(state.licensed, isFalse);
  });

  test('a store error leaves access unchanged', () async {
    await state.applyStoreSubscription(clinicBridgeProMonthlyId);
    failure = StateError('offline');
    await iap.syncSubscription();
    expect(state.licensed, isTrue);
  });

  test('the PICC discount only opens Apple links', () async {
    var url = 'https://apps.apple.com/redeem?code=A1';
    final s = AppState(licenceTransport: (path, body) async {
      expect(path, '/v1/picc/discount');
      expect(body, {'plan': 'annual', 'transaction': 'jws'});
      return {'url': url};
    });
    expect((await s.piccDiscountLink(plan: 'annual', transaction: 'jws')).host, 'apps.apple.com');
    url = 'https://evil.example/redeem';
    await expectLater(s.piccDiscountLink(plan: 'annual', transaction: 'jws'), throwsA(isA<LicenceException>()));
  });
}
