# kubeadm Kubernetes Cluster Automation

Automated Kubernetes cluster deployment using:

- kubeadm
- containerd
- kubelet
- kubectl
- Calico CNI
- Bash automation

This project provides a modular shell-based framework to provision Kubernetes clusters on Ubuntu servers.

The automation supports:

- Kubernetes control-plane installation
- Worker node joining
- Container runtime configuration
- Kubernetes package installation
- Calico networking deployment
- Optional scheduling of application pods on the control-plane node
- Cluster reset and rebuild

> **Start here for install order:** [EXECUTION_ORDER.md](EXECUTION_ORDER.md)

---

# Table of Contents

1. Architecture
2. Requirements
3. Network Design
4. Repository Structure
5. Configuration
6. Node Preparation
7. Control Plane Installation
8. Worker Node Installation
9. Cluster Validation
10. Calico Validation
11. Common Operations
12. Troubleshooting
13. Reset Procedure
14. Upgrade Considerations
15. Production Recommendations

---

# 1. Architecture

Example cluster:

```
                         Users / Applications
                                  |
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
       |
   kube-controller-manager
       |
   kube-scheduler


                 Calico Network

        +----------------+      +----------------+
        | Worker Node 1  |      | Worker Node 2  |
        |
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

| Component | Default |
| --------- | ------- |
| Kubernetes | `1.36` |
| Calico | `v3.32.0` |
| Runtime | containerd |

---

# 3. Network Design

This deployment uses Calico as the Kubernetes CNI.

Default configuration:

```
Pod Network:

10.244.0.0/16


Service Network:

10.96.0.0/12


Cluster DNS:

cluster.local
```

Important: `POD_NETWORK_CIDR` must **not** overlap your node LAN.
This cluster uses node LAN `10.1.120.0/24`. Do **not** use a pod CIDR that overlaps that range (for example avoid `10.1.0.0/16`).

The values are configurable in:

```
config.env
```

Example:

```bash
POD_NETWORK_CIDR="10.244.0.0/16"

SERVICE_CIDR="10.96.0.0/12"

CLUSTER_DNS_DOMAIN="cluster.local"
```

---

# Required Ports

## Control Plane


| Port      | Purpose               |
| --------- | --------------------- |
| 6443      | Kubernetes API Server |
| 2379-2380 | etcd                  |
| 10250     | kubelet               |
| 10257     | controller manager    |
| 10259     | scheduler             |


## Worker Nodes


| Port  | Purpose |
| ----- | ------- |
| 10250 | kubelet |


---

# 4. Repository Structure

```
kubeadm-cluster/

├── README.md
├── EXECUTION_ORDER.md
├── config.env
│
├── install.sh
├── control-plane.sh
├── worker.sh
├── reset.sh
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

Edit:

```
config.env
```

Example:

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

`SCHEDULE_ON_CONTROL_PLANE=true` removes the control-plane `NoSchedule` taint
after Calico is ready so applications can run on the master node.

---

# 6. Node Preparation

Perform these steps on all nodes.

## Update system

```bash
sudo apt update
sudo apt upgrade -y
```

## Set hostname

Example:

Control plane:

```bash
sudo hostnamectl set-hostname master01
```

Workers:

```bash
sudo hostnamectl set-hostname worker01
sudo hostnamectl set-hostname worker02
```

---

## Configure hosts file

```bash
sudo vi /etc/hosts
```

Example:

```
10.1.120.213 master01
10.1.120.214 worker01
10.1.120.215 worker02
```

---

## Clone repository

```bash
git clone <repository-url>

cd kubeadm-cluster
```

---

## Make scripts executable

```bash
chmod +x *.sh

chmod +x common/*.sh

chmod +x addons/*.sh
```

---

# 7. Install Control Plane

Run only on the first control plane node:

```bash
sudo ./install.sh --role control-plane
```

The automation performs:

```
System preparation
        |
        |
Kernel configuration
        |
        |
Disable swap
        |
        |
Install containerd
        |
        |
Install kubeadm/kubelet/kubectl
        |
        |
Generate kubeadm configuration
        |
        |
Initialize Kubernetes
        |
        |
Configure kubectl
        |
        |
Install Calico
        |
        |
Allow workloads on control plane (optional)
        |
        |
Generate worker join script
```

---

# Generated Files

After successful installation:

```
output/

├── join-worker.sh

└── cluster-info.txt
```

Example:

```bash
cat output/join-worker.sh
```

