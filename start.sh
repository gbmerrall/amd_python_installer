#!/bin/env bash

# Default ROCm version
DOCKER_ROCM_VERSION="6.4.3"

detect_gpus() {
    print_section "Detecting GPUs"

    # Check if ROCm is installed
    if ! command -v rocminfo &> /dev/null; then
        print_error "ROCm is not installed. Please install ROCm first."
        return 1
    fi

    # Get GPU count
    gpu_count=$(rocminfo | grep -Po '(?s:^.*?Uuid:\s*GPU-XX)' | wc -l)

    if [ "$gpu_count" -eq 0 ]; then
        print_error "No AMD GPUs detected"
        return 1
    fi

    print_step "Detected $gpu_count AMD GPU(s)"

    # List AMD GPUs
    print_step "AMD GPUs:"
    rocminfo | grep -B 1 -A 1 -P 'Uuid:\s*GPU-XX' | awk '
        /^\s*Name:/ {
            sub(/^\s*Name:\s*/, "")
            sub(/\s*$/, "")
            arch = $0
        }
        /^\s*Marketing Name:/ {
            sub(/^\s*Marketing Name:\s*/, "")
            sub(/\s*$/, "")
            print "  - " $0 " (" arch ")"
        }
    '

    print_success "GPUs detected successfully"
    return 0
}

print_section() {
    echo "=================================="
    echo "  $1"
    echo "=================================="
}

print_step() {
    echo "→ $1"
}

print_error() {
    echo "❌ Error: $1"
}

print_success() {
    echo "✅ $1"
}

show_rocm_version_menu() {
    echo ""
    print_section "ROCm Version Selection"
    echo "Select ROCm version:"
    echo "1) 6.4.3"
    echo "2) 7.0"
    echo ""

    while true; do
        read -p "Select ROCm version [1-2]: " rocm_choice
        case $rocm_choice in
            1)
                DOCKER_ROCM_VERSION="6.4.3"
                print_success "ROCm version set to 6.4.3"
                break
                ;;
            2)
                DOCKER_ROCM_VERSION="7.0"
                print_success "ROCm version set to 7.0"
                break
                ;;
            *)
                echo "Invalid option. Please select 1-2."
                ;;
        esac
    done
}

show_pytorch_menu() {
    echo ""
    print_section "PyTorch Installation Options"
    echo "1) Install from wheels (faster)"
    echo "2) Install from source (slower, optimized)"
    echo "3) Back to main menu"
    echo ""

    while true; do
        read -p "Select an option [1-3]: " pytorch_choice
        case $pytorch_choice in
            1)
                echo "Installing PyTorch from wheels..."
                ./install_pytorch.sh wheels "$DOCKER_ROCM_VERSION"
                break
                ;;
            2)
                echo "Compiling PyTorch from source..."
                ./install_pytorch.sh source "$DOCKER_ROCM_VERSION"
                break
                ;;
            3)
                break
                ;;
            *)
                echo "Invalid option. Please select 1-3."
                ;;
        esac
    done
}

show_main_menu() {
    echo ""
    print_section "AMD ROCm ML Stack Installer"
    echo "1) Change ROCm version (current $DOCKER_ROCM_VERSION)"
    echo "2) Detect GPUs"
    echo "3) Install PyTorch"
    echo "4) Install basic packages"
    echo "5) Install additional packages"
    echo "6) Environment/shell setup"
    echo "7) Exit"
    echo ""
}

main() {
    while true; do
        show_main_menu
        read -p "Select an option [1-7]: " choice

        case $choice in
            1)
                show_rocm_version_menu
                ;;
            2)
                detect_gpus
                ;;
            3)
                show_pytorch_menu
                ;;
            4)
                echo "Installing basic packages..."
                ./install_packages.sh basic "$DOCKER_ROCM_VERSION"
                ;;
            5)
                echo "Installing additional packages..."
                ./install_packages.sh additional "$DOCKER_ROCM_VERSION"
                ;;
            6)
                echo "Installing environment..."
                ./setup_environment.sh
                ;;
            7)
                echo ""
                print_section "Installation Complete"
                echo "To ensure all environment changes take effect, please either:"
                echo "1) Log out and log back in, OR"
                echo "2) Run: source ~/.bashrc"
                echo ""
                exit 0
                ;;
            *)
                echo "Invalid option. Please select 1-7."
                ;;
        esac

        echo ""
        read -p "Press Enter to continue..."
    done
}

# Start the main menu
main
