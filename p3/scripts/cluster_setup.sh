#!/bin/bash

set -euo pipefail

k3d cluster delete iot

k3d cluster create iot -p "8888:8888@loadbalancer" -p "8443:8443@loadbalancer"

kubectl create namespace argocd

kubectl create namespace dev

kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

kubectl wait -n argocd --for=condition=Ready pods --all --timeout=300s

kubectl apply -f ../confs/application.yaml
kubectl apply -f ../confs/argocd-server-lb.yaml

kubectl wait -n dev --for=create pod -l app=rpepi-playground --timeout=300s  # 3
kubectl wait -n dev --for=condition=Ready pod -l app=rpepi-playground --timeout=300s

curl http://localhost:8888/