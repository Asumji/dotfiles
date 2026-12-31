#!/usr/bin/env bash
# Desktop config sync for ~/dotfiles: Qt/GTK app theming, Noctalia and EasyEffects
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
#
# Not in the lists: the files that carry the Crimson Orbit colors (kdeglobals, the
# CrimsonOrbit color scheme and Kvantum theme). scripts/theme-apply.py writes them from the
# repo's copies in the colors of Noctalia's palette, so edit those in the repo directly.

set -euo pipefail

DOTFILES="${DOTFILES:-$HOME/dotfiles}"

# Each entry: "source folder|path inside it|folder in the repo"
ITEMS=(
    # ---- App theming (Crimson Orbit): Qt apps via qt6ct + Kvantum, KDE apps, GTK apps ----
    "$HOME/.config|qt6ct|apptheme/config"                                         # Qt style (Kvantum), icons, fonts
    "$HOME/.config/Kvantum|kvantum.kvconfig|apptheme/config/Kvantum"              # selected Kvantum theme
    "$HOME/.config/luciole|settings.toml|apptheme/config/luciole"                 # Luciole (file manager) settings
    "$HOME/.config|easyeffectsrc|apptheme/config"                                 # EasyEffects window colors
    "$HOME/.config/gtk-3.0|settings.ini|apptheme/config/gtk-3.0"                  # GTK 3: adw-gtk3-dark, icons, font
    "$HOME/.config/gtk-4.0|settings.ini|apptheme/config/gtk-4.0"                  # GTK 4: dark, icons, font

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
    # Crimson Orbit colors (kdeglobals, color scheme, Kvantum, Hyprland, cursor) from Noctalia's palette
    python3 "$DOTFILES/scripts/theme-apply.py" || echo "theme-apply.py failed; run it again by hand"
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
