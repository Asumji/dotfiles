#!/usr/bin/env bash
# Installs these dotfiles on a fresh (or existing) Arch Linux setup.
#
#   ./scripts/install.sh               link the stow packages, then import KDE + Noctalia settings
#   ./scripts/install.sh --packages    also install the needed packages first (pacman + AUR helper)
#
# Options:
#   --packages    install dependencies with pacman, AUR packages with yay or paru if present
#   --no-import   don't copy the KDE + Noctalia settings (scripts/desktop-sync.sh import)
#   --yes         don't ask, answer every question with yes
#   --dry-run     only show what would happen, change nothing
#
# Files that are in the way of a link (e.g. a default kitty.conf) are moved to
# ~/.cache/dotfiles-backup-<date>/ first, nothing is deleted. Safe to run again: links that
# already point into this repo are left alone.

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Stow packages, each mirrors $HOME
STOW_PACKAGES=(hypr kitty nvim wallpapers noctalia-plugins tuxblox)

# Created before stowing, so stow links only the files/folders below them and doesn't turn
# these into symlinks themselves (other programs keep their own files there)
PARENT_DIRS=(
    "$HOME/.config"
    "$HOME/.config/nvim"
    "$HOME/Pictures"
    "$HOME/.local/share/noctalia/plugins"
    "$HOME/.local/bin"
)

PACMAN_PACKAGES=(
    # core
    hyprland noctalia kitty neovim git stow
    xdg-desktop-portal-hyprland hyprpolkitagent plasma-integration
    # used by the scripts
    jq socat grim xorg-xrandr libpulse procps-ng xdotool xorg-xwininfo
    # apps referenced in the config
    dolphin steam easyeffects kwallet-pam libsecret
)
AUR_PACKAGES=(helium-browser-bin ttf-meslo-nerd-font-powerlevel10k)

# ---------------------------------------------------------------------------

do_packages=false do_import=true assume_yes=false dry_run=false
for arg in "$@"; do
    case "$arg" in
        --packages)  do_packages=true ;;
        --no-import) do_import=false ;;
        --yes|-y)    assume_yes=true ;;
        --dry-run|-n) dry_run=true ;;
        -h|--help)   sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg (see --help)" >&2; exit 1 ;;
    esac
done

bold() { printf '\n\033[1m%s\033[0m\n' "$*"; }
run() {   # run a command, or only print it in dry-run mode
    if $dry_run; then printf '  [dry-run] %s\n' "$*"; else "$@"; fi
}
ask() {   # ask "question" -> 0 for yes
    $assume_yes && return 0
    local answer
    read -rp "$1 [Y/n] " answer
    [[ -z "$answer" || "$answer" == [yY]* ]]
}

if [[ $EUID -eq 0 ]]; then
    echo "Run this as your normal user, not as root (it uses sudo where needed)." >&2
    exit 1
fi

echo "Dotfiles: $DOTFILES"
$dry_run && echo "Dry run: nothing will be changed."

# ---- 1. Packages ----------------------------------------------------------
if $do_packages; then
    bold "Installing packages"
    run sudo pacman -S --needed "${PACMAN_PACKAGES[@]}"

    aur_helper=""
    for h in yay paru; do command -v "$h" >/dev/null && { aur_helper=$h; break; }; done
    if [[ -n "$aur_helper" ]]; then
        run "$aur_helper" -S --needed "${AUR_PACKAGES[@]}"
    else
        echo "No AUR helper (yay/paru) found. Install these from the AUR yourself:"
        printf '  %s\n' "${AUR_PACKAGES[@]}"
    fi
fi

if ! command -v stow >/dev/null; then
    echo "GNU stow is missing: sudo pacman -S stow (or run with --packages)" >&2
    $dry_run || exit 1
fi

# ---- 2. Links -------------------------------------------------------------
bold "Linking stow packages: ${STOW_PACKAGES[*]}"

for dir in "${PARENT_DIRS[@]}"; do
    [[ -d "$dir" ]] || run mkdir -p "$dir"
done

backup="$HOME/.cache/dotfiles-backup-$(date +%Y%m%d-%H%M%S)"
moved=0
present=()
for pkg in "${STOW_PACKAGES[@]}"; do
    [[ -d "$DOTFILES/$pkg" ]] || { echo "  skipping $pkg: not in the repo"; continue; }
    present+=("$pkg")
    while IFS= read -r -d '' src; do
        rel="${src#"$DOTFILES/$pkg/"}"
        target="$HOME/$rel"
        # Nothing there, or already resolves to this repo's file (direct or via a linked folder)
        [[ -e "$target" || -L "$target" ]] || continue
        [[ "$(realpath -m "$target")" == "$(realpath -m "$src")" ]] && continue
        echo "  in the way, backing up: ~/$rel"
        run mkdir -p "$backup/$(dirname "$rel")"
        run mv "$target" "$backup/$rel"
        moved=$((moved + 1))
    done < <(find "$DOTFILES/$pkg" \( -type f -o -type l \) -print0)
done

(( ${#present[@]} )) && run stow --restow --verbose=1 --dir="$DOTFILES" --target="$HOME" "${present[@]}"

run chmod +x "$DOTFILES"/hypr/.config/hypr/scripts/*.sh "$DOTFILES"/scripts/*.sh \
    "$DOTFILES"/tuxblox/.local/bin/*

if (( moved > 0 )); then
    if $dry_run; then echo "Would move $moved existing file(s) to $backup"
    else echo "Moved $moved existing file(s) to $backup"; fi
fi

# ---- 3. KDE + Noctalia settings (copied, not linked) ----------------------
if $do_import; then
    bold "KDE + Noctalia settings"
    if [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* ]]; then
        echo "You're in a Plasma session: Plasma would overwrite the imported files on logout."
        echo "Skipped. Run it later from Hyprland or a TTY:  $DOTFILES/scripts/desktop-sync.sh import"
    elif ask "Copy the KDE + Noctalia settings from the repo into place (old files are backed up)?"; then
        if $assume_yes; then
            run bash -c "yes | '$DOTFILES/scripts/desktop-sync.sh' import"
        else
            run "$DOTFILES/scripts/desktop-sync.sh" import
        fi
    else
        echo "Skipped. Later:  $DOTFILES/scripts/desktop-sync.sh import"
    fi
fi

# ---- 4. What's left to do by hand ----------------------------------------
bold "Done. Left to do by hand:"
cat <<'TODO'
  - Log in to Hyprland and check for config errors:  hyprctl configerrors
  - Monitors: adjust the connector names in hypr/.config/hypr/conf/monitor.lua (hyprctl monitors)
  - Noctalia (SUPER + ,) -> Plugins: enable Minimized Windows, special-workspaces and
    screen_recorder, then add their widgets to the bar
  - System config that isn't in this repo: s2idle sleep, Secure Boot (sbctl), Timeshift
TODO
