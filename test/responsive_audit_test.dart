import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footbal/football_api.dart';
import 'package:footbal/main.dart';
import 'package:footbal/match_card.dart';
import 'package:footbal/navigation_effects.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

FootballApi auditApi() => FootballApi(
  client: MockClient((request) async {
    final now = DateTime.now();
    if (request.url.path.contains('getbltable')) {
      return http.Response(
        jsonEncode([
          {
            'teamName': 'Borussia Mönchengladbach Football Club',
            'rank': 1,
            'matches': 12,
            'won': 10,
            'draw': 1,
            'lost': 1,
            'goalDiff': 25,
            'points': 123,
            'group': 'Championship group with a long name',
          },
        ]),
        200,
      );
    }
    return http.Response(
      jsonEncode(
        request.url.path.contains('/bl1/')
            ? [
                for (final offset in [0, 10])
                  {
                    'matchID': offset + 1,
                    'leagueSeason': FootballApi.season(now),
                    'team1': {
                      'teamName': 'Borussia Mönchengladbach Football Club',
                    },
                    'team2': {'teamName': 'Football Club Bayern München'},
                    'matchDateTimeUTC': now
                        .add(Duration(days: offset))
                        .toUtc()
                        .toIso8601String(),
                    'matchIsFinished': true,
                    'matchResults': [
                      {
                        'resultOrderID': 1,
                        'pointsTeam1': 12,
                        'pointsTeam2': 10,
                      },
                    ],
                    'goals': [
                      {
                        'goalGetterName': 'A player with a very long name',
                        'matchMinute': 90,
                        'extraMinute': 8,
                        'isHome': true,
                      },
                    ],
                  },
              ]
            : [],
      ),
      200,
    );
  }),
);

void main() {
  final sizes = [
    const Size(320, 568),
    const Size(390, 844),
    const Size(568, 320),
    const Size(844, 390),
    const Size(1024, 600),
    const Size(1280, 800),
  ];
  for (final size in sizes) {
    for (final scale in [1.0, 2.0]) {
      for (final dark in [true, false]) {
        testWidgets(
          'All screens ${size.width}x${size.height}, text $scale, dark $dark',
          (tester) async {
            SharedPreferences.setMockInitialValues({});
            await tester.binding.setSurfaceSize(size);
            addTearDown(() => tester.binding.setSurfaceSize(null));
            await tester.pumpWidget(
              MaterialApp(
                theme: ThemeData(
                  useMaterial3: true,
                  brightness: dark ? Brightness.dark : Brightness.light,
                ),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: ScoresHome(
                  dark: dark,
                  toggleTheme: () {},
                  api: auditApi(),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'Matches');
            final search = find.widgetWithText(
              TextField,
              'Search teams, leagues or countries',
            );
            await tester.enterText(search, 'bayern');
            await tester.pumpAndSettle();
            expect(find.byType(MatchCard), findsWidgets);
            expect(
              tester.takeException(),
              isNull,
              reason: 'Search and season results',
            );
            await tester.ensureVisible(find.byType(MatchCard).first);
            await tester.tap(find.byType(MatchCard).first);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'Match details');
            await tester.tap(find.byTooltip('Close'));
            await tester.pumpAndSettle();
            await tester.ensureVisible(search);
            await tester.enterText(search, '');
            await tester.pumpAndSettle();
            Future<void> navigate(String label) async {
              final target = size.width >= 1000
                  ? find.widgetWithText(ListTile, label)
                  : find.descendant(
                      of: find.byType(MatchNavigation),
                      matching: find.text(label),
                    );
              if (size.width >= 1000 && target.evaluate().isEmpty) {
                await tester.scrollUntilVisible(
                  target,
                  -100,
                  scrollable: find
                      .descendant(
                        of: find.byKey(const ValueKey('competition-sidebar')),
                        matching: find.byType(Scrollable),
                      )
                      .first,
                );
              }
              await tester.ensureVisible(target);
              await tester.pumpAndSettle();
              await tester.tap(target);
              await tester.pumpAndSettle();
            }

            await navigate('Standings');
            expect(find.text('Pts'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'Standings');
            await navigate('Favorites');
            expect(tester.takeException(), isNull, reason: 'Favorites');
            await tester.ensureVisible(
              find.byTooltip('Favorite 2. Bundesliga'),
            );
            await tester.tap(find.byTooltip('Favorite 2. Bundesliga'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'Favorite toggle');
            await navigate('Matches');
            await tester.ensureVisible(find.byTooltip('Filter competitions'));
            await tester.tap(find.byTooltip('Filter competitions'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'Competition sheet');
            final leagueSearch = find.widgetWithText(
              TextField,
              'Search league or country',
            );
            await tester.scrollUntilVisible(
              leagueSearch,
              100,
              scrollable: find
                  .descendant(
                    of: find.byType(BottomSheet),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );
            await tester.pumpAndSettle();
            await tester.enterText(leagueSearch, 'Germany');
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Competition search',
            );
            Navigator.of(tester.element(leagueSearch)).pop();
            await tester.pumpAndSettle();
            await tester.pumpWidget(const SizedBox());
          },
        );
      }
    }
  }
}
