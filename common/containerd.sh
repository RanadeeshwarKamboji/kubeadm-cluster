#!/usr/bin/env bash

###############################################################################
#
# common/containerd.sh
#
# Container Runtime Configuration
#
# Installs containerd.io and configures it for Kubernetes
#
###############################################################################

set -Eeuo pipefail


###############################################################################
# Install Docker Repository Prerequisites
###############################################################################

install_containerd_dependencies() {

    log_step "Installing containerd dependencies"


    retry apt-get install -y \
        ca-certificates \
        curl \
        gnupg \
        lsb-release


    log_success "containerd dependencies installed"

}


###############################################################################
# Add Docker Repository
###############################################################################

configure_docker_repository() {


    log_step "Adding Docker repository"


    install -m 0755 -d /etc/apt/keyrings


    curl -fsSL \
        https://download.docker.com/linux/ubuntu/gpg \
        | gpg --dearmor \
        -o /etc/apt/keyrings/docker.gpg


    chmod a+r /etc/apt/keyrings/docker.gpg


    echo \
"deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
https://download.docker.com/linux/ubuntu \
$(lsb_release -cs) stable" \
        > /etc/apt/sources.list.d/docker.list


    retry apt-get update


    log_success "Docker repository configured"

}


###############################################################################
# Install containerd
###############################################################################

install_containerd() {


    log_step "Installing containerd.io"


    if command_exists containerd
    then

        log_warning "containerd already installed"

        return

    fi


    retry apt-get install -y containerd.io


    log_success "containerd installed"

}


###############################################################################
# Configure containerd
###############################################################################

configure_containerd() {


    log_step "Configuring containerd"


    mkdir -p /etc/containerd


    containerd config default \
        > /etc/containerd/config.toml


    sed -i \
    's/SystemdCgroup = false/SystemdCgroup = true/' \
    /etc/containerd/config.toml


    log_success "containerd configuration updated"

}


###############################################################################
# Enable containerd Service
###############################################################################

enable_containerd() {


    log_step "Starting containerd service"


    systemctl daemon-reload


    systemctl enable containerd


    systemctl restart containerd


    if systemctl is-active --quiet containerd
    then

        log_success "containerd is running"

    else

        log_error "containerd failed to start"

        exit 1

    fi

}


###############################################################################
# Install crictl
###############################################################################

install_crictl() {


    log_step "Installing crictl"


    # Align crictl with the configured Kubernetes minor version when possible.
    CRICTL_VERSION="v${KUBERNETES_VERSION}.0"

    if [[ -n "${KUBE_VERSION_FULL:-}" ]]
    then

        CRICTL_VERSION="${KUBE_VERSION_FULL}"

        if [[ "${CRICTL_VERSION}" != v* ]]
        then

            CRICTL_VERSION="v${CRICTL_VERSION}"

        fi

    fi


    ARCH=$(uname -m)


    case "${ARCH}" in

        x86_64)
            ARCH="amd64"
            ;;

        aarch64)
            ARCH="arm64"
            ;;

    esac


    curl -fsSL \
"https://github.com/kubernetes-sigs/cri-tools/releases/download/${CRICTL_VERSION}/crictl-${CRICTL_VERSION}-linux-${ARCH}.tar.gz" \
-o /tmp/crictl.tar.gz


    tar -C /usr/local/bin \
        -xzf /tmp/crictl.tar.gz


cat >/etc/crictl.yaml <<EOF
runtime-endpoint: unix:///run/containerd/containerd.sock
image-endpoint: unix:///run/containerd/containerd.sock
timeout: 10
debug: false
EOF


    log_success "crictl installed"

}


###############################################################################
# Validate containerd
###############################################################################

validate_containerd() {


    log_step "Validating container runtime"


    if ! command_exists crictl
    then

        log_error "crictl not installed"

        exit 1

    fi


    crictl info >/dev/null 2>&1


    if [[ $? -eq 0 ]]
    then

        log_success "CRI runtime working"

    else

        log_error "CRI runtime validation failed"

        exit 1

    fi

}


###############################################################################
# Main
###############################################################################

setup_containerd() {


    install_containerd_dependencies

    configure_docker_repository

    install_containerd

    configure_containerd

    enable_containerd

    install_crictl

    validate_containerd


    log_success "containerd setup completed"

}