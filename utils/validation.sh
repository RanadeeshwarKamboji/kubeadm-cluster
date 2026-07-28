#!/usr/bin/env bash

###############################################################################
#
# validation.sh
#
# System Validation
#
###############################################################################

###############################################################################
# Root Validation
###############################################################################

validate_root() {

    if [[ "${EUID}" -ne 0 ]]; then
        log_error "This installer must be run as root."
        exit 1
    fi

}

###############################################################################
# Operating System
###############################################################################

validate_os() {

    log_step "Validating Operating System"

    if [[ ! -f /etc/os-release ]]; then
        log_error "Unable to determine operating system."
        exit 1
    fi

    source /etc/os-release

    if [[ "${ID}" != "ubuntu" ]]; then
        log_error "Only Ubuntu is currently supported."
        exit 1
    fi

    case "${VERSION_ID}" in
        "22.04"|"24.04")
            log_success "Ubuntu ${VERSION_ID} detected."
            ;;
        *)
            log_error "Unsupported Ubuntu version: ${VERSION_ID}"
            exit 1
            ;;
    esac

}

###############################################################################
# Architecture
###############################################################################

validate_architecture() {

    log_step "Checking CPU Architecture"

    ARCH="$(dpkg --print-architecture)"

    case "${ARCH}" in
        amd64|arm64)
            log_success "Architecture: ${ARCH}"
            ;;
        *)
            log_error "Unsupported architecture: ${ARCH}"
            exit 1
            ;;
    esac

}

###############################################################################
# CPU
###############################################################################

validate_cpu() {

    log_step "Checking CPU"

    CPU_COUNT=$(nproc)

    if (( CPU_COUNT < 2 )); then
        log_error "Minimum 2 CPU cores required."
        exit 1
    fi

    log_success "CPU Cores : ${CPU_COUNT}"

}

###############################################################################
# Memory
###############################################################################

validate_memory() {

    log_step "Checking Memory"

    MEM_MB=$(free -m | awk '/^Mem:/ {print $2}')

    local min_mb=1700
    local role="${INSTALLER_ROLE:-unknown}"

    if [[ "${role}" == "control-plane" ]]; then
        min_mb=3500
    fi

    if (( MEM_MB < min_mb )); then
        if [[ "${STRICT_VALIDATION:-true}" == "true" ]]; then
            log_error "Minimum $((min_mb / 1000))GB RAM required for role '${role}' (found ${MEM_MB} MB)."
            exit 1
        fi

        log_warning "Memory below recommended minimum for role '${role}' (${MEM_MB} MB)."
        return
    fi

    log_success "Memory : ${MEM_MB} MB"

}

###############################################################################
# Disk
###############################################################################

validate_disk() {

    log_step "Checking Disk Space"

    AVAILABLE=$(df / --output=avail | tail -1)

    AVAILABLE_GB=$((AVAILABLE / 1024 / 1024))

    if (( AVAILABLE_GB < 20 )); then
        log_error "Minimum 20GB free disk required."
        exit 1
    fi

    log_success "Free Disk : ${AVAILABLE_GB} GB"

}

###############################################################################
# Internet Connectivity
###############################################################################

validate_internet() {

    log_step "Checking Required HTTPS Endpoints"

    local endpoints=(
        "Docker repository|https://download.docker.com/linux/ubuntu/gpg|download.docker.com"
        "Kubernetes repository|https://pkgs.k8s.io/core:/stable:/v${KUBERNETES_VERSION}/deb/Release.key|pkgs.k8s.io"
        "Kubernetes registry|https://registry.k8s.io/v2/|registry.k8s.io"
        "GitHub releases|https://github.com/|github.com"
    )

    if [[ "${INSTALLER_ROLE:-unknown}" == "control-plane" ]]; then
        endpoints+=(
            "Calico manifests|https://raw.githubusercontent.com/projectcalico/calico/${CALICO_VERSION}/manifests/calico.yaml|raw.githubusercontent.com"
        )
    fi

    local endpoint
    local label
    local url
    local host
    local failed=0

    for endpoint in "${endpoints[@]}"; do
        IFS='|' read -r label url host <<< "${endpoint}"

        if command -v curl >/dev/null 2>&1; then
            if curl --fail --silent --show-error \
                --connect-timeout 5 --max-time 15 \
                --output /dev/null "${url}"; then
                log_success "${label} reachable (${host}:443)."
            else
                log_error "${label} unreachable (${host}:443)."
                failed=1
            fi
        elif timeout 10 bash -c "exec 3<>/dev/tcp/${host}/443" \
            >/dev/null 2>&1; then
            log_success "${label} reachable (${host}:443)."
        else
            log_error "${label} unreachable (${host}:443)."
            failed=1
        fi
    done

    if (( failed != 0 )); then
        log_error "One or more required download endpoints are unavailable."
        exit 1
    fi

    log_success "Required HTTPS connectivity verified."

}

