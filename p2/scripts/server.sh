#!/bin/bash

set -euo pipefail
NODE_IP="192.168.56.110"
KUBECTL="/usr/local/bin/k3s kubectl"
IFACE=$(ip -o -4 addr show | awk -v ip="$NODE_IP" '$4 ~ ip {print $2}') # get the host-only card

systemctl disable --now firewalld || true 

curl -sfL https://get.k3s.io | \
    INSTALL_K3S_EXEC="server --node-ip $NODE_IP --flannel-iface $IFACE --write-kubeconfig-mode 664" \
    sh -
echo "alias k=kubectl" >> /home/vagrant/.bashrc

echo "Waiting for node..."
for i in $(seq 1 150); do
  $KUBECTL get nodes 2>/dev/null | grep -q " Ready" && break
  sleep 2
done

$KUBECTL get nodes | grep -q " Ready" || { echo "Node not ready after 5 min"; exit 1; }

# déployer les applications
$KUBECTL apply -R -f /home/vagrant/confs/