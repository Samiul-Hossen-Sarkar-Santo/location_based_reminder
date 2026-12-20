import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_config.dart';
import 'ads_service.dart';

/// A standard 320x50 banner, shown at the bottom of Settings and of the
/// Time / Places / Done lists, never on the main "All" list. Takes no space until an ad has
/// loaded, and none at all when ads are not allowed (no consent yet, or no
/// release unit ID).
class BannerAdSlot extends StatelessWidget {
  const BannerAdSlot({super.key, required this.ads});

  final AdsService ads;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ads,
      builder: (context, _) {
        final unitId = AdConfig.bannerUnitId;
        if (!ads.canShowAds || unitId == null) return const SizedBox.shrink();
        return _Banner(unitId: unitId);
      },
    );
  }
}

class _Banner extends StatefulWidget {
  const _Banner({required this.unitId});

  final String unitId;

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _ad = BannerAd(
      adUnitId: widget.unitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('Ads: banner failed to load: ${error.message}');
          ad.dispose();
          if (mounted) setState(() => _ad = null);
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_loaded) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: SizedBox(
          width: ad.size.width.toDouble(),
          height: ad.size.height.toDouble(),
          child: AdWidget(ad: ad),
        ),
      ),
    );
  }
}
