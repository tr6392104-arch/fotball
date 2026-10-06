import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footbal/ads/multi_ads.dart';
import 'package:footbal/ads/src/networks/ads.dart';
import 'package:footbal/ads/src/networks/no_ads.dart';
import 'package:footbal/const.dart';
import 'package:footbal/main.dart';
import 'package:footbal/navigation_effects.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'responsive_audit_test.dart' show auditApi;

class CountingAds extends NoAds {
  int interstitials = 0;
  @override
  void showInterstitialAd() => interstitials++;
}

class TestMultiAds implements MultiAds {
  final CountingAds ads;
  TestMultiAds(this.ads);
  @override
  Ads get interInstance => ads;
  @override
  Ads get rewardInstance => NoAds();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'Each navigation and screenshot button requests exactly one interstitial',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final counter = CountingAds();
      gAds = TestMultiAds(counter);
      adsInitialized = true;
      addTearDown(() => adsInitialized = false);
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: ScoresHome(dark: true, toggleTheme: () {}, api: auditApi()),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> click(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        final before = counter.interstitials;
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(counter.interstitials, before + 1);
        expect(tester.takeException(), isNull);
      }

      Finder nav(String label) => find.descendant(
        of: find.byType(MatchNavigation),
        matching: find.text(label),
      );
      for (final label in ['Matches', 'Standings', 'Favorites', 'Matches']) {
        await click(nav(label));
      }
      for (final label in [
        'Yesterday',
        'Today',
        'Tomorrow',
        'Season',
        'All matches',
      ]) {
        await click(find.text(label));
      }
      await click(find.text('Live 0'));
      await click(find.text('All matches'));
      await click(find.text('Favorites').first);
      await click(nav('Matches'));
      for (final button in [
        find.byTooltip('Filter competitions'),
        find.text('All competitions'),
      ]) {
        await click(button);
        Navigator.of(tester.element(find.text('Find your competition'))).pop();
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox());
    },
  );
}
