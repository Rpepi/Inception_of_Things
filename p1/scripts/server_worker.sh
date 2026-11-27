#!/bin/bash
set -euo pipefail
NODE_IP="192.168.56.111"
systemctl disable --now firewalld || true
IFACE=$(ip -o -4 addr show | awk -v ip="$NODE_IP" '$4 ~ ip {print $2}')

curl -sfL https://get.k3s.io | \
  K3S_URL="https://192.168.56.110:6443" \
  K3S_TOKEN="$K3S_TOKEN" \
  INSTALL_K3S_EXEC="agent --node-ip $NODE_IP --flannel-iface $IFACE" \
  sh -