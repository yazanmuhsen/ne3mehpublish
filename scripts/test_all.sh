#!/usr/bin/env bash
# Runs every automated check of the main system with one command:  scripts/test_all.sh
# Needs: PostgreSQL running with the `ne3meh_test` database (docker compose up -d db), uv, Flutter.
# It never touches the demo site and never talks to anything outside this computer
# (except downloading packages and the list of known vulnerabilities).
set -u
cd "$(dirname "$0")/.."
fail=0
step() { echo; echo "=== $1 ==="; shift; ( "$@" ) || { echo ">>> FAILED: $*"; fail=1; }; }

step "Backend tests (API, worker, AI layer, audit tests)"   bash -c "cd backend && uv run pytest -q"
step "Backend code check (bugs and unsafe patterns)"        bash -c "cd backend && uvx ruff check app --select F,B,S --ignore F401,F841,S101,S105,S110,B008"
step "Backend dependencies: known vulnerabilities"          bash -c "cd backend && uv export -q --no-hashes --no-emit-project > /tmp/ne3meh-req.txt && uvx pip-audit -r /tmp/ne3meh-req.txt"
step "App code check"                                       bash -c "cd mobile && flutter pub get >/dev/null && flutter analyze --no-fatal-infos"
step "App tests (every screen, both languages)"             bash -c "cd mobile && flutter test"
step "App tests (connected-to-server mode)"                 bash -c "cd mobile && flutter test --dart-define=LIVE=true test_live"
step "First app (kept for its API-layer tests)"             bash -c "cd mobile_legacy && flutter pub get >/dev/null && flutter test"
step "Requirement-to-test matrix"                           python3 audit/tools/trace.py

echo
[ $fail -eq 0 ] && echo "ALL CHECKS PASSED" || echo "SOME CHECKS FAILED (see >>> lines above)"
exit $fail
