import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:footbal/network_logo.dart';

void main() {
  for (final body in [
    '<html><body>Access denied</body></html>',
    '<svg><path',
    '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10"/></svg>',
  ]) {
    testWidgets('Handles logo response: $body', (tester) async {
      final client = MockClient((_) async => http.Response(body, 200));
      addTearDown(client.close);
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 44,
            height: 44,
            child: NetworkLogo(
              url: 'https://example.com/crest.svg',
              client: client,
              fallback: const Icon(Icons.shield_outlined),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (body.endsWith('</svg>')) {
        expect(find.byType(SvgPicture), findsOneWidget);
      } else {
        expect(find.byIcon(Icons.shield_outlined), findsOneWidget);
        expect(find.byType(SvgPicture), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
