import unittest
from unittest.mock import patch
import proxy

class GatewayTests(unittest.TestCase):
    def fixture(self, date):
        return {'fixture': {'date': date, 'status': {'short': 'HT', 'elapsed': 45}}, 'teams': {'home': {'name': 'Home', 'logo': 'https://example.com/a.png'}, 'away': {'name': 'Away', 'logo': 'https://example.com/b.png'}}, 'league': {'id': 39, 'name': 'Premier League', 'country': 'England'}, 'goals': {'home': 0, 'away': 0}}

    def test_active_season_excludes_archives_even_when_provider_marks_current(self):
        seasons = [
            {'year': 2024, 'current': True, 'start': '2024-06-01', 'end': '2024-07-31'},
            {'year': 2026, 'current': True, 'start': '2026-08-21', 'end': '2027-05-30'},
        ]
        self.assertEqual(proxy.active_season(seasons, '2026-10-04'), 2026)
        self.assertIsNone(proxy.active_season(seasons[:1], '2026-10-04'))
        self.assertIsNone(proxy.active_season(seasons, '2027-07-01'))

    def test_catalog_does_not_fall_back_to_latest_archived_season(self):
        rows = [{'league': {'id': 4, 'name': 'Euro'}, 'country': {'name': 'Europe'},
                 'seasons': [{'year': 2024, 'current': False}]}]
        with patch('proxy.upstream', return_value=rows) as upstream:
            self.assertEqual(proxy.route('/leagues', {}), [])
            upstream.assert_called_once_with('leagues', {'current': 'true'})

    def test_preserves_zero_score_and_live_status(self):
        row = proxy.normalize_fixture(self.fixture('2026-10-03T12:00:00+00:00'))
        self.assertEqual(row['matchResults'][0]['pointsTeam1'], 0)
        self.assertEqual(row['minute'], 45)
        self.assertEqual(row['liveStatus'], 'HT')

    def test_local_date_fetches_both_utc_days(self):
        with patch('proxy.upstream', side_effect=[[self.fixture('2026-10-02T23:30:00+00:00')], [self.fixture('2026-10-03T23:30:00+00:00')]]) as upstream:
            rows = proxy.route('/matches', {'date': ['2026-10-03'], 'offset': ['60']})
            self.assertEqual(upstream.call_count, 2)
            self.assertEqual(len(rows), 1)

    def test_group_rank_preserved(self):
        data = [{'league': {'standings': [[{'team': {'name': 'Club'}, 'rank': 1, 'group': 'Group A', 'all': {'played': 1, 'win': 1, 'draw': 0, 'lose': 0}, 'goalsDiff': 2, 'points': 3}]]}}]
        with patch('proxy.upstream', return_value=data):
            rows = proxy.route('/table', {'league': ['1'], 'season': ['2026']})
            self.assertEqual(rows[0]['group'], 'Group A')
            self.assertEqual(rows[0]['rank'], 1)

if __name__ == '__main__':
    unittest.main()
