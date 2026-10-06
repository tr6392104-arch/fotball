import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:footbal/main.dart';
import 'package:footbal/match_card.dart';
import 'package:footbal/football_api.dart';

void main() {
  testWidgets('Standings fit a narrow phone and show club logos', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final api = FootballApi(
      client: MockClient(
        (request) async => http.Response(
          jsonEncode(
            request.url.path.contains('getbltable')
                ? [
                    {
                      'teamName': 'Borussia Dortmund',
                      'rank': 1,
                      'matches': 4,
                      'points': 12,
                      'won': 4,
                      'draw': 0,
                      'lost': 0,
                      'goalDiff': 8,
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
    await tester.tap(find.text('Standings'));
    await tester.pumpAndSettle();
    expect(find.text('Borussia Dortmund'), findsOneWidget);
    expect(find.text('BD'), findsOneWidget);
    expect(find.text('Pts'), findsOneWidget);
    expect(tester.getRect(find.text('12')).right, lessThanOrEqualTo(320));

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test(
    'API loads supported leagues and propagates total HTTP failures',
    () async {
      final paths = <String>[];
      final api = FootballApi(
        client: MockClient((request) async {
          paths.add(request.url.path);
          return http.Response('[]', 200);
        }),
      );
      expect(await api.matches(), isEmpty);
      expect(paths.length, 7);
      api.close();
      final failed = FootballApi(
        client: MockClient((_) async => http.Response('', 500)),
      );
      await expectLater(failed.matches(), throwsException);
      failed.close();
    },
  );
  test(
    'International catalog resolves extra leagues and preserves live state',
    () async {
      final api = FootballApi(
        baseUrl: 'https://gateway.example',
        client: MockClient((request) async {
          if (request.url.path == '/leagues') {
            return http.Response(
              jsonEncode([
                {
                  'id': 999,
                  'name': 'Local Cup',
                  'country': 'Morocco',
                  'season': 2026,
                },
              ]),
              200,
            );
          }
          expect(request.url.queryParameters['date'], '2026-10-03');
          return http.Response(
            jsonEncode([
              {
                'team1': {
                  'teamName': 'Home',
                  'teamIconUrl': 'https://example.com/home.png',
                },
                'team2': {
                  'teamName': 'Away',
                  'teamIconUrl': 'https://example.com/away.svg',
                },
                'leagueId': 999,
                'leagueName': 'Local Cup',
                'country': 'Morocco',
                'matchDateTimeUTC': '2026-10-03T12:00:00Z',
                'matchIsFinished': false,
                'liveStatus': 'HT',
                'minute': 45,
                'matchResults': [
                  {'resultOrderID': 1, 'pointsTeam1': 0, 'pointsTeam2': 0},
                ],
              },
            ]),
            200,
          );
        }),
      );
      await api.discover();
      final matches = await api.matches(date: DateTime(2026, 10, 3));
      expect(api.leagues[matches.single.league].id, 999);
      expect(matches.single.potentiallyLive, isTrue);
      expect(matches.single.minute, 45);
      expect(matches.single.homeCrest, 'https://example.com/home.png');
      api.close();
    },
  );
  test(
    'Current-season fallback excludes archived rows and uses current year',
    () async {
      final requests = <Uri>[];
      final current = FootballApi.season(DateTime.now());
      final api = FootballApi(
        baseUrl: 'https://gateway.example',
        client: MockClient((request) async {
          requests.add(request.url);
          if (request.url.host == 'gateway.example') {
            return http.Response(
              jsonEncode({'error': 'Plan does not allow current season'}),
              503,
            );
          }
          return http.Response(
            jsonEncode([
              for (final year in [current - 2, current])
                {
                  'leagueSeason': year,
                  'team1': {'teamName': 'Home $year'},
                  'team2': {'teamName': 'Away'},
                  'matchDateTimeUTC': '$year-10-01T12:00:00Z',
                  'matchIsFinished': false,
                  'matchResults': [],
                },
            ]),
            200,
          );
        }),
      );
      api.seasons[78] = current;
      final matches = await api.matches(selected: 0);
      expect(matches.single.home, 'Home $current');
      expect(requests.last.host, 'api.openligadb.de');
      expect(requests.last.path, '/getmatchdata/bl1/$current');
      expect(api.notice, contains('current-season'));
      expect(matches.single.fromOpenLiga, isTrue);
      final requestCount = requests.length;
      expect(await api.matchGoals(matches.single), isEmpty);
      expect(requests.length, requestCount);
      api.close();
    },
  );

  test('Archived Euro feed is never requested as a current season', () async {
    final api = FootballApi(
      client: MockClient((_) async {
        fail('An archived feed must not be requested');
      }),
    );
    final euro = api.leagues.indexWhere((league) => league.id == 4);
    await expectLater(api.matches(selected: euro), throwsException);
    api.close();
  });

  test('Fixture chooses final score independent of response ordering', () {
    final f = Fixture.fromJson({
      'team1': {'teamName': 'Home'},
      'team2': {'teamName': 'Away'},
      'matchDateTimeUTC': '2026-10-03T12:00:00Z',
      'matchIsFinished': true,
      'matchResults': [
        {'resultOrderID': 2, 'pointsTeam1': 3, 'pointsTeam2': 1},
        {'resultOrderID': 1, 'pointsTeam1': 0, 'pointsTeam2': 1},
      ],
    }, 0);
    expect(f.score, '3 : 1');
    expect(f.time, 'FT');
    expect(f.potentiallyLive, false);
  });
  testWidgets('Match card fits an iPhone and exposes both team crests', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final fixture = Fixture.fromJson({
      'team1': {'teamName': 'Borussia Dortmund'},
      'team2': {'teamName': 'Bayern Munich'},
      'matchDateTimeUTC': '2026-10-03T12:00:00Z',
      'matchIsFinished': true,
      'matchResults': [
        {'resultOrderID': 2, 'pointsTeam1': 2, 'pointsTeam2': 1},
      ],
    }, 0);
    bool opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MatchCard(
            fixture: fixture,
            league: 'Bundesliga',
            onTap: () => opened = true,
          ),
        ),
      ),
    );
    expect(find.byType(TeamCrest), findsNWidgets(2));
    expect(find.text('2 - 1'), findsOneWidget);
    expect(find.text('Full time'), findsOneWidget);
    await tester.tap(find.text('2 - 1'));
    expect(opened, isTrue);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Empty API shows honest state and favorites persist', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final api = FootballApi(
      client: MockClient((_) async => http.Response(jsonEncode([]), 200)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ScoresHome(dark: true, toggleTheme: () {}, api: api),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No matches found'), findsOneWidget);
    await tester.ensureVisible(find.text('All competitions'));
    await tester.tap(find.text('All competitions'));
    await tester.pumpAndSettle();
    expect(find.text('Find your competition'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Search league or country'),
      'Spain',
    );
    await tester.pumpAndSettle();
    expect(find.text('Spanish La Liga'), findsOneWidget);
    expect(find.text('English Premier League'), findsNothing);
    await tester.tap(find.text('Spanish La Liga'));
    await tester.pumpAndSettle();
    expect(find.text('Find your competition'), findsNothing);
    await tester.tap(find.text('Favorites').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Favorite 2. Bundesliga'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Favorite 2. Bundesliga'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('favorites'), contains('1'));
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    await tester.pumpAndSettle();
    expect(find.text('EXPLORE LEAGUES'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
