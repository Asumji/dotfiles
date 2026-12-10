#!/usr/bin/env bash
# KDE Plasma config sync for ~/dotfiles
#
# Plasma rewrites its config files all the time, which can replace symlinks
# with plain files, so KDE configs are COPIED instead of stowed.
#
#   kde-sync.sh export   copy your current KDE settings into ~/dotfiles/kde
#   kde-sync.sh import   copy the repo's KDE settings back into place
#                        (backs up what's there first; log out of Plasma before
#                        running this, e.g. from Hyprland or a TTY)
#
# To track another file, add it to CONFIG_FILES or DATA_DIRS below.

set -euo pipefail

REPO="${DOTFILES:-$HOME/dotfiles}/kde"

# Files in ~/.config
CONFIG_FILES=(
    kdeglobals                              # colors, fonts, icons, global theme
    kwinrc                                  # window manager: effects, decorations, virtual desktops
    kwinrulesrc                             # window rules
    plasmarc                                # Plasma theme
    plasmashellrc                           # panel sizes and positions
    plasma-org.kde.plasma.desktop-appletsrc # panels, widgets, wallpaper
    kglobalshortcutsrc                      # keyboard shortcuts
    khotkeysrc                              # custom shortcuts (older Plasma)
    krunnerrc                               # KRunner
    kcminputrc                              # mouse, keyboard, cursor theme
    kxkbrc                                  # keyboard layout
    ksplashrc                               # splash screen
    kscreenlockerrc                         # lock screen
    powerdevilrc                            # power management / sleep
    breezerc                                # Breeze window decoration
    dolphinrc                               # Dolphin
    konsolerc                               # Konsole
    spectaclerc                             # Spectacle (screenshots)
    systemsettingsrc                        # System Settings
    plasma-localerc                         # language / formats
)

# Folders in ~/.local/share
DATA_DIRS=(
    color-schemes                           # Crimson Orbit and other color schemes
    konsole                                 # Konsole profiles and color schemes
)

export_kde() {
    mkdir -p "$REPO/config" "$REPO/local-share"
    local n=0
    for f in "${CONFIG_FILES[@]}"; do
        if [[ -f "$HOME/.config/$f" ]]; then
            cp -a "$HOME/.config/$f" "$REPO/config/$f"
            n=$((n + 1))
        fi
    done
    for d in "${DATA_DIRS[@]}"; do
        if [[ -d "$HOME/.local/share/$d" ]]; then
            rm -rf "$REPO/local-share/$d"
            cp -a "$HOME/.local/share/$d" "$REPO/local-share/$d"
            n=$((n + 1))
        fi
    done
    echo "Exported $n KDE items to $REPO"
    echo "Review with: cd ${REPO%/kde} && git status && git diff"
}

import_kde() {
    if [[ ! -d "$REPO" ]]; then
        echo "Nothing to import: $REPO doesn't exist." >&2
        exit 1
    fi
    if pgrep -x plasmashell >/dev/null; then
        echo "Plasma is running. It may overwrite the imported files when you log out."
        read -rp "Import anyway? [y/N] " answer
        [[ "$answer" == [yY] ]] || exit 0
    fi

    local backup="$HOME/.cache/kde-config-backup-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$backup/config" "$backup/local-share"

    local n=0
    for f in "${CONFIG_FILES[@]}"; do
        if [[ -f "$REPO/config/$f" ]]; then
            [[ -f "$HOME/.config/$f" ]] && cp -a "$HOME/.config/$f" "$backup/config/$f"
            cp -a "$REPO/config/$f" "$HOME/.config/$f"
            n=$((n + 1))
        fi
    done
    for d in "${DATA_DIRS[@]}"; do
        if [[ -d "$REPO/local-share/$d" ]]; then
            [[ -d "$HOME/.local/share/$d" ]] && cp -a "$HOME/.local/share/$d" "$backup/local-share/$d"
            mkdir -p "$HOME/.local/share"
            rm -rf "$HOME/.local/share/$d"
            cp -a "$REPO/local-share/$d" "$HOME/.local/share/$d"
            n=$((n + 1))
        fi
    done
    echo "Imported $n KDE items. Your previous files are in $backup"
    echo "Log in to Plasma to see the changes."
}

case "${1:-}" in
    export) export_kde ;;
    import) import_kde ;;
    *)
        echo "Usage: $(basename "$0") export|import" >&2
        exit 1
        ;;
esac
