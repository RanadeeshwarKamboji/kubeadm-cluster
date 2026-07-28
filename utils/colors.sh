#!/usr/bin/env bash

###############################################################################
# colors.sh
#
# ANSI Color Definitions
#
# Source this file in any script:
#
# source utils/colors.sh
#
###############################################################################

# Reset
RESET="\033[0m"

# Regular Colors
BLACK="\033[0;30m"
RED="\033[0;31m"
GREEN="\033[0;32m"
YELLOW="\033[0;33m"
BLUE="\033[0;34m"
PURPLE="\033[0;35m"
CYAN="\033[0;36m"
WHITE="\033[0;37m"

# Bold Colors
BOLD_BLACK="\033[1;30m"
BOLD_RED="\033[1;31m"
BOLD_GREEN="\033[1;32m"
BOLD_YELLOW="\033[1;33m"
BOLD_BLUE="\033[1;34m"
BOLD_PURPLE="\033[1;35m"
BOLD_CYAN="\033[1;36m"
BOLD_WHITE="\033[1;37m"

# Underline
UNDERLINE="\033[4m"

# Background Colors
BG_RED="\033[41m"
BG_GREEN="\033[42m"
BG_YELLOW="\033[43m"
BG_BLUE="\033[44m"

###############################################################################
# Icons
###############################################################################

INFO_ICON="[INFO]"
SUCCESS_ICON="[ OK ]"
WARNING_ICON="[WARN]"
ERROR_ICON="[FAIL]"
STEP_ICON="[STEP]"

###############################################################################
# Print Functions
###############################################################################

print_line() {
    printf '%*s\n' "${COLUMNS:-80}" '' | tr ' ' '-'
}

print_banner() {

    echo

    print_line

    echo -e "${BOLD_CYAN}$1${RESET}"

    print_line

}

print_info() {

    echo -e "${BLUE}${INFO_ICON}${RESET} $1"

}

print_success() {

    echo -e "${GREEN}${SUCCESS_ICON}${RESET} $1"

}

print_warning() {

    echo -e "${YELLOW}${WARNING_ICON}${RESET} $1"

}

print_error() {

    echo -e "${RED}${ERROR_ICON}${RESET} $1"

}

print_step() {

    echo

    echo -e "${BOLD_PURPLE}${STEP_ICON} $1${RESET}"

}

###############################################################################
# Exit Helpers
###############################################################################

die() {

    print_error "$1"

    exit 1

}

###############################################################################
# Progress Helper
###############################################################################

spinner() {

    local pid=$!
    local delay=0.10
    local spin='|/-\'

    while ps -p "$pid" >/dev/null 2>&1
    do
        for i in $(seq 0 3)
        do
            printf "\r${CYAN}[%c]${RESET} " "${spin:$i:1}"
            sleep $delay
        done
    done

    printf "\r"
}

###############################################################################
# End
###############################################################################