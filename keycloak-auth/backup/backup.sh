#!/bin/sh
set -eu

require_env() {
  var_name="$1"
  eval "var_val=\${$var_name:-}"
  if [ -z "$var_val" ]; then
    echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) [ERROR] Missing required environment variable: $var_name" >&2
    exit 1
  fi
}

require_env PGHOST
require_env PGPORT
require_env PGDATABASE
require_env PGUSER
require_env PGPASSWORD
require_env AWS_REGION
require_env BACKUP_S3_BUCKET
require_env BACKUP_S3_PREFIX

timestamp="$(date -u +%Y-%m-%dT%H-%M-%SZ)"
prefix="$(printf '%s' "$BACKUP_S3_PREFIX" | sed 's:^/*::; s:/*$::')"
filename="${PGDATABASE}-${timestamp}.dump"
tmp_file="/tmp/${filename}"
if [ -n "$prefix" ]; then
  s3_uri="s3://${BACKUP_S3_BUCKET}/${prefix}/${filename}"
else
  s3_uri="s3://${BACKUP_S3_BUCKET}/${filename}"
fi

cleanup() {
  rm -f "$tmp_file"
}
trap cleanup EXIT INT TERM

echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) [INFO] Starting PostgreSQL backup for database '${PGDATABASE}'"

pg_dump \
  --format=custom \
  --compress=9 \
  --no-owner \
  --no-acl \
  --file="$tmp_file"

if [ ! -s "$tmp_file" ]; then
  echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) [ERROR] Backup file is empty: $tmp_file" >&2
  exit 1
fi

size_bytes="$(wc -c < "$tmp_file" | tr -d ' ')"

aws s3 cp "$tmp_file" "$s3_uri" \
  --region "$AWS_REGION" \
  --sse AES256 \
  --only-show-errors

echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) [INFO] Backup uploaded successfully (${size_bytes} bytes) -> ${s3_uri}"