###############################################################################
# DNS Resolution
###############################################################################

validate_dns() {

    log_step "Checking DNS"

    if getent hosts registry.k8s.io >/dev/null 2>&1; then
        log_success "DNS resolution successful."
    else
        log_error "DNS resolution failed."
        exit 1
    fi

}

###############################################################################
# Time Sync
###############################################################################

validate_timesync() {

    log_step "Checking Time Synchronization"

    if systemctl is-active --quiet systemd-timesyncd; then
        log_success "systemd-timesyncd is active."
    else
        log_warning "Time synchronization service not active."
    fi

}

###############################################################################
# Swap
###############################################################################

validate_swap() {

    log_step "Checking Swap"

    if swapon --summary | grep -q .; then

        if [[ "${DISABLE_SWAP}" == "true" ]]; then

            log_warning "Swap enabled (will be disabled during installation)."

        else

            log_error "Swap is enabled."

            exit 1

        fi

    else

        log_success "Swap already disabled."

    fi

}

###############################################################################
# Existing Kubernetes
###############################################################################

validate_existing_cluster() {

    log_step "Checking Existing Kubernetes Installation"

    if command -v kubeadm >/dev/null 2>&1; then
        log_warning "kubeadm already installed."
    fi

    if [[ -f /etc/kubernetes/admin.conf ]]; then

        log_error "Existing Kubernetes cluster detected."

        log_error "Run: sudo ./install.sh --role reset"

        exit 1

    fi

}

###############################################################################
# Container Runtime
###############################################################################

validate_container_runtime() {

    log_step "Checking Container Runtime"

    if systemctl is-active --quiet containerd; then

        log_success "containerd detected."

    else

        log_info "containerd will be installed."

    fi

}

###############################################################################
# Required Ports
###############################################################################

validate_ports() {

    log_step "Checking Required Ports"

    local role="${INSTALLER_ROLE:-unknown}"

    if [[ "${role}" == "worker" ]]; then
        PORTS=(
            10250
        )
    else
        PORTS=(
            6443
            2379
            2380
            10250
            10257
            10259
        )
    fi

    for port in "${PORTS[@]}"
    do

        if ss -lnt | awk '{print $4}' | grep -q ":${port}$"; then

            log_warning "Port ${port} already in use."

        fi

    done

    log_success "Port validation completed for role '${role}'."

}

###############################################################################
# Kernel Modules
###############################################################################

validate_kernel_modules() {

    log_step "Checking Kernel Modules"

    for module in "${KERNEL_MODULES[@]}"
    do

        if lsmod | grep -q "^${module}"; then

            log_success "${module} loaded."

        else

            log_warning "${module} not loaded."

        fi

    done

}

###############################################################################
# Sysctl
###############################################################################

validate_sysctl() {

    log_step "Checking sysctl"

    for entry in "${SYSCTL_PARAMETERS[@]}"
    do

        KEY="${entry%%=*}"

        VALUE="${entry##*=}"

        CURRENT=$(sysctl -n "${KEY}" 2>/dev/null || echo "undefined")

        if [[ "${CURRENT}" == "${VALUE}" ]]; then

            log_success "${KEY}=${VALUE}"

        else

            log_warning "${KEY}=${CURRENT}"

        fi

    done

}

###############################################################################
# Validation Summary
###############################################################################

run_validations() {

    print_banner "System Validation"

    validate_root
    validate_os
    validate_architecture
    validate_cpu
    validate_memory
    validate_disk
    validate_internet
    validate_dns
    validate_timesync
    validate_swap
    validate_existing_cluster
    validate_container_runtime
    validate_kernel_modules
    validate_sysctl
    validate_ports

    echo

    log_success "All validation checks completed."

}