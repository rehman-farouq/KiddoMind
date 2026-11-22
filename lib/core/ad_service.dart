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

  // Google's official sample ad units.
  static const String _testBanner = 'ca-app-pub-3940256099942544/6300978111';
  static const String _testInterstitial =
      'ca-app-pub-3940256099942544/1033173712';

  bool get isEnabled =>
      adsEnabled && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  String get bannerUnitId => kReleaseMode ? _realBanner : _testBanner;
  String get _interstitialUnitId =>
      kReleaseMode ? _realInterstitial : _testInterstitial;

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
