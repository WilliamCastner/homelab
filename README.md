# homelab

My home server: an old Lenovo Legion gaming laptop running Ubuntu Server, with every service defined as a Docker Compose stack in this repo. It streams my media, backs up my phone's photos, blocks ads for the whole network, and replaces a few subscriptions. It's only reachable over [Tailscale](https://tailscale.com), so nothing is exposed to the internet.

There's no Kubernetes and no Ansible: one setup script and a handful of Compose files.

> **Status:** being built. The [roadmap](#roadmap) tracks what's running.

## What runs

| Service | What it does | Stack | Port |
| --- | --- | --- | --- |
| [Jellyfin](https://jellyfin.org) | Streams my movies and TV to the TV and phone | `media` | 8096 |
| [Navidrome](https://www.navidrome.org) | Streams my music library | `media` | 4533 |
| [Immich](https://immich.app) | Backs up phone photos and videos | `photos` | 2283 |
| [AdGuard Home](https://github.com/AdguardTeam/AdGuardHome) | Blocks ads and trackers for every device on the network | `core` | 53, 3000 |
| [Homepage](https://gethomepage.dev) | One dashboard linking everything | `core` | 3001 |
| [Beszel](https://beszel.dev) | CPU, temperature and disk monitoring | `core` | 8090 |
| [Uptime Kuma](https://github.com/louislam/uptime-kuma) | Checks that every service is up | `core` | 3003 |
| [ntfy](https://ntfy.sh) | Sends alerts to my phone | `core` | 8081 |
| [Portainer](https://www.portainer.io) | Manages containers from a browser | `core` | 9443 |
| [Cockpit](https://cockpit-project.org) | Manages the server itself from a browser | host | 9090 |
| [Wallos](https://github.com/ellite/Wallos) | Tracks subscriptions and what they cost | `apps` | 8282 |
| [Memos](https://usememos.com) | Quick private notes | `apps` | 5230 |
| [n8n](https://n8n.io) | Automations between apps | `apps` | 5678 |
| [Open WebUI](https://openwebui.com) + [Ollama](https://ollama.com) | A private chat AI running on the laptop's GPU | `ai` | 3002 |

## How it fits together

```mermaid
flowchart LR
    phone["iPhone"]
    mac["Mac"]
    tailscale(("Tailscale"))

    subgraph home["Home network"]
        router["Router<br/>DNS points at AdGuard"]
        tv["Google TV"]

        subgraph server["Lenovo Legion · Ubuntu Server 26.04"]
            core["core<br/>AdGuard · Homepage · Beszel<br/>Uptime Kuma · ntfy · Portainer"]
            media["media<br/>Jellyfin · Navidrome"]
            photos["photos<br/>Immich"]
            apps["apps<br/>Wallos · Memos · n8n"]
            ai["ai<br/>Open WebUI · Ollama"]
            gpu[("NVIDIA GPU")]
            disk[("External drive<br/>media + photos")]
        end
    end

    phone --> tailscale
    mac --> tailscale
    tailscale --> server
    router --> core
    tv --> media
    media --- gpu
    ai --- gpu
    media --- disk
    photos --- disk
```

## How it's built

- **No open ports.** Nothing is forwarded on the router. Phones and laptops reach the server over Tailscale, at home or away.
- **One folder per stack.** Each `stacks/<name>/` has a `compose.yaml` and an `.env.example`. The real `.env` files hold secrets and never get committed.
- **Data lives outside the repo,** in `/srv/homelab` and on the external drive, which is why this repo can be public.
- **Updates arrive as pull requests.** [Renovate](https://docs.renovatebot.com) pins every image to a digest and opens a weekly PR to bump them. CI checks every Compose file and script on each push.
- **The laptop is treated like a server.** Battery capped at 60%, sleep disabled, lid closed, security updates installed automatically.

The reasoning behind the bigger choices (a laptop at home instead of a VPS, Tailscale instead of port forwarding, Jellyfin instead of Plex) is in [docs/decisions.md](docs/decisions.md).

## Layout

```
.
├── scripts/bootstrap.sh     # base setup for a fresh Ubuntu Server install
├── stacks/
│   ├── core/                # AdGuard, Homepage, Beszel, Uptime Kuma, ntfy, Portainer
│   │   └── homepage/        # dashboard config (tiles, widgets, layout)
│   ├── media/               # Jellyfin, Navidrome
│   ├── photos/              # Immich, using its official compose file
│   ├── apps/                # Wallos, Memos, n8n
│   └── ai/                  # Ollama, Open WebUI
├── docs/
│   ├── setup.md             # step by step, from a wiped laptop to a running server
│   └── decisions.md         # why it's built this way
├── renovate.json            # automated image updates
└── .github/workflows/       # CI: compose validation and shellcheck
```

## Setup

The full walkthrough is in [docs/setup.md](docs/setup.md). The short version, on a fresh Ubuntu Server 26.04 LTS install:

```sh
git clone https://github.com/WilliamCastner/homelab.git && cd homelab
sudo ./scripts/bootstrap.sh    # updates, 24/7 settings, Docker, NVIDIA, Tailscale
sudo reboot
sudo tailscale up --ssh

cd stacks/core
cp .env.example .env           # fill in the values
docker compose up -d
```

Then the same `cp .env.example .env && docker compose up -d` for `media`, `apps` and `ai`. Immich has its own steps in [stacks/photos](stacks/photos/README.md).

## Hardware

| Part | Details |
| --- | --- |
| Machine | Lenovo Legion gaming laptop with an NVIDIA GPU |
| OS | Ubuntu Server 26.04 LTS |
| Storage | Internal SSD for the OS, apps and databases; external USB drive for media and photos |
| Power | Lenovo Legion Slim 230W adapter, battery capped at 60% with Conservation Mode |
| Idle draw | _to measure_ |

## Roadmap

- [ ] Base setup: Ubuntu Server, 24/7 settings, battery cap
- [ ] Tailscale for remote access
- [ ] Cockpit and Portainer
- [ ] Beszel monitoring
- [ ] ntfy alerts and Uptime Kuma checks
- [ ] Jellyfin with GPU transcoding
- [ ] Immich phone backup
- [ ] AdGuard Home as the network's DNS
- [ ] Samba file share, plus Time Machine for the Mac
- [ ] Homepage dashboard
- [ ] Navidrome
- [ ] Nextcloud
- [ ] Syncthing
- [ ] E-books for the Kindle (Calibre-Web)
- [ ] Wallos
- [ ] Print server with AirPrint
- [ ] Open WebUI and Ollama
- [ ] Memos
- [ ] n8n
- [ ] Caddy for HTTPS names
- [ ] Offsite backup of photos and configs

## License

[MIT](LICENSE)
