# kubeadm Kubernetes Cluster Automation

Automated Kubernetes cluster deployment using:

- kubeadm
- containerd
- kubelet
- kubectl
- Calico CNI
- Bash automation

This project provides a modular shell-based framework to provision Kubernetes
clusters on Ubuntu servers.

The automation supports:

- Kubernetes control-plane installation
- Worker node joining
- Container runtime configuration
- Kubernetes package installation
- Calico networking deployment
- Optional scheduling of application pods on the control-plane node
- Cluster reset and rebuild

## Documentation Map

| Document | Purpose |
| --- | --- |
| [docs/UFW_PORTS.md](docs/UFW_PORTS.md) | Firewall / UFW port rules |
| [docs/EXECUTION_ORDER.md](docs/EXECUTION_ORDER.md) | Step-by-step installation runbook |
| [docs/VALIDATION.md](docs/VALIDATION.md) | Post-install checks, tests, and troubleshooting |
| [docs/POD_COMMUNICATION_TEST.md](docs/POD_COMMUNICATION_TEST.md) | Cross-node pod connectivity test |

> **Install next:** [docs/EXECUTION_ORDER.md](docs/EXECUTION_ORDER.md)
>
> **Validate after install:** [docs/VALIDATION.md](docs/VALIDATION.md)

---

# Table of Contents

1. Architecture
2. Requirements
3. Network Design
4. Repository Structure
5. Configuration
6. Quick Start
7. Reset Procedure
8. Upgrade Considerations
9. Production Recommendations

---

# 1. Architecture

Example cluster:

```
                         Users / Applications
                                  |
                           Kubernetes API
                                  |
                    +-------------+-------------+
                    |
              Control Plane Node
                    |
       +------------+-------------+
       |                          |
   kube-apiserver             etcd
       |
   kube-controller-manager
       |
   kube-scheduler


                 Calico Network

        +----------------+      +----------------+
        | Worker Node 1  |      | Worker Node 2  |
        | kubelet        |      | kubelet        |
        | containerd     |      | containerd     |
        | Pods           |      | Pods           |
        +----------------+      +----------------+
```

With `SCHEDULE_ON_CONTROL_PLANE=true` (default), application pods may also run
on the control-plane node. This is intended for labs and small clusters.

---

# 2. Requirements

## Operating System

Supported:

- Ubuntu Server 22.04 LTS
- Ubuntu Server 24.04 LTS

## Control Plane Node

Minimum:

| Resource | Requirement           |
| -------- | --------------------- |
| CPU      | 2 cores               |
| Memory   | 4 GB RAM              |
| Disk     | 20 GB                 |
| Network  | Static IP recommended |

Recommended:

| Resource | Recommended |
| -------- | ----------- |
| CPU      | 4+ cores    |
| Memory   | 8+ GB RAM   |
| Disk     | 50+ GB      |

## Worker Node

Minimum:

| Resource | Requirement |
| -------- | ----------- |
| CPU      | 2 cores     |
| Memory   | 2 GB RAM    |
| Disk     | 20 GB       |

## Supported Component Versions (defaults)

| Component  | Default      |
| ---------- | ------------ |
| Kubernetes | `1.36`       |
| Calico     | `v3.32.0`    |
| Runtime    | containerd   |

---

# 3. Network Design

This deployment uses Calico as the Kubernetes CNI.

Default configuration:

```
Pod Network:     10.244.0.0/16
Service Network: 10.96.0.0/12
Cluster DNS:     cluster.local
```

Important: `POD_NETWORK_CIDR` must **not** overlap your node LAN.
This cluster uses node LAN `10.1.120.0/24`. Do **not** use a pod CIDR that
overlaps that range (for example avoid `10.1.0.0/16`).

The values are configurable in `config.env`:

```bash
POD_NETWORK_CIDR="10.244.0.0/16"
SERVICE_CIDR="10.96.0.0/12"
CLUSTER_DNS_DOMAIN="cluster.local"
```

## Required Ports

UFW commands are in [docs/UFW_PORTS.md](docs/UFW_PORTS.md).

Control-plane: `6443`, `2379-2380`, `10250`, `10257`, `10259`

Workers: `10250`, `10256`, `179`, and NodePort range `30000-32767` (TCP/UDP)

---

# 4. Repository Structure

