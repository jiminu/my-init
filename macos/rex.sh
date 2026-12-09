#!/usr/bin/env bash
# ==============================================================================
# my-init - macos/rex.sh
# Apply Rex terminal configuration on macOS when Rex is installed.
# ==============================================================================

set -euo pipefail

REPO_RAW_URL="https://raw.githubusercontent.com/jiminu/my-init/main"
REX_DOMAIN="com.superlogical.rex"

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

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

if [[ "$(uname)" != "Darwin" ]]; then
    error "This script is only intended for macOS."
    exit 1
fi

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

if ! is_rex_installed; then
    info "Rex is not installed. Skipping Rex configuration."
    exit 0
fi

TEMP_DIR=""
cleanup() {
    if [[ -n "${TEMP_DIR}" && -d "${TEMP_DIR}" ]]; then
        rm -rf "${TEMP_DIR}"
    fi
}
trap cleanup EXIT

SCRIPT_PATH="${BASH_SOURCE[0]:-}"
IS_REMOTE=0
if [[ "${MY_INIT_REMOTE:-0}" == "1" ]] || [[ -z "${SCRIPT_PATH}" || ! -f "${SCRIPT_PATH}" ]]; then
    IS_REMOTE=1
fi

if [[ "${IS_REMOTE}" -eq 0 ]]; then
    SCRIPT_DIR="$(cd "$(dirname "${SCRIPT_PATH}")" && pwd)"
    REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
    SRC_INIT_LUA="${REPO_ROOT}/config/rex/init.lua"
    SRC_SHORTCUTS="${REPO_ROOT}/config/rex/macos/shortcuts.json"
    if [[ ! -f "${SRC_INIT_LUA}" ]]; then
        error "Local Rex config not found: ${SRC_INIT_LUA}"
        exit 1
    fi
    if [[ ! -f "${SRC_SHORTCUTS}" ]]; then
        error "Local Rex shortcuts config not found: ${SRC_SHORTCUTS}"
        exit 1
    fi
else
    info "Downloading Rex config files from remote repository..."
    TEMP_DIR="$(mktemp -d -t my-init-rex.XXXXXX)"
    SRC_INIT_LUA="${TEMP_DIR}/init.lua"
    SRC_SHORTCUTS="${TEMP_DIR}/shortcuts.json"
    curl -fsSL "${REPO_RAW_URL}/config/rex/init.lua" -o "${SRC_INIT_LUA}"
    curl -fsSL "${REPO_RAW_URL}/config/rex/macos/shortcuts.json" -o "${SRC_SHORTCUTS}"
fi

if command -v rex >/dev/null 2>&1; then
    if ! rex config check "${SRC_INIT_LUA}" >/dev/null; then
        error "Rex config check failed for ${SRC_INIT_LUA}. Aborting without modifying files."
        exit 1
    fi
fi

sync_file() {
    local src="$1"
    local dest="$2"
    local label="$3"

    if [[ -L "${dest}" ]]; then
        local link_target
        link_target="$(readlink "${dest}" 2>/dev/null || true)"
        error "Refusing to overwrite symlink for ${label}: ${dest} -> ${link_target}"
        return 1
    fi

    local dest_dir
    dest_dir="$(dirname "${dest}")"
    mkdir -p "${dest_dir}"

    if [[ -e "${dest}" ]] && cmp -s "${src}" "${dest}"; then
        success "${label} is already up to date (${dest})."
        return 0
    fi

    if [[ -e "${dest}" ]]; then
        local timestamp
        timestamp="$(date +%Y%m%d%H%M%S)"
        local backup_path="${dest}.bak.${timestamp}"
        if [[ -e "${backup_path}" ]]; then
            local suffix=1
            while [[ -e "${backup_path}.${suffix}" ]]; do
                suffix=$((suffix + 1))
            done
            backup_path="${backup_path}.${suffix}"
        fi
        cp -p "${dest}" "${backup_path}"
        info "Backed up existing ${label} to ${backup_path}"
    fi

    local tmp_dest
    tmp_dest="$(mktemp "${dest_dir}/.tmp.XXXXXX")"
    if ! cp "${src}" "${tmp_dest}"; then
        rm -f "${tmp_dest}"
        error "Failed to stage ${label} at ${tmp_dest}"
        return 1
    fi
    if ! mv -f "${tmp_dest}" "${dest}"; then
        rm -f "${tmp_dest}"
        error "Failed to install ${label} to ${dest}"
        return 1
    fi

    success "Applied ${label} to ${dest}"
}

