#!/usr/bin/env bash
# Deploy the app on the server. GitHub Actions and Jenkins call it over SSH,
# right after updating the repo (git pull is done by the caller, NOT here, so this
# script never overwrites itself while bash is running it):
#   cd ~/mern-todo-app && git pull --ff-only && bash mern-todo-app/scripts/deploy.sh <IMAGE_TAG>
# Rollback = run it again with an older tag, e.g.  deploy.sh sha-1a2b3c4
set -euo pipefail

IMAGE_TAG="${1:-latest}"
APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"   # folder containing docker-compose.yml
cd "$APP_DIR"

echo ">>> [1/4] Checking required config files in $APP_DIR"
for f in .env backend/.env; do
  [ -f "$f" ] || { echo "ERROR: $APP_DIR/$f is missing"; exit 1; }
done

export IMAGE_TAG
COMPOSE="docker compose -f docker-compose.yml -f docker-compose.prod.yml"

echo ">>> [2/4] Pulling images with tag: $IMAGE_TAG"
$COMPOSE pull backend frontend

echo ">>> [3/4] Restarting containers (waits until all are healthy)"
$COMPOSE up -d --no-build --wait --wait-timeout 180

echo ">>> [4/4] Smoke test through the frontend Nginx"
curl -fsS http://127.0.0.1:3000/api/health && echo

docker image prune -f >/dev/null   # remove old, now-unused image layers to save disk
echo ">>> Deploy OK: $IMAGE_TAG"
