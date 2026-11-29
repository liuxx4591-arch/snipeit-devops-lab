#!/usr/bin/env bash
set -euo pipefail

BASE="$HOME/snipeit-devops/compose/snipe-it"
DEST="$HOME/snipeit-devops/backups"
STAMP="$(date +%Y%m%d_%H%M%S)"

mkdir -p "$DEST"
cd "$BASE"

# 数据库备份核心命令
docker compose exec -T db sh -c \
'mariadb-dump --single-transaction -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE"' \
| gzip > "$DEST/snipeit-db-$STAMP.sql.gz"

# 校验：判断文件不为空，输出sha256校验码
test -s "$DEST/snipeit-db-$STAMP.sql.gz"
sha256sum "$DEST/snipeit-db-$STAMP.sql.gz"
echo "Backup saved: $DEST/snipeit-db-$STAMP.sql.gz"
