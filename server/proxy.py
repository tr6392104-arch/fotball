"""Local API-Football gateway. Deploy behind HTTPS and access controls for production."""
import datetime as dt
import json
import os
import threading
import time
import urllib.parse
import urllib.request
from pathlib import Path
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

KEY_FILE = Path.home() / '.config/ostora/api-football.key'
API_KEY = os.environ.get('API_FOOTBALL_KEY', '') or (KEY_FILE.read_text().strip() if KEY_FILE.exists() else '')
CACHE = {}
LOCK = threading.Lock()
USED = 0
DAY = ''
BUDGET = int(os.environ.get('API_DAILY_BUDGET', '100'))


def upstream(endpoint, params):
    global USED, DAY
    url = 'https://v3.football.api-sports.io/' + endpoint + '?' + urllib.parse.urlencode(params)
    with LOCK:
        now = time.time()
        if url in CACHE and CACHE[url][0] > now:
            return CACHE[url][1]
        if not API_KEY:
            raise ValueError('API_FOOTBALL_KEY is not configured on the server')
        today = dt.datetime.now(dt.timezone.utc).date().isoformat()
        if DAY != today:
            DAY, USED = today, 0
        if USED >= BUDGET:
            raise ValueError('Configured daily request budget reached')
        USED += 1
        req = urllib.request.Request(url, headers={'x-apisports-key': API_KEY})
        with urllib.request.urlopen(req, timeout=20) as response:
            data = json.load(response)
        if data.get('errors'):
            raise ValueError('Your API-Football plan does not allow this season. Upgrade the account for current-season standings and season schedules.' if isinstance(data['errors'], dict) and 'plan' in data['errors'] else 'Provider rejected request: check account plan and quota')
        if data.get('paging', {}).get('total', 1) > 1:
            raise ValueError('Provider returned paginated data; narrower query required')
        CACHE[url] = (now + (86400 if endpoint == 'leagues' else 120), data['response'])
        return data['response']


def normalize_fixture(row):
    fixture, teams = row['fixture'], row['teams']
    status = fixture['status']['short']
    goals = row['goals']
    return {
        'matchID': fixture.get('id'),
        'team1': {'teamName': teams['home']['name'], 'teamIconUrl': teams['home']['logo']},
        'team2': {'teamName': teams['away']['name'], 'teamIconUrl': teams['away']['logo']},
        'leagueId': row['league']['id'], 'leagueName': row['league']['name'],
        'country': row['league']['country'],
        'matchDateTimeUTC': fixture['date'],
        'matchIsFinished': status in ('FT', 'AET', 'PEN'),
        'liveStatus': status, 'minute': fixture['status'].get('elapsed'),
        'matchResults': [] if goals['home'] is None or goals['away'] is None else [
            {'resultOrderID': 1, 'pointsTeam1': goals['home'], 'pointsTeam2': goals['away']}],
    }


def active_season(seasons, today=None):
    today = today or dt.datetime.now(dt.timezone.utc).date().isoformat()
    active = [s for s in seasons if s.get('current')
              and s.get('start', '9999') <= today <= s.get('end', '0000')]
    return max(active, key=lambda s: s['start'])['year'] if active else None


def route(path, query):
    if path == '/events':
        fixture_id = int(query.get('fixture', ['0'])[0])
        if fixture_id < 1:
            raise ValueError('Fixture required')
        fixtures = upstream('fixtures', {'id': fixture_id})
        if not fixtures:
            return []
        home_id = fixtures[0]['teams']['home']['id']
        events = upstream('fixtures/events', {'fixture': fixture_id})
        return [{'goalGetterName': event['player'].get('name'),
                 'matchMinute': event['time'].get('elapsed'),
                 'extraMinute': event['time'].get('extra'),
                 'isHome': event['team']['id'] == home_id,
                 'isOwnGoal': event.get('detail') == 'Own Goal',
                 'isPenalty': event.get('detail') == 'Penalty'}
                for event in events if event.get('type') == 'Goal'
                and event.get('detail') != 'Missed Penalty']
    if path == '/leagues':
        rows = upstream('leagues', {'current': 'true'})
        result = []
        for row in rows:
            seasons = row['seasons']
            if not seasons:
                continue
            season = active_season(seasons)
            if season is None:
                continue
            result.append({'id': row['league']['id'], 'name': row['league']['name'], 'country': row['country']['name'], 'season': season, 'logo': row['league'].get('logo')})
        return result
    if path not in ('/matches', '/table'):
        raise ValueError('Unknown endpoint')
    params = {}
    for key in ('league', 'season'):
        if key in query:
            value = int(query[key][0])
            if value < 1 or value > 100000:
                raise ValueError('Invalid parameter')
            params[key] = value
    if path == '/table':
        if set(params) != {'league', 'season'}:
            raise ValueError('League and season required')
        rows = upstream('standings', params)
        result = []
        for row in rows:
            for group in row['league']['standings']:
                for team in group:
                    result.append({'teamName': team['team']['name'], 'teamIconUrl': team['team'].get('logo'), 'rank': team['rank'], 'group': team['group'], 'matches': team['all']['played'], 'won': team['all']['win'], 'draw': team['all']['draw'], 'lost': team['all']['lose'], 'goalDiff': team['goalsDiff'], 'points': team['points']})
        return result
    if 'date' in query:
        date = dt.date.fromisoformat(query['date'][0])
        offset = int(query.get('offset', ['0'])[0])
        if abs(offset) > 840:
            raise ValueError('Invalid timezone offset')
        start = dt.datetime.combine(date, dt.time(), tzinfo=dt.timezone(dt.timedelta(minutes=offset))).astimezone(dt.timezone.utc)
        end = start + dt.timedelta(days=1)
        dates = {start.date(), (end - dt.timedelta(seconds=1)).date()}
        rows = []
        for utc_date in sorted(dates):
            rows.extend(upstream('fixtures', {'date': utc_date.isoformat()}))
        rows = [r for r in rows if start <= dt.datetime.fromisoformat(r['fixture']['date']) < end and ('league' not in params or r['league']['id'] == params['league'])]
    else:
        if set(params) != {'league', 'season'}:
            raise ValueError('Date or league and season required')
        rows = upstream('fixtures', params)
    return [normalize_fixture(row) for row in rows]


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        try:
            data = route(parsed.path, urllib.parse.parse_qs(parsed.query))
            status = 200
        except (ValueError, KeyError) as exc:
            status, data = 503, {'error': str(exc)}
        except Exception:
            status, data = 502, {'error': 'Football provider unavailable'}
        body = json.dumps(data).encode()
        self.send_response(status)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == '__main__':
    ThreadingHTTPServer(('127.0.0.1', int(os.environ.get('PORT', '8080'))), Handler).serve_forever()
