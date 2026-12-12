#!/usr/bin/env bash
# ==============================================================================
# dotfiles installer — Umbriel/Hyprland Material 3 desktop
#
# Usage:
#   ./install.sh                 # install packages + dotfiles + system files
#   ./install.sh --optional      # also install optional apps (Spotify, etc.)
#   ./install.sh --no-packages   # only copy configuration files
#   ./install.sh --no-system     # do not touch /etc or /usr
#   ./install.sh --no-wallpapers # keep the user's Pictures/Wallpapers folder
#   ./install.sh --dry-run       # print what would be done
#
# Tested on Arch Linux / EndeavourOS. Run as a regular user, not root.
# ==============================================================================
set -Eeuo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="${HOME}/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
DRY_RUN=0
INSTALL_PACKAGES=1
INSTALL_AUR=1
INSTALL_OPTIONAL=0
INSTALL_SYSTEM=1
INSTALL_WALLPAPERS=1
AUR_HELPER=""

log()  { printf '\033[1;35m==>\033[0m %s\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
    sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

for arg in "$@"; do
    case "$arg" in
        --dry-run)       DRY_RUN=1 ;;
        --no-packages)   INSTALL_PACKAGES=0; INSTALL_AUR=0 ;;
        --no-aur)        INSTALL_AUR=0 ;;
        --optional)      INSTALL_OPTIONAL=1 ;;
        --no-system)     INSTALL_SYSTEM=0 ;;
        --no-wallpapers) INSTALL_WALLPAPERS=0 ;;
        -h|--help)       usage; exit 0 ;;
        *)               die "Unknown option: $arg (use --help)" ;;
    esac
done

[[ "${EUID}" -eq 0 ]] && die "Do not run this script as root. Run it as your normal user."
command -v pacman >/dev/null 2>&1 || die "This installer is for Arch-based systems (pacman not found)."

run_root() {
    if (( DRY_RUN )); then
        printf '    [dry-run] sudo'; printf ' %q' "$@"; printf '\n'
    else
        sudo "$@"
    fi
}

read_list() {
    grep -vE '^[[:space:]]*(#|$)' "$1"
}

sudo_keepalive() {
    (( DRY_RUN )) && return 0
    sudo -v
    ( while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) 2>/dev/null &
    SUDO_KEEPALIVE_PID=$!
    trap 'kill "${SUDO_KEEPALIVE_PID:-}" 2>/dev/null || true' EXIT
}