XDG_CFG="${XDG_CONFIG_HOME:-${HOME}/.config}"
DEST_INIT_LUA="${XDG_CFG}/rex/init.lua"
DEST_SHORTCUTS="${HOME}/Library/Application Support/com.superlogical.rex/Shortcuts/shortcuts.json"

sync_file "${SRC_INIT_LUA}" "${DEST_INIT_LUA}" "Rex init.lua"
sync_file "${SRC_SHORTCUTS}" "${DEST_SHORTCUTS}" "Rex shortcuts.json"

if [[ "${REX_SKIP_DEFAULTS:-0}" != "1" ]]; then
    info "Applying portable Rex defaults (${REX_DOMAIN})..."

    # Theme & appearance
    defaults write "${REX_DOMAIN}" Workspace.darkThemeID -string "merino-dark"
    defaults write "${REX_DOMAIN}" Workspace.lightThemeID -string "merino-light"
    defaults write "${REX_DOMAIN}" Workspace.interfaceStyle -string "system"
    defaults write "${REX_DOMAIN}" Workspace.appIcon -string "shell"
    defaults write "${REX_DOMAIN}" Workspace.appIconVisibility -string "dockOnly"
    defaults write "${REX_DOMAIN}" Workspace.paneDensity -string "compact"
    defaults write "${REX_DOMAIN}" Workspace.prefersSampledPaneRim -bool true
    defaults write "${REX_DOMAIN}" Workspace.showsActivePaneBorder -bool true
    defaults write "${REX_DOMAIN}" Workspace.activePaneBorderOpacity -float 0.5
    defaults write "${REX_DOMAIN}" Workspace.usesPaneGlass -bool true
    defaults write "${REX_DOMAIN}" Workspace.shellIconTheme -string "default"

    # Terminal font & input
    defaults write "${REX_DOMAIN}" Workspace.terminalFontName -string "JetBrainsMonoNL Nerd Font Mono"
    defaults write "${REX_DOMAIN}" Workspace.terminalFontPointSize -float 13
    defaults write "${REX_DOMAIN}" Workspace.terminalCellHeightPercent -float 15
    defaults write "${REX_DOMAIN}" Workspace.terminalFontSmoothing -bool true
    defaults write "${REX_DOMAIN}" Workspace.terminalOptionKeyBehavior -string "leftActsAsAlt"
    defaults write "${REX_DOMAIN}" Workspace.terminalSmoothScrolling -bool true
    defaults write "${REX_DOMAIN}" Workspace.terminalSelectionRoundedCorners -bool true

    # Tabs, toolbar & sidebar
    defaults write "${REX_DOMAIN}" Workspace.tabStyle -string "vertical"
    defaults write "${REX_DOMAIN}" Workspace.tabIconCount -int 3
    defaults write "${REX_DOMAIN}" Workspace.tabIconTintMode -string "off"
    defaults write "${REX_DOMAIN}" Workspace.tabsFillAvailableSpace -bool false
    defaults write "${REX_DOMAIN}" Workspace.toolbarBehavior -string "alwaysShow"
    defaults write "${REX_DOMAIN}" Workspace.sidebarCollapsed -bool false
    defaults write "${REX_DOMAIN}" Workspace.sidebarPosition -string "left"
    defaults write "${REX_DOMAIN}" Workspace.sidebarShowsActivity -bool false
    defaults write "${REX_DOMAIN}" Workspace.activityGrouping -string "priority"

    # Quick Terminal
    defaults write "${REX_DOMAIN}" Workspace.quickTerminalDisplay -string "containingPointer"
    defaults write "${REX_DOMAIN}" Workspace.quickTerminalHidesDuringScreenSharing -bool false
    defaults write "${REX_DOMAIN}" Workspace.quickTerminalPin -string "top"
    defaults write "${REX_DOMAIN}" Workspace.quickTerminalPinHeightPercent -int 41
    defaults write "${REX_DOMAIN}" Workspace.quickTerminalPinWidthPercent -int 100
    defaults write "${REX_DOMAIN}" Workspace.quickTerminalToolbarBehavior -string "alwaysShow"

    # Agent / Server behavior
    defaults write "${REX_DOMAIN}" rex.agents.names-sessions -bool false
    defaults write "${REX_DOMAIN}" rex.client.remoteControl -bool true
    defaults write "${REX_DOMAIN}" rex.server.automatic-restart-enabled -bool true
    defaults write "${REX_DOMAIN}" rex.server.block-plugin-reload-enabled -bool false
    defaults write "${REX_DOMAIN}" rex.server.run-mode -string "bundled"

    success "Portable Rex defaults applied."
    info "Reload Rex config ('rex config reload') or restart Rex.app to apply updated preferences."
fi