Output:

```bash
kubeadm join 10.1.120.213:6443 \
--token xxxxx \
--discovery-token-ca-cert-hash sha256:xxxxx
```

---

# 8. Install Worker Nodes

Copy the join script into the worker repository root (or `output/`):

```bash
scp output/join-worker.sh worker01:/path/to/kubeadm-cluster/join-worker.sh
scp output/join-worker.sh worker02:/path/to/kubeadm-cluster/join-worker.sh
```

On worker node:

```bash
cd /path/to/kubeadm-cluster
sudo ./install.sh --role worker
```

Accepted join script locations:

- `<repo>/join-worker.sh`
- `<repo>/output/join-worker.sh`

The worker performs:

```
System preparation
        |
containerd installation
        |
Kubernetes binaries
        |
kubeadm join
        |
Node registration
```

---

# 9. Validate Cluster

From the control plane:

## Nodes

```bash
kubectl get nodes
```

Expected:

```
NAME       STATUS   ROLES
master01   Ready    control-plane
worker01   Ready    <none>
worker02   Ready    <none>
```

---

## System Pods

```bash
kubectl get pods -A
```

Expected:

```
kube-system

calico-node                 Running
calico-kube-controllers     Running
coredns                     Running
kube-proxy                  Running
```

---

## Control-plane scheduling

```bash
kubectl describe node master01 | grep -A5 Taints
```

With `SCHEDULE_ON_CONTROL_PLANE=true`, the control-plane `NoSchedule` taint
should be absent so application pods can schedule there.

---

# 10. Calico Validation

Check Calico:

```bash
kubectl get pods -n kube-system | grep calico
```

Check networking:

```bash
kubectl get nodes -o wide
```

Verify Pod CIDR:

```bash
kubectl get nodes -o yaml | grep podCIDR
```

---

# 11. Common Kubernetes Operations

## Cluster information

```bash
kubectl cluster-info
```

---

## View nodes

```bash
kubectl get nodes
```

---

## View all workloads

```bash
kubectl get pods -A
```

---

## Describe node

```bash
kubectl describe node <node-name>
```

---

## View events

```bash
kubectl get events -A
```

---

## View logs

```bash
kubectl logs <pod-name>
```

---

# 12. Troubleshooting

## Node is NotReady

Check:

```bash
kubectl get pods -n kube-system
```

Common reasons:

- Calico not installed
- containerd issue
- incorrect Pod CIDR
- kubelet failure

---

## Worker cannot find join script

Ensure the script was copied into the worker repo:

```bash
ls join-worker.sh output/join-worker.sh
```

---

## containerd issue

Check:

```bash
systemctl status containerd
```

Logs:

```bash
journalctl -u containerd -f
```

---

## kubelet issue

Check:

```bash
systemctl status kubelet
```

Logs:

```bash
journalctl -u kubelet -f
```

---

## CRI validation

Run:

```bash
crictl info
```

Expected:

Container runtime information.

---

# 13. Reset Procedure

To remove Kubernetes configuration:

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

and cleans Kubernetes/CNI iptables chains (without flushing the entire host firewall).

---

# 14. Upgrade Considerations

Before upgrading:

Backup:

```
/etc/kubernetes
```

Unhold packages first:

```bash
sudo apt-mark unhold kubeadm kubelet kubectl
```

Check versions:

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
kubectl drain <node> \
--ignore-daemonsets
```

After upgrade:

```bash
kubectl uncordon <node>
```

Then hold packages again:

```bash
sudo apt-mark hold kubeadm kubelet kubectl
```

---

# 15. Production Recommendations

For production environments consider:

## High Availability

Use:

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

Enable:

- RBAC
- Audit logging
- Pod Security Standards
- Network policies

## Monitoring

Recommended stack:

- Prometheus
- Grafana
- Alertmanager

## Backup

Backup:

- etcd snapshots
- Kubernetes manifests
- Secrets

Example:

```
etcd snapshot
        |
        |
backup storage
```

---

# Deployment Summary

Complete installation flow:

```
Clone Repository

        |

Configure config.env

        |

Run control plane installer
(includes Calico + optional master scheduling)

        |

Copy worker join script into worker repo

        |

Install workers

        |

Validate cluster

        |

Deploy workloads
```

Detailed ordered steps: [EXECUTION_ORDER.md](EXECUTION_ORDER.md)

---

# Conclusion

This project provides a repeatable kubeadm-based Kubernetes installation workflow using:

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
