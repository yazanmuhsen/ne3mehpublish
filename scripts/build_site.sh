#!/usr/bin/env bash
# Builds the published site (GitHub Pages, branch gh-pages) into ./_site:
#   /            chooser page
#   /demo/       the app on sample data (no server)
#   /app/        the app talking to a backend (default: http://localhost:8000/api/v1)
# Usage: scripts/build_site.sh [base path, default /ne3mehpublish]
set -euo pipefail
BASE="${1:-/ne3mehpublish}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/_site"
rm -rf "$OUT"
mkdir -p "$OUT/demo" "$OUT/app"
cp "$ROOT/site/index.html" "$OUT/"
cp "$ROOT/site/demo/index.html" "$OUT/demo/"
cp "$ROOT/site/app/index.html" "$OUT/app/"
touch "$OUT/.nojekyll"
cd "$ROOT/mobile"
flutter pub get
COMMON=(--release --no-web-resources-cdn --pwa-strategy=none --no-wasm-dry-run)
flutter build web "${COMMON[@]}" --base-href "$BASE/demo/run/" -o "$OUT/demo/run"
# SEED_PASSWORD is the development password of the seeded accounts (backend/app/seed.py);
# it only puts them on the log-in screen as one-tap choices.
flutter build web "${COMMON[@]}" --base-href "$BASE/app/run/" \
  --dart-define=LIVE=true --dart-define=SEED_PASSWORD=Ne3meh-dev-2026 -o "$OUT/app/run"
echo "Built $OUT. Publish: copy its contents to the gh-pages branch and push."
