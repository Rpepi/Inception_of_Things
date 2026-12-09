#!/bin/bash

set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "run this script with sudo: sudo $0" >&2
    exit 1
fi

ARCH=$(dpkg --print-architecture)          # amd64 or arm64
REAL_USER="${SUDO_USER:-$USER}"            # the user who called sudo

# ---------- Docker ----------
if ! command -v docker >/dev/null 2>&1; then
  echo "[+] Installing Docker"
  apt-get update
  apt-get install -y ca-certificates curl

  # Add Docker's official GPG key (used to verify the packages)
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc

  # Add Docker's official repository
  CODENAME=$(./etc/os-release && echo "$VERSION_CODENAME")
  echo "deb [arch=$ARCH signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian $CODENAME stable" \
    > /etc/apt/sources.list.d/docker.list

  apt-get update
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
else
  echo "[=] Docker already installed"
fi

systemctl enable --now docker

# Let the normal user run docker without sudo (takes effect after re-login)
usermod -aG docker "$REAL_USER"

# ---------- kubectl ----------
if ! command -v kubectl >/dev/null 2>&1; then
  echo "[+] Installing kubectl"
  VERSION=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
  curl -fsSLo /tmp/kubectl "https://dl.k8s.io/release/${VERSION}/bin/linux/${ARCH}/kubectl"
  install -o root -g root -m 0755 /tmp/kubectl /usr/local/bin/kubectl
  rm -f /tmp/kubectl
else
  echo "[=] kubectl already installed"
fi

# ---------- k3d ----------
if ! command -v k3d >/dev/null 2>&1; then
  echo "[+] Installing k3d"
  curl -fsSL https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
else
  echo "[=] k3d already installed"
fi

# ---------- Check ----------
echo
docker --version
kubectl version --client
k3d version
echo
echo "Done. Log out and back in (or run 'newgrp docker') to use docker without sudo."git@github.com:Rpepi/rpepi_playground.gitgit@github.com:Rpepi/rpepi_playground.git