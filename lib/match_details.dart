import 'package:flutter/material.dart';

import 'football_api.dart';
import 'match_card.dart';

class MatchDetails extends StatefulWidget {
  final Fixture fixture;
  final String league;
  final FootballApi api;
  const MatchDetails({
    super.key,
    required this.fixture,
    required this.league,
    required this.api,
  });

  @override
  State<MatchDetails> createState() => _MatchDetailsState();
}

class _MatchDetailsState extends State<MatchDetails> {
  late Future<List<MatchGoal>> goals;
  @override
  void initState() {
    super.initState();
    goals = widget.api.matchGoals(widget.fixture);
  }

  Widget team(String name, String? crest, Iterable<MatchGoal> scorers) =>
      Expanded(
        child: Column(
          children: [
            TeamCrest(name: name, url: crest),
            const SizedBox(height: 12),
            Text(
              name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            for (final goal in scorers)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: goal.scorer),
                      TextSpan(
                        text: ' ${goal.clock}',
                        style: const TextStyle(
                          color: scoreRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (goal.ownGoal || goal.penalty)
                        TextSpan(text: goal.ownGoal ? ' (OG)' : ' (P)'),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, height: 1.5),
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final f = widget.fixture;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? const Color(0xFF9CA9AF) : const Color(0xFF746970);
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .82,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.emoji_events_outlined,
                    size: 18,
                    color: scoreRed,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.league,
                      style: TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              FutureBuilder<List<MatchGoal>>(
                future: goals,
                builder: (context, snapshot) {
                  final rows = snapshot.data ?? f.goals;
                  return Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          team(f.home, f.homeCrest, rows.where((g) => g.home)),
                          Expanded(
                            child: Column(
                              children: [
                                const SizedBox(height: 10),
                                FittedBox(
                                  child: Text(
                                    f.score == '—'
                                        ? 'VS'
                                        : f.score.replaceAll(':', '–'),
                                    style: const TextStyle(
                                      fontSize: 36,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scoreRed.withValues(alpha: .12),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    f.time == 'FT'
                                        ? 'FULL TIME'
                                        : f.minute != null
                                        ? '${f.minute}′'
                                        : f.statusLabel ?? f.time,
                                    style: const TextStyle(
                                      color: scoreRed,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          team(f.away, f.awayCrest, rows.where((g) => !g.home)),
                        ],
                      ),
                      if (snapshot.connectionState != ConnectionState.done)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(color: scoreRed),
                        ),
                      if (snapshot.hasError) ...[
                        Text(
                          'Could not load scorers.',
                          style: TextStyle(color: muted),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => goals = widget.api.matchGoals(f)),
                          child: const Text('Retry'),
                        ),
                      ] else if (snapshot.connectionState ==
                              ConnectionState.done &&
                          rows.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            f.score == '0 : 0'
                                ? 'No goals scored'
                                : f.score == '—'
                                ? 'Goals will appear here after kickoff.'
                                : 'Scorer details are not available yet.',
                            style: TextStyle(color: muted),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
