import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../app_config.dart';
import 'travis_api.dart';

class StoreBillingService {
  StoreBillingService({
    required this.api,
    required this.onMessage,
    required this.onEntitlementChanged,
  });

  final TravisApi api;
  final void Function(String message) onMessage;
  final Future<void> Function() onEntitlementChanged;
  final InAppPurchase _store = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  ProductDetails? _product;
  String? _accountBinding;
  bool _available = false;
  bool _disposed = false;

  String? get price => _product?.price;

  String get _provider =>
      defaultTargetPlatform == TargetPlatform.android
          ? 'google_play'
          : 'app_store';

  Future<void> initialize() async {
    _purchaseSubscription ??= _store.purchaseStream.listen(
      (purchases) => unawaited(_handlePurchases(purchases)),
      onError: (Object error) {
        if (!_disposed) onMessage('Store billing error: $error');
      },
      onDone: () => _purchaseSubscription?.cancel(),
    );
    try {
      _available = await _store.isAvailable();
      if (!_available) {
        onMessage('The app store is unavailable on this device.');
        return;
      }
      _accountBinding = await api.getStoreAccountBinding(_provider);
      final response = await _store.queryProductDetails(
        {AppConfig.storeProductId},
      );
      if (response.error != null) {
        onMessage('Could not load the subscription: ${response.error!.message}');
        return;
      }
      if (response.productDetails.isEmpty) {
        onMessage(
          'Subscription ${AppConfig.storeProductId} is not configured in the app store.',
        );
        return;
      }
      _product = response.productDetails.first;
      await _store.restorePurchases(applicationUserName: _accountBinding);
    } catch (error) {
      if (!_disposed) onMessage('Could not connect to store billing: $error');
    }
  }

  Future<void> purchase() async {
    if (!_available || _product == null) {
      await initialize();
    }
    final product = _product;
    final binding = _accountBinding;
    if (!_available || product == null || binding == null) {
      onMessage('The subscription is not available in the app store yet.');
      return;
    }
    try {
      final started = await _store.buyNonConsumable(
        purchaseParam: PurchaseParam(
          productDetails: product,
          applicationUserName: binding,
        ),
      );
      if (!started) onMessage('The store could not start the purchase.');
    } catch (error) {
      onMessage('Could not start the store purchase: $error');
    }
  }

  Future<void> restorePurchases() async {
    if (!_available) await initialize();
    if (!_available) {
      onMessage('The app store is unavailable on this device.');
      return;
    }
    try {
      final binding = _accountBinding ??
          await api.getStoreAccountBinding(_provider);
      await _store.restorePurchases(applicationUserName: binding);
      onMessage('Checking purchases linked to this store account...');
    } catch (error) {
      onMessage('Could not restore purchases: $error');
    }
  }

  Future<void> _handlePurchases(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (_disposed) return;
      if (purchase.status == PurchaseStatus.pending) {
        onMessage('Your store purchase is pending.');
        continue;
      }
      if (purchase.status == PurchaseStatus.error) {
        onMessage(
          purchase.error?.message ?? 'The store purchase did not complete.',
        );
        continue;
      }
      if (purchase.status == PurchaseStatus.canceled) {
        onMessage('Store purchase canceled.');
        continue;
      }
      if (purchase.status != PurchaseStatus.purchased &&
          purchase.status != PurchaseStatus.restored) {
        continue;
      }
      try {
        if (purchase.productID != AppConfig.storeProductId) {
          throw const TravisApiException(
            'The store returned an unrecognized subscription product.',
          );
        }
        if (_provider == 'google_play') {
          final purchaseToken =
              purchase.verificationData.serverVerificationData;
          if (purchaseToken.isEmpty) {
            throw const TravisApiException(
              'Google Play did not provide a purchase token.',
            );
          }
          await api.verifyStorePurchase(
            provider: _provider,
            productId: purchase.productID,
            verificationData: purchaseToken,
          );
        } else {
          final transactionId = purchase.purchaseID;
          if (transactionId == null || transactionId.isEmpty) {
            throw const TravisApiException(
              'The App Store did not provide a transaction ID.',
            );
          }
          await api.verifyStorePurchase(
            provider: _provider,
            productId: purchase.productID,
            transactionId: transactionId,
          );
        }
        if (purchase.pendingCompletePurchase) {
          await _store.completePurchase(purchase);
        }
        onMessage(
          purchase.status == PurchaseStatus.restored
              ? 'Subscription restored.'
              : 'Subscription verified and activated.',
        );
        await onEntitlementChanged();
      } catch (error) {
        onMessage('Could not verify the store purchase: $error');
      }
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await _purchaseSubscription?.cancel();
  }
}
