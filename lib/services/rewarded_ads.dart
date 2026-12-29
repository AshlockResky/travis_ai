import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../app_config.dart';

class RewardedAds {
  Future<void> show({
    required String kind,
    required String userId,
  }) async {
    final unitId = kind == 'chat'
        ? AppConfig.chatRewardedAdUnitId
        : AppConfig.imageRewardedAdUnitId;
    if (unitId.isEmpty) {
      throw StateError('Rewarded ads are not configured for this app build.');
    }

    final loaded = Completer<RewardedAd>();
    await RewardedAd.load(
      adUnitId: unitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => loaded.complete(ad),
        onAdFailedToLoad: (error) {
          loaded.completeError(
            StateError('Could not load a rewarded ad: ${error.message}'),
          );
        },
      ),
    );
    final ad = await loaded.future;
    ad.setServerSideOptions(ServerSideVerificationOptions(userId: userId));
    final closed = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!closed.isCompleted) closed.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (!closed.isCompleted) {
          closed.completeError(
            StateError('Could not show a rewarded ad: ${error.message}'),
          );
        }
      },
    );
    ad.show(onUserEarnedReward: (_, __) {});
    await closed.future;
  }
}
