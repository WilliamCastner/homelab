# Setup

From a wiped laptop to a running server. Each step lines up with the [roadmap](../README.md#roadmap).

## 1. Before wiping

- Copy off anything worth keeping.
- **Turn on Conservation Mode** in Lenovo Vantage (or Legion Space on newer models). It stops the battery charging at about 60%, which matters for a laptop that stays plugged in forever. The setting lives in the laptop's firmware, so it usually survives the wipe, and `bootstrap.sh` turns it on again from Linux anyway.
- Note the Windows license isn't lost: it's tied to the hardware, so Windows can be reinstalled later.

## 2. Install Ubuntu Server

1. Download **Ubuntu Server 26.04 LTS** (the LTS one, not the newer interim release) and write it to a USB stick of 8 GB or more.
2. Boot from the stick and install. Tick **Install OpenSSH server** when asked.
3. Plug in an Ethernet cable if you can, through a USB-C adapter if the laptop has no port. It's more reliable than Wi-Fi for streaming.
4. Give `/` more room. With the default LVM layout the installer hands it only 100 GB, however big the SSD is, and Docker images, AI models and databases all land there. Growing it works while the system is running; shrinking it later doesn't, so leave some of the disk unallocated:

   ```sh
   sudo vgs                                            # VFree is what's unused
   sudo lvextend -r -L 400G /dev/ubuntu-vg/ubuntu-lv
   ```

## 3. Run the bootstrap script

```sh
git clone https://github.com/WilliamCastner/homelab.git
cd homelab
sudo ./scripts/bootstrap.sh
sudo reboot
```

It installs updates, keeps the laptop awake with the lid closed, caps the battery, frees port 53 for AdGuard Home, and installs Docker, the NVIDIA driver, Tailscale and Cockpit. Read it first; it's short.

After the reboot, check the GPU is visible to Docker:

```sh
docker run --rm --gpus all ubuntu nvidia-smi
```

## 4. Tailscale

```sh
sudo tailscale up --ssh
```

Open the link it prints and log in. Install Tailscale on the iPhone and Mac with the same account, and the server is reachable from anywhere by its name (turn on MagicDNS in the Tailscale admin console). Nothing needs forwarding on the router.

While you're in the admin console, open the server's menu and choose **Disable key expiry**. Otherwise it drops off the tailnet after 180 days and stays off until someone logs in again at its keyboard.

## 5. Stacks

Start them in this order. Each one is the same three commands:

```sh
cd stacks/<name>
cp .env.example .env && nano .env
docker compose up -d
```

In each `.env`, `SERVER_HOST` is the name the server has in `tailscale status`. The examples say `homelab`; use yours.

### core

Every app in this stack asks you to create its admin account the first time you open it, and until you do, anyone on the network can. Open each one right after starting the stack.

- **AdGuard Home:** open `http://<server>:3000` and run the setup wizard. It suggests port 80 for the admin interface: change that to **3000**, or the dashboard won't load once the wizard finishes. Then reserve the server's home IP in the router's DHCP settings so it never changes, and set the router's DNS server to that IP, so every device gets ad blocking. To keep ad blocking away from home, add the server's Tailscale IP as a DNS nameserver in the Tailscale admin console.
- **Portainer:** open `https://<server>:9443` and create the admin account within five minutes of starting the stack. It asks for a setup token, which `docker logs portainer` prints. After five minutes it locks its setup page; `docker restart portainer` opens it again with a new token.
- **Beszel:** open `http://<server>:8090`, create an account, click **Add System**, enter `/beszel_socket/beszel.sock` as the host, and copy the key and token into `.env`. Then `docker compose up -d beszel-agent`.
- **ntfy:** install the ntfy app on the iPhone, add the server as `http://<server>:8081` (it has to match `NTFY_BASE_URL` exactly), and subscribe to a topic like `homelab`.
- **Uptime Kuma:** open `http://<server>:3003`, add a monitor for each service, and add ntfy as the notification method.
- **Homepage:** open `http://<server>:3001`. If it complains about the host, add the exact address you used to `HOMEPAGE_ALLOWED_HOSTS` and run `docker compose up -d` again.

### media

Plug in the external drive and mount it at `/mnt/media` (add it to `/etc/fstab` by UUID so it mounts on boot, with the `nofail` option so the server still starts when the drive is unplugged). Then start the stack and open Jellyfin at `http://<server>:8096`. Under **Dashboard > Playback > Transcoding**, choose **NVIDIA NVENC**.

### photos

See [stacks/photos/README.md](../stacks/photos/README.md).

### apps and ai

Nothing special: start them and open each one. For Open WebUI, download a small model first, for example `docker exec -it ollama ollama pull llama3.2`.

## Battery

If `bootstrap.sh` warned that Conservation Mode isn't available, check it with:

```sh
cat /sys/bus/platform/drivers/ideapad_acpi/VPC2004:*/conservation_mode
```

If that file doesn't exist on your kernel, the [Lenovo Legion Linux](https://github.com/johnfanv2/LenovoLegionLinux) tools can turn it on. Either way, look at the battery now and then. If the case bulges or the touchpad lifts, unplug the laptop and replace the battery.

## Keeping it safe

- Never commit a `.env` file. They're gitignored, but check `git status` before pushing.
- Don't publish the server's Tailscale name, IPs or screenshots that show them.
- Security updates install themselves, and the server restarts itself at 4am on the days one needs it. Container updates arrive as Renovate pull requests: merge them, then `docker compose pull && docker compose up -d` in that stack.
