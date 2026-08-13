#!/bin/bash
# EduCore Database Restore Script
# Usage: ./restore.sh backups/educore_db_20260608_202517.sql.gz

BACKUP_FILE=$1

if [ -z "$BACKUP_FILE" ]; then
  echo "Usage: ./restore.sh <backup_file.sql.gz>"
  echo ""
  echo "Available backups:"
  ls -lh /home/richmond/educore/backups/*.sql.gz 2>/dev/null
  exit 1
fi

if [ ! -f "$BACKUP_FILE" ]; then
  echo "ERROR: Backup file not found: $BACKUP_FILE"
  exit 1
fi

echo "WARNING: This will OVERWRITE the current database with: $BACKUP_FILE"
echo "Type 'yes' to confirm:"
read CONFIRM

if [ "$CONFIRM" != "yes" ]; then
  echo "Aborted."
  exit 0
fi

echo "[$(date)] Starting restore from $BACKUP_FILE..."

# Drop and recreate database
docker compose -f /home/richmond/educore/docker-compose.yml exec -T postgres \
  psql -U educore_user -c "DROP DATABASE IF EXISTS educore_db;"
docker compose -f /home/richmond/educore/docker-compose.yml exec -T postgres \
  psql -U educore_user -c "CREATE DATABASE educore_db;"

# Restore
gunzip -c "$BACKUP_FILE" | docker compose -f /home/richmond/educore/docker-compose.yml exec -T postgres \
  psql -U educore_user educore_db

if [ $? -eq 0 ]; then
  echo "[$(date)] Restore SUCCESS from $BACKUP_FILE"
else
  echo "[$(date)] Restore FAILED"
  exit 1
fi
