import 'package:flutter/foundation.dart';

/// Every AdMob ID the app uses, in one place.
///
/// Debug and profile builds always use Google's public test IDs, so tapping
/// an ad while developing can never count against the account. Release builds
/// use the real IDs below.
///
/// The AdMob *App ID* has to live in the Android manifest, so it is set in
/// `android/app/build.gradle.kts` (`admobAppIdRelease`). Keep the two in step.
///
/// Ad categories (dating, get-rich-quick, politics, sexual, sensational,
/// social casino) are blocked in the AdMob console, not in code.
abstract final class AdConfig {
  // ---- Real IDs (release builds only) -------------------------------------
  // Fill these in after registering the app in AdMob under
  // pub-3725299020428144 and creating the "Support button" rewarded unit.
  static const _releaseRewardedUnitId = '';

  // ---- Google's public test IDs (debug / profile) -------------------------
  // https://developers.google.com/admob/android/test-ads
  static const _testRewardedUnitId = 'ca-app-pub-3940256099942544/5224354917';

  /// Hashed IDs of our own phones, so even release builds on them get test
  /// ads. Run a debug build once and copy the hash from the log line
  /// "Use RequestConfiguration.Builder().setTestDeviceIds(...)".
  static const testDeviceIds = <String>[];

  /// The rewarded unit for this build, or null when a release build has no
  /// real ID yet (the "Support the app" entry is then hidden).
  static String? get rewardedUnitId {
    if (!kReleaseMode) return _testRewardedUnitId;
    return _releaseRewardedUnitId.isEmpty ? null : _releaseRewardedUnitId;
  }
}
