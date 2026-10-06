class League {
  final String name, country, mark;
  final int id;
  final String? openLiga;
  final String? logo;
  String get logoUrl =>
      logo ?? 'https://media.api-sports.io/football/leagues/$id.png';
  final int? fixedSeason;
  const League(
    this.name,
    this.country,
    this.mark,
    this.id, {
    this.openLiga,
    this.logo,
    this.fixedSeason,
  });
}

// Existing indices are retained so saved favorites remain valid.
const coreLeagues = [
  League('Bundesliga', 'Germany', 'DE', 78, openLiga: 'bl1'),
  League('2. Bundesliga', 'Germany', 'D2', 79, openLiga: 'bl2'),
  League('3. Liga', 'Germany', 'D3', 80, openLiga: 'bl3'),
  League('English Premier League', 'England', 'EN', 39, openLiga: 'pl'),
  League('Spanish La Liga', 'Spain', 'ES', 140, openLiga: 'la1'),
  League('Italian Serie A', 'Italy', 'IT', 135),
  League('French Ligue 1', 'France', 'FR', 61),
  League('UEFA Champions League', 'Europe', 'CL', 2, openLiga: 'ucl'),
  League('UEFA Europa League', 'Europe', 'EL', 3, openLiga: 'uel{season}'),
  League('FIFA World Cup', 'International', 'WC', 1),
  League('UEFA European Championship', 'Europe', 'EU', 4),
];
