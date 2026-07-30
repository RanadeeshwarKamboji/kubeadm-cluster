# Cluster Validation

Use this guide after following [EXECUTION_ORDER.md](EXECUTION_ORDER.md).

Run validation commands from the control-plane node unless a step says otherwise.
`kubectl` must be configured for your login user:

```bash
mkdir -p "$HOME/.kube"
sudo cp /etc/kubernetes/admin.conf "$HOME/.kube/config"
sudo chown "$(id -u):$(id -g)" "$HOME/.kube/config"
chmod 600 "$HOME/.kube/config"
```

| Document | Purpose |
| --- | --- |
| [../README.md](../README.md) | Architecture, requirements, and configuration reference |
| [UFW_PORTS.md](UFW_PORTS.md) | Firewall / UFW port rules |
| [EXECUTION_ORDER.md](EXECUTION_ORDER.md) | Step-by-step installation runbook |
| [POD_COMMUNICATION_TEST.md](POD_COMMUNICATION_TEST.md) | Cross-node pod connectivity test |

---

## 1. Node service health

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

CRI check:

```bash
sudo crictl info
```

Expected: container runtime information without connection errors.

---

## 2. Nodes and system pods

On the control plane:

```bash
kubectl get nodes -o wide
kubectl get pods -A
kubectl get nodes --show-labels
```

Expected nodes:

```text
NAME       STATUS   ROLES           AGE   VERSION
master01   Ready    control-plane   ...   ...
worker01   Ready    <none>          ...   ...
worker02   Ready    <none>          ...   ...
```

Expected system pods in `kube-system`:

- `calico-node` Running
- `calico-kube-controllers` Running
- `coredns` Running
- `kube-proxy` Running
- control-plane pods (`kube-apiserver`, `etcd`, `kube-controller-manager`,
  `kube-scheduler`) Running

---

## 3. Calico and networking

```bash
kubectl get pods -n kube-system | grep calico
kubectl get nodes -o wide
kubectl get nodes -o yaml | grep podCIDR
```

Expected:

- Calico pods are `Running`
- Each Ready node has a `podCIDR` assigned
- Node INTERNAL-IP values match your LAN addresses

If nodes remain `NotReady`, re-check Calico pods and the Pod CIDR overlap rule
in [../README.md](../README.md).

---

## 4. Control-plane scheduling

```bash
kubectl describe node master01 | grep -A5 Taints
```

With `SCHEDULE_ON_CONTROL_PLANE=true`, the control-plane `NoSchedule` taint
should be absent so application pods can schedule there.

If the taint is still present:

```bash
kubectl taint nodes "$(hostname)" node-role.kubernetes.io/control-plane:NoSchedule-
```

---

## 5. Prove apps can schedule on the control plane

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

## 6. Cross-node pod communication

For a dedicated BusyBox connectivity test between `master01` and `worker01`,
follow [POD_COMMUNICATION_TEST.md](POD_COMMUNICATION_TEST.md).

That test verifies:

- Pods can schedule on both node types
- Pod IPs are reachable across nodes
- Calico routing and UFW forwarded traffic are working

---

## 7. Common cluster operations

```bash
kubectl cluster-info
kubectl get nodes
kubectl get pods -A
kubectl describe node <node-name>
kubectl get events -A
kubectl logs <pod-name>
```

Day-2 service logs:

```bash
journalctl -u kubelet -f
journalctl -u containerd -f
```

---

## 8. Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| Node `NotReady` | Calico missing / failing | Check `kubectl get pods -n kube-system`; review control-plane install logs |
| `join-worker.sh not found` | Script not copied into worker repo | Copy to `<repo>/join-worker.sh` |
| `could not find a JWS signature` | Expired or invalid join token | Recreate token and regenerate `join-worker.sh` on the control plane |
| Pods stuck `Pending` on master | Taint still present | Set `SCHEDULE_ON_CONTROL_PLANE=true` and remove the taint |
| Broken networking | Pod CIDR overlaps LAN | Change `POD_NETWORK_CIDR`, reset, and reinstall |
| Cross-node pod ping fails | UFW blocking routed traffic | Run `sudo ufw default allow routed` on every node |
| `envsubst: command not found` | Missing package | Install `gettext-base` |
| `gpg: no valid OpenPGP data found` | Key download failed (often curl EOF) | Fix HTTPS access to `pkgs.k8s.io`, then retry repository setup |

### Node is NotReady

```bash
kubectl get pods -n kube-system
kubectl describe node <node-name>
```

Common reasons:

- Calico not installed or not Ready
- containerd issue
- incorrect Pod CIDR
- kubelet failure

### Worker cannot find join script

```bash
ls join-worker.sh output/join-worker.sh
```

### containerd issue

```bash
systemctl status containerd
journalctl -u containerd -f
```

### kubelet issue

```bash
systemctl status kubelet
journalctl -u kubelet -f
```

### CRI validation

```bash
sudo crictl info
```

---

## Validation checklist

```text
1. containerd and kubelet are active on every node
2. All nodes report Ready
3. Calico, CoreDNS, and kube-proxy pods are Running
4. Control-plane NoSchedule taint is absent when scheduling is enabled
5. A test Deployment can run on master01
6. Cross-node pod communication succeeds
```

When all checks pass, the cluster is ready for application workloads.
