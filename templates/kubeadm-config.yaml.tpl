###############################################################################
# kubeadm configuration template
#
# Generated automatically by kubeadm installer
#
###############################################################################

apiVersion: kubeadm.k8s.io/v1beta4
kind: InitConfiguration

bootstrapTokens:
  - token: ${KUBEADM_TOKEN}
    description: "worker-node-bootstrap-token"
    ttl: "24h"


localAPIEndpoint:
  advertiseAddress: ${CONTROL_PLANE_IP}
  bindPort: ${API_SERVER_PORT}


nodeRegistration:

  name: ${NODE_NAME}

  criSocket: unix:///run/containerd/containerd.sock

  kubeletExtraArgs:
    - name: node-ip
      value: "${CONTROL_PLANE_IP}"



---

apiVersion: kubeadm.k8s.io/v1beta4
kind: ClusterConfiguration


clusterName: ${CLUSTER_NAME}


kubernetesVersion: ${KUBE_VERSION_FULL}


networking:

  podSubnet: ${POD_NETWORK_CIDR}

  serviceSubnet: ${SERVICE_CIDR}

  dnsDomain: ${CLUSTER_DNS_DOMAIN}



apiServer:

  certSANs:

    - ${CONTROL_PLANE_IP}

    - ${NODE_NAME}

    - kubernetes

    - kubernetes.default

    - kubernetes.default.svc

    - kubernetes.default.svc.${CLUSTER_DNS_DOMAIN}



controllerManager: {}


scheduler: {}


etcd:

  local:

    dataDir: /var/lib/etcd
