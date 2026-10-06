import 'dart:ui';

import 'package:footbal/ads/src/multi_ads_factory.dart';

// https://drive.google.com/file/d//view?usp=sharing
class Constants {
  static const jsonConfigUrl =
      'https://drive.google.com/uc?export=download&id=1RNErBUGdeFcoVzCdFiHMEHcSbQyBdFFi';

  static Color mainColor = const Color(0xff33FD24);
}

late MultiAds gAds;
bool adsInitialized = false;
bool isInterShowed = false;
