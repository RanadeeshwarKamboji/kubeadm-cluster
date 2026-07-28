#!/usr/bin/env bash

###############################################################################
#
# logging.sh
#
# Logging and Error Handling
#
###############################################################################

set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${SCRIPT_DIR}/colors.sh"

###############################################################################
# Configuration
###############################################################################

# config.env should already be sourced by the calling script.
# Fall back to sane defaults if it is not.

LOG_FILE="${LOG_FILE:-/var/log/kubeadm-installer.log}"
VERBOSE="${VERBOSE:-true}"

###############################################################################
# Timestamp
###############################################################################

timestamp() {
    date +"%Y-%m-%d %H:%M:%S"
}

###############################################################################
# Internal Logger
###############################################################################

log() {

    local level="$1"
    shift

    local message="$*"

    printf "[%s] [%s] %s\n" \
        "$(timestamp)" \
        "$level" \
        "$message" \
        >> "${LOG_FILE}"

}

###############################################################################
# Console + Log
###############################################################################

log_info() {

    print_info "$*"

    log INFO "$*"

}

log_success() {

    print_success "$*"

    log SUCCESS "$*"

}

log_warning() {

    print_warning "$*"

    log WARNING "$*"

}

log_error() {

    print_error "$*"

    log ERROR "$*"

}

###############################################################################
# Verbose Logger
###############################################################################

log_debug() {

    if [[ "${VERBOSE}" == "true" ]]; then

        echo -e "${CYAN}[DEBUG]${RESET} $*"

    fi

    log DEBUG "$*"

}

###############################################################################
# Separator
###############################################################################

log_separator() {

    echo "------------------------------------------------------------" \
        >> "${LOG_FILE}"

}

###############################################################################
# Command Executor
###############################################################################

run_cmd() {

    local cmd="$*"

    log_debug "Executing: ${cmd}"

    eval "${cmd}"

}

###############################################################################
# Retry Wrapper
###############################################################################

retry() {

    local attempts="${MAX_RETRIES:-5}"

    local delay="${RETRY_INTERVAL:-5}"

    local count=1

    until "$@"
    do

        if (( count >= attempts ))
        then

            log_error "Command failed after ${attempts} attempts."

            return 1

        fi

        log_warning "Attempt ${count}/${attempts} failed."

        log_info "Retrying in ${delay} seconds..."

        sleep "${delay}"

        ((count++))

    done

}

###############################################################################
# Error Trap
###############################################################################

error_handler() {

    local exit_code=$?

    local line=$1

    local command="$2"

    log_error "Command failed."

    log_error "Line      : ${line}"

    log_error "Command   : ${command}"

    log_error "Exit Code : ${exit_code}"

    exit "${exit_code}"

}

###############################################################################
# Enable Error Trap
###############################################################################

enable_error_trap() {

    trap 'error_handler ${LINENO} "${BASH_COMMAND}"' ERR

}

###############################################################################
# Root Check
###############################################################################

require_root() {

    if [[ $EUID -ne 0 ]]
    then

        log_error "Please run this script as root."

        exit 1

    fi

}

###############################################################################
# Start Log
###############################################################################

start_log() {

    mkdir -p "$(dirname "${LOG_FILE}")"

    touch "${LOG_FILE}"

    log_separator

    log INFO "Installer Started"

    log INFO "Hostname: $(hostname)"

    log INFO "User: $(whoami)"

    log INFO "Kernel: $(uname -r)"

}

###############################################################################
# Finish Log
###############################################################################

finish_log() {

    log INFO "Installer Finished"

    log_separator

}