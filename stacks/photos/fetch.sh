#!/usr/bin/env bash
# Downloads Immich's official compose file for the current release, plus the
# .env template the first time. Immich changes its compose file between
# releases, so it isn't hand-written here.
set -euo pipefail

cd "$(dirname "$0")"
base="https://github.com/immich-app/immich/releases/latest/download"

curl -fsSL -o docker-compose.yml "$base/docker-compose.yml"
echo "Downloaded docker-compose.yml"

if [[ -f .env ]]; then
  echo "Kept your existing .env"
else
  curl -fsSL -o .env "$base/example.env"
  echo "Downloaded .env. Edit it before starting: UPLOAD_LOCATION, DB_DATA_LOCATION, TZ, DB_PASSWORD."
fi
