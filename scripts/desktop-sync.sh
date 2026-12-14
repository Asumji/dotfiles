#!/usr/bin/env bash
# Desktop config sync for ~/dotfiles: Qt/KDE app theming, Noctalia and EasyEffects
#
# These apps rewrite their config files whenever you change a setting, which
# can replace symlinks with plain files. So instead of stowing them, this
# script COPIES them between their real location and the repo.
#
#   desktop-sync.sh export   copy your current settings into ~/dotfiles
#   desktop-sync.sh import   copy the repo's settings back into place
#                            (backs up what's there first)
#
# To track another file or folder, add it to one of the lists below.

set -euo pipefail

DOTFILES="${DOTFILES:-$HOME/dotfiles}"

# Each entry: "source folder|path inside it|folder in the repo"
ITEMS=(
    # ---- Qt / KDE apps (Dolphin etc.) in Hyprland: QT_QPA_PLATFORMTHEME=kde reads these ----
    "$HOME/.config|kdeglobals|kde/config"                              # color scheme, fonts, icons, Kvantum style, kitty as terminal
    "$HOME/.config|kcminputrc|kde/config"                              # cursor theme for KDE apps
    "$HOME/.config|dolphinrc|kde/config"                               # Dolphin
    "$HOME/.config/Kvantum|kvantum.kvconfig|kde/config/Kvantum"        # selected Kvantum theme
    "$HOME/.config/Kvantum|CrimsonOrbit|kde/config/Kvantum"            # Crimson Orbit Kvantum theme
    "$HOME/.local/share|color-schemes|kde/local-share"                 # Crimson Orbit and other color schemes

    # ---- Noctalia: ~/.local/state/noctalia ----
    "$HOME/.local/state/noctalia|settings.toml|noctalia"               # everything from Noctalia's Settings window

    # ---- EasyEffects ----
    "$HOME/.config|easyeffects|easyeffects/config"                     # current effects (mic filter + noise reduction, output)
    "$HOME/.local/share|easyeffects|easyeffects/local-share"           # saved presets
)

export_all() {
    local n=0 src rel dest
    for item in "${ITEMS[@]}"; do
        IFS='|' read -r src rel dest <<< "$item"
        [[ -e "$src/$rel" ]] || continue
        mkdir -p "$DOTFILES/$dest"
        rm -rf "${DOTFILES:?}/$dest/$rel"
        cp -a "$src/$rel" "$DOTFILES/$dest/$rel"
        n=$((n + 1))
    done
    echo "Exported $n items to $DOTFILES"
    echo "Review with: cd $DOTFILES && git status && git diff"
}

import_all() {
    local running=()
    pgrep -x noctalia    >/dev/null && running+=("Noctalia")
    pgrep -x easyeffects >/dev/null && running+=("EasyEffects")
    if (( ${#running[@]} )); then
        echo "Running right now: ${running[*]}. Running apps can overwrite imported files."
        echo "(Restart Noctalia / EasyEffects afterwards.)"
        read -rp "Import anyway? [y/N] " answer
        [[ "$answer" == [yY] ]] || exit 0
    fi

    local backup="$HOME/.cache/desktop-config-backup-$(date +%Y%m%d-%H%M%S)"
    local n=0 src rel dest
    for item in "${ITEMS[@]}"; do
        IFS='|' read -r src rel dest <<< "$item"
        [[ -e "$DOTFILES/$dest/$rel" ]] || continue
        if [[ -e "$src/$rel" ]]; then
            mkdir -p "$backup/$dest"
            cp -a "$src/$rel" "$backup/$dest/$rel"
        fi
        mkdir -p "$src"
        rm -rf "${src:?}/$rel"
        cp -a "$DOTFILES/$dest/$rel" "$src/$rel"
        n=$((n + 1))
    done
    echo "Imported $n items."
    [[ -d "$backup" ]] && echo "Your previous files are in $backup"
}

case "${1:-}" in
    export) export_all ;;
    import) import_all ;;
    *)
        echo "Usage: $(basename "$0") export|import" >&2
        exit 1
        ;;
esac
