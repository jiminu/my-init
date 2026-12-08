#!/usr/bin/env bash
# ==============================================================================
# my-init - macos/bootstrap.sh
# Automated setup script for macOS
# ==============================================================================

set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]:-}"
IS_LOCAL_CHECKOUT=0
SCRIPT_DIR=""
BREWFILE=""
if [[ -n "${SCRIPT_PATH}" && -f "${SCRIPT_PATH}" ]]; then
    IS_LOCAL_CHECKOUT=1
    SCRIPT_DIR="$(cd "$(dirname "${SCRIPT_PATH}")" && pwd)"
    BREWFILE="${SCRIPT_DIR}/Brewfile"
fi
REPO_RAW_URL="https://raw.githubusercontent.com/jiminu/my-init/main"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

info() {
    printf "${BLUE}[INFO]${NC} %s\n" "$1"
}

success() {
    printf "${GREEN}[OK]${NC} %s\n" "$1"
}

warn() {
    printf "${YELLOW}[WARN]${NC} %s\n" "$1"
}

error() {
    printf "${RED}[ERROR]${NC} %s\n" "$1" >&2
}

TEMP_FILES=()
cleanup() {
    if [[ ${#TEMP_FILES[@]} -gt 0 ]]; then
        local f
        for f in "${TEMP_FILES[@]}"; do
            if [[ -n "${f}" && -f "${f}" ]]; then
                rm -f "${f}"
            fi
        done
    fi
}
trap cleanup EXIT

# 1. macOS check
if [[ "$(uname)" != "Darwin" ]]; then
    error "This script is only intended for macOS."
    exit 1
fi

info "Starting my-init macOS setup..."

# 2. Xcode Command Line Tools
if ! xcode-select -p &>/dev/null; then
    info "Installing Xcode Command Line Tools..."
    xcode-select --install
    echo "Xcode Command Line Tools dialog prompted. Press Enter after installation completes."
    read -r
else
    success "Xcode Command Line Tools already installed."
fi

# 3. Homebrew
if ! command -v brew &>/dev/null; then
    info "Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

    # Set PATH for Apple Silicon / Intel
    if [[ -f "/opt/homebrew/bin/brew" ]]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [[ -f "/usr/local/bin/brew" ]]; then
        eval "$(/usr/local/bin/brew shellenv)"
    fi
else
    success "Homebrew already installed."
fi

# Ensure brew is available in current shell session
if ! command -v brew &>/dev/null; then
    if [[ -f "/opt/homebrew/bin/brew" ]]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [[ -f "/usr/local/bin/brew" ]]; then
        eval "$(/usr/local/bin/brew shellenv)"
    fi
fi

info "Updating Homebrew..."
brew update

# 4. Prepare Brewfile (require local in checkout, or download in curl mode)
if [[ "${IS_LOCAL_CHECKOUT}" -eq 1 ]]; then
    if [[ ! -f "${BREWFILE}" ]]; then
        error "Local Brewfile not found: ${BREWFILE}"
        exit 1
    fi
else
    info "Downloading Brewfile from remote repository..."
    TEMP_BREWFILE="$(mktemp -t Brewfile.XXXXXX)"
    TEMP_FILES+=("${TEMP_BREWFILE}")
    curl -fsSL "${REPO_RAW_URL}/macos/Brewfile" -o "${TEMP_BREWFILE}"
    BREWFILE="${TEMP_BREWFILE}"
fi

# 5. Install bundle from Brewfile
info "Installing packages and applications from Brewfile..."
brew bundle --file="${BREWFILE}"
success "Brewfile packages installed successfully!"

# 6. Apply macOS Developer System Defaults
echo ""
read -r -p "Apply macOS developer defaults (Trackpad, Dock, Finder, Keyboard, Battery %, Dark Mode)? [Y/n] " apply_defaults
apply_defaults="${apply_defaults:-Y}"
if [[ "$apply_defaults" =~ ^[Yy]$ ]]; then
    info "Configuring macOS defaults..."

    # Dark Mode
    defaults write NSGlobalDomain AppleInterfaceStyle -string "Dark"

    # Keyboard: Fast key repeat rate
    defaults write NSGlobalDomain KeyRepeat -int 2
    defaults write NSGlobalDomain InitialKeyRepeat -int 15

    # Trackpad: Tap to click
    defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool true
    defaults write com.apple.AppleMultitouchTrackpad Clicking -bool true
    defaults write NSGlobalDomain com.apple.mouse.tapBehavior -int 1

    # Trackpad: Three finger drag
    defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad TrackpadThreeFingerDrag -bool true
    defaults write com.apple.AppleMultitouchTrackpad TrackpadThreeFingerDrag -bool true

    # Dock: Automatically hide and do not show recent applications
    defaults write com.apple.dock autohide -bool true
    defaults write com.apple.dock "show-recents" -bool false

    # Finder: Show all filename extensions
    defaults write NSGlobalDomain AppleShowAllExtensions -bool true

    # Finder: Default search scope to current folder
    defaults write com.apple.finder FXDefaultSearchScope -string "SCev"

    # Finder: Default view style to column view (clmv)
    defaults write com.apple.finder FXPreferredViewStyle -string "clmv"

    # Battery: Show percentage in menu bar
    defaults -currentHost write com.apple.controlcenter BatteryShowPercentage -bool true

    # Restart affected services
    killall Finder Dock ControlCenter 2>/dev/null || true
    success "macOS defaults applied."
fi

# 7. Apply Rex terminal configuration (skip if Rex is not installed)
echo ""
is_rex_installed() {
    local apps_dir="${REX_APPLICATIONS_DIR:-/Applications}"
    if [[ -d "${apps_dir}/Rex.app" ]] || [[ -d "${HOME}/Applications/Rex.app" ]]; then
        return 0
    fi
    if command -v rex >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

if is_rex_installed; then
    read -r -p "Apply Rex terminal configuration? [Y/n] " apply_rex
    apply_rex="${apply_rex:-Y}"
    if [[ "$apply_rex" =~ ^[Yy]$ ]]; then
        if [[ "${IS_LOCAL_CHECKOUT}" -eq 1 ]]; then
            if [[ ! -f "${SCRIPT_DIR}/rex.sh" ]]; then
                error "Local Rex script not found: ${SCRIPT_DIR}/rex.sh"
                exit 1
            fi
            bash "${SCRIPT_DIR}/rex.sh"
        else
            TEMP_REX_SCRIPT="$(mktemp -t rex-setup.XXXXXX)"
            TEMP_FILES+=("${TEMP_REX_SCRIPT}")
            curl -fsSL "${REPO_RAW_URL}/macos/rex.sh" -o "${TEMP_REX_SCRIPT}"
            MY_INIT_REMOTE=1 bash "${TEMP_REX_SCRIPT}"
        fi
    fi
else
    info "Rex is not installed. Skipping Rex configuration."
fi

# 8. Chain Selfishell Installation
echo ""
read -r -p "Install and set up selfishell environment? [Y/n] " install_selfishell
install_selfishell="${install_selfishell:-Y}"
if [[ "$install_selfishell" =~ ^[Yy]$ ]]; then
    info "Installing selfishell CLI and running setup (--setup)..."
    curl -fsSL https://raw.githubusercontent.com/jiminu/selfishell/main/install.sh | bash -s -- --setup
    success "selfishell setup completed."
fi

echo ""
success "=================================================="
success "  my-init macOS setup complete! Enjoy your Mac"
success "=================================================="
