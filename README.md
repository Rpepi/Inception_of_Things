<div align="center">

# ☸️ Inception-of-Things

**First steps with Kubernetes: from a Vagrant VM to GitOps continuous deployment**

![Vagrant](https://img.shields.io/badge/Vagrant-1868F2?style=for-the-badge&logo=vagrant&logoColor=white)
![VirtualBox](https://img.shields.io/badge/VirtualBox-183A61?style=for-the-badge&logo=virtualbox&logoColor=white)
![Rocky Linux](https://img.shields.io/badge/Rocky_Linux_10-10B981?style=for-the-badge&logo=rockylinux&logoColor=white)
![K3s](https://img.shields.io/badge/K3s-FFC61C?style=for-the-badge&logo=k3s&logoColor=black)
![K3d](https://img.shields.io/badge/K3d-0F1689?style=for-the-badge&logo=kubernetes&logoColor=white)
![Traefik](https://img.shields.io/badge/Traefik-24A1C1?style=for-the-badge&logo=traefikproxy&logoColor=white)
![Argo CD](https://img.shields.io/badge/Argo_CD-EF7B4D?style=for-the-badge&logo=argo&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-2496ED?style=for-the-badge&logo=docker&logoColor=white)

*System administration project · 42 · subject v4.1*

</div>

---

## 📑 Table of contents

1. [Overview](#-overview)
2. [Repository layout](#-repository-layout)
3. [Prerequisites](#-prerequisites)
4. [Part 1: K3s & Vagrant](#️-part-1-k3s--vagrant)
5. [Part 2: K3s & three applications](#-part-2-k3s--three-applications)
6. [Part 3: K3d & Argo CD](#-part-3-k3d--argo-cd)
7. [K3s vs K3d](#️-k3s-vs-k3d)
8. [kubectl cheat sheet](#-kubectl-cheat-sheet)
9. [Troubleshooting](#️-troubleshooting)
10. [Evaluation checklist](#-evaluation-checklist)

---

## 🧭 Overview

The project builds up in three steps, each one reusing what the previous one taught:

```mermaid
flowchart LR
    P1["🖥️ <b>Part 1</b><br/>2 Vagrant VMs<br/>K3s cluster<br/>server + agent"]
    P2["🌐 <b>Part 2</b><br/>1 Vagrant VM<br/>3 web apps<br/>Traefik Ingress"]
    P3["🔄 <b>Part 3</b><br/>K3d in Docker<br/>Argo CD<br/>GitOps deployment"]
    P1 -- "multi-node" --> P2 -- "HTTP routing" --> P3

    classDef p fill:#1e293b,stroke:#38bdf8,stroke-width:2px,color:#f8fafc
    class P1,P2,P3 p
```

| Part | Tools | Machines | What you learn |
|:---:|---|---|---|
| **p1** | Vagrant · VirtualBox · K3s | `rpepiS` + `rpepiSW` | Building a multi-node cluster, private network, join token |
| **p2** | Vagrant · K3s · Traefik | `rpepiS` | Deployments, Services, Ingress, routing on the `Host` header |
| **p3** | Docker · K3d · Argo CD · GitHub | host machine | Containerised cluster, GitOps, v1 → v2 update with a `git push` |

---

## 📂 Repository layout

```text
.
├── 📁 p1/                      # K3s server + agent with Vagrant
│   ├── Vagrantfile
│   └── scripts/
│       ├── server.sh           # installs K3s in server (controller) mode
│       └── server_worker.sh    # installs K3s in agent mode, joins the server
│
├── 📁 p2/                      # K3s + 3 applications behind an Ingress
│   ├── Vagrantfile
│   ├── scripts/
│   │   └── server.sh           # installs K3s, waits for the node, applies confs/
│   └── confs/
│       ├── deployments/        # app-1 (×1), app-2 (×3), app-3 (×1)
│       ├── services/           # ClusterIP :80 → :8080
│       └── ingress/            # routing app1.com / app2.com / default
│
├── 📁 p3/                      # K3d + Argo CD
│   ├── scripts/
│   │   ├── install_script.sh   # Docker, kubectl, k3d
│   │   └── cluster_setup.sh    # cluster, namespaces, Argo CD, Application
│   └── confs/
│       ├── application.yaml    # Argo CD Application → GitHub repository
│       └── argocd-server-lb.yaml
│
└── fr.subject.pdf
```

The GitOps repository watched by Argo CD is separate: **[`Rpepi/rpepi_playground`](https://github.com/Rpepi/rpepi_playground)**, folder `manifest/`.

---

## 🧰 Prerequisites

| Tool | Used in | Role |
|---|---|---|
| [VirtualBox](https://www.virtualbox.org/) | p1, p2 | Hypervisor, Vagrant provider |
| [Vagrant](https://developer.hashicorp.com/vagrant) | p1, p2 | Creates and provisions the VMs |
| Docker · kubectl · k3d | p3 | Installed by `p3/scripts/install_script.sh` |

> [!NOTE]
> The box comes straight from Rocky Linux, through a `config.vm.box_url` pointing to `dl.rockylinux.org`. The project therefore does not depend on HashiCorp's public box registry, which is no longer guaranteed after 2026.

> [!IMPORTANT]
> **p1 and p2 use the same IP (`192.168.56.110`) and the same VM name (`rpepiS`).** Run `vagrant destroy -f` in one before running `vagrant up` in the other.

---

## 🖥️ Part 1: K3s & Vagrant

### Architecture

```mermaid
flowchart TB
    subgraph HOST["💻 Host machine"]
        direction TB
        V["vagrant up / vagrant ssh"]
        subgraph NET["🔌 Private host-only network · 192.168.56.0/24"]
            direction LR
            subgraph S["rpepiS · 192.168.56.110"]
                KS["☸️ K3s <b>server</b><br/>control-plane<br/>API :6443"]
            end
            subgraph SW["rpepiSW · 192.168.56.111"]
                KA["☸️ K3s <b>agent</b><br/>worker"]
            end
            KA -- "join<br/>K3S_URL + K3S_TOKEN" --> KS
        end
        V -. key-based SSH .-> S
        V -. key-based SSH .-> SW
    end

    classDef srv fill:#fef3c7,stroke:#d97706,stroke-width:2px,color:#1c1917
    classDef wrk fill:#dbeafe,stroke:#2563eb,stroke-width:2px,color:#1c1917
    class KS srv
    class KA wrk
```

### Provisioning, step by step

```mermaid
sequenceDiagram
    autonumber
    actor U as User
    participant V as Vagrant
    participant S as rpepiS
    participant W as rpepiSW

    U->>V: vagrant up
    V->>S: boot Rocky 10 · IP .110
    V->>S: scripts/server.sh (K3S_TOKEN)
    S->>S: detect the host-only interface
    S->>S: install K3s server (--node-ip, --flannel-iface)
    V->>W: boot Rocky 10 · IP .111
    V->>W: scripts/server_worker.sh (K3S_TOKEN)
    W->>S: join https://192.168.56.110:6443
    S-->>W: node registered ✅
```

| Specification | Value |
|---|---|
| Box | Rocky Linux 10 (latest stable release) |
| Resources | 1 CPU · 1024 MB RAM per VM |
| Server | `rpepiS` · `192.168.56.110` · K3s in **server** mode |
| Worker | `rpepiSW` · `192.168.56.111` · K3s in **agent** mode |
| SSH | passwordless, key-based (`vagrant ssh`) |

> [!TIP]
> `--flannel-iface` forces Flannel onto the host-only adapter. Without it, Flannel would use VirtualBox's NAT adapter, which has the same IP `10.0.2.15` on both VMs, and pods could not talk to each other across nodes.

### Run & check

```bash
cd p1
vagrant up

vagrant ssh rpepiS
kubectl get nodes -o wide
```

```text
NAME      STATUS   ROLES                  INTERNAL-IP      OS-IMAGE
rpepis    Ready    control-plane,master   192.168.56.110   Rocky Linux 10
rpepisw   Ready    <none>                 192.168.56.111   Rocky Linux 10
```

```bash
ip a show                      # the .110 / .111 IP sits on the host-only adapter (enp0s8)
```

---

## 🌐 Part 2: K3s & three applications

### Routing

The Traefik Ingress, bundled with K3s, picks the application from the HTTP **`Host`** header:

```mermaid
flowchart TB
    C["🧑‍💻 Client<br/>http://192.168.56.110"]

    subgraph K3S["☸️ K3s · rpepiS"]
        I{{"🚦 Traefik Ingress<br/>app-ingress"}}

        subgraph A1["app-1"]
            S1["Service :80"] --> P1(("pod"))
        end
        subgraph A2["app-2 · 3 replicas"]
            S2["Service :80"] --> P2a(("pod"))
            S2 --> P2b(("pod"))
            S2 --> P2c(("pod"))
        end
        subgraph A3["app-3 · default"]
            S3["Service :80"] --> P3(("pod"))
        end

        I -- "Host: app1.com" --> S1
        I -- "Host: app2.com" --> S2
        I -- "anything else" --> S3
    end

    C --> I

    classDef ing fill:#cffafe,stroke:#0891b2,stroke-width:2px,color:#0c4a6e
    classDef pod fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    class I ing
    class P1,P2a,P2b,P2c,P3 pod
```

| Request | Response |
|---|---|
| `Host: app1.com` | `Hello from app1.` |
| `Host: app2.com` | `Hello from app2.` (served by one of the 3 pods) |
| any other `Host`, or the bare IP | `Hello from app3.` |

Each application runs the `paulbouwer/hello-kubernetes:1.11` image, which listens on port `8080`. The message is set through the `MESSAGE` environment variable. The `ClusterIP` Services expose port `80` and forward to `8080`.

### Run & check

```bash
cd p2
vagrant up
```

Provisioning installs K3s, waits until the node is `Ready`, then applies the whole `confs/` folder with `kubectl apply -R`.

```bash
curl -H "Host: app1.com" 192.168.56.110     # → app1
curl -H "Host: app2.com" 192.168.56.110     # → app2
curl 192.168.56.110                         # → app3 (default)
```

```bash
vagrant ssh rpepiS
kubectl get all
kubectl get ingress
kubectl describe ingress app-ingress        # show this during the evaluation
```

> [!TIP]
> To test in a browser, add `192.168.56.110 app1.com app2.com` to `/etc/hosts` on the host.

---

## 🔄 Part 3: K3d & Argo CD

### GitOps architecture

```mermaid
flowchart LR
    DEV["🧑‍💻 Developer"]
    GH[("🐙 GitHub<br/>rpepi_playground<br/>manifest/")]
    DH[("🐳 Docker Hub<br/>wil42/playground<br/>v1 · v2")]

    subgraph HOST["💻 Host machine · Docker"]
        subgraph K3D["☸️ K3d cluster “iot”"]
            subgraph NS1["namespace argocd"]
                ARGO["🔄 Argo CD"]
            end
            subgraph NS2["namespace dev"]
                APP["📦 rpepi-playground<br/>Deployment + Service LB"]
            end
        end
        LB["⚖️ k3d loadbalancer<br/>:8888 → app<br/>:8443 → Argo CD UI"]
    end

    DEV -- "① git push<br/>(v1 → v2)" --> GH
    ARGO -- "② watches & syncs" --> GH
    ARGO -- "③ applies the manifests" --> APP
    APP -- "④ pulls the image" --> DH
    LB --> APP
    DEV -- "⑤ curl localhost:8888" --> LB

    classDef argo fill:#ffedd5,stroke:#ea580c,stroke-width:2px,color:#431407
    classDef app fill:#dcfce7,stroke:#16a34a,stroke-width:2px,color:#052e16
    class ARGO argo
    class APP app
```

| Item | Value |
|---|---|
| Cluster | `k3d`, named `iot` |
| Namespaces | `argocd` (Argo CD) · `dev` (application) |
| Watched repository | `https://github.com/Rpepi/rpepi_playground.git` · `HEAD` · `manifest/` |
| Sync | automatic · `prune: true` · `selfHeal: true` |
| Application | `wil42/playground` · port `8888` · tags `v1` / `v2` |
| Exposed ports | `localhost:8888` → app · `localhost:8443` → Argo CD UI |

### Installation

```bash
cd p3/scripts
sudo ./install_script.sh       # Docker, kubectl, k3d
newgrp docker                  # or log out and back in
./cluster_setup.sh             # run from p3/scripts (uses ../confs paths)
```

```mermaid
flowchart LR
    A["k3d cluster create iot<br/>-p 8888 -p 8443"] --> B["namespaces<br/>argocd · dev"]
    B --> C["install Argo CD<br/>(stable manifest)"]
    C --> D["wait for pods Ready"]
    D --> E["apply<br/>Application + LB"]
    E --> F["wait for pod<br/>rpepi-playground"]
    F --> G["curl :8888 ✅"]
```

### Accessing Argo CD

```bash
# initial admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d; echo
```

Open **https://localhost:8443**, log in as `admin` with that password, and accept the self-signed certificate.

### 🎬 Demo: moving from v1 to v2

```bash
kubectl get ns                                  # argocd + dev
kubectl get pods -n dev
curl http://localhost:8888/                     # {"status":"ok","message":"v1"}

# in your clone of rpepi_playground
sed -i 's/playground:v1/playground:v2/' manifest/deployment.yaml
git commit -am "v2" && git push

# Argo CD resyncs (≤ 3 min, or click "Refresh" in the UI)
kubectl get pods -n dev -w                      # the new pod replaces the old one
curl http://localhost:8888/                     # {"status":"ok","message":"v2"}
```

```mermaid
sequenceDiagram
    autonumber
    actor D as Dev
    participant G as GitHub
    participant A as Argo CD
    participant K as Cluster (dev)
    participant H as Docker Hub

    D->>G: push image: playground:v2
    loop every ~3 min
        A->>G: compare HEAD with the cluster state
    end
    A-->>A: OutOfSync detected
    A->>K: kubectl apply (Deployment v2)
    K->>H: pull wil42/playground:v2
    K-->>K: rolling update: v2 pod Ready, v1 pod removed
    A-->>D: Synced ✅ Healthy 💚
```

---

## ⚖️ K3s vs K3d

| | **K3s** | **K3d** |
|---|---|---|
| **What it is** | Lightweight Kubernetes distribution (single binary, ~70 MB) | Tool that runs K3s **inside Docker containers** |
| **Where the cluster runs** | Directly on a machine's OS (VM or bare-metal server) | Each node is a Docker container on the host |
| **One node =** | One machine | One container |
| **Creation** | `curl -sfL https://get.k3s.io \| sh -` | `k3d cluster create <name>` |
| **Multi-node** | One machine per node (p1: 2 VMs) | `--agents N`, in seconds on a single machine |
| **Use cases** | Edge, IoT, small servers, lightweight production | Local development, CI, throwaway tests |
| **Used here** | p1, p2 | p3 |

> **In one sentence:** K3s *is* Kubernetes, while K3d is a tool that *runs* K3s in Docker.

---

## 🧾 kubectl cheat sheet

```bash
k get nodes -o wide                 # nodes + IPs   (alias k=kubectl)
k get all -A                        # everything, all namespaces
k get pods -n dev -o wide           # pods in one namespace
k describe ingress app-ingress      # routing rules
k logs -f deploy/app-2              # logs of a deployment
k get applications -n argocd        # Argo CD app status
k rollout status deploy/rpepi-playground -n dev
```

---

## 🛠️ Troubleshooting

<details>
<summary><b><code>VERR_ALREADY_EXISTS</code>: could not rename … to 'VirtualBox VMs/rpepiS'</b></summary>

Another VM is already named `rpepiS` (usually the one from the other part).

```bash
VBoxManage list vms
cd p2 && vagrant destroy -f         # or p1, whichever one exists
```
</details>

<details>
<summary><b>"The VirtualBox VM was created with a user that doesn't match… UID: (empty)"</b></summary>

A `vagrant up` was interrupted before it finished writing the state files `.vagrant/machines/<vm>/virtualbox/{id,creator_uid}`. Fill them in with the UUID from `VBoxManage list vms` and your UID (`id -u`), then run `vagrant destroy -f` again.
</details>

<details>
<summary><b>The worker is missing from <code>kubectl get nodes</code></b></summary>

- Check that the server was provisioned: `vagrant ssh rpepiS -c "systemctl status k3s"`.
- Check the join on the worker side: `vagrant ssh rpepiSW -c "sudo journalctl -u k3s-agent -f"`.
- The token must be identical on both sides (`K3S_TOKEN` in the `Vagrantfile`).
</details>

<details>
<summary><b>p2: <code>curl</code> returns 404</b></summary>

Traefik sometimes starts after the Ingress. Check with `kubectl get pods -n kube-system | grep traefik`, then `kubectl get ingress`.
</details>

<details>
<summary><b>p3: <code>permission denied … docker.sock</code></b></summary>

Your user was just added to the `docker` group. Run `newgrp docker` or log in again.
</details>

<details>
<summary><b>p3: the application does not switch to v2</b></summary>

- In the Argo CD UI, click **Refresh** to force an immediate comparison.
- Check that the push actually reached the tracked branch (`HEAD`).
- `kubectl describe application rpepi-playground -n argocd`
</details>

---

## ✅ Evaluation checklist

**Part 1**
- [ ] `vagrant up` creates `rpepiS` and `rpepiSW`
- [ ] `vagrant ssh` works without a password on both
- [ ] `ip a` shows `.110` / `.111` on the host-only adapter
- [ ] `kubectl get nodes -o wide` lists two `Ready` nodes

**Part 2**
- [ ] `app1.com` → app1 · `app2.com` → app2 · default → app3
- [ ] `app-2` runs with **3/3** replicas
- [ ] The Ingress is shown (`kubectl get/describe ingress`)

**Part 3**
- [ ] Explain the difference between K3s and K3d
- [ ] `install_script.sh` installs every tool
- [ ] `kubectl get ns` lists `argocd` and `dev`
- [ ] A pod runs in `dev`, and `curl :8888` returns `v1`
- [ ] After pushing v1 → v2 to GitHub, Argo CD syncs and `curl :8888` returns `v2`

---

<div align="center">

**rpepi** · 42 · Inception-of-Things

</div>
