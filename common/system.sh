#!/usr/bin/env bash

###############################################################################
#
# common/system.sh
#
# OS and Kernel Configuration
#
###############################################################################

set -Eeuo pipefail


###############################################################################
# Update OS
###############################################################################

update_system() {

    log_step "Updating operating system packages"

    retry apt-get update

    retry apt-get upgrade -y

    log_success "System updated"

}


###############################################################################
# Install Utilities
###############################################################################

install_utilities() {

    if [[ "${INSTALL_UTILITIES}" != "true" ]]; then
        return
    fi


    log_step "Installing utility packages"


    retry apt-get install -y \
        "${UTILITY_PACKAGES[@]}"


    log_success "Utilities installed"

}


###############################################################################
# Configure Timezone
###############################################################################

configure_timezone() {

    if [[ "${SET_TIMEZONE}" != "true" ]]; then
        return
    fi


    log_step "Setting timezone"

    timedatectl set-timezone "${TIMEZONE}"


    log_success "Timezone configured"

}


###############################################################################
# Disable Swap
###############################################################################

disable_swap() {


    if [[ "${DISABLE_SWAP}" != "true" ]]; then
        return
    fi


    log_step "Disabling swap"


    swapoff -a


    sed -ri '/\sswap\s/s/^#?/#/' /etc/fstab


    log_success "Swap disabled"

}


###############################################################################
# Kernel Modules
###############################################################################

configure_kernel_modules() {


    log_step "Loading Kubernetes kernel modules"


cat >/etc/modules-load.d/kubernetes.conf <<EOF
overlay
br_netfilter
EOF


    modprobe overlay

    modprobe br_netfilter


    log_success "Kernel modules loaded"

}


###############################################################################
# Sysctl Configuration
###############################################################################

configure_sysctl() {


    log_step "Configuring Kubernetes networking"


cat >/etc/sysctl.d/99-kubernetes.conf <<EOF
net.bridge.bridge-nf-call-ip6tables=1
net.bridge.bridge-nf-call-iptables=1
net.ipv4.ip_forward=1
EOF


    sysctl --system >/dev/null


    log_success "Sysctl configured"

}


###############################################################################
# Main
###############################################################################

prepare_system() {


    update_system

    install_utilities

    configure_timezone

    disable_swap

    configure_kernel_modules

    configure_sysctl


    log_success "System preparation completed"

}