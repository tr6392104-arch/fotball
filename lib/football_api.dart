import 'leagues.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

class MatchGoal {
  final String scorer;
  final int? minute;
  final int? extra;
  final bool home, ownGoal, penalty;
  MatchGoal.fromJson(Map<String, dynamic> data)
    : scorer = (data['goalGetterName'] as String?)?.trim().isNotEmpty == true
          ? data['goalGetterName'] as String
          : 'Unknown scorer',
      minute = (data['matchMinute'] as num?)?.toInt(),
      extra = (data['extraMinute'] as num?)?.toInt(),
      home = data['isHome'] == true,
      ownGoal = data['isOwnGoal'] == true,
      penalty = data['isPenalty'] == true;
  String get clock => minute == null
      ? '—'
      : "$minute${extra != null && extra! > 0 ? '+$extra' : ''}′";
}

class Fixture {
  final int? id;
  final bool fromOpenLiga;
  final List<MatchGoal> goals;
  final int league;
  final String home, away, score, time;
  final DateTime kickoff;
  final String? homeCrest, awayCrest;
  final String? liveStatus;
  final int? minute;
  Fixture.fromJson(
    Map<String, dynamic> data,
    this.league, {
    this.fromOpenLiga = false,
  }) : id = data['matchID'] as int?,
       goals = parseGoals(data['goals'] as List? ?? []),
       liveStatus = data['liveStatus'] as String?,
       minute = data['minute'] as int?,
       homeCrest = data['team1']['teamIconUrl'] as String?,
       awayCrest = data['team2']['teamIconUrl'] as String?,
       home = data['team1']['teamName'] as String,
       away = data['team2']['teamName'] as String,
       kickoff = DateTime.parse(data['matchDateTimeUTC'] as String).toLocal(),
       score = result(data),
       time = status(data);

  static List<MatchGoal> parseGoals(List rows) {
    var homeScore = 0;
    var awayScore = 0;
    return rows.map((row) {
      final data = Map<String, dynamic>.from(row as Map);
      final nextHome = (data['scoreTeam1'] as num?)?.toInt();
      final nextAway = (data['scoreTeam2'] as num?)?.toInt();
      if (data['isHome'] == null && nextHome != null && nextAway != null) {
        final creditedHome = nextHome > homeScore;
        final creditedAway = nextAway > awayScore;
        if (creditedHome || creditedAway) {
          data['isHome'] = data['isOwnGoal'] == true
              ? !creditedHome
              : creditedHome;
        }
      }
      homeScore = nextHome ?? homeScore;
      awayScore = nextAway ?? awayScore;
      return MatchGoal.fromJson(data);
    }).toList();
  }

  // OpenLigaDB does not expose a reliable live flag or match clock.
  // Only show a match as potentially ongoing in a bounded kickoff window.
  bool get potentiallyLive => liveStatus != null
      ? ['1H', 'HT', '2H', 'ET', 'BT', 'P', 'LIVE'].contains(liveStatus)
      : time != 'FT' &&
            DateTime.now().isAfter(kickoff) &&
            DateTime.now().difference(kickoff).inMinutes < 150;
  String? get statusLabel => switch (liveStatus) {
    'PST' => 'Postponed',
    'CANC' => 'Cancelled',
    'ABD' => 'Abandoned',
    'SUSP' => 'Suspended',
    'INT' => 'Interrupted',
    'AWD' => 'Awarded',
    'WO' => 'Walkover',
    _ => null,
  };
  static String result(Map<String, dynamic> data) {
    final results =
        (data['matchResults'] as List).cast<Map<String, dynamic>>().toList()
          ..sort(
            (a, b) => (a['resultOrderID'] as int).compareTo(
              b['resultOrderID'] as int,
            ),
          );
    if (results.isEmpty) return '—';
    final r = results.last;
    return '${r['pointsTeam1']} : ${r['pointsTeam2']}';
  }

  static String status(Map<String, dynamic> data) {
    if (data['matchIsFinished'] == true) return 'FT';
    final state = data['liveStatus'] as String?;
    if (state != null && state != 'NS') return state;
    final date = DateTime.parse(data['matchDateTimeUTC'] as String).toLocal();
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}

class FootballApi {
  final http.Client client;
  final String baseUrl;
  bool get international => baseUrl.isNotEmpty;
  final List<League> leagues = List.of(coreLeagues);
  final Map<int, String> availability = {};
  String? notice;
  List<Fixture> _recentInternational = [];
  final Map<int, int> seasons = {};
  final Map<int, List<Fixture>> _cache = {};
  int? _cacheSeason;
  Future<void> discover() async {
    if (!international) return;
    final rows = await get('/leagues');
    for (final row in rows) {
      final id = row['id'] as int;
      seasons[id] = row['season'] as int;
      final index = leagues.indexWhere((l) => l.id == id);
      if (index >= 0 && row['logo'] is String) {
        final old = leagues[index];
        leagues[index] = League(
          old.name,
          old.country,
          old.mark,
          old.id,
          openLiga: old.openLiga,
          fixedSeason: old.fixedSeason,
          logo: row['logo'] as String,
        );
      }
      if (!leagues.any((l) => l.id == id)) {
        leagues.add(
          League(
            row['name'] as String,
            row['country'] as String,
            'FC',
            id,
            logo: row['logo'] as String?,
          ),
        );
      }
    }
  }

