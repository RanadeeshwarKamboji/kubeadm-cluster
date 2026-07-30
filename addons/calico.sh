#!/usr/bin/env bash

###############################################################################
#
# addons/calico.sh
#
# Calico CNI Installation
#
###############################################################################

set -Eeuo pipefail


###############################################################################
# Resolve Calico Version
###############################################################################

resolve_calico_version() {

    if [[ -z "${CALICO_VERSION:-}" ]] || [[ "${CALICO_VERSION}" == "latest" ]]
    then

        CALICO_VERSION="v3.32.0"

        log_warning "CALICO_VERSION unset or 'latest'; using ${CALICO_VERSION}"

    fi


    if [[ "${CALICO_VERSION}" != v* ]]
    then

        CALICO_VERSION="v${CALICO_VERSION}"

    fi


    CALICO_MANIFEST_URL="https://raw.githubusercontent.com/projectcalico/calico/${CALICO_VERSION}/manifests/calico.yaml"


    export CALICO_VERSION CALICO_MANIFEST_URL

}



###############################################################################
# Download Calico Manifest
###############################################################################

download_calico_manifest() {


    log_step "Downloading Calico manifest (${CALICO_VERSION})"


    mkdir -p /etc/kubernetes/addons


    curl -fsSL \
        "${CALICO_MANIFEST_URL}" \
        -o /etc/kubernetes/addons/calico.yaml



    log_success "Calico manifest downloaded"

}



###############################################################################
# Configure Calico CIDR
###############################################################################

configure_calico_cidr() {


    log_step "Configuring Calico Pod CIDR (${POD_NETWORK_CIDR})"


    if grep -q "192.168.0.0/16" /etc/kubernetes/addons/calico.yaml
    then

        sed -i \
            "s#192.168.0.0/16#${POD_NETWORK_CIDR}#g" \
            /etc/kubernetes/addons/calico.yaml

    elif grep -Eq 'CALICO_IPV4POOL_CIDR' /etc/kubernetes/addons/calico.yaml
    then

        # Fallback: rewrite any existing quoted CIDR next to the env name.
        awk -v cidr="${POD_NETWORK_CIDR}" '
            /name:[[:space:]]*CALICO_IPV4POOL_CIDR/ { hit=1 }
            hit && /value:/ {
                sub(/value:[[:space:]]*"[^"]*"/, "value: \"" cidr "\"")
                hit=0
            }
            { print }
        ' /etc/kubernetes/addons/calico.yaml > /etc/kubernetes/addons/calico.yaml.tmp

        mv /etc/kubernetes/addons/calico.yaml.tmp /etc/kubernetes/addons/calico.yaml

    else

        log_error "Unable to locate CALICO_IPV4POOL_CIDR in Calico manifest."
        exit 1

    fi



    log_success "Calico CIDR configured"

}



###############################################################################
# Install Calico
###############################################################################

install_calico() {


    log_step "Installing Calico CNI"


    kubectl apply \
        -f /etc/kubernetes/addons/calico.yaml



    log_success "Calico installed"

}



###############################################################################
# Wait For Calico
###############################################################################

wait_for_calico() {


    log_step "Waiting for Calico pods"


    TIMEOUT=300

    ELAPSED=0



    while true
    do

        READY=$(kubectl \
        -n kube-system \
        get pods \
        -l k8s-app=calico-node \
        -o jsonpath='{.items[*].status.containerStatuses[*].ready}' \
        2>/dev/null || true)



        if [[ "${READY}" != "" ]] && \
           [[ "${READY}" != *false* ]]
        then

            log_success "Calico pods are ready"

            break

        fi



        sleep 10


        ELAPSED=$((ELAPSED+10))


        if (( ELAPSED >= TIMEOUT ))
        then

            log_error "Calico did not become ready."

            kubectl -n kube-system get pods


            exit 1

        fi


    done

}



###############################################################################
# Validate Cluster
###############################################################################

validate_nodes() {


    log_step "Checking Kubernetes node status"


    kubectl get nodes



    STATUS=$(kubectl \
        get nodes \
        -o jsonpath='{.items[0].status.conditions[?(@.type=="Ready")].status}')



    if [[ "${STATUS}" == "True" ]]
    then

        log_success "Control plane node is Ready"

    else

        log_error "Node is not Ready"

        exit 1

    fi

}



###############################################################################
# Main
###############################################################################

install_calico_addon() {


    print_banner "Installing Calico CNI"


    resolve_calico_version


    download_calico_manifest


    configure_calico_cidr


    install_calico


    wait_for_calico


    validate_nodes



    log_success "Calico installation completed"

}
