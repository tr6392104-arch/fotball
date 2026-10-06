import 'match_details.dart';
import 'league_logo.dart';
import 'network_logo.dart';
import 'splash_screen.dart';
import 'const.dart';

import 'package:flutter/services.dart';

import 'navigation_effects.dart';
import 'leagues.dart';
import 'match_card.dart';

import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'football_api.dart';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

void main() => runApp(const MyApp());

const accentRed = Color(0xFFF20A46);

class MyApp extends StatefulWidget {
  final Future<void> Function()? initializer;
  const MyApp({super.key, this.initializer});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool dark = true;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Yasis-TV-بث-مباشر',
    theme: ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: dark
          ? const Color(0xFF090D0E)
          : const Color(0xFFF4F6F1),
      colorScheme: ColorScheme.fromSeed(
        seedColor: accentRed,
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      fontFamily: 'Arial',
    ),
    home: SplashScreen(
      initializer: widget.initializer,
      destination: (_) => Builder(
        builder: (context) => ScoresHome(
          dark: Theme.of(context).brightness == Brightness.dark,
          toggleTheme: () => setState(() => dark = !dark),
        ),
      ),
    ),
  );
}

class ScoresHome extends StatefulWidget {
  final bool dark;
  final VoidCallback toggleTheme;
  final FootballApi? api;
  const ScoresHome({
    super.key,
    required this.dark,
    required this.toggleTheme,
    this.api,
  });
  @override
  State<ScoresHome> createState() => _ScoresHomeState();
}