```
kubeadm-cluster/

├── README.md
├── config.env
├── install.sh
├── pod-communication-test.yaml
│
├── docs/
│   ├── UFW_PORTS.md
│   ├── EXECUTION_ORDER.md
│   ├── VALIDATION.md
│   └── POD_COMMUNICATION_TEST.md
│
├── scripts/
│   ├── control-plane.sh
│   ├── worker.sh
│   └── reset.sh
│
├── common/
│   ├── system.sh
│   ├── containerd.sh
│   └── kubernetes.sh
│
├── addons/
│   └── calico.sh
│
├── templates/
│   └── kubeadm-config.yaml.tpl
│
├── utils/
│   ├── colors.sh
│   ├── logging.sh
│   ├── helpers.sh
│   ├── validation.sh
│   └── demo.sh
│
└── output/
    ├── join-worker.sh
    └── cluster-info.txt
```

---

# 5. Configuration

Edit only `config.env` before installation:

```bash
CLUSTER_NAME="kubernetes"
CONTROL_PLANE_IP="10.1.120.213"
KUBERNETES_VERSION="1.36"
POD_NETWORK_CIDR="10.244.0.0/16"
SERVICE_CIDR="10.96.0.0/12"
CLUSTER_DNS_DOMAIN="cluster.local"
CNI_PLUGIN="calico"
CALICO_VERSION="v3.32.0"
SCHEDULE_ON_CONTROL_PLANE=true
```

| Variable | Purpose |
| --- | --- |
| `CONTROL_PLANE_IP` | Must match the control-plane node IP |
| `KUBERNETES_VERSION` | Kubernetes minor version to install |
| `POD_NETWORK_CIDR` | Must not overlap the node LAN |
| `CALICO_VERSION` | Pinned tested Calico release |
| `SCHEDULE_ON_CONTROL_PLANE` | Allow application pods on the master |

`SCHEDULE_ON_CONTROL_PLANE=true` removes the control-plane `NoSchedule` taint
after Calico is ready so applications can run on the master node.

Copy the same `config.env` to every node before install.

---

# 6. Quick Start

High-level flow:

```
Clone repository
        |
Configure config.env
        |
Install control plane
        |
Copy join-worker.sh to workers
        |
Install workers
        |
Validate cluster
        |
Deploy workloads
```

Detailed steps:

1. Follow [docs/EXECUTION_ORDER.md](docs/EXECUTION_ORDER.md) to prepare nodes and install.
2. Follow [docs/VALIDATION.md](docs/VALIDATION.md) to verify the cluster and networking.

```bash
chmod +x install.sh scripts/*.sh common/*.sh addons/*.sh
sudo ./install.sh --role control-plane
```

---

# 7. Reset Procedure

To remove Kubernetes configuration from a node:

```bash
sudo ./install.sh --role reset
```

The reset removes:

```
/etc/kubernetes
/var/lib/kubelet
/etc/cni/net.d
/var/lib/cni
```

and cleans Kubernetes/CNI iptables chains without flushing the entire host
firewall.

After reset, re-run the install role for that node. See
[docs/EXECUTION_ORDER.md](docs/EXECUTION_ORDER.md).

---

# 8. Upgrade Considerations

Before upgrading:

1. Backup `/etc/kubernetes`.
2. Unhold packages:

```bash
sudo apt-mark unhold kubeadm kubelet kubectl
```

3. Check versions:

```bash
kubeadm version
kubectl version
kubelet --version
```

Recommended upgrade order:

```
Control Plane
      |
kubeadm upgrade
      |
kubelet upgrade
      |
Worker nodes
```

Always drain nodes before upgrades:

```bash
kubectl drain <node> --ignore-daemonsets
```

After upgrade:

```bash
kubectl uncordon <node>
sudo apt-mark hold kubeadm kubelet kubectl
```

---

# 9. Production Recommendations

## High Availability

- Multiple control planes
- External load balancer
- Three-node etcd cluster

## Control-plane isolation

Set:

```bash
SCHEDULE_ON_CONTROL_PLANE=false
```

Running application workloads on the control plane is convenient for labs, but
in production it increases resource contention and blast radius.

## Security

- RBAC
- Audit logging
- Pod Security Standards
- Network policies

## Monitoring

- Prometheus
- Grafana
- Alertmanager

## Backup

- etcd snapshots
- Kubernetes manifests
- Secrets

---

# Conclusion

This project provides a repeatable kubeadm-based Kubernetes installation
workflow using:

- containerd as runtime
- kubeadm for cluster bootstrap
- Calico for networking
- Bash automation for repeatability

It can be extended with:

- HA control planes
- MetalLB
- Ingress controllers
- CSI storage drivers
- Monitoring stack
- GitOps tooling
