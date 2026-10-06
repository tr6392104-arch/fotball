import 'package:flutter/material.dart';

const accent = Color(0xFFF20A46);

class MatchNavigation extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelected;
  const MatchNavigation({
    super.key,
    required this.selected,
    required this.onSelected,
  });
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 300);
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF111719) : Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: accent.withValues(alpha: .13)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .12),
              blurRadius: 24,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            for (int i = 0; i < 3; i++)
              Expanded(
                child: Semantics(
                  selected: selected == i,
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => onSelected(i),
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: selected == i
                            ? accent.withValues(alpha: .14)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected == i
                              ? accent.withValues(alpha: .4)
                              : Colors.transparent,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedScale(
                            scale: selected == i ? 1.12 : 1,
                            duration: duration,
                            child: Icon(
                              [
                                Icons.sports_soccer_rounded,
                                Icons.bar_chart_rounded,
                                Icons.star_rounded,
                              ][i],
                              color: selected == i ? accent : Colors.grey,
                              size: 27,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            ['Matches', 'Standings', 'Favorites'][i],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: selected == i
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: selected == i ? accent : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class PageReveal extends StatelessWidget {
  final Widget child;
  final int page;
  const PageReveal({super.key, required this.child, required this.page});
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 320),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [
        for (final old in previous)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(child: ExcludeSemantics(child: old)),
          ),
        ?current,
      ],
    ),
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, .035),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    ),
    child: KeyedSubtree(key: ValueKey(page), child: child),
  );
}
