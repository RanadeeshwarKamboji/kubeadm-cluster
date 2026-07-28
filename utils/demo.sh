source utils/colors.sh

print_banner "Kubernetes Installer"

print_step "Installing containerd"

print_info "Downloading packages"

print_success "containerd installed successfully"

print_warning "Swap is enabled"

print_error "Unable to reach repository"

die "Installation aborted."