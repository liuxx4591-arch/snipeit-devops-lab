#!/usr/bin/env bash
set -euo pipefail
cd "$HOME/snipeit-devops/compose/snipe-it"
echo "== Compose service status =="
docker compose ps
echo "== Recent application logs =="
docker compose logs --tail=40 app
echo "== HTTP check =="
curl -fsSI http://192.168.123.103:8000
echo "Check completed."
chmod +x scripts/compose-check.sh
./scripts/compose-check.sh
