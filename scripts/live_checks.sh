#!/bin/bash
# Integration live checks: the app's ApiRepository classes against a running backend + worker.
# Needs: PostgreSQL with an EMPTY, migrated and seeded `ne3meh` database (it writes data), uv, flutter.
#   cd backend && uv run alembic upgrade head && uv run python -m app.seed
# The checks run in module order because later ones use the records earlier ones made.
set -u
cd "$(dirname "$0")/../backend"
export RATE_LIMIT_PER_MINUTE=100000   # the checks log in many times in a few seconds
export AI_PROVIDER=demo               # scripted AI answers, no key needed (never used in production)
uv run uvicorn app.main:app --port 8000 > /tmp/ne3meh-api.log 2>&1 &
API_PID=$!
uv run python -m app.worker > /tmp/ne3meh-worker.log 2>&1 &
WORKER_PID=$!
trap 'kill $API_PID $WORKER_PID 2>/dev/null' EXIT
sleep 7
cd ../mobile_legacy
D="--dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 --dart-define=SEED_PASSWORD=${SEED_PASSWORD:-Ne3meh-dev-2026}"
fail=0
run() { if flutter test --no-pub "$@" $D > /tmp/ne3meh-live.log 2>&1; then echo "PASS $*"; else echo "FAIL $*"; tail -20 /tmp/ne3meh-live.log; fail=1; fi; }
for m in ovam na dcm cnm aidie aidm dcc thc dht itr orr ora; do run test_live/${m}_api_live_test.dart; done
run test_live/oqst_api_live_test.dart --plain-name "1 lower"
(cd ../backend && uv run python -m app.modules.oqst.jobs > /dev/null 2>&1) || fail=1   # the daily tag reassessment
run test_live/oqst_api_live_test.dart --plain-name "2 check"
for m in usvr am; do run test_live/${m}_api_live_test.dart; done
exit $fail
