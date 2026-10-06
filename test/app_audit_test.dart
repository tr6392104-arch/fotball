import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footbal/football_api.dart';
import 'package:footbal/main.dart';
import 'package:footbal/match_card.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> fixture(DateTime day, {String status = 'FT'}) => {
  'matchID': 1,
  'team1': {'teamName': 'Raja Casablanca'},
  'team2': {'teamName': 'CR Khemis Zemamra'},
  'leagueId': 200,
  'leagueName': 'Botola Pro',
  'country': 'Morocco',
  'matchDateTimeUTC': DateTime(
    day.year,
    day.month,
    day.day,
    20,
  ).toUtc().toIso8601String(),
  'liveStatus': status,
  'matchIsFinished': status == 'FT',
  'matchResults': status == 'FT'
      ? [
          {'resultOrderID': 1, 'pointsTeam1': 2, 'pointsTeam2': 1},
        ]
      : [],
};

void main() {
  testWidgets('Theme toggle updates the app without losing navigation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MyApp(initializer: () async {}));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(ScoresHome));
    expect(Theme.of(context).brightness, Brightness.dark);
    await tester.tap(find.byTooltip('Toggle dark mode'));
    await tester.pumpAndSettle();
    expect(Theme.of(context).brightness, Brightness.light);
    await tester.tap(find.byTooltip('Toggle dark mode'));
    await tester.pumpAndSettle();
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('International dates, search, details and provider errors work', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final dates = <String>[];
    final api = FootballApi(
      baseUrl: 'https://gateway.example',
      client: MockClient((request) async {
        switch (request.url.path) {
          case '/leagues':
            return http.Response(
              jsonEncode([
                {
                  'id': 200,
                  'name': 'Botola Pro',
                  'country': 'Morocco',
                  'season': 2026,
                },
              ]),
              200,
            );
          case '/matches':
            final date = request.url.queryParameters['date']!;
            dates.add(date);
            return http.Response(
              jsonEncode([fixture(DateTime.parse(date))]),
              200,
            );
          case '/events':
            return http.Response(
              jsonEncode([
                {'goalGetterName': 'Scorer', 'matchMinute': 72, 'isHome': true},
              ]),
              200,
            );
          default:
            return http.Response(
              jsonEncode({
                'error': 'Current-season standings require a different plan',
              }),
              503,
            );
        }
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ScoresHome(dark: true, toggleTheme: () {}, api: api),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Raja Casablanca'), findsWidgets);
    final search = find.widgetWithText(
      TextField,
      'Search teams, leagues or countries',
    );
    await tester.enterText(search, '  MOROCCO  ');
    await tester.pumpAndSettle();
    expect(find.byType(MatchCard), findsOneWidget);
    await tester.enterText(search, 'missing team');
    await tester.pumpAndSettle();
    expect(find.text('No matches found'), findsOneWidget);
    await tester.enterText(search, 'raja');
    await tester.pumpAndSettle();
    expect(find.byType(MatchCard), findsOneWidget);
    await tester.ensureVisible(find.text('Tomorrow'));
    await tester.tap(find.text('Tomorrow'));
    await tester.pumpAndSettle();
    expect(
      dates.last,
      DateTime.now()
          .add(const Duration(days: 1))
          .toIso8601String()
          .substring(0, 10),
    );
    await tester.ensureVisible(find.text('Yesterday'));
    await tester.tap(find.text('Yesterday'));
    await tester.pumpAndSettle();
    expect(
      dates.last,
      DateTime.now()
          .subtract(const Duration(days: 1))
          .toIso8601String()
          .substring(0, 10),
    );
    await tester.ensureVisible(find.byType(MatchCard));
    await tester.tap(find.byType(MatchCard));
    await tester.pumpAndSettle();
    expect(find.textContaining('Scorer'), findsOneWidget);
    expect(find.textContaining('Scores may be delayed'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Standings'));
    await tester.pumpAndSettle();
    expect(
      find.text('No active season is available for this competition'),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Selecting a searched team loads its season and clears search', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final requests = <Uri>[];
    final seasonPaths = <String>[];
    final api = FootballApi(
      baseUrl: 'https://gateway.example',
      client: MockClient((request) async {
        if (request.url.path == '/leagues') {
          return http.Response(
            jsonEncode([
              {
                'id': 200,
                'name': 'Botola Pro',
                'country': 'Morocco',
                'season': 2026,
              },
            ]),
            200,
          );
        }
        if (request.url.host == 'api.openligadb.de') {
          seasonPaths.add(request.url.path);
          return http.Response(
            jsonEncode(
              request.url.path.contains('/la1/')
                  ? [
                      {
                        ...fixture(
                          DateTime.now().add(const Duration(days: 10)),
                        ),
                        'team1': {'teamName': 'Real Madrid'},
                        'team2': {'teamName': 'Barcelona'},
                      },
                    ]
                  : [],
            ),
            200,
          );
        }
        if (request.url.path == '/matches') {
          requests.add(request.url);
          final date = request.url.queryParameters['date'];
          return http.Response(
            jsonEncode([
              fixture(
                date == null
                    ? DateTime.now().add(const Duration(days: 10))
                    : DateTime.parse(date),
              ),
              if (!request.url.queryParameters.containsKey('league'))
                {
                  ...fixture(DateTime.parse(date!)),
                  'leagueId': 140,
                  'leagueName': 'La Liga',
                  'country': 'Spain',
                  'team1': {'teamName': 'Real Madrid'},
                  'team2': {'teamName': 'Barcelona'},
                },
            ]),
            200,
          );
        }
        return http.Response('[]', 200);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ScoresHome(dark: true, toggleTheme: () {}, api: api),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Standings'));
    await tester.pumpAndSettle();
    final search = find.widgetWithText(
      TextField,
      'Search teams, leagues or countries',
    );
    await tester.enterText(search, '  RAJA  ');
    await tester.pumpAndSettle();
    final suggestion = find.widgetWithText(ActionChip, 'Raja Casablanca');
    expect(suggestion, findsOneWidget);
    await tester.tap(suggestion);
    await tester.pumpAndSettle();
    expect(requests.last.queryParameters['league'], '200');
    expect(requests.last.queryParameters['season'], '2026');
    expect(requests.last.queryParameters.containsKey('date'), isFalse);
    expect(find.byType(MatchCard), findsWidgets);
    expect(
      tester.widget<TextField>(search).controller!.text,
      'Raja Casablanca',
    );
    await tester.enterText(search, ' Spain ');
    await tester.pumpAndSettle();
    expect(
      seasonPaths,
      contains('/getmatchdata/la1/${FootballApi.season(DateTime.now())}'),
    );
    expect(requests.last.queryParameters.containsKey('date'), isFalse);
    expect(find.byType(MatchCard), findsOneWidget);
    expect(find.text('Real Madrid'), findsWidgets);
    expect(find.text('No matches found'), findsNothing);
    await tester.enterText(search, 'raja');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(requests.last.queryParameters['league'], '200');
    expect(requests.last.queryParameters.containsKey('date'), isFalse);
    expect(find.byType(MatchCard), findsOneWidget);
    expect(
      tester.widget<TextField>(search).controller!.text,
      'Raja Casablanca',
    );
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
    expect(find.byType(ActionChip), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Typing a team shows its season even when it has no match today',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final api = FootballApi(
        client: MockClient(
          (request) async => http.Response(
            jsonEncode(
              request.url.path.contains('/getmatchdata/bl1/')
                  ? [
                      {
                        ...fixture(
                          DateTime.now().add(const Duration(days: 10)),
                        ),
                        'team1': {'teamName': 'Bayern Munich'},
                        'team2': {'teamName': 'Dortmund'},
                      },
                    ]
                  : [],
            ),
            200,
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ScoresHome(dark: true, toggleTheme: () {}, api: api),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MatchCard), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextField, 'Search teams, leagues or countries'),
        'bayern',
      );
      await tester.pumpAndSettle();
      expect(find.byType(MatchCard), findsWidgets);
      expect(find.text('Bayern Munich'), findsWidgets);
      expect(find.text('No matches found'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Invalid saved favorites do not prevent startup', (tester) async {
    SharedPreferences.setMockInitialValues({
      'favorites': ['bad', '-1', '9999', '1'],
    });
    final api = FootballApi(
      client: MockClient((_) async => http.Response('[]', 200)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ScoresHome(dark: true, toggleTheme: () {}, api: api),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favorites').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 favorite competitions'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Newest standings request wins when responses arrive out of order',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final pending = <Completer<http.Response>>[];
      final api = FootballApi(
        client: MockClient((request) {
          if (request.url.path.contains('getbltable')) {
            final response = Completer<http.Response>();
            pending.add(response);
            return response.future;
          }
          return Future.value(http.Response('[]', 200));
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ScoresHome(dark: true, toggleTheme: () {}, api: api),
        ),
      );
      await tester.pumpAndSettle();
      expect(pending, hasLength(1));
      await tester.tap(find.text('Standings'));
      await tester.pump(const Duration(minutes: 2));
      await tester.pump();
      expect(pending, hasLength(2));
      pending[1].complete(
        http.Response(
          jsonEncode([
            {'teamName': 'Latest club', 'points': 12},
          ]),
          200,
        ),
      );
      await tester.pumpAndSettle();
      pending[0].complete(
        http.Response(
          jsonEncode([
            {'teamName': 'Old club', 'points': 3},
          ]),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Latest club'), findsOneWidget);
      expect(find.text('Old club'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final entry in {'PST': 'Postponed', 'CANC': 'Cancelled'}.entries) {
    testWidgets('${entry.value} fixtures display their actual status', (
      tester,
    ) async {
      final f = Fixture.fromJson(fixture(DateTime.now(), status: entry.key), 0);
      expect(f.potentiallyLive, isFalse);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MatchCard(fixture: f, league: 'Botola Pro', onTap: () {}),
          ),
        ),
      );
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('UPCOMING'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
