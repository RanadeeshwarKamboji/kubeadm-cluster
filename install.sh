#!/usr/bin/env bash

###############################################################################
#
# install.sh
#
# Kubernetes Cluster Installer Entry Point
#
###############################################################################

set -Eeuo pipefail


###############################################################################
# Paths
###############################################################################

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"


###############################################################################
# Load Configuration
###############################################################################

source "${BASE_DIR}/config.env"

source "${BASE_DIR}/utils/colors.sh"
source "${BASE_DIR}/utils/logging.sh"


###############################################################################
# Usage
###############################################################################

usage() {

cat <<EOF

Kubernetes kubeadm Installer

Usage:

  ./install.sh --role <role>


Roles:

  control-plane
        Install first Kubernetes control plane node


  worker
        Join a worker node


  reset
        Remove Kubernetes installation


Examples:

  ./install.sh --role control-plane

  ./install.sh --role worker

  ./install.sh --role reset


EOF

exit 1

}



###############################################################################
# Argument Parsing
###############################################################################

ROLE=""


while [[ $# -gt 0 ]]
do

    case "$1" in

        --role)

            ROLE="$2"

            shift 2

            ;;


        -h|--help)

            usage

            ;;


        *)

            echo "Unknown option: $1"

            usage

            ;;

    esac

done



###############################################################################
# Validate Arguments
###############################################################################

if [[ -z "${ROLE}" ]]
then

    usage

fi



###############################################################################
# Execute Role
###############################################################################

case "${ROLE}" in


control-plane)


    print_banner \
    "Starting Kubernetes Control Plane Installation"


    exec \
    "${BASE_DIR}/scripts/control-plane.sh"


    ;;



worker)


    print_banner \
    "Starting Kubernetes Worker Installation"


    exec \
    "${BASE_DIR}/scripts/worker.sh"


    ;;



reset)


    print_banner \
    "Resetting Kubernetes Node"


    exec \
    "${BASE_DIR}/scripts/reset.sh"


    ;;



*)


    echo

    print_error "Unknown role: ${ROLE}"

    usage


    ;;

esac