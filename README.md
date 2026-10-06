# Ostora — Live Scores

iOS Flutter football app with responsive English UI, dark/light themes, date and team filters, match details, persistent favorite leagues, and league tables.

## Run

```sh
flutter pub get
flutter run -d <iphone-or-simulator-id>
```

## Startup and ads

The animated splash fetches `Constants.jsonConfigUrl`, validates the JSON,
initializes `MultiAds`, and starts loading ads before replacing the splash with
the match screen. HTTP/configuration/SDK failures display an error and a Retry
button. Requests have timeouts; the splash remains visible for at least 2.4
seconds and respects reduced-motion settings. Native ad initialization runs on
Android and iOS only.

AndroidManifest.xml and iOS Info.plist currently contain Google's **sample AdMob
app IDs** for development. Replace these with the app IDs for your own Android
and iOS apps before publishing, and supply the matching ad unit IDs in the remote
configuration. Loading ads does not guarantee an ad fill or display an ad at
startup.

## Data coverage and license

Uses the documented public OpenLigaDB API, without credentials or scraping:
https://api.openligadb.de/

Default coverage: the available OpenLigaDB competitions listed below. Fixtures load for the current season and refresh every two minutes while the screen is mounted. Yesterday/Today/Tomorrow use the device timezone; Season displays the full schedule. Tables are fetched for the chosen competition.

Data source: OpenLigaDB, https://www.openligadb.de/ . Data licensed under ODbL 1.0: https://www.openligadb.de/lizenz and https://opendatacommons.org/licenses/odbl/1-0/ . Attribution and license link are included in the application. Respect upstream terms and ODbL obligations when redistributing data or derived databases. Team crests are displayed from image URLs supplied by OpenLigaDB, with PNG and SVG support. These third-party images have their own rights and are not covered automatically by the data license. Missing or failed images display a neutral shield.

Community updates may be delayed. OpenLigaDB does not supply a reliable in-play flag or minute clock: the Live filter estimates potentially ongoing fixtures within 150 minutes of kickoff, excluding finished matches. This can include postponed matches. Errors are displayed and previously fetched data remains visible with its update timestamp. There are no invented results or demo fixtures.

News, push notifications and lineups are not implemented. International coverage is described below.

## Validation

```sh
flutter analyze
flutter test
flutter build ios --simulator
```

Open `ios/Runner.xcworkspace` in Xcode to run on an iPhone. Physical-device distribution requires your Apple development team and signing configuration.

## International coverage (API-Football)

The competition menu now includes Premier League, La Liga, Serie A, Bundesliga,
Ligue 1, Champions League, Europa League, World Cup and European Championship.
OpenLigaDB remains the default fallback: it loads seven current-season competition
feeds. World Cup and Euro archives are excluded. Serie A and Ligue 1
are explicitly marked as requiring the international connection.

Create an account at https://dashboard.api-football.com/ and review the current
coverage, season access and usage allowance at https://www.api-football.com/pricing.
The international adapter discovers the provider's league catalog; it does not
promise coverage of every league in the world. Only seasons whose provider start/end dates include today are discovered; archived seasons are excluded. When international fixture requests fail, supported competitions use current-season OpenLigaDB schedules with a visible source notice.

Keep the API key on the server, never in Flutter or a committed file:

```sh
# Set API_FOOTBALL_KEY in your server environment/secret manager.
# Set API_DAILY_BUDGET to match your plan (default: 100).
python3 server/proxy.py
```

The gateway listens on localhost:8080. For an iPhone, deploy behind an HTTPS reverse
proxy with appropriate access controls/rate limits, then build with the public URL:

```sh
flutter run --dart-define=FOOTBALL_PROXY_URL=https://your-football-gateway.example
```

API-Football credentials are read from API_FOOTBALL_KEY or the private local file ~/.config/ostora/api-football.key. A local gateway is configured for simulator testing; no public server has been deployed. International automatic refresh runs every 15 minutes to conserve the free-plan allowance.
The gateway caches fixture/table queries for two minutes and catalog queries for
24 hours. Its per-process daily request guard defaults to 100; use a durable shared
quota store before multi-instance production deployment. Provider errors are
reported rather than replaced with fabricated results. Free plans may not support
the current season. Polling all day requires a sufficient request allowance.

```sh
(cd server && python3 -m unittest test_proxy.py)
```

For the iOS Simulator on this Mac, start `python3 server/proxy.py`, then run `flutter run --dart-define=FOOTBALL_PROXY_URL=http://localhost:8080`. A physical iPhone requires an accessible HTTPS gateway; its localhost is not this Mac.

To start the gateway and simulator together, use
`sh scripts/run_simulator.sh -d <simulator-id>`. This keeps the gateway running
until Flutter exits. Running plain `flutter run` uses OpenLigaDB, whose available
schedules may contain no fixtures on the selected day.
# fotball
