import 'package:flutter/material.dart';

import 'network_logo.dart';

import 'football_api.dart';

const scoreRed = Color(0xFFF20A46);

class TeamCrest extends StatelessWidget {
  final String name;
  final String? url;
  const TeamCrest({super.key, required this.name, this.url});

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      Icons.shield_outlined,
      color: Colors.grey.shade500,
      size: 34,
      semanticLabel: '$name crest unavailable',
    );
    return Semantics(
      label: '$name crest',
      image: true,
      child: Container(
        width: 66,
        height: 66,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: NetworkLogo(url: url, fallback: fallback),
      ),
    );
  }
}

class MatchCard extends StatelessWidget {
  final Fixture fixture;
  final String league;
  final VoidCallback onTap;
  final bool showDate;
  const MatchCard({
    super.key,
    required this.fixture,
    required this.league,
    required this.onTap,
    this.showDate = false,
  });

  Widget team(String name, String? crest) => Expanded(
    child: Column(
      children: [
        TeamCrest(name: name, url: crest),
        const SizedBox(height: 10),
        Text(
          name,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            height: 1.35,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? const Color(0xFFA7AFBD) : const Color(0xFF75676B);
    final ongoing = fixture.potentiallyLive;
    final finished = fixture.time == 'FT';
    final status = finished
        ? 'FT'
        : ongoing
        ? (fixture.liveStatus == null ? 'LIVE*' : 'LIVE')
        : fixture.statusLabel?.toUpperCase() ?? 'UPCOMING';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: dark ? const Color(0xFF151C1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.emoji_events_outlined, size: 18, color: muted),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        league,
                        style: TextStyle(
                          color: muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: ongoing
                            ? scoreRed
                            : scoreRed.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          color: ongoing ? Colors.white : scoreRed,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 17),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    team(fixture.home, fixture.homeCrest),
                    SizedBox(
                      width: 90,
                      child: Column(
                        children: [
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: scoreRed.withValues(alpha: .07),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                fixture.score == '—'
                                    ? 'VS'
                                    : fixture.score.replaceAll(':', '-'),
                                style: TextStyle(
                                  color: dark ? Colors.white : Colors.black,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 9),
                          Text(
                            finished
                                ? 'Full time'
                                : ongoing
                                ? (fixture.minute == null
                                      ? 'In play*'
                                      : "${fixture.minute}′")
                                : fixture.statusLabel ?? fixture.time,
                            style: TextStyle(
                              color: ongoing ? scoreRed : muted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (showDate)
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Text(
                                '${fixture.kickoff.day}/${fixture.kickoff.month}',
                                style: TextStyle(color: muted, fontSize: 10),
                              ),
                            ),
                        ],
                      ),
                    ),
                    team(fixture.away, fixture.awayCrest),
                  ],
                ),
                if (ongoing)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: fixture.minute == null
                            ? null
                            : (fixture.minute! / 90).clamp(0.0, 1.0),
                        color: const Color(0xFFF20A46),
                        backgroundColor: const Color(0xFF303A40),
                        minHeight: 4,
                      ),
                    ),
                  ),
                if (ongoing && fixture.liveStatus == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      '* Estimated from kickoff',
                      style: TextStyle(color: muted, fontSize: 9),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
