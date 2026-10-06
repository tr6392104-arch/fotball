#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

# Keep the local football gateway available for the entire Flutter session.
gateway_pid=''
if ! curl --silent --max-time 2 --output /dev/null http://localhost:8080/; then
  python3 server/proxy.py &
  gateway_pid=$!
fi
cleanup() {
  if [ -n "$gateway_pid" ]; then
    kill "$gateway_pid" 2>/dev/null || true
  fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

flutter run --dart-define=FOOTBALL_PROXY_URL=http://localhost:8080 "$@"
