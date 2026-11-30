# photos: Immich

Immich backs up the photos and videos from my phone, like Google Photos or iCloud Photos, but onto the server.

Immich publishes a new compose file with each release and warns against mixing versions, so this folder doesn't keep a hand-written one. `fetch.sh` downloads the official file instead.

## Set up

```sh
./fetch.sh       # downloads docker-compose.yml, and .env the first time
nano .env
docker compose up -d
```

In `.env`, set:

| Setting | Value |
| --- | --- |
| `UPLOAD_LOCATION` | Where photos go, e.g. `/mnt/media/photos` on the external drive |
| `DB_DATA_LOCATION` | `/srv/homelab/immich/postgres`. Keep the database on the internal SSD. |
| `TZ` | `America/Los_Angeles` |
| `DB_PASSWORD` | A long random string (letters and numbers only), e.g. from `openssl rand -hex 24` |

Then open `http://<server>:2283`, create the admin account, and install the Immich app on the phone.

## iPhone notes

- iOS decides when apps can run in the background. Turn on Background App Refresh for Immich, and open the app now and then so it catches up.
- Immich backs up photos and videos, not the whole phone. Keep iCloud (or a Mac backup) for that.

## GPU (optional)

Immich can use the NVIDIA GPU for face recognition, search and video conversion. Download the two extra files from the same release and follow the `extends:` comments in `docker-compose.yml`:

```sh
base=https://github.com/immich-app/immich/releases/latest/download
curl -fsSLO "$base/hwaccel.ml.yml"
curl -fsSLO "$base/hwaccel.transcoding.yml"
```

## Updating

Read the release notes first, since some releases need changes to the compose file. Then:

```sh
docker compose pull && docker compose up -d
```

## Backups

For now Immich holds extra copies: the phone and iCloud still have every photo. Once Immich becomes the main copy, it needs an offsite backup too (see the roadmap).
