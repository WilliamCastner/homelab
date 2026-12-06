#!/usr/bin/env bash
#
# Base setup for the homelab server. Run once on a fresh Ubuntu Server 26.04 LTS
# install, from your normal user account (it's safe to run again):
#
#   sudo ./scripts/bootstrap.sh
#
# It:
#   1. updates packages and turns on automatic security updates, with a restart
#      at 4am on the days an update needs one
#   2. keeps the laptop running 24/7 with the lid closed
#   3. caps the battery at about 60% (Lenovo Conservation Mode)
#   4. frees port 53 so AdGuard Home can be the network's DNS server
#   5. installs Docker, the NVIDIA driver and container toolkit, Tailscale and Cockpit
#   6. creates the data folders the stacks expect
#
# Override the defaults with environment variables, for example:
#   sudo TIMEZONE=Europe/London DATA_DIR=/data REBOOT_TIME=03:00 ./scripts/bootstrap.sh

set -euo pipefail

TIMEZONE="${TIMEZONE:-America/Los_Angeles}"
DATA_DIR="${DATA_DIR:-/srv/homelab}"
REBOOT_TIME="${REBOOT_TIME:-04:00}"
ADMIN_USER="${SUDO_USER:-}"

log()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[33mWARNING:\033[0m %s\n' "$*" >&2; }

if [[ $EUID -ne 0 ]]; then
  echo "Run this with sudo: sudo $0" >&2
  exit 1
fi
if [[ -z "$ADMIN_USER" || "$ADMIN_USER" == "root" ]]; then
  echo "Run this with sudo from your normal user account, not as root." >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

# --- 1. Packages and automatic security updates -----------------------------

log "Updating packages"
apt-get update
apt-get -y full-upgrade
apt-get -y install ca-certificates curl gnupg git pciutils smartmontools htop unattended-upgrades

log "Turning on automatic security updates"
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF

# Kernel and library fixes only take effect after a restart. Without this they
# sit installed but unused until someone remembers to reboot.
cat > /etc/apt/apt.conf.d/52unattended-upgrades-homelab <<EOF
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "$REBOOT_TIME";
EOF

timedatectl set-timezone "$TIMEZONE"

# --- 2. Run 24/7 with the lid closed -----------------------------------------

log "Ignoring the lid switch and turning off sleep"
install -d /etc/systemd/logind.conf.d
cat > /etc/systemd/logind.conf.d/10-homelab.conf <<'EOF'
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
EOF
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target

log "Blanking the built-in screen after a minute"
if ! grep -q 'consoleblank=' /etc/default/grub; then
  sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT="\(.*\)"/GRUB_CMDLINE_LINUX_DEFAULT="\1 consoleblank=60"/' /etc/default/grub
  update-grub
fi

# --- 3. Battery: stop charging at about 60% ----------------------------------

log "Capping the battery at about 60% (Lenovo Conservation Mode)"
cat > /usr/local/sbin/battery-conservation <<'EOF'
#!/bin/sh
# Turn on Lenovo Conservation Mode (stops charging at about 60%) where supported.
for f in /sys/bus/platform/drivers/ideapad_acpi/VPC2004:*/conservation_mode; do
  if [ -w "$f" ]; then
    echo 1 > "$f"
  fi
done
exit 0
EOF
chmod 755 /usr/local/sbin/battery-conservation

cat > /etc/systemd/system/battery-conservation.service <<'EOF'
[Unit]
Description=Lenovo Conservation Mode (cap battery charge at about 60%)

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/battery-conservation

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now battery-conservation.service

if compgen -G "/sys/bus/platform/drivers/ideapad_acpi/VPC2004:*/conservation_mode" > /dev/null; then
  for f in /sys/bus/platform/drivers/ideapad_acpi/VPC2004:*/conservation_mode; do
    echo "Conservation Mode is $(cat "$f") (1 means on)."
  done
else
  warn "This kernel doesn't expose Conservation Mode. See 'Battery' in docs/setup.md before leaving the laptop plugged in 24/7."
fi

# --- 4. Free port 53 for AdGuard Home -----------------------------------------

log "Freeing port 53 for AdGuard Home"
install -d /etc/systemd/resolved.conf.d
cat > /etc/systemd/resolved.conf.d/10-adguardhome.conf <<'EOF'
# Stop systemd-resolved from listening on port 53 so AdGuard Home can.
# The server itself keeps using the DNS servers the router hands out.
[Resolve]
DNSStubListener=no
EOF
ln -sf /run/systemd/resolve/resolv.conf /etc/resolv.conf
systemctl restart systemd-resolved

# --- 5. Docker, NVIDIA, Tailscale, Cockpit ------------------------------------

if ! command -v docker > /dev/null; then
  log "Installing Docker from Docker's apt repository"
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  # shellcheck source=/dev/null
  codename="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")"
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $codename stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update
  apt-get -y install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi
usermod -aG docker "$ADMIN_USER"

if [[ ! -f /etc/docker/daemon.json ]]; then
  log "Capping container log size"
  install -d /etc/docker
  cat > /etc/docker/daemon.json <<'EOF'
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m", "max-file": "3" }
}
EOF
  systemctl restart docker
fi

if lspci | grep -i nvidia > /dev/null; then
  log "Installing the NVIDIA driver"
  apt-get -y install ubuntu-drivers-common
  ubuntu-drivers install

  log "Installing the NVIDIA Container Toolkit"
  curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey \
    | gpg --dearmor --yes -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg
  curl -fsSL https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list \
    | sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' \
    > /etc/apt/sources.list.d/nvidia-container-toolkit.list
  apt-get update
  apt-get -y install nvidia-container-toolkit
  nvidia-ctk runtime configure --runtime=docker
  systemctl restart docker
else
  warn "No NVIDIA GPU found. The media and ai stacks expect one; remove their GPU sections if you run them anyway."
fi

if ! command -v tailscale > /dev/null; then
  log "Installing Tailscale"
  curl -fsSL https://tailscale.com/install.sh | sh
fi

log "Installing Cockpit (server admin in the browser, port 9090)"
apt-get -y install --no-install-recommends cockpit

# --- 6. Data folders -----------------------------------------------------------

log "Creating data folders under $DATA_DIR"
for dir in \
  adguardhome/work adguardhome/conf uptime-kuma ntfy/cache \
  beszel/data beszel/socket beszel/agent portainer \
  jellyfin/config jellyfin/cache navidrome \
  immich/library \
  wallos/db wallos/logos memos n8n \
  ollama open-webui; do
  install -d -o "$ADMIN_USER" -g "$ADMIN_USER" "$DATA_DIR/$dir"
done

log "Done"
cat <<EOF

Next:
  1. Reboot so the NVIDIA driver, lid and screen settings take effect:
       sudo reboot
  2. Join your tailnet (opens a login link):
       sudo tailscale up --ssh
  3. Start the core stack:
       cd stacks/core && cp .env.example .env && nano .env && docker compose up -d

docs/setup.md has the rest.
EOF
