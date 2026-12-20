import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:kids_learning_app/core/audio_service.dart';

/// AdMob wrapper for a child-directed (Play Families) app.
///
/// - Child-directed + under-age-of-consent + max rating G are applied
///   BEFORE any ad request is made.
/// - Debug/profile builds always use Google's test ad units, only release
///   builds use the real ones (so you never click your own live ads).
/// - Android only. Other platforms are a silent no-op.
class AdService {
  AdService._();
  static final AdService instance = AdService._();

  /// Master kill switch. Set to false to ship the app without any ads.
  static const bool adsEnabled = true;

  // Show an interstitial on every Nth quiz completion, but never closer than
  // _minGap. Currently: every time (N = 1, no gap). Raise these to show fewer.
  static const int _interstitialEveryN = 1;
  static const Duration _minGap = Duration.zero;

  // Real ad units (KiddoMind, AdMob).
  static const String _realBanner = 'ca-app-pub-1898326785419043/9398539838';
  static const String _realInterstitial =
      'ca-app-pub-1898326785419043/5954118845';

  // Rewarded ad unit. Create a "Rewarded" ad unit in AdMob and paste its id
  // here. While this is empty, rewarded buttons are hidden in release builds.
  static const String _realRewarded = 'ca-app-pub-1898326785419043/6891733325';

  // Google's official sample ad units.
  static const String _testBanner = 'ca-app-pub-3940256099942544/6300978111';
  static const String _testInterstitial =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _testRewarded = 'ca-app-pub-3940256099942544/5224354917';

  bool get isEnabled =>
      adsEnabled && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  String get bannerUnitId => kReleaseMode ? _realBanner : _testBanner;
  String get _interstitialUnitId =>
      kReleaseMode ? _realInterstitial : _testInterstitial;

  String get _rewardedUnitId => kReleaseMode ? _realRewarded : _testRewarded;

  /// true while a rewarded video is loaded and ready to show.
  final ValueNotifier<bool> rewardedReady = ValueNotifier<bool>(false);
  RewardedAd? _rewarded;
  bool _loadingRewarded = false;
  int _rewardedRetries = 0;

  Future<void>? _initFuture;
  InterstitialAd? _interstitial;
  bool _loading = false;
  bool _showing = false;
  int _transitions = 0;
  DateTime? _lastShown;

  static const AdRequest _request = AdRequest(nonPersonalizedAds: true);
  AdRequest get request => _request;

  /// Safe to call many times. Completes once the SDK is ready.
  Future<void> init() {
    if (!isEnabled) return Future.value();
    return _initFuture ??= _doInit();
  }

  Future<void> _doInit() async {
    try {
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(
          tagForChildDirectedTreatment: TagForChildDirectedTreatment.yes,
          tagForUnderAgeOfConsent: TagForUnderAgeOfConsent.yes,
          maxAdContentRating: MaxAdContentRating.g,
        ),
      );
      await MobileAds.instance.initialize();
      _loadInterstitial();
      _loadRewarded();
    } catch (e) {
      debugPrint('AdService init failed: $e');
      _initFuture = null;
    }
  }

  void _loadInterstitial() {
    if (!isEnabled || _loading || _interstitial != null) return;
    _loading = true;
    InterstitialAd.load(
      adUnitId: _interstitialUnitId,
      request: _request,
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loading = false;
          _interstitial = ad;
        },
        onAdFailedToLoad: (error) {
          _loading = false;
          debugPrint('Interstitial failed to load: $error');
        },
      ),
    );
  }

  void _loadRewarded() {
    if (!isEnabled || _loadingRewarded || _rewarded != null) return;
    if (_rewardedUnitId.isEmpty) return;
    _loadingRewarded = true;
    RewardedAd.load(
      adUnitId: _rewardedUnitId,
      request: _request,
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingRewarded = false;
          _rewardedRetries = 0;
          _rewarded = ad;
          rewardedReady.value = true;
        },
        onAdFailedToLoad: (error) {
          _loadingRewarded = false;
          rewardedReady.value = false;
          debugPrint('Rewarded failed to load: $error');
          if (_rewardedRetries < 3) {
            _rewardedRetries++;
            Future.delayed(const Duration(seconds: 30), _loadRewarded);
          }
        },
      ),
    );
  }

  /// Shows a rewarded video. Returns true only if the child watched it far
  /// enough to earn the reward.
  Future<bool> showRewarded() async {
    final ad = _rewarded;
    if (!isEnabled || ad == null || _showing) return false;
    _rewarded = null;
    rewardedReady.value = false;
    _showing = true;
    AppAudio.instance.stop();

    final done = Completer<bool>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _showing = false;
        _loadRewarded();
        if (!done.isCompleted) done.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _showing = false;
        _loadRewarded();
        if (!done.isCompleted) done.complete(false);
      },
    );
    ad.show(onUserEarnedReward: (ad, reward) => earned = true);
    return done.future;
  }

  /// Awaitable version of [maybeShowInterstitial]: completes right away if no
  /// ad is due, or after the ad has been closed.
  Future<void> interstitialThenContinue() {
    final c = Completer<void>();
    maybeShowInterstitial(then: () {
      if (!c.isCompleted) c.complete();
    });
    return c.future;
  }

  /// Call when a quiz is completed, before the result is shown.
  /// Runs [then] right away, or after the ad is closed if one is shown.
  void maybeShowInterstitial({required VoidCallback then}) {
    if (!isEnabled || _showing) {
      if (!_showing) then();
      return;
    }

    _transitions++;
    final ad = _interstitial;
    final now = DateTime.now();
    final due = _transitions % _interstitialEveryN == 0 &&
        (_lastShown == null || now.difference(_lastShown!) >= _minGap);

    if (!due || ad == null) {
      if (_interstitial == null) _loadInterstitial();
      then();
      return;
    }

    _interstitial = null;
    _showing = true;
    _lastShown = now;
    AppAudio.instance.stop();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _showing = false;
        _loadInterstitial();
        then();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _showing = false;
        _loadInterstitial();
        then();
      },
    );
    ad.show();
  }
}
