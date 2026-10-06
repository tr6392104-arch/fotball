import 'package:flutter/material.dart';

import 'network_logo.dart';

import 'leagues.dart';

class LeagueLogo extends StatelessWidget {
  final League league;
  final double size;
  const LeagueLogo({super.key, required this.league, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      Icons.emoji_events_outlined,
      size: size * .52,
      color: const Color(0xFF8E747A),
    );
    return Semantics(
      label: '${league.name} logo',
      image: true,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .15),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(size * .25),
        ),
        child: NetworkLogo(url: league.logoUrl, fallback: fallback),
      ),
    );
  }
}
