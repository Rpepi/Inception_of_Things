#!/bin/bash

set -euo pipefail
NODE_IP="192.168.56.110"
IFACE=$(ip -o -4 addr show | awk -v ip="$NODE_IP" '$4 ~ ip {print $2}') # get the host-only card

systemctl disable --now firewalld || true 

curl -sfL https://get.k3s.io | \
    K3S_TOKEN="$K3S_TOKEN" \  # setup access token for worker machines
    INSTALL_K3S_EXEC="server --node-ip $NODE_IP --flannel-iface $IFACE --write-kubeconfig-mode 664" \
    sh -
echo "alias k=kubectl" >> /home/vagrant/.bashrc