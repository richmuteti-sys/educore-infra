#!/bin/bash

# EduCore Database Backup Script
BACKUP_DIR="/home/richmond/educore/backups"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BACKUP_FILE="$BACKUP_DIR/educore_db_$TIMESTAMP.sql.gz"
KEEP_DAYS=30

# Create backup directory if it doesn't exist
mkdir -p "$BACKUP_DIR"

# Run pg_dump inside the postgres container and compress
docker compose -f /home/richmond/educore/docker-compose.yml exec -T postgres \
  pg_dump -U educore_user educore_db | gzip > "$BACKUP_FILE"

if [ $? -eq 0 ]; then
  SIZE=$(du -sh "$BACKUP_FILE" | cut -f1)
  echo "[$(date)] Backup SUCCESS: $BACKUP_FILE ($SIZE)"

  # Upload to Google Drive
  if command -v rclone &> /dev/null; then
    rclone copy "$BACKUP_FILE" gdrive:educore-backups/
    if [ $? -eq 0 ]; then
      echo "[$(date)] Uploaded to Google Drive: gdrive:educore-backups/"
      # Delete Google Drive backups older than 30 days
      rclone delete --min-age 30d gdrive:educore-backups/
    else
      echo "[$(date)] Google Drive upload FAILED — backup kept locally"
    fi
  else
    echo "[$(date)] rclone not found — skipping Google Drive upload"
  fi

  # Delete local backups older than 30 days
  find "$BACKUP_DIR" -name "*.sql.gz" -mtime +$KEEP_DAYS -delete
  echo "[$(date)] Cleaned local backups older than $KEEP_DAYS days"

  COUNT=$(ls "$BACKUP_DIR"/*.sql.gz 2>/dev/null | wc -l)
  echo "[$(date)] Total local backups: $COUNT"
else
  echo "[$(date)] Backup FAILED!"
  rm -f "$BACKUP_FILE"
  exit 1
fi
