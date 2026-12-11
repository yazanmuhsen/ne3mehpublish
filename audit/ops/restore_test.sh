#!/usr/bin/env bash
# Proves that a backup can be restored (NFR-REL-03). A backup nobody has restored is a hope.
#
#   ADMIN_URL=postgresql://user:password@host:5432/postgres  audit/ops/restore_test.sh /srv/backups/ne3meh/ne3meh-20261211-020000
#
# It restores into a NEW, EMPTY scratch database named ne3meh_restore_check_<time>, counts the
# rows of the main tables, and drops that scratch database again. It never touches the real
# database: it refuses to run if the scratch name already exists.
set -euo pipefail
dir="${1:?usage: restore_test.sh <backup folder>}"
: "${ADMIN_URL:?set ADMIN_URL: a connection that may create a database, ending in /postgres}"
admin="${ADMIN_URL/postgresql+psycopg:/postgresql:}"
scratch="ne3meh_restore_check_$(date -u +%H%M%S)"
target="${admin%/*}/$scratch"

( cd "$dir" && sha256sum --check --quiet SHA256SUMS ) && echo "checksums match"
if [ "$(psql "$admin" -Atc "select count(*) from pg_database where datname='$scratch'")" != "0" ]; then
  echo "scratch database $scratch already exists: refusing"; exit 1
fi
psql "$admin" -qc "create database $scratch"
trap 'psql "$admin" -qc "drop database if exists $scratch"' EXIT
pg_restore --no-owner --no-privileges --exit-on-error --dbname="$target" "$dir/db.dump"
echo "restored into $scratch:"
psql "$target" -At -F ': ' <<'SQL'
select 'migration version', version_num from alembic_version;
select 'accounts', count(*) from account;
select 'offers', count(*) from offer;
select 'requests', count(*) from request;
select 'matches', count(*) from donation_match;
select 'status log rows', count(*) from account_status_log;
SQL
if [ -f "$dir/files.tar.gz" ]; then echo "uploaded files in the backup: $(tar -tzf "$dir/files.tar.gz" | grep -vc '/$')"; fi
echo "RESTORE TEST PASSED (scratch database is dropped now)"
