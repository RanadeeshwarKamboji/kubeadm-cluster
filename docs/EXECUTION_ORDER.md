# Step-by-Step Execution Order

Use this runbook to build a kubeadm cluster with containerd and Calico.

For lab / small clusters, the control-plane (master) node is allowed to schedule
application pods by default (`SCHEDULE_ON_CONTROL_PLANE=true` in `config.env`).

| Document | Purpose |
| --- | --- |
| [../README.md](../README.md) | Architecture, requirements, and configuration reference |
| [UFW_PORTS.md](UFW_PORTS.md) | Firewall / UFW port rules |
| [VALIDATION.md](VALIDATION.md) | Post-install checks, tests, and troubleshooting |
| [POD_COMMUNICATION_TEST.md](POD_COMMUNICATION_TEST.md) | Cross-node pod connectivity test |

---

## 0. Prerequisites (all nodes)

1. Use Ubuntu 22.04 or 24.04 (amd64 or arm64).
2. Ensure each node has a static IP and internet access.
3. Confirm Pod CIDR will **not** overlap your LAN.
   - Default in this repo: `10.244.0.0/16`
   - Your LAN `10.1.120.0/24` is safe with that default.
4. Open required ports. See [UFW_PORTS.md](UFW_PORTS.md).
5. Always allow SSH before enabling UFW so remote sessions are not locked out.

---

## 1. Prepare every node

```bash
sudo apt update
sudo apt upgrade -y
```

Set hostnames:

```bash
# control plane
sudo hostnamectl set-hostname master01

# worker
sudo hostnamectl set-hostname worker01

# second worker
sudo hostnamectl set-hostname worker02
```

Edit `/etc/hosts` on **all** nodes:

```text
10.1.120.213 master01
10.1.120.214 worker01
10.1.120.215 worker02
```

Clone the repository:

```bash
git clone <repository-url>
cd kubeadm-cluster
chmod +x install.sh scripts/*.sh common/*.sh addons/*.sh
```

---

## 2. Edit configuration (once, then copy to all nodes)

Edit only `config.env`:

```bash
vi config.env
```

Required values:

| Variable | Example | Notes |
| --- | --- | --- |
| `CONTROL_PLANE_IP` | `10.1.120.213` | Must match the control-plane node IP |
| `KUBERNETES_VERSION` | `1.36` | Supported default |
| `POD_NETWORK_CIDR` | `10.244.0.0/16` | Must not overlap LAN |
| `CALICO_VERSION` | `v3.32.0` | Pinned tested Calico release |
| `SCHEDULE_ON_CONTROL_PLANE` | `true` | Allow apps on master |

Copy the same `config.env` to every node before install.

---

## 3. Install the control plane (master only)

On `master01`:

```bash
cd /path/to/kubeadm-cluster
sudo ./install.sh --role control-plane
```

This single command:

1. Validates the host
2. Prepares the OS (swap off, kernel modules, sysctl)
3. Installs and configures containerd
4. Installs kubeadm / kubelet / kubectl
5. Generates kubeadm config and runs `kubeadm init`
6. Configures kubectl
7. Installs Calico CNI
8. Removes the control-plane `NoSchedule` taint when enabled
9. Writes join artifacts under `output/`

Generated files:

```text
output/join-worker.sh
output/cluster-info.txt
```

### Configure kubectl for the login user

Because the installer is run with `sudo`, configure the regular login user's
kubeconfig before running `kubectl` without `sudo`:

```bash
mkdir -p "$HOME/.kube"
sudo cp /etc/kubernetes/admin.conf "$HOME/.kube/config"
sudo chown "$(id -u):$(id -g)" "$HOME/.kube/config"
chmod 600 "$HOME/.kube/config"

kubectl get nodes -o wide
```

Run these commands on the control-plane node as the regular login user, not from
a root shell. Do not copy `admin.conf` to worker nodes.

---

## 4. Copy the worker join script

From the control plane:

```bash
scp output/join-worker.sh worker01:/path/to/kubeadm-cluster/join-worker.sh
scp output/join-worker.sh worker02:/path/to/kubeadm-cluster/join-worker.sh
```

If SCP fails with permission denied, copy to the worker home directory first,
then move the file into the repository:

```bash
scp output/join-worker.sh user@worker01:~/
# on the worker:
sudo mv ~/join-worker.sh /path/to/kubeadm-cluster/join-worker.sh
sudo chmod 700 /path/to/kubeadm-cluster/join-worker.sh
```

Accepted locations on the worker:

- `<repo>/join-worker.sh` (preferred)
- `<repo>/output/join-worker.sh`

If the join token expires or `kubeadm join` fails with a JWS signature error,
regenerate the script on the control plane:

```bash
JOIN_COMMAND="$(sudo kubeadm token create --ttl 24h --print-join-command)"
printf '#!/usr/bin/env bash\nset -e\n\n%s\n' "$JOIN_COMMAND" \
  > output/join-worker.sh
chmod 700 output/join-worker.sh
```

Then copy the new script to each worker again.

---

## 5. Install each worker

On each worker:

```bash
cd /path/to/kubeadm-cluster
sudo ./install.sh --role worker
```

The worker installer:

1. Validates the host
2. Prepares the OS
3. Installs and configures containerd
4. Installs kubeadm / kubelet (and kubectl unless disabled)
5. Runs the join script
6. Confirms kubelet configuration exists

---

## 6. Next step: validate

Installation is complete when:

- Control-plane install finished without errors
- Each worker joined successfully
- `join-worker.sh` was present on every worker before join

Continue with [VALIDATION.md](VALIDATION.md) to verify nodes, Calico, scheduling,
and networking.

---

## 7. Reset a node

```bash
cd /path/to/kubeadm-cluster
sudo ./install.sh --role reset
```

This removes Kubernetes state and Kubernetes/CNI iptables chains without
flushing the entire host firewall.

After reset, re-run the install role for that node starting from section 3 or 5.

---

## Quick order checklist

```text
1. Prepare OS / hostnames / /etc/hosts on all nodes
2. Edit config.env (CONTROL_PLANE_IP, CIDRs, versions)
3. sudo ./install.sh --role control-plane
4. Configure ~/.kube/config for the control-plane login user
5. scp output/join-worker.sh to each worker repo root
6. sudo ./install.sh --role worker  (each worker)
7. Follow VALIDATION.md
```

---

## Production note

Scheduling applications on the control plane is convenient for labs and small
clusters, but not recommended for production HA environments because app
workloads compete with etcd/API server resources and increase blast radius.
Set `SCHEDULE_ON_CONTROL_PLANE=false` for production-style deployments.
