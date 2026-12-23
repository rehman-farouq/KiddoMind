import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:kids_learning_app/core/ad_service.dart';
import 'package:kids_learning_app/widgets/ad_offer_button.dart';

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
    final page = ModalRoute.of(context);
    return ValueListenableBuilder(
      valueListenable: adOffersOnScreen,
      builder: (context, offers, _) {
        // One ad placement per screen: hide while a video offer is showing
        // on this page or in a dialog.
        final offerShown =
            offers.values.any((r) => r == page || r is PopupRoute);
        return offerShown ? const SizedBox.shrink() : _banner();
      },
    );
  }

  Widget _banner() {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        // Dark strip + "AD" tag so the ad never looks like part of the app.
        decoration: const BoxDecoration(
          color: Color(0xFF263238),
          border: Border(top: BorderSide(color: Color(0xFFFFD600), width: 2)),
        ),
        // Small gap above the ad against accidental taps.
        padding: const EdgeInsets.only(top: 6),
        child: LayoutBuilder(
          builder: (context, box) {
            const tag = _AdTag();
            final banner = SizedBox(
              width: ad.size.width.toDouble(),
              height: ad.size.height.toDouble(),
              child: AdWidget(ad: ad),
            );
            // Tag beside the ad saves height; very narrow screens stack it.
            if (box.maxWidth >= ad.size.width + 24) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [tag, const SizedBox(width: 2), banner],
              );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [tag, const SizedBox(height: 2), banner],
            );
          },
        ),
      ),
    );
  }
}

class _AdTag extends StatelessWidget {
  const _AdTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      color: const Color(0xFFFFD600),
      alignment: Alignment.center,
      height: 14,
      child: const Text(
        'AD',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: Colors.black,
          fontSize: 10,
          height: 1,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
