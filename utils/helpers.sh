#!/usr/bin/env bash

###############################################################################
#
# helpers.sh
#
# Common Helper Functions
#
###############################################################################

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

###############################################################################
# Step Logger
###############################################################################

log_step() {

    print_step "$1"

    log INFO "STEP: $1"

}

###############################################################################
# Command Exists
###############################################################################

command_exists() {

    command -v "$1" >/dev/null 2>&1

}

###############################################################################
# Verify Required Commands
###############################################################################

require_commands() {

    local missing=0

    for cmd in "$@"
    do

        if ! command_exists "$cmd"
        then
            log_error "Missing required command: ${cmd}"
            missing=1
        fi

    done

    if [[ $missing -eq 1 ]]
    then
        exit 1
    fi

}

###############################################################################
# File Exists
###############################################################################

require_file() {

    local file="$1"

    if [[ ! -f "$file" ]]
    then
        log_error "Required file not found: ${file}"
        exit 1
    fi

}

###############################################################################
# Directory Exists
###############################################################################

ensure_directory() {

    local dir="$1"

    mkdir -p "$dir"

}

###############################################################################
# Backup File
###############################################################################

backup_file() {

    local file="$1"

    if [[ -f "$file" ]]
    then

        cp "$file" "${file}.bak.$(date +%s)"

        log_info "Backup created for ${file}"

    fi

}

###############################################################################
# Download File
###############################################################################

download_file() {

    local url="$1"
    local output="$2"

    retry curl -fsSL "$url" -o "$output"

}

###############################################################################
# Wait for Command
###############################################################################

wait_for_command() {

    local cmd="$1"

    local timeout="${2:-120}"

    local elapsed=0

    until eval "$cmd"
    do

        sleep 5

        elapsed=$((elapsed + 5))

        if (( elapsed >= timeout ))
        then
            log_error "Timeout waiting for command."
            return 1
        fi

    done

}

###############################################################################
# Package Installed?
###############################################################################

package_installed() {

    dpkg -s "$1" >/dev/null 2>&1

}

###############################################################################
# Install Package
###############################################################################

install_package() {

    local package="$1"

    if package_installed "$package"
    then
        log_info "${package} already installed."
        return
    fi

    retry apt-get install -y "$package"

}

###############################################################################
# Service Exists
###############################################################################

service_exists() {

    systemctl list-unit-files | grep -q "^$1.service"

}

###############################################################################
# Enable Service
###############################################################################

enable_service() {

    local svc="$1"

    if service_exists "$svc"
    then

        systemctl enable "$svc"

        systemctl restart "$svc"

        log_success "${svc} enabled."

    else

        log_warning "${svc} not installed."

    fi

}

###############################################################################
# Verify Port
###############################################################################

port_open() {

    local port="$1"

    ss -tln | grep -q ":${port} "

}

###############################################################################
# Wait for Port
###############################################################################

wait_for_port() {

    local port="$1"

    local timeout="${2:-120}"

    local elapsed=0

    until port_open "$port"
    do

        sleep 2

        elapsed=$((elapsed + 2))

        if (( elapsed >= timeout ))
        then
            log_error "Port ${port} did not become available."
            return 1
        fi

    done

}

###############################################################################
# Enable Systemd Service
###############################################################################

restart_service() {

    local svc="$1"

    systemctl daemon-reload

    systemctl enable "$svc"

    systemctl restart "$svc"

}

###############################################################################
# Kubernetes Version Helper
###############################################################################

kubernetes_major_minor() {

    echo "${KUBERNETES_VERSION}" | cut -d'.' -f1,2

}

###############################################################################
# Detect Ubuntu Version
###############################################################################

ubuntu_version() {

    . /etc/os-release

    echo "${VERSION_ID}"

}

###############################################################################
# Detect Architecture
###############################################################################

architecture() {

    dpkg --print-architecture

}

###############################################################################
# Print Summary
###############################################################################

print_summary() {

    echo

    print_banner "Configuration Summary"

    echo "Cluster Name        : ${CLUSTER_NAME}"
    echo "Kubernetes Version  : ${KUBERNETES_VERSION}"
    echo "Container Runtime   : ${CONTAINER_RUNTIME}"
    echo "Control Plane IP    : ${CONTROL_PLANE_IP}"
    echo "Pod CIDR            : ${POD_NETWORK_CIDR}"
    echo "Service CIDR        : ${SERVICE_CIDR}"
    echo "CNI                 : ${CNI_PLUGIN}"

    echo

}

###############################################################################
# Confirmation
###############################################################################

confirm() {

    local answer

    read -rp "$1 [y/N]: " answer

    [[ "$answer" =~ ^[Yy]$ ]]

}

###############################################################################
# End
###############################################################################