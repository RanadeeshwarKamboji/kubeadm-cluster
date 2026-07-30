#!/usr/bin/env bash

###############################################################################
#
# reset.sh
#
# Kubernetes Node Reset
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


###############################################################################
# Initialization
###############################################################################

require_root

enable_error_trap

start_log



###############################################################################
# Confirm
###############################################################################

confirm_reset() {


    echo

    print_warning \
    "This will remove Kubernetes configuration from this node."

    echo


    if ! confirm "Continue?"
    then

        log_info "Reset cancelled."

        exit 0

    fi

}



###############################################################################
# Reset kubeadm
###############################################################################

reset_kubeadm() {


    log_step "Running kubeadm reset"


    if command_exists kubeadm
    then

        kubeadm reset -f

    else

        log_warning "kubeadm not installed."

    fi


}



###############################################################################
# Remove Kubernetes Files
###############################################################################

remove_kubernetes_files() {


    log_step "Removing Kubernetes configuration"


    rm -rf \
        /etc/kubernetes \
        /var/lib/kubelet \
        /var/lib/etcd \
        ~/.kube



    log_success "Kubernetes files removed"

}



###############################################################################
# Remove CNI
###############################################################################

remove_cni() {


    log_step "Removing CNI configuration"


    rm -rf \
        /etc/cni/net.d \
        /var/lib/cni



    log_success "CNI configuration removed"

}



###############################################################################
# Clean iptables
###############################################################################

clean_networking() {


    log_step "Cleaning Kubernetes networking rules"


    if command_exists iptables
    then

        # Remove Kubernetes / CNI chains without flushing the entire host firewall.
        for table in filter nat mangle raw
        do

            while read -r chain
            do

                [[ -z "${chain}" ]] && continue

                iptables -t "${table}" -F "${chain}" 2>/dev/null || true
                iptables -t "${table}" -X "${chain}" 2>/dev/null || true

            done < <(iptables -t "${table}" -S 2>/dev/null | awk '/^-N (KUBE-|CALI-|CNI-)/ {print $2}')

        done

    fi


    if command_exists ip6tables
    then

        for table in filter nat mangle raw
        do

            while read -r chain
            do

                [[ -z "${chain}" ]] && continue

                ip6tables -t "${table}" -F "${chain}" 2>/dev/null || true
                ip6tables -t "${table}" -X "${chain}" 2>/dev/null || true

            done < <(ip6tables -t "${table}" -S 2>/dev/null | awk '/^-N (KUBE-|CALI-|CNI-)/ {print $2}')

        done

    fi



    log_success "Kubernetes network rules cleaned"

}



###############################################################################
# Restart Runtime
###############################################################################

restart_runtime() {


    log_step "Restarting container runtime"


    if systemctl list-unit-files | grep -q containerd
    then

        systemctl restart containerd

        log_success "containerd restarted"

    fi

}



###############################################################################
# Remove Generated Output
###############################################################################

remove_output() {


    if [[ -d "${BASE_DIR}/output" ]]
    then

        rm -rf "${BASE_DIR}/output"

        log_success "Installer output removed"

    fi

}



###############################################################################
# Main
###############################################################################

main() {


    print_banner "Kubernetes Reset"


    confirm_reset


    reset_kubeadm


    remove_kubernetes_files


    remove_cni


    clean_networking


    restart_runtime


    remove_output



    finish_log


    log_success "Node reset completed"

}


main "$@"