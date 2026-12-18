#!/usr/bin/env bash

###############################################################################
#
# worker.sh
#
# Kubernetes Worker Node Bootstrap
#
###############################################################################

set -Eeuo pipefail


###############################################################################
# Paths
###############################################################################

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"


###############################################################################
# Load Configuration
###############################################################################

source "${BASE_DIR}/config.env"


source "${BASE_DIR}/utils/colors.sh"
source "${BASE_DIR}/utils/logging.sh"
source "${BASE_DIR}/utils/helpers.sh"
source "${BASE_DIR}/utils/validation.sh"


source "${BASE_DIR}/common/system.sh"
source "${BASE_DIR}/common/containerd.sh"
source "${BASE_DIR}/common/kubernetes.sh"



###############################################################################
# Initialization
###############################################################################

require_root

enable_error_trap

start_log



###############################################################################
# Resolve Join Script Path
###############################################################################

resolve_join_script() {


    local candidates=(
        "${BASE_DIR}/join-worker.sh"
        "${BASE_DIR}/output/join-worker.sh"
        "./join-worker.sh"
        "./output/join-worker.sh"
    )


    for candidate in "${candidates[@]}"
    do

        if [[ -f "${candidate}" ]]
        then

            JOIN_SCRIPT="$(cd "$(dirname "${candidate}")" && pwd)/$(basename "${candidate}")"
            export JOIN_SCRIPT
            return 0

        fi

    done


    return 1

}



###############################################################################
# Join Command Validation
###############################################################################

validate_join_script() {


    if ! resolve_join_script
    then

        log_error "join-worker.sh not found."

        echo

        echo "Copy the generated join script from the control plane into this repository:"
        echo
        echo "  scp user@control-plane:/path/to/kubeadm-cluster/output/join-worker.sh ${BASE_DIR}/"
        echo
        echo "Accepted locations:"
        echo "  ${BASE_DIR}/join-worker.sh"
        echo "  ${BASE_DIR}/output/join-worker.sh"

        exit 1

    fi


    log_success "Found join script: ${JOIN_SCRIPT}"


}



###############################################################################
# Execute Join
###############################################################################

join_cluster() {


    log_step "Joining Kubernetes cluster"



    if [[ -f /etc/kubernetes/kubelet.conf ]]
    then

        log_warning "Node already joined."

        return

    fi



    chmod +x "${JOIN_SCRIPT}"


    "${JOIN_SCRIPT}"



    log_success "Worker joined successfully"


}



###############################################################################
# Validate Worker
###############################################################################

validate_worker() {


    log_step "Validating worker node"


    systemctl status kubelet --no-pager



    if [[ -f /etc/kubernetes/kubelet.conf ]]
    then

        log_success "Worker kubelet configuration exists"

    else

        log_error "Worker registration failed"

        exit 1

    fi


}



###############################################################################
# Main
###############################################################################

main() {


    print_banner "Kubernetes Worker Installation"



    INSTALLER_ROLE="worker"


    run_validations


    prepare_system


    setup_containerd


    setup_kubernetes


    validate_join_script


    join_cluster


    validate_worker



    finish_log



    log_success "Worker node installation completed"


}



main "$@"