install_official_packages() {
    local -a pkgs=()
    mapfile -t pkgs < <(read_list "${REPO_DIR}/packages/official.txt")
    (( ${#pkgs[@]} )) || return 0

    # This setup uses the PipeWire JACK implementation. If a standalone JACK
    # server is installed, pacman asks about the conflict and defaults to "No",
    # which aborts the transaction. Replace it before installing.
    local conflict
    for conflict in jack2 jack; do
        if pacman -Qq | grep -Fxq "${conflict}"; then
            log "Replacing ${conflict} with pipewire-jack"
            run_root pacman -Rdd --noconfirm "${conflict}"
        fi
    done

    log "Installing ${#pkgs[@]} official packages"
    if (( DRY_RUN )); then
        printf '    [dry-run] sudo pacman -S --needed --noconfirm %s\n' "${pkgs[*]}"
        return 0
    fi
    sudo pacman -S --needed --noconfirm "${pkgs[@]}"
}

ensure_aur_helper() {
    if command -v paru >/dev/null 2>&1; then
        AUR_HELPER="paru"
        return 0
    fi
    if command -v yay >/dev/null 2>&1; then
        AUR_HELPER="yay"
        return 0
    fi

    log "No AUR helper found — bootstrapping yay-bin"
    if (( DRY_RUN )); then
        info "[dry-run] install base-devel/git and build yay-bin from AUR"
        AUR_HELPER="yay"
        return 0
    fi

    sudo pacman -S --needed --noconfirm base-devel git
    local tmp
    tmp="$(mktemp -d /tmp/yay-build.XXXXXX)"
    git clone --depth=1 https://aur.archlinux.org/yay-bin.git "${tmp}/yay-bin"
    ( cd "${tmp}/yay-bin" && makepkg -si --noconfirm )
    rm -rf "${tmp}"
    AUR_HELPER="yay"
}

install_aur_packages() {
    local file="$1"
    local -a pkgs=()
    mapfile -t pkgs < <(read_list "$file")
    (( ${#pkgs[@]} )) || return 0

    ensure_aur_helper
    log "Installing ${#pkgs[@]} AUR packages from $(basename "$file") with ${AUR_HELPER}"
    if (( DRY_RUN )); then
        printf '    [dry-run] %s -S --needed --noconfirm %s\n' "${AUR_HELPER}" "${pkgs[*]}"
        return 0
    fi
    "${AUR_HELPER}" -S --needed --noconfirm "${pkgs[@]}"
}

install_dotfiles() {
    log "Copying dotfiles into ${HOME}"
    info "Backup of replaced files: ${BACKUP_DIR}/home"
    mkdir -p "${BACKUP_DIR}"

    local -a rsync_args=(
        -a
        --backup
        --backup-dir="${BACKUP_DIR}/home"
        --exclude='Pictures/Wallpapers/***'
    )
    if (( INSTALL_WALLPAPERS )); then
        rsync_args=(
            -a
            --backup
            --backup-dir="${BACKUP_DIR}/home"
        )
    fi

    if (( DRY_RUN )); then
        rsync "${rsync_args[@]}" -n --itemize-changes "${REPO_DIR}/home/" "${HOME}/" | sed 's/^/    /'
        return 0
    fi

    rsync "${rsync_args[@]}" "${REPO_DIR}/home/" "${HOME}/"

    # Keep executable bits even if the archive was extracted on a weird filesystem.
    chmod +x "${HOME}"/.config/hypr/scripts/*.sh 2>/dev/null || true
    chmod +x "${HOME}"/.config/umbriel/scripts/*.sh 2>/dev/null || true
    chmod +x "${HOME}"/.config/umbriel/scripts/*.py 2>/dev/null || true

    # Restore the systemd mask for swaync: the compositor starts swaync itself.
    mkdir -p "${HOME}/.config/systemd/user"
    ln -sfn /dev/null "${HOME}/.config/systemd/user/swaync.service"
}

install_system_files() {
    (( INSTALL_SYSTEM )) || return 0

    log "Installing system files (sudo)"
    local sddm_theme_src="${REPO_DIR}/system/usr/share/sddm/themes/catppuccin-mocha-mauve"
    local sddm_theme_dst="/usr/share/sddm/themes/catppuccin-mocha-mauve"

    if [[ -d "${sddm_theme_src}" ]]; then
        if [[ -e "${sddm_theme_dst}" ]]; then
            run_root cp -a "${sddm_theme_dst}" "${sddm_theme_dst}.bak.$(date +%Y%m%d-%H%M%S)"
        fi
        run_root mkdir -p /usr/share/sddm/themes
        run_root cp -a "${sddm_theme_src}" /usr/share/sddm/themes/
    fi

    run_root mkdir -p /etc/sddm.conf.d
    if [[ -f /etc/sddm.conf.d/10-theme.conf ]]; then
        run_root cp -a /etc/sddm.conf.d/10-theme.conf "/etc/sddm.conf.d/10-theme.conf.bak.$(date +%Y%m%d-%H%M%S)"
    fi
    run_root install -Dm644 "${REPO_DIR}/system/etc/sddm.conf.d/10-theme.conf" /etc/sddm.conf.d/10-theme.conf

    # TUXEDO Control Center custom profiles (only if TCC is installed).
    # Merge by profile id so profiles created by the user are preserved.
    if pacman -Q tuxedo-control-center >/dev/null 2>&1; then
        run_root mkdir -p /etc/tcc
        if [[ -f /etc/tcc/profiles ]]; then
            run_root cp -a /etc/tcc/profiles "/etc/tcc/profiles.bak.$(date +%Y%m%d-%H%M%S)"
        fi
        local merged
        merged="$(mktemp /tmp/tcc-profiles.XXXXXX)"
        python3 - "${REPO_DIR}/system/etc/tcc/profiles" /etc/tcc/profiles "${merged}" <<'PY'
import json
import os
import sys

src_path, dst_path, out_path = sys.argv[1:4]
with open(src_path, encoding="utf-8") as fh:
    wanted = json.load(fh)
try:
    with open(dst_path, encoding="utf-8") as fh:
        existing = json.load(fh)
except FileNotFoundError:
    existing = []
except Exception:
    existing = []

by_id = {profile.get("id"): index for index, profile in enumerate(existing)}
for profile in wanted:
    profile_id = profile.get("id")
    if profile_id in by_id:
        existing[by_id[profile_id]] = profile
    else:
        by_id[profile_id] = len(existing)
        existing.append(profile)

with open(out_path, "w", encoding="utf-8") as fh:
    json.dump(existing, fh, separators=(",", ":"))
os.chmod(out_path, 0o644)
PY
        run_root install -Dm644 "${merged}" /etc/tcc/profiles
        rm -f "${merged}"
        run_root systemctl enable tccd.service tccd-sleep.service 2>/dev/null || true
    fi
}

enable_services() {
    (( INSTALL_SYSTEM )) || return 0
    log "Enabling services"
    local -a units=(
        NetworkManager.service
        bluetooth.service
        firewalld.service
        power-profiles-daemon.service
        sddm.service
    )
    if pacman -Q tuxedo-control-center >/dev/null 2>&1; then
        units+=(tccd.service tccd-sleep.service)
    fi
    run_root systemctl enable "${units[@]}"
}

post_install() {
    (( DRY_RUN )) && { log "Post-install skipped in dry-run mode"; return 0; }

    log "Updating font cache"
    fc-cache -f >/dev/null 2>&1 || warn "fc-cache failed"

    log "Updating XDG user directories"
    xdg-user-dirs-update >/dev/null 2>&1 || true

    if command -v dconf >/dev/null 2>&1 && [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
        log "Loading GTK/GNOME preferences"
        dconf load / < "${REPO_DIR}/home/.config/dconf/desktop.ini" || warn "dconf load failed"
    else
        warn "No D-Bus session — GTK theme/cursor settings were not applied now."
    fi

    if command -v hyprcursor-util >/dev/null 2>&1 && command -v rsvg-convert >/dev/null 2>&1; then
        log "Generating Material You cursor theme"
        "${HOME}/.config/umbriel/scripts/matugen-cursor.sh" || warn "Cursor generation failed"
    fi

    if command -v magick >/dev/null 2>&1; then
        "${HOME}/.config/umbriel/scripts/wlogout-icons.sh" || true
    fi

    if (( INSTALL_SYSTEM )) && [[ "${SHELL:-}" != "/usr/bin/fish" ]] && command -v fish >/dev/null 2>&1; then
        log "Setting fish as the login shell"
        run_root chsh -s /usr/bin/fish "${USER}" || warn "Could not change login shell"
    fi

    if command -v systemctl >/dev/null 2>&1 && [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
        systemctl --user daemon-reload >/dev/null 2>&1 || true
    fi
}

main() {
    log "Repository: ${REPO_DIR}"
    (( DRY_RUN )) && warn "Dry-run mode: nothing will be changed"
    if (( INSTALL_PACKAGES || INSTALL_SYSTEM )); then
        sudo_keepalive
    fi

    if (( INSTALL_PACKAGES )); then
        install_official_packages
        if (( INSTALL_AUR )); then
            install_aur_packages "${REPO_DIR}/packages/aur.txt"
            if (( INSTALL_OPTIONAL )); then
                install_aur_packages "${REPO_DIR}/packages/optional.txt"
            fi
        fi
    else
        info "Skipping package installation"
    fi

    install_dotfiles
    install_system_files
    enable_services
    post_install

    cat <<EOF

$(printf '\033[1;32mDone.\033[0m')

Next steps:
  1. Reboot (or log out and back in).
  2. Select the "Umbriel" or "Hyprland" session in SDDM.
  3. If your monitor names differ, adjust ~/.config/umbriel/config.toml
     and the eDP-1/eDP-2 entries in ~/.config/hypr/hyprland.lua.
  4. Apply the wallpaper/theme once after login:
       ~/.config/hypr/scripts/set-wallpaper.sh --init
  5. Backups of replaced dotfiles: ${BACKUP_DIR}/home

EOF
}

main "$@"
