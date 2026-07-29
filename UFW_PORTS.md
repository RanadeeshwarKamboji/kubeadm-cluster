# UFW Ports for the Kubernetes Cluster

These rules use the cluster node network `10.1.120.0/24`. Run the appropriate
section on each node. Change the subnet if the node network changes.

Always allow SSH before enabling UFW so that the current remote session is not
locked out:

```bash
sudo ufw allow OpenSSH
```

## Control-plane node (`master01`)

| Port | Protocol | Purpose |
| --- | --- | --- |
| `6443` | TCP | Kubernetes API server |
| `2379:2380` | TCP | etcd client and peer communication |
| `10250` | TCP | kubelet API |
| `10257` | TCP | kube-controller-manager |
| `10259` | TCP | kube-scheduler |
| `179` | TCP | Calico BGP between nodes |

Run on `master01`:

```bash
sudo ufw allow from 10.1.120.0/24 to any port 6443 proto tcp comment 'Kubernetes API'
sudo ufw allow from 10.1.120.0/24 to any port 2379:2380 proto tcp comment 'etcd'
sudo ufw allow from 10.1.120.0/24 to any port 10250 proto tcp comment 'kubelet'
sudo ufw allow from 10.1.120.0/24 to any port 10257 proto tcp comment 'controller manager'
sudo ufw allow from 10.1.120.0/24 to any port 10259 proto tcp comment 'scheduler'
sudo ufw allow from 10.1.120.0/24 to any port 179 proto tcp comment 'Calico BGP'
```

## Worker nodes (`worker01` and `worker02`)

| Port | Protocol | Purpose |
| --- | --- | --- |
| `10250` | TCP | kubelet API |
| `10256` | TCP | kube-proxy health endpoint |
| `179` | TCP | Calico BGP between nodes |

Run on every worker:

```bash
sudo ufw allow from 10.1.120.0/24 to any port 10250 proto tcp comment 'kubelet'
sudo ufw allow from 10.1.120.0/24 to any port 10256 proto tcp comment 'kube-proxy'
sudo ufw allow from 10.1.120.0/24 to any port 179 proto tcp comment 'Calico BGP'
```

## Allow routed pod traffic on every node

Kubernetes and Calico route pod traffic between interfaces. Allow forwarded
traffic on the control-plane and every worker:

```bash
sudo ufw default allow routed
```

This is required in addition to opening TCP ports; otherwise pods on different
nodes may be unable to communicate.

## Optional NodePort range

Only add these rules on nodes that will receive NodePort traffic:

```bash
sudo ufw allow from 10.1.120.0/24 to any port 30000:32767 proto tcp comment 'Kubernetes NodePort TCP'
sudo ufw allow from 10.1.120.0/24 to any port 30000:32767 proto udp comment 'Kubernetes NodePort UDP'
```

## Apply and verify

Run on every node:

```bash
sudo ufw reload
sudo ufw status numbered
```

If UFW is currently inactive, enable it after confirming that SSH is allowed:

```bash
sudo ufw enable
sudo ufw status verbose
```
