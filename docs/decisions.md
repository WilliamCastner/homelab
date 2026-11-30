# Decisions

Why it's built this way. Prices and facts are as of November 2026.

## An old laptop at home, not a VPS

I looked at renting a VPS first. Hostinger's KVM 2 (2 vCPU, 8 GB RAM, 100 GB disk) was $8.79 a month on a 24-month prepay, then $14.99 a month. That's fine for a website, but this setup is mostly media and photos:

- **Storage:** 100 GB is a few movies, or a couple of years of phone video. An external drive gives terabytes for a one-time cost.
- **Transcoding:** a VPS has no GPU, so converting video on the fly falls on a couple of shared CPU cores. The laptop has an NVIDIA GPU that does it easily.
- **Cost over time:** the laptop was already paid for. It costs a few dollars a month in electricity.

The tradeoff is that I'm the one fixing it, and a power cut at home takes it down. The battery covers short outages.

## Tailscale, not port forwarding

Nothing on the router is open to the internet. Every device joins a Tailscale network and reaches the server by name. This removes the biggest risk of self-hosting (a forgotten service exposed to the whole internet), and Tailscale's personal plan is free.

## Jellyfin, not Plex

Jellyfin is free and open source with no account or subscription. Plex now charges to stream outside the home, which is exactly the case Tailscale makes easy.

## A Google TV with AirPlay as the TV client (planned)

Jellyfin has an official app for Google TV. A Google TV can also receive Google Cast, which is how the Immich app sends photos to the TV, and models with AirPlay 2 work with the iPhone and Mac too. That makes a separate streaming box unnecessary.

## No self-hosted password manager (yet)

Vaultwarden is on the list of things people self-host, but passwords are the worst possible thing to lose to a dead disk or a botched update. Apple Passwords (free, and already syncing between iPhone and Mac) or Bitwarden's free plan cover it without that risk.

## Immich's own compose file

Immich publishes a compose file with each release and changes it between versions. A hand-written copy would drift, so `stacks/photos/fetch.sh` downloads the official one.

## Docker Compose, not Kubernetes

It's one machine. Compose files are readable, easy to back up, and match how each project documents its own setup.
