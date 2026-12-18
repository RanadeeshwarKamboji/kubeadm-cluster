#!/usr/bin/env bash

###############################################################################
#
# control-plane.sh
#
# Kubernetes Control Plane Bootstrap
#
###############################################################################

set -Eeuo pipefail


###############################################################################
# Paths
###############################################################################

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"


###############################################################################
# Load Libraries
###############################################################################

source "${BASE_DIR}/config.env"

source "${BASE_DIR}/utils/colors.sh"
source "${BASE_DIR}/utils/logging.sh"
source "${BASE_DIR}/utils/helpers.sh"
source "${BASE_DIR}/utils/validation.sh"

source "${BASE_DIR}/common/system.sh"
source "${BASE_DIR}/common/containerd.sh"
source "${BASE_DIR}/common/kubernetes.sh"

source "${BASE_DIR}/addons/calico.sh"


###############################################################################
# Initialization
###############################################################################

require_root

enable_error_trap

start_log



###############################################################################
# Resolve Kubernetes Version
###############################################################################

resolve_full_version() {


    KUBE_VERSION_FULL=$(kubeadm version -o short)


    export KUBE_VERSION_FULL


}



###############################################################################
# Generate kubeadm configuration
###############################################################################

generate_kubeadm_config() {


    log_step "Generating kubeadm configuration"


    mkdir -p /etc/kubernetes


    if ! command_exists envsubst
    then

        log_error "envsubst not found. Install gettext-base."
        exit 1

    fi


    KUBEADM_TOKEN=$(kubeadm token generate)


    NODE_NAME=$(hostname)


    resolve_full_version



    export \
        KUBEADM_TOKEN \
        NODE_NAME \
        KUBE_VERSION_FULL \
        CONTROL_PLANE_IP \
        CLUSTER_NAME \
        POD_NETWORK_CIDR \
        SERVICE_CIDR \
        CLUSTER_DNS_DOMAIN \
        API_SERVER_PORT



    envsubst \
    < "${BASE_DIR}/templates/kubeadm-config.yaml.tpl" \
    > /etc/kubernetes/kubeadm-config.yaml



    if grep -Eq '\$\{[A-Za-z_][A-Za-z0-9_]*\}' /etc/kubernetes/kubeadm-config.yaml
    then

        log_error "Unresolved placeholders remain in kubeadm configuration."
        exit 1

    fi



    log_success "kubeadm configuration generated"


}



###############################################################################
# Initialize Cluster
###############################################################################

initialize_cluster() {


    log_step "Initializing Kubernetes control plane"


    if [[ -f /etc/kubernetes/admin.conf ]]
    then

        log_warning "Cluster already initialized"

        return

    fi



    kubeadm init \
        --config /etc/kubernetes/kubeadm-config.yaml



    log_success "Control plane initialized"


}



###############################################################################
# Configure kubectl
###############################################################################

configure_kubectl() {


    log_step "Configuring kubectl access"


    mkdir -p "${HOME}/.kube"


    cp \
        /etc/kubernetes/admin.conf \
        "${HOME}/.kube/config"


    chown \
        "$(id -u):$(id -g)" \
        "${HOME}/.kube/config"



    log_success "kubectl configured"


}



###############################################################################
# Wait for API server
###############################################################################

wait_for_api_server() {


    log_step "Waiting for Kubernetes API server"


    retry \
    kubectl get nodes



    log_success "API server is ready"


}



###############################################################################
# Allow workloads on control plane
###############################################################################

configure_control_plane_scheduling() {


    if [[ "${SCHEDULE_ON_CONTROL_PLANE:-false}" != "true" ]]
    then

        log_info "Control-plane scheduling disabled (SCHEDULE_ON_CONTROL_PLANE=false)"
        return

    fi


    log_step "Allowing workloads on the control-plane node"


    NODE_NAME=$(hostname)


    kubectl taint nodes "${NODE_NAME}" \
        node-role.kubernetes.io/control-plane:NoSchedule- \
        --overwrite >/dev/null 2>&1 || true


    kubectl taint nodes "${NODE_NAME}" \
        node-role.kubernetes.io/master:NoSchedule- \
        --overwrite >/dev/null 2>&1 || true



    log_success "Control-plane NoSchedule taint removed"


}



###############################################################################
# Generate Worker Join Script
###############################################################################

generate_worker_join() {


    log_step "Generating worker join script"


    mkdir -p "${BASE_DIR}/output"



    JOIN_COMMAND=$(kubeadm token create \
        --print-join-command)



cat > "${BASE_DIR}/output/join-worker.sh" <<EOF
#!/usr/bin/env bash

set -e

${JOIN_COMMAND}
EOF



chmod +x "${BASE_DIR}/output/join-worker.sh"



log_success "Worker join script created: ${BASE_DIR}/output/join-worker.sh"

}



###############################################################################
# Save Cluster Information
###############################################################################

save_cluster_info() {


    log_step "Saving cluster information"


mkdir -p "${BASE_DIR}/output"


cat > "${BASE_DIR}/output/cluster-info.txt" <<EOF

Kubernetes Cluster Information
==============================

Cluster Name:
${CLUSTER_NAME}


Kubernetes Version:
${KUBE_VERSION_FULL}


Control Plane:
${CONTROL_PLANE_IP}


Pod Network:
${POD_NETWORK_CIDR}


Service Network:
${SERVICE_CIDR}


Container Runtime:
containerd


CNI:
${CNI_PLUGIN}


Calico Version:
${CALICO_VERSION}


Schedule On Control Plane:
${SCHEDULE_ON_CONTROL_PLANE}


Worker Join Script:
${BASE_DIR}/output/join-worker.sh

EOF


log_success "Cluster information saved"

}



###############################################################################
# Main
###############################################################################

main() {


    print_banner "Kubernetes Control Plane Installation"


    INSTALLER_ROLE="control-plane"


    run_validations


    prepare_system


    setup_containerd


    setup_kubernetes


    generate_kubeadm_config


    initialize_cluster


    configure_kubectl


    wait_for_api_server


    install_calico_addon


    configure_control_plane_scheduling


    generate_worker_join


    save_cluster_info



    finish_log


    log_success "Control plane installation completed"


}


main "$@"
