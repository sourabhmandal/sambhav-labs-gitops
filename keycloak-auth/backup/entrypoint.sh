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
require_env BACKUP_CRON

printf '%s /usr/local/bin/backup.sh >> /proc/1/fd/1 2>> /proc/1/fd/2\n' "$BACKUP_CRON" > /etc/crontabs/root

echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) [INFO] Scheduled PostgreSQL S3 backups with cron '${BACKUP_CRON}' -> s3://${BACKUP_S3_BUCKET}/${BACKUP_S3_PREFIX}"

exec crond -f -d 8