  FootballApi({
    http.Client? client,
    this.baseUrl = const String.fromEnvironment('FOOTBALL_PROXY_URL'),
  }) : client = client ?? http.Client();
  static int season(DateTime now) => now.month >= 7 ? now.year : now.year - 1;
  Future<List<Map<String, dynamic>>> get(String path) async {
    final response = await client
        .get(
          international
              ? Uri.parse('$baseUrl$path')
              : Uri.https('api.openligadb.de', path),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      if (international) {
        final body = jsonDecode(response.body);
        if (body is Map && body['error'] is String) {
          throw Exception(body['error']);
        }
      }
      throw Exception('Football data unavailable (${response.statusCode})');
    }
    return (jsonDecode(response.body) as List).cast<Map<String, dynamic>>();
  }

  Future<List<Fixture>> matches({int? selected, DateTime? date}) async {
    notice = null;
    if (international) {
      final league = selected == null ? null : leagues[selected];
      if (date == null && selected == null) {
        final matches = await fallbackMatches();
        notice = 'Current-season schedules from OpenLigaDB. Other competitions require international season access.';
        return [
          ...matches,
          ..._recentInternational.where(
            (fixture) => leagues[fixture.league].openLiga == null,
          ),
        ]..sort((a, b) => a.kickoff.compareTo(b.kickoff));
      }
      if (date == null && league != null && !seasons.containsKey(league.id)) {
        return fallbackMatches(selected: selected);
      }
      final path = date != null
          ? '/matches?date=${date.toIso8601String().substring(0, 10)}&offset=${date.timeZoneOffset.inMinutes}${league == null ? '' : '&league=${league.id}'}'
          : league != null
          ? '/matches?league=${league.id}&season=${seasons[league.id]}'
          : '/matches?date=${DateTime.now().toIso8601String().substring(0, 10)}&offset=${DateTime.now().timeZoneOffset.inMinutes}';
      final List<Map<String, dynamic>> rows;
      try {
        rows = await get(path);
      } catch (_) {
        final fallback = await fallbackMatches(selected: selected);
        notice = 'International data unavailable. Showing verified current-season OpenLigaDB matches; other competitions require the international connection.';
        return fallback;
      }
      final parsed = rows.map((r) {
        var index = leagues.indexWhere((l) => l.id == r['leagueId']);
        if (index < 0) {
          index = leagues.length;
          leagues.add(
            League(
              r['leagueName'] as String,
              r['country'] as String,
              'FC',
              r['leagueId'] as int,
            ),
          );
        }
        return Fixture.fromJson(r, index);
      }).toList()..sort((a, b) => a.kickoff.compareTo(b.kickoff));
      _recentInternational = parsed;
      return parsed;
    }
    return fallbackMatches(selected: selected);
  }

  String fallbackCode(League league) =>
      league.openLiga!.replaceAll('{season}', '${season(DateTime.now())}');

  Future<List<Fixture>> fallbackMatches({int? selected}) async {
    final currentSeason = season(DateTime.now());
    if (_cacheSeason != currentSeason) {
      _cache.clear();
      _cacheSeason = currentSeason;
    }
    final indices = selected == null
        ? List.generate(coreLeagues.length, (i) => i)
        : [selected];
    int failures = 0;
    // Sequential calls keep request bursts below the provider's limits.
    for (final i in indices) {
      final league = leagues[i];
      if (league.openLiga == null) {
        availability[i] =
            'Current-season matches require the international data connection';
        if (selected != null) {
          throw Exception(availability[i]);
        }
        continue;
      }
      try {
        final response = await client
            .get(
              Uri.https(
                'api.openligadb.de',
                '/getmatchdata/${fallbackCode(league)}/${season(DateTime.now())}',
              ),
            )
            .timeout(const Duration(seconds: 20));
        if (response.statusCode != 200) throw Exception('Scores unavailable');
        final rows = (jsonDecode(response.body) as List)
            .cast<Map<String, dynamic>>();
        _cache[i] = rows
            .where(
              (r) =>
                  r['leagueSeason'] == null ||
                  '${r['leagueSeason']}' == '$currentSeason',
            )
            .map((r) => Fixture.fromJson(r, i, fromOpenLiga: true))
            .toList();
        availability.remove(i);
      } catch (_) {
        failures++;
        availability[i] = 'Could not refresh this competition';
      }
    }
    if (failures > 0 &&
        failures == indices.where((i) => leagues[i].openLiga != null).length) {
      throw Exception('Scores unavailable');
    }
    return indices.expand((i) => _cache[i] ?? <Fixture>[]).toList()
      ..sort((a, b) => a.kickoff.compareTo(b.kickoff));
  }

  Future<List<Map<String, dynamic>>> table(int index) async {
    final league = leagues[index];
    final List<Map<String, dynamic>> rows;
    if (international) {
      if (!seasons.containsKey(league.id)) {
        throw Exception('No active season is available for this competition');
      }
      rows = await get(
        '/table?league=${league.id}&season=${seasons[league.id]}',
      );
    } else {
      if (league.openLiga == null) {
        throw Exception('International data connection required');
      }
      rows = await get(
        '/getbltable/${fallbackCode(league)}/${season(DateTime.now())}',
      );
    }
    final crests = <String, String>{};
    for (final fixture in _cache[index] ?? <Fixture>[]) {
      if (fixture.homeCrest != null) crests[fixture.home] = fixture.homeCrest!;
      if (fixture.awayCrest != null) crests[fixture.away] = fixture.awayCrest!;
    }
    return [
      for (final row in rows)
        {
          ...row,
          'teamIconUrl':
              row['teamIconUrl'] ??
              row['teamLogo'] ??
              row['logo'] ??
              crests[row['teamName']],
        },
    ];
  }

  Future<List<MatchGoal>> matchGoals(Fixture fixture) async {
    if (!international || fixture.fromOpenLiga || fixture.id == null) {
      return fixture.goals;
    }
    final rows = await get('/events?fixture=${fixture.id}');
    return rows.map(MatchGoal.fromJson).toList();
  }

  void close() => client.close();
}
