#!/usr/bin/env bash

###############################################################################
#
# common/kubernetes.sh
#
# Kubernetes Package Installation
#
###############################################################################

set -Eeuo pipefail


###############################################################################
# Kubernetes Repository
###############################################################################

configure_kubernetes_repository() {


    log_step "Configuring Kubernetes APT repository"


    mkdir -p /etc/apt/keyrings


    curl -fsSL \
https://pkgs.k8s.io/core:/stable:/v${KUBERNETES_VERSION}/deb/Release.key \
    | gpg --dearmor \
    -o /etc/apt/keyrings/kubernetes.gpg


    chmod a+r /etc/apt/keyrings/kubernetes.gpg



cat >/etc/apt/sources.list.d/kubernetes.list <<EOF
deb [signed-by=/etc/apt/keyrings/kubernetes.gpg] \
https://pkgs.k8s.io/core:/stable:/v${KUBERNETES_VERSION}/deb/ /
EOF


    retry apt-get update


    log_success "Kubernetes repository configured"

}


###############################################################################
# Resolve Kubernetes Package Version
###############################################################################

resolve_kubernetes_version() {


    log_step "Resolving Kubernetes package version"


    VERSION=$(apt-cache madison kubeadm \
        | awk '{print $3}' \
        | grep "^${KUBERNETES_VERSION}" \
        | head -1)


    if [[ -z "${VERSION}" ]]
    then

        log_error \
        "Unable to find Kubernetes version ${KUBERNETES_VERSION}"

        exit 1

    fi


    export KUBE_PACKAGE_VERSION="${VERSION}"


    log_success "Selected Kubernetes version ${VERSION}"

}


###############################################################################
# Install Kubernetes Packages
###############################################################################

install_kubernetes_packages() {


    log_step "Installing Kubernetes packages"


    local packages=(
        "kubelet=${KUBE_PACKAGE_VERSION}"
        "kubeadm=${KUBE_PACKAGE_VERSION}"
    )


    if [[ "${INSTALLER_ROLE:-}" != "worker" ]] || [[ "${INSTALL_KUBECTL:-true}" == "true" ]]
    then

        packages+=("kubectl=${KUBE_PACKAGE_VERSION}")

    fi


    retry apt-get install -y "${packages[@]}"


    apt-mark hold \
        kubelet \
        kubeadm


    if command_exists kubectl
    then

        apt-mark hold kubectl

    fi


    log_success "Kubernetes packages installed"

}


###############################################################################
# Enable kubelet
###############################################################################

enable_kubelet() {


    log_step "Enabling kubelet"


    systemctl daemon-reload


    systemctl enable kubelet


    log_success "kubelet enabled"

}


###############################################################################
# Configure kubelet defaults
###############################################################################

configure_kubelet() {


    log_step "Configuring kubelet"


    mkdir -p /etc/default


    local node_ip

    if [[ "${INSTALLER_ROLE:-}" == "control-plane" ]] && [[ -n "${CONTROL_PLANE_IP:-}" ]]
    then

        node_ip="${CONTROL_PLANE_IP}"

    else

        node_ip="$(hostname -I | awk '{print $1}')"

    fi


cat >/etc/default/kubelet <<EOF
KUBELET_EXTRA_ARGS="--node-ip=${node_ip}"
EOF


    log_success "kubelet configuration created (node-ip=${node_ip})"

}


###############################################################################
# Validate Installation
###############################################################################

validate_kubernetes_installation() {


    log_step "Validating Kubernetes installation"


    require_commands \
        kubeadm \
        kubelet


    if command_exists kubectl
    then

        kubectl version --client

    elif [[ "${INSTALLER_ROLE:-}" == "worker" ]] && [[ "${INSTALL_KUBECTL:-true}" != "true" ]]
    then

        log_info "kubectl skipped on worker (INSTALL_KUBECTL=false)"

    else

        log_error "kubectl not installed"
        exit 1

    fi



    kubeadm version

    kubelet --version


    log_success "Kubernetes binaries validated"

}


###############################################################################
# Pull Kubernetes Images
###############################################################################

pull_kubernetes_images() {


    log_step "Pulling Kubernetes images"


    kubeadm config images pull


    log_success "Kubernetes images downloaded"

}


###############################################################################
# Main
###############################################################################

setup_kubernetes() {


    configure_kubernetes_repository

    resolve_kubernetes_version

    install_kubernetes_packages

    configure_kubelet

    enable_kubelet

    validate_kubernetes_installation

    pull_kubernetes_images


    log_success "Kubernetes setup completed"

}