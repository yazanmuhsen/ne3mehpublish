#!/usr/bin/env bash
# Daily backup of the Ne3meh database and uploaded files (NFR-REL-02).
#
#   DATABASE_URL=postgresql://user:password@host:5432/ne3meh \
#   FILE_STORAGE_DIR=/srv/ne3meh/var/files  BACKUP_DIR=/srv/backups/ne3meh  audit/ops/backup.sh
#
# Writes  $BACKUP_DIR/ne3meh-YYYYMMDD-HHMMSS/{db.dump,files.tar.gz,SHA256SUMS}  and deletes
# backups older than $KEEP_DAYS (default 14). It only reads the database.
# A backup on the same disk as the database is not a backup: copy $BACKUP_DIR to another
# place (another provider or a university drive) and encrypt it there: it holds personal data.
set -euo pipefail
: "${DATABASE_URL:?set DATABASE_URL (postgresql://…)}"
: "${BACKUP_DIR:?set BACKUP_DIR}"
FILE_STORAGE_DIR="${FILE_STORAGE_DIR:-}"
KEEP_DAYS="${KEEP_DAYS:-14}"
url="${DATABASE_URL/postgresql+psycopg:/postgresql:}"   # the app's form of the address also works

stamp="$(date -u +%Y%m%d-%H%M%S)"
out="$BACKUP_DIR/ne3meh-$stamp"
umask 077                                   # backups are readable by this user only
mkdir -p "$out"
pg_dump --format=custom --no-owner --no-privileges --file="$out/db.dump" "$url"
if [ -n "$FILE_STORAGE_DIR" ] && [ -d "$FILE_STORAGE_DIR" ]; then
  tar -czf "$out/files.tar.gz" -C "$FILE_STORAGE_DIR" .
fi
( cd "$out" && sha256sum * > SHA256SUMS )
find "$BACKUP_DIR" -maxdepth 1 -type d -name 'ne3meh-*' -mtime +"$KEEP_DAYS" -exec rm -rf {} +
echo "backup written: $out ($(du -sh "$out" | cut -f1))"
