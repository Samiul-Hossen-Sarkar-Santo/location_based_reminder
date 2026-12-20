import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_config.dart';

/// What happened when the user chose to watch a support ad.
enum SupportAdResult { rewarded, dismissed, unavailable }

/// Ads and the Google consent (UMP) flow: a small banner under the home list
/// ([BannerAdSlot], in Settings and under the filtered lists) and an opt-in rewarded ad that only plays after the user
/// opens "Support the app" and taps "Watch ad".
class AdsService extends ChangeNotifier {
  AdsService(this._prefs);

  final SharedPreferences _prefs;
  static const _kThanks = 'ads.thanks';

  bool _started = false;
  bool _canRequestAds = false;
  bool _privacyOptionsRequired = false;

  /// True when the "Support the app" rewarded ad can be offered.
  bool get ready => _canRequestAds && AdConfig.rewardedUnitId != null;

  /// True once consent allows ads and the SDK is initialised.
  bool get canShowAds => _canRequestAds && _sdkReady;

  /// Show the "Privacy choices" entry (EEA, UK and Switzerland users).
  bool get privacyOptionsRequired => _privacyOptionsRequired;

  /// How many "Thank you"s the user has given by watching an ad.
  int get thanks => _prefs.getInt(_kThanks) ?? 0;

  /// Asks for consent where required, then initialises the SDK. Safe to call
  /// more than once; never throws.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await _updateConsentInfo();
      await _showConsentFormIfRequired();
      await _refreshConsentState();
      if (_canRequestAds) await _initSdk();
    } catch (e) {
      debugPrint('Ads: start failed: $e');
    }
    notifyListeners();
  }

  Future<void> _updateConsentInfo() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      done.complete,
      (error) {
        debugPrint('Ads: consent info update failed: ${error.message}');
        done.complete();
      },
    );
    return done.future;
  }

  Future<void> _showConsentFormIfRequired() {
    final done = Completer<void>();
    ConsentForm.loadAndShowConsentFormIfRequired((error) {
      if (error != null) debugPrint('Ads: consent form error: ${error.message}');
      done.complete();
    });
    return done.future;
  }

  Future<void> _refreshConsentState() async {
    final info = ConsentInformation.instance;
    _canRequestAds = await info.canRequestAds();
    _privacyOptionsRequired = await info.getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;
  }

  bool _sdkReady = false;
  Future<void> _initSdk() async {
    if (_sdkReady) return;
    await MobileAds.instance.updateRequestConfiguration(RequestConfiguration(
      maxAdContentRating: MaxAdContentRating.t,
      testDeviceIds: AdConfig.testDeviceIds,
    ));
    await MobileAds.instance.initialize();
    _sdkReady = true;
  }

  /// Re-opens the consent form so the user can change their choices.
  Future<void> showPrivacyOptions() async {
    final done = Completer<void>();
    ConsentForm.showPrivacyOptionsForm((error) {
      if (error != null) debugPrint('Ads: privacy options error: ${error.message}');
      done.complete();
    });
    await done.future;
    await _refreshConsentState();
    if (_canRequestAds) await _initSdk();
    notifyListeners();
  }

  /// Loads and shows one rewarded ad. Only call this after the user tapped
  /// "Watch ad".
  Future<SupportAdResult> watchSupportAd() async {
    final unitId = AdConfig.rewardedUnitId;
    if (unitId == null || !_canRequestAds) return SupportAdResult.unavailable;
    await _initSdk();

    final ad = await _loadRewarded(unitId);
    if (ad == null) return SupportAdResult.unavailable;

    final done = Completer<SupportAdResult>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!done.isCompleted) {
          done.complete(earned ? SupportAdResult.rewarded : SupportAdResult.dismissed);
        }
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Ads: rewarded failed to show: ${error.message}');
        ad.dispose();
        if (!done.isCompleted) done.complete(SupportAdResult.unavailable);
      },
    );
    await ad.show(onUserEarnedReward: (_, _) {
      earned = true;
      _prefs.setInt(_kThanks, thanks + 1);
    });
    final result = await done.future;
    notifyListeners();
    return result;
  }

  Future<RewardedAd?> _loadRewarded(String unitId) {
    final done = Completer<RewardedAd?>();
    RewardedAd.load(
      adUnitId: unitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: done.complete,
        onAdFailedToLoad: (error) {
          debugPrint('Ads: rewarded failed to load: ${error.message}');
          done.complete(null);
        },
      ),
    );
    return done.future.timeout(const Duration(seconds: 20), onTimeout: () => null);
  }
}
