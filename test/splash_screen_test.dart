import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footbal/service/app_initializer.dart';
import 'package:footbal/splash_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('Startup validates config and waits for ad initialization', () async {
    final ads = Completer<void>();
    var called = false;
    var finished = false;
    final future = initializeApp(
      client: MockClient((_) async => http.Response('{"ads": {}}', 200)),
      initializeAds: (config) {
        expect(jsonDecode(config)['ads'], isA<Map>());
        called = true;
        return ads.future;
      },
    ).then((_) => finished = true);
    await Future<void>.delayed(Duration.zero);
    expect(called, isTrue);
    expect(finished, isFalse);
    ads.complete();
    await future;
    expect(finished, isTrue);
  });

  for (final response in [
    http.Response('offline', 503),
    http.Response('<html>error</html>', 200),
    http.Response('{}', 200),
  ]) {
    test(
      'Startup rejects HTTP ${response.statusCode} or invalid configuration',
      () async {
        var adsCalled = false;
        await expectLater(
          initializeApp(
            client: MockClient((_) async => response),
            initializeAds: (_) async {
              adsCalled = true;
            },
          ),
          throwsA(isA<StartupException>()),
        );
        expect(adsCalled, isFalse);
      },
    );
  }

  testWidgets(
    'Splash stays visible until initialization, then replaces route',
    (tester) async {
      final ready = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          home: SplashScreen(
            initializer: () => ready.future,
            minimumDuration: Duration.zero,
            destination: (_) => const Scaffold(body: Text('Match center')),
          ),
        ),
      );
      expect(find.text('YASIS'), findsOneWidget);
      expect(find.text('Match center'), findsNothing);
      await tester.pump(const Duration(milliseconds: 500));
      ready.complete();
      await tester.pumpAndSettle();
      expect(find.text('Match center'), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Failed startup shows retry and recovers without duplicate navigation',
    (tester) async {
      var calls = 0;
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: SplashScreen(
            initializer: () async {
              if (++calls == 1) throw const StartupException('You are offline');
            },
            minimumDuration: Duration.zero,
            destination: (_) => const Scaffold(body: Text('Ready')),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('You are offline'), findsWidgets);
      expect(find.text('Ready'), findsNothing);
      await tester.ensureVisible(find.text('Retry'));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text('Ready'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Disposed splash ignores late initialization completion', (
    tester,
  ) async {
    final ready = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(
          initializer: () => ready.future,
          minimumDuration: Duration.zero,
          destination: (_) => const Text('Unexpected navigation'),
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox());
    ready.complete();
    await tester.pump();
    expect(find.text('Unexpected navigation'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Splash fits landscape and respects reduced motion', (
    tester,
  ) async {
    final ready = Completer<void>();
    await tester.binding.setSurfaceSize(const Size(568, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(568, 320),
            disableAnimations: true,
          ),
          child: SplashScreen(
            initializer: () => ready.future,
            minimumDuration: Duration.zero,
            destination: (_) => const Text('Ready'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('YASIS'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    ready.complete();
    await tester.pump();
  });
}
