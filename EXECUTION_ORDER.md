# Step-by-Step Execution Order

Use this runbook to build a kubeadm cluster with containerd and Calico.

For lab / small clusters, the control-plane (master) node is allowed to schedule
application pods by default (`SCHEDULE_ON_CONTROL_PLANE=true` in `config.env`).

---

## 0. Prerequisites (all nodes)

1. Use Ubuntu 22.04 or 24.04 (amd64 or arm64).
2. Ensure each node has a static IP and internet access.
3. Confirm Pod CIDR will **not** overlap your LAN.
   - Default in this repo: `10.244.0.0/16`
   - Your LAN `10.1.120.0/24` is safe with that default.
4. Open required ports:
   - Control plane: `6443`, `2379-2380`, `10250`, `10257`, `10259`
   - Workers: `10250`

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
chmod +x *.sh common/*.sh addons/*.sh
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

This single command now:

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
scp output/join-worker.sh worker01:/path/to/kubeadm-cluster/
scp output/join-worker.sh worker02:/path/to/kubeadm-cluster/
```

Accepted locations on the worker:

- `<repo>/join-worker.sh` (preferred)
- `<repo>/output/join-worker.sh`

---

## 5. Install each worker

On each worker:

```bash
cd /path/to/kubeadm-cluster
sudo ./install.sh --role worker
```

---

## 6. Validate the cluster

On every node, verify that containerd and kubelet are running:

```bash
sudo systemctl status containerd kubelet --no-pager
sudo systemctl is-active containerd kubelet
sudo systemctl --failed
```

Both `containerd` and `kubelet` should report `active`. If either service is
inactive:

```bash
sudo systemctl restart containerd kubelet
sudo journalctl -u containerd -u kubelet -n 100 --no-pager
```

On the control plane:

```bash
kubectl get nodes -o wide
kubectl get pods -A
kubectl get nodes --show-labels
kubectl describe node master01 | grep -A5 Taints
```

Expected:

- All nodes `Ready`
- Calico pods running (`calico-node`, `calico-kube-controllers`)
- Control-plane taints empty / none when scheduling is enabled

---

## 7. Prove apps can schedule on the control plane

```bash
kubectl create deployment nginx-on-master --image=nginx --replicas=1
kubectl expose deployment nginx-on-master --port=80 --type=NodePort

# Force scheduling on the control-plane node (optional)
kubectl patch deployment nginx-on-master -p \
'{"spec":{"template":{"spec":{"nodeName":"master01"}}}}'

kubectl get pods -o wide
```

Confirm the pod lands on `master01` and reaches `Running`.

Cleanup:

```bash
kubectl delete deployment nginx-on-master
kubectl delete service nginx-on-master
```

---

## 8. Day-2 operations

Cluster info:

```bash
kubectl cluster-info
kubectl get events -A
```

Logs:

```bash
journalctl -u kubelet -f
journalctl -u containerd -f
```

---

## 9. Reset a node

```bash
cd /path/to/kubeadm-cluster
sudo ./install.sh --role reset
```

This removes Kubernetes state and Kubernetes/CNI iptables chains without
flushing the entire host firewall.

After reset, re-run the install role for that node.

---

## Quick order checklist

```text
1. Prepare OS / hostnames / /etc/hosts on all nodes
2. Edit config.env (CONTROL_PLANE_IP, CIDRs, versions)
3. sudo ./install.sh --role control-plane
4. Configure ~/.kube/config for the control-plane login user
5. scp output/join-worker.sh to each worker repo root
6. sudo ./install.sh --role worker  (each worker)
7. kubectl get nodes / pods -A
8. Deploy a test app and verify it can run on master
```

---

## Troubleshooting shortcuts

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| Node `NotReady` | Calico missing / failing | Re-check control-plane install logs; `kubectl get pods -n kube-system` |
| `join-worker.sh not found` | Script not copied into worker repo | Copy to `<repo>/join-worker.sh` |
| Pods stuck `Pending` on master | Taint still present | Set `SCHEDULE_ON_CONTROL_PLANE=true` and re-run taint removal, or `kubectl taint nodes $(hostname) node-role.kubernetes.io/control-plane:NoSchedule-` |
| Broken networking | Pod CIDR overlaps LAN | Change `POD_NETWORK_CIDR`, reset, and reinstall |
| `envsubst: command not found` | Missing package | Install `gettext-base` |

---

## Production note

Scheduling applications on the control plane is convenient for labs and small
clusters, but not recommended for production HA environments because app
workloads compete with etcd/API server resources and increase blast radius.
Set `SCHEDULE_ON_CONTROL_PLANE=false` for production-style deployments.
