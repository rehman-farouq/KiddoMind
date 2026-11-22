import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:kids_learning_app/core/ad_service.dart';

/// Fixed bottom banner. Renders nothing until an ad has actually loaded,
/// so there is no empty gap if the ad fails or the device is offline.
class AdBanner extends StatefulWidget {
  const AdBanner({super.key});

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!AdService.instance.isEnabled) return;
    // Child-directed config must be applied before the first ad request.
    await AdService.instance.init();
    if (!mounted) return;

    final ad = BannerAd(
      adUnitId: AdService.instance.bannerUnitId,
      size: AdSize.banner,
      request: AdService.instance.request,
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('Banner failed to load: $error');
          ad.dispose();
          if (mounted) {
            setState(() {
              _ad = null;
              _loaded = false;
            });
          }
        },
      ),
    );
    _ad = ad;
    ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        color: const Color(0xFFFFF3E0),
        // Gap above the ad keeps small fingers away from accidental taps.
        padding: EdgeInsets.only(top: 12.h, bottom: 4.h),
        alignment: Alignment.center,
        height: ad.size.height.toDouble() + 16.h,
        child: SizedBox(
          width: ad.size.width.toDouble(),
          height: ad.size.height.toDouble(),
          child: AdWidget(ad: ad),
        ),
      ),
    );
  }
}