class _ScoresHomeState extends State<ScoresHome> {
  int page = 0, day = 1;
  int requestVersion = 0;
  int tableRequestVersion = 0;
  int visibleMatches = 30;
  int? selectedLeague;
  bool liveOnly = false;
  String query = '';
  final searchController = TextEditingController();
  final knownTeams = <String, int>{};
  final favorites = <int>{0};
  late final FootballApi api;
  List<League> get leagues => api.leagues;
  List<Fixture> fixtures = [];
  List<Map<String, dynamic>> table = [];
  int tableLeague = 0;
  bool loading = true;
  bool tableLoading = false;
  String? error, tableError;
  DateTime? updated;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    api = widget.api ?? FootballApi();
    initialize();
    timer = Timer.periodic(Duration(minutes: api.international ? 15 : 2), (_) {
      refresh();
      if (page == 1) refreshTable();
    });
  }

  Future<void> initialize() async {
    try {
      await api.discover();
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not load the international competition catalog. Retry refresh.',
        );
      }
    }
    if (!mounted) return;
    await restoreFavorites();
    await refresh();
    if (mounted) refreshTable();
  }

  Future<void> restoreFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList('favoriteLeagueIds');
    final saved = ids == null
        ? prefs.getStringList('favorites')
        : [
            for (int i = 0; i < leagues.length; i++)
              if (ids.contains('${leagues[i].id}')) '$i',
          ];
    if (mounted && saved != null) {
      setState(() {
        favorites.clear();
        favorites.addAll(
          saved
              .map(int.tryParse)
              .whereType<int>()
              .where((id) => id >= 0 && id < leagues.length),
        );
      });
    }
  }

  Future<void> refresh() async {
    final request = ++requestVersion;
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await api.matches(
        selected: selectedLeague,
        date: day == 3 ? null : DateTime.now().add(Duration(days: day - 1)),
      );
      if (mounted && request == requestVersion) {
        setState(() {
          fixtures = data;
          for (final fixture in data) {
            knownTeams[fixture.home] = fixture.league;
            knownTeams[fixture.away] = fixture.league;
          }
          error = api.notice;
          updated = DateTime.now();
        });
      }
    } catch (failure) {
      if (mounted && request == requestVersion) {
        setState(
          () => error = failure.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted && request == requestVersion) setState(() => loading = false);
    }
  }

  Future<void> refreshTable() async {
    if (!mounted) return;
    final request = ++tableRequestVersion;
    final requested = tableLeague;
    setState(() {
      tableLoading = true;
      tableError = null;
    });
    try {
      final data = await api.table(requested);
      if (mounted && request == tableRequestVersion) {
        setState(() => table = data);
      }
    } catch (failure) {
      if (mounted && request == tableRequestVersion) {
        setState(
          () => tableError = api.international
              ? failure.toString().replaceFirst('Exception: ', '')
              : 'Standings unavailable. Please retry.',
        );
      }
    } finally {
      if (mounted && request == tableRequestVersion) {
        setState(() => tableLoading = false);
      }
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    searchController.dispose();
    api.close();
    super.dispose();
  }

  Color get panel => widget.dark ? const Color(0xFF151A1D) : Colors.white;
  Color get muted =>
      widget.dark ? const Color(0xFFA7AFBD) : const Color(0xFF627066);
  Future<void> favorite(int id) async {
    HapticFeedback.selectionClick();
    setState(
      () => favorites.contains(id) ? favorites.remove(id) : favorites.add(id),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorites', favorites.map((i) => '$i').toList());
    await prefs.setStringList(
      'favoriteLeagueIds',
      favorites.map((i) => '${leagues[i].id}').toList(),
    );
  }

  void showInterstitialAd() {
    if (adsInitialized) {
      gAds.interInstance.showInterstitialAd();
    }
  }

  Future<void> openPrivacyPolicy() async {
    try {
      final opened = await launchUrl(
        Uri.parse('https://sites.google.com/view/peiva?usp=sharing'),
        mode: LaunchMode.externalApplication,
      );
      if (opened) return;
    } catch (_) {
      // Show the same feedback if the browser could not be launched.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not open Privacy Policy. Please retry.'),
      ),
    );
  }

  void navigate(int next) {
    showInterstitialAd();
    if (next == page) return;
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() => page = next);
  }

  void searchMatches(String value) {
    final nextQuery = value.trim().toLowerCase();
    final reloadData =
        api.international || selectedLeague != null || fixtures.isEmpty;
    final needsRefresh =
        nextQuery.isNotEmpty &&
        (day != 3 ||
            selectedLeague != null ||
            (updated != null && !sameDay(updated!, DateTime.now())));
    setState(() {
      query = nextQuery;
      visibleMatches = 30;
      if (query.isNotEmpty) {
        page = 0;
        selectedLeague = null;
        liveOnly = false;
        day = 3;
      }
    });
    if (needsRefresh && reloadData) refresh();
  }

  void selectTeam(String team, int league) {
    searchController.text = team;
    setState(() {
      query = team.toLowerCase();
      page = 0;
      day = 3;
      selectedLeague = league;
      liveOnly = false;
      visibleMatches = 30;
    });
    FocusScope.of(context).unfocus();
    refresh();
  }

  Map<String, int> matchingTeams() {
    return Map.fromEntries(
      knownTeams.entries.where(
        (team) => team.key.toLowerCase().contains(query),
      ),
    );
  }

  void submitTeamSearch(String value) {
    final search = value.trim().toLowerCase();
    if (search.isEmpty) return;
    final teams = matchingTeams();
    final exact = teams.entries.where(
      (team) => team.key.toLowerCase() == search,
    );
    if (exact.isNotEmpty) {
      selectTeam(exact.first.key, exact.first.value);
    } else if (teams.length == 1) {
      selectTeam(teams.entries.single.key, teams.entries.single.value);
    } else {
      FocusScope.of(context).unfocus();
    }
  }

  Widget teamSuggestions() {
    final teams = matchingTeams();
    if (teams.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final team in teams.entries.take(8))
            ActionChip(
              avatar: const Icon(Icons.sports_soccer, size: 18),
              label: Text(team.key),
              tooltip: 'View season matches for ${team.key}',
              onPressed: () => selectTeam(team.key, team.value),
            ),
        ],
      ),
    );
  }

  Widget competitionButton({bool forTable = false}) {
    final selected = forTable ? tableLeague : selectedLeague;
    return Material(
      color: panel,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => chooseCompetition(forTable: forTable),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (selected != null)
                LeagueLogo(league: leagues[selected])
              else
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accentRed.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.emoji_events_outlined,
                    size: 21,
                    color: accentRed,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'COMPETITION',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 1.6,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      selected == null
                          ? 'All competitions'
                          : leagues[selected].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.unfold_more_rounded, color: accentRed),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> chooseCompetition({bool forTable = false}) async {
    showInterstitialAd();
    String search = '';
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final ids = List.generate(leagues.length, (i) => i)
              .where(
                (i) => '${leagues[i].name} ${leagues[i].country}'
                    .toLowerCase()
                    .contains(search),
              )
              .toList();
          ids.sort((a, b) {
            final order =
                (favorites.contains(b) ? 1 : 0) -
                (favorites.contains(a) ? 1 : 0);
            return order != 0 ? order : a.compareTo(b);
          });
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * .72,
              child: ListView(
                children: [
                  const Text(
                    'Find your competition',
                    style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your favorites first. Football from everywhere.',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    onChanged: (value) =>
                        update(() => search = value.toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Search league or country',
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!forTable && search.isEmpty)
                    ListTile(
                      leading: const Icon(Icons.public, color: accentRed),
                      title: const Text('All competitions'),
                      onTap: () => Navigator.pop(context, -1),
                    ),
                  ids.isEmpty
                      ? const Center(child: Text('No competitions found'))
                      : ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: ids.length,
                          itemBuilder: (context, index) {
                            final i = ids[index];
                            final selected =
                                (forTable ? tableLeague : selectedLeague) == i;
                            return ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              selected: selected,
                              selectedTileColor: accentRed.withValues(
                                alpha: .1,
                              ),
                              leading: LeagueLogo(league: leagues[i]),
                              title: Text(
                                leagues[i].name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                leagues[i].country,
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                              trailing: selected
                                  ? const Icon(
                                      Icons.check_circle,
                                      color: accentRed,
                                    )
                                  : favorites.contains(i)
                                  ? const Icon(
                                      Icons.star_rounded,
                                      color: accentRed,
                                      size: 18,
                                    )
                                  : null,
                              onTap: () => Navigator.pop(context, i),
                            );
                          },
                        ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!mounted || result == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      visibleMatches = 30;
      if (forTable) {
        tableLeague = result;
      } else {
        selectedLeague = result == -1 ? null : result;
      }
    });
    if (forTable) {
      refreshTable();
    } else {
      refresh();
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 1000;
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              if (wide) SizedBox(width: 240, child: sidebar()),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: initialize,
                  color: accentRed,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 40 : 20,
                      vertical: 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.sports_soccer,
                              color: accentRed,
                              size: 38,
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Yasis-TV-بث-مباشر',
                                      textDirection: TextDirection.ltr,
                                      style: TextStyle(
                                        fontSize: 32,
                                        height: 1,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -1,
                                      ),
                                    ),
                                    SizedBox(height: 5),
                                    Text(
                                      'YASIS TV',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Color(0xFF77808C),
                                        letterSpacing: 2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: openPrivacyPolicy,
                              tooltip: 'Privacy Policy',
                              icon: const Icon(Icons.privacy_tip_outlined),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: panel,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: muted.withValues(alpha: .15),
                                ),
                              ),
                              child: IconButton(
                                onPressed: widget.toggleTheme,
                                tooltip: 'Toggle dark mode',
                                icon: const Icon(Icons.brightness_4_outlined),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 26),

                        Text(
                          'Every match. Every moment.',
                          style: TextStyle(color: muted, fontSize: 17),
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: searchController,
                          onChanged: searchMatches,
                          onSubmitted: submitTeamSearch,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Search teams, leagues or countries',
                            suffixIcon: query.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Clear search',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () {
                                      searchController.clear();
                                      searchMatches('');
                                    },
                                  ),
                            hintStyle: TextStyle(color: muted),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 25,
                            ),
                            filled: true,
                            fillColor: panel,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 18,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(
                                color: muted.withValues(alpha: .18),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(color: accentRed),
                            ),
                          ),
                        ),
                        if (query.isNotEmpty) teamSuggestions(),
                        const SizedBox(height: 14),
                        if (loading)
                          const LinearProgressIndicator(minHeight: 2),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(
                              error!,
                              style: const TextStyle(color: Colors.orange),
                            ),
                          ),
                        PageReveal(
                          page: page,
                          child: page == 1
                              ? standings()
                              : page == 2
                              ? favoriteLeagues()
                              : matches(),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: wide
            ? null
            : MatchNavigation(selected: page, onSelected: navigate),
      );
    },
  );

  Widget sidebar() => Material(
    color: panel,
    child: Container(
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: muted.withValues(alpha: .12))),
      ),
      padding: const EdgeInsets.all(22),
      child: ListView(
        key: const ValueKey('competition-sidebar'),
        children: [
          const SizedBox(height: 14),
          const Row(
            children: [
              Icon(Icons.sports_soccer, color: accentRed, size: 32),
              SizedBox(width: 10),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Yasis-TV-بث-مباشر',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'YASIS TV',
            style: TextStyle(color: muted, fontSize: 9, letterSpacing: 1.6),
          ),
          const SizedBox(height: 44),
          for (int i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                selected: page == i,
                selectedTileColor: accentRed,
                selectedColor: Colors.white,
                leading: Icon(
                  [Icons.sports_soccer, Icons.bar_chart, Icons.star_outline][i],
                ),
                title: Text(
                  ['Matches', 'Standings', 'Favorites'][i],
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => navigate(i),
              ),
            ),
          const SizedBox(height: 28),
          Text(
            'EXPLORE LEAGUES',
            style: TextStyle(color: muted, fontSize: 10, letterSpacing: 1.5),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < leagues.length; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: LeagueLogo(league: leagues[i], size: 32),
              title: Text(
                leagues[i].name,
                style: const TextStyle(fontSize: 12),
              ),
              onTap: () {
                setState(() {
                  page = 0;
                  selectedLeague = i;
                });
                refresh();
              },
            ),
          const SizedBox(height: 16),
          Text(
            'Made for the love of football.',
            style: TextStyle(fontSize: 11, color: muted),
          ),
        ],
      ),
    ),
  );

  Widget matches() {
    final shown = fixtures
        .where(
          (f) =>
              (selectedLeague == null || f.league == selectedLeague) &&
              (!liveOnly || f.potentiallyLive) &&
              (day == 3 ||
                  sameDay(
                    f.kickoff,
                    DateTime.now().add(Duration(days: day - 1)),
                  )) &&
              ('${f.home} ${f.away} ${leagues[f.league].name} ${leagues[f.league].country}'
                  .toLowerCase()
                  .contains(query)),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (int i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      showInterstitialAd();
                      HapticFeedback.selectionClick();
                      setState(() => day = i);
                      if (api.international) refresh();
                    },
                    child: Container(
                      width: i == 0 || i == 2 ? 88 : 74,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: BoxDecoration(
                        color: day == i ? accentRed : panel,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: day == i
                              ? accentRed
                              : muted.withValues(alpha: .2),
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            ['Yesterday', 'Today', 'Tomorrow', 'Season'][i],
                            style: TextStyle(
                              fontSize: 12,
                              color: day == i ? Colors.white : null,
                              fontWeight: day == i
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            i == 3
                                ? 'All dates'
                                : dateLabel(
                                    DateTime.now().add(Duration(days: i - 1)),
                                  ),
                            style: TextStyle(
                              fontSize: 11,
                              color: day == i ? Colors.white : muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              filterPill('All matches', Icons.sports_soccer, !liveOnly, () {
                showInterstitialAd();
                setState(() => liveOnly = false);
              }),
              const SizedBox(width: 8),
              filterPill(
                'Live ${fixtures.where((f) => f.potentiallyLive).length}',
                Icons.circle,
                liveOnly,
                () {
                  showInterstitialAd();
                  setState(() => liveOnly = !liveOnly);
                },
                live: true,
              ),
              const SizedBox(width: 8),
              filterPill(
                'Favorites',
                Icons.star_border_rounded,
                false,
                () => navigate(2),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (shown.isNotEmpty)
          MatchCard(
            fixture: shown.first,
            league: leagues[shown.first.league].name,
            showDate: day == 3,
            onTap: () => details(shown.first),
          ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                day == 1 ? 'Today’s matches' : 'Matches',
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.6,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Filter competitions',
              onPressed: chooseCompetition,
              icon: const Icon(Icons.tune_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        competitionButton(),
        const SizedBox(height: 12),
        if (selectedLeague != null && api.availability[selectedLeague] != null)
          Text(
            api.availability[selectedLeague]!,
            style: const TextStyle(color: Colors.orange),
          ),
        if (day == 3 && selectedLeague != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Current season: ${api.seasons[leagues[selectedLeague!].id] ?? FootballApi.season(DateTime.now())}',
              style: TextStyle(color: muted),
            ),
          ),
        if (day == 3 && api.international && selectedLeague == null)
          const Text(
            'Showing available current-season matches across competitions.',
          ),
        if (shown.isEmpty && !loading)
          empty(
            'No matches found',
            query.isEmpty
                ? 'Try another competition or turn off the live filter.'
                : 'Try another team name, date or competition.',
          ),
        if (shown.isEmpty && !loading)
          TextButton.icon(
            icon: const Icon(Icons.calendar_month_rounded),
            label: const Text('Browse current season'),
            onPressed: () {
              searchController.clear();
              setState(() {
                query = '';
                selectedLeague = null;
                liveOnly = false;
                day = 3;
                visibleMatches = 30;
              });
              refresh();
            },
          ),
        for (final id
            in shown.take(visibleMatches).map((f) => f.league).toSet())
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: muted.withValues(alpha: .16)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      LeagueLogo(league: leagues[id], size: 30),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          leagues[id].name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Favorite ${leagues[id].name}',
                        onPressed: () => favorite(id),
                        icon: Icon(
                          favorites.contains(id)
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: favorites.contains(id) ? accentRed : muted,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
                for (final f
                    in shown.take(visibleMatches).where((f) => f.league == id))
                  matchRow(f),
              ],
            ),
          ),
        if (shown.length > visibleMatches)
          Center(
            child: TextButton(
              onPressed: () => setState(() => visibleMatches += 30),
              child: Text('Show more (${shown.length - visibleMatches})'),
            ),
          ),
      ],
    );
  }

  String dateLabel(DateTime date) =>
      '${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][date.month - 1]} ${date.day}';

  Widget filterPill(
    String label,
    IconData icon,
    bool selected,
    VoidCallback onTap, {
    bool live = false,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(30),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: selected ? accentRed.withValues(alpha: .05) : panel,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: selected ? accentRed : muted.withValues(alpha: .18),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: live ? 10 : 20,
            color: live
                ? scoreRed
                : selected
                ? accentRed
                : muted,
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? accentRed : muted,
            ),
          ),
        ],
      ),
    ),
  );

  Widget matchRow(Fixture f) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 500 &&
          MediaQuery.textScalerOf(context).scale(12) > 18) {
        return MatchCard(
          fixture: f,
          league: leagues[f.league].name,
          showDate: day == 3,
          onTap: () => details(f),
        );
      }
      return InkWell(
        onTap: () => details(f),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: muted.withValues(alpha: .12)),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 48,
                child: Text(
                  f.potentiallyLive
                      ? (f.minute == null ? 'LIVE*' : "${f.minute}′")
                      : f.statusLabel ?? f.time,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: f.potentiallyLive ? scoreRed : muted,
                  ),
                ),
              ),
              SizedBox(
                width: 26,
                height: 32,
                child: TeamCrest(name: f.home, url: f.homeCrest),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  f.home,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  f.score == '—' ? 'vs' : f.score.replaceAll(' : ', ' - '),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: f.score == '—' ? muted : null,
                  ),
                ),
              ),
              SizedBox(
                width: 26,
                height: 32,
                child: TeamCrest(name: f.away, url: f.awayCrest),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  f.away,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget favoriteLeagues() {
    final ids = List.generate(leagues.length, (i) => i).where(
      (i) => '${leagues[i].name} ${leagues[i].country}'.toLowerCase().contains(
        query,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${favorites.length} favorite competitions • Tap a star to customize',
          style: TextStyle(color: muted, fontSize: 12),
        ),
        const SizedBox(height: 14),
        for (final i in ids)
          Card(
            color: panel,
            elevation: 0,
            child: ListTile(
              leading: LeagueLogo(league: leagues[i]),
              title: Text(leagues[i].name),
              subtitle: Text(
                '${leagues[i].country}${!api.international && leagues[i].openLiga == null ? ' • Connection required' : ''}',
              ),
              trailing: IconButton(
                tooltip: 'Favorite ${leagues[i].name}',
                icon: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 240),
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: Icon(
                    favorites.contains(i) ? Icons.star : Icons.star_border,
                    key: ValueKey(favorites.contains(i)),
                    color: accentRed,
                  ),
                ),
                onPressed: () => favorite(i),
              ),
              onTap: () {
                setState(() {
                  selectedLeague = i;
                  page = 0;
                });
                refresh();
              },
            ),
          ),
      ],
    );
  }

  bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  Widget standings() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      competitionButton(forTable: true),
      const SizedBox(height: 20),
      if (tableLoading)
        const LinearProgressIndicator()
      else if (tableError != null)
        Column(
          children: [
            Text(tableError!),
            TextButton(onPressed: refreshTable, child: const Text('Retry')),
          ],
        )
      else if (table.isEmpty)
        empty(
          'No standings available',
          'The provider has not published a table yet.',
        )
      else
        LayoutBuilder(
          builder: (context, constraints) {
            final detailed = constraints.maxWidth >= 600;
            final stats = detailed
                ? {
                    'matches': 'P',
                    'won': 'W',
                    'draw': 'D',
                    'lost': 'L',
                    'goalDiff': 'GD',
                    'points': 'Pts',
                  }
                : {'matches': 'P', 'points': 'Pts'};
            return Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: muted.withValues(alpha: .15)),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 28,
                          child: Text(
                            '#',
                            style: TextStyle(color: muted, fontSize: 11),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Club',
                            style: TextStyle(color: muted, fontSize: 11),
                          ),
                        ),
                        for (final key in stats.keys)
                          SizedBox(
                            width: 34,
                            child: Text(
                              stats[key]!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: key == 'points' ? accentRed : muted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (int i = 0; i < table.length; i++)
                    if ('${table[i]['teamName']}'.toLowerCase().contains(query))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: i.isOdd
                              ? muted.withValues(alpha: .025)
                              : Colors.transparent,
                          border: Border(
                            top: BorderSide(color: muted.withValues(alpha: .1)),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 28,
                              child: Text(
                                '${table[i]['rank'] ?? i + 1}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  color: i < 4 ? accentRed : muted,
                                ),
                              ),
                            ),
                            Container(
                              width: 36,
                              height: 40,
                              padding: const EdgeInsets.all(3),
                              child: NetworkLogo(
                                url: table[i]['teamIconUrl'] as String?,
                                fallback: Container(
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: accentRed.withValues(alpha: .12),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Text(
                                    clubInitials('${table[i]['teamName']}'),
                                    style: const TextStyle(
                                      color: accentRed,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${table[i]['teamName']}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      height: 1.3,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (table[i]['group'] != null)
                                    Text(
                                      '${table[i]['group']}',
                                      style: TextStyle(
                                        color: muted,
                                        fontSize: 10,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            for (final key in stats.keys)
                              SizedBox(
                                width: 34,
                                child: Text(
                                  '${table[i][key] ?? '—'}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: key == 'points' ? 15 : 12,
                                    color: key == 'points' ? accentRed : muted,
                                    fontWeight: key == 'points'
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                ],
              ),
            );
          },
        ),
    ],
  );

  String clubInitials(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word[0])
      .join()
      .toUpperCase();

  Widget empty(String title, String subtitle) => Padding(
    padding: const EdgeInsets.all(30),
    child: Center(
      child: Column(
        children: [
          Icon(Icons.sports_soccer, size: 40, color: muted),
          const SizedBox(height: 12),
          Text(title),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: muted),
          ),
        ],
      ),
    ),
  );
  void details(Fixture f) {
    if (adsInitialized) {
      gAds.rewardInstance.showRewardAd(() {
        debugPrint('Rewarded ad shown');
      });
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF101719)
          : Colors.white,
      builder: (context) =>
          MatchDetails(fixture: f, league: leagues[f.league].name, api: api),
    );
  }
}
