# Pod Communication Test

This test creates one BusyBox pod on the control-plane node and one on a worker,
then checks pod-to-pod connectivity in both directions.

## Prerequisites

- `master01` and `worker01` are both `Ready`.
- Calico is running.
- The control-plane node allows workload scheduling.
- `kubectl` is configured on the control-plane node.

Confirm the node names:

```bash
kubectl get nodes
```

The manifest expects the hostnames `master01` and `worker01`. If your node names
are different, update the `kubernetes.io/hostname` values in
`pod-communication-test.yaml`.

## Create the test pods

Run from the repository directory:

```bash
kubectl apply -f pod-communication-test.yaml
kubectl wait --for=condition=Ready pod/test-on-master pod/test-on-worker \
  --timeout=120s
kubectl get pods -o wide
```

Confirm:

- `test-on-master` is running on `master01`.
- `test-on-worker` is running on `worker01`.

## Test communication

Get both pod IP addresses:

```bash
MASTER_POD_IP=$(kubectl get pod test-on-master \
  -o jsonpath='{.status.podIP}')
WORKER_POD_IP=$(kubectl get pod test-on-worker \
  -o jsonpath='{.status.podIP}')

echo "Master pod: $MASTER_POD_IP"
echo "Worker pod: $WORKER_POD_IP"
```

Test connectivity in both directions:

```bash
kubectl exec test-on-master -- ping -c 3 "$WORKER_POD_IP"
kubectl exec test-on-worker -- ping -c 3 "$MASTER_POD_IP"
```

Both commands should report `0% packet loss`. This confirms that Calico routes
pod traffic between the control-plane and worker nodes.

## Cleanup

```bash
kubectl delete -f pod-communication-test.yaml
```

## Troubleshooting

If a pod remains `Pending`, inspect it:

```bash
kubectl describe pod test-on-master
kubectl describe pod test-on-worker
```

Check node names, control-plane taints, and Calico status:

```bash
kubectl get nodes
kubectl describe node master01 | grep -A5 Taints
kubectl get pods -n kube-system -o wide
```
