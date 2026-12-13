#!/usr/bin/env bash
# Installs these dotfiles on a fresh (or existing) Arch Linux setup.
#
#   ./scripts/install.sh                      link the dotfiles, Noctalia plugins, KDE + Noctalia settings
#   ./scripts/install.sh --packages --system  everything: packages, dotfiles and system config
#
# Options:
#   --packages    install the needed packages (pacman + yay/paru; offers to install yay)
#   --system      also apply the system config from system/ (kernel cmdline, boot images,
#                 zram, Timeshift, services, ...): shows a diff and asks before every file
#   --no-import   don't copy the KDE + Noctalia settings into place
#   --yes         don't ask, answer every question with yes
#   --dry-run     only show what would happen, change nothing
#
# Nothing gets deleted: files in the way of a link and replaced system files are backed up
# to ~/.cache/dotfiles-backup-<date>/ first. Safe to run again.

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP="$HOME/.cache/dotfiles-backup-$(date +%Y%m%d-%H%M%S)"

# ---------------------------------------------------------------- what gets installed

# Stow packages, each mirrors $HOME
STOW_PACKAGES=(hypr kitty nvim zsh helium systemd wallpapers noctalia-plugins tuxblox)

# systemd user services from the systemd/ package (run in Hyprland and Plasma)
USER_SERVICES=(easyeffects.service hs80-micmute.service steam-silent-shortcuts.service)

# Created before stowing, so stow links only what's below them and doesn't turn these
# folders into symlinks (other programs keep their own files there)
PARENT_DIRS=(
    "$HOME/.config"
    "$HOME/.config/nvim"
    "$HOME/Pictures"
    "$HOME/.local/share/noctalia/plugins"
    "$HOME/.local/bin"
    "$HOME/.config/systemd/user"
)

PACMAN_PACKAGES=(
    # core
    hyprland noctalia kitty neovim zsh zsh-theme-powerlevel10k fastfetch git stow base-devel
    xdg-desktop-portal-hyprland hyprpolkitagent plasma-integration
    # used by the scripts
    jq socat grim xorg-xrandr libpulse procps-ng xdotool xorg-xwininfo python
    # Noctalia screen recorder plugin
    slurp
    # apps referenced in the config
    dolphin steam easyeffects kwallet-pam libsecret
    # other apps
    avidemux-qt tailscale
)
SYSTEM_PACKAGES=(
    # kernels, NVIDIA driver, boot
    linux-lts linux-lts-headers nvidia-open nvidia-open-lts nvidia-utils sbctl edk2-shell
    # backups, swap, firewall
    timeshift cronie zram-generator ufw
    # services enabled below
    networkmanager bluez bluez-utils cups avahi
)
AUR_PACKAGES=(helium-browser-bin ttf-meslo-nerd-font-powerlevel10k openlinkhub gpu-screen-recorder)

# Enabled with --system (only the ones that are installed)
SERVICES_NOW=(NetworkManager bluetooth cups avahi-daemon cronie ufw fstrim.timer systemd-timesyncd systemd-boot-update openlinkhub tailscaled)
SERVICES_ENABLE=(nvidia-suspend nvidia-resume nvidia-hibernate)   # only take effect on sleep

UWSM_SESSION="usr/share/wayland-sessions/hyprland-uwsm.desktop"

# ---------------------------------------------------------------- options

do_packages=false do_system=false do_import=true assume_yes=false dry_run=false
for arg in "$@"; do
    case "$arg" in
        --packages)   do_packages=true ;;
        --system)     do_system=true ;;
        --no-import)  do_import=false ;;
        --yes|-y)     assume_yes=true ;;
        --dry-run|-n) dry_run=true ;;
        -h|--help)    sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg (see --help)" >&2; exit 1 ;;
    esac
done

# ---------------------------------------------------------------- looks

if [[ -t 1 ]]; then
    C=$'\e[38;5;161m' C2=$'\e[38;5;204m' G=$'\e[32m' Y=$'\e[33m' RD=$'\e[31m'
    D=$'\e[2m' B=$'\e[1m' R=$'\e[0m'
else
    C='' C2='' G='' Y='' RD='' D='' B='' R=''
fi

STEP=0 STEPS=0
TODO=()

banner() {
    local mode="link dotfiles"
    $do_packages && mode="packages · $mode"
    $do_system && mode="$mode · system"
    $dry_run && mode="$mode · DRY RUN"
    printf '\n%s' "$C"
    printf '   ╭──────────────────────────────────────────────────────╮\n'
    printf '   │  %s✦  Asumji'"'"'s dotfiles%s%s                                │\n' "$B$C2" "$R" "$C"
    printf '   │     %sCrimson Orbit · Hyprland + Noctalia + KDE Plasma%s%s │\n' "$D" "$R" "$C"
    printf '   ╰──────────────────────────────────────────────────────╯%s\n' "$R"
    printf '   %srepo%s   %s\n' "$D" "$R" "$DOTFILES"
    printf '   %smode%s   %s\n' "$D" "$R" "$mode"
}
step() {
    STEP=$((STEP + 1))
    local title=" [$STEP/$STEPS] $1 " pad
    printf -v pad '%*s' $(( 60 - ${#title} )) ''
    printf '\n%s━━%s%s%s%s%s\n' "$C" "$B$C2" "$title" "$R$C" "${pad// /━}" "$R"
}
info() { printf '  %s→%s %s\n' "$C2" "$R" "$*"; }
ok()   { printf '  %s✓%s %s\n' "$G" "$R" "$*"; }
skip() { printf '  %s○ %s%s\n' "$D" "$*" "$R"; }
warn() { printf '  %s!%s %s\n' "$Y" "$R" "$*"; }
fail() { printf '  %s✗%s %s\n' "$RD" "$R" "$*"; }
todo() { TODO+=("$*"); }

run() {   # show a command, then run it (or only show it in dry-run mode)
    printf '    %s$ %s%s\n' "$D" "$*" "$R"
    $dry_run || "$@"
}
ask_no() {   # like ask, but the default answer is no
    $assume_yes && return 0
    $dry_run && { printf '  %s?%s %s %s(dry run: assuming yes)%s\n' "$C2" "$R" "$1" "$D" "$R"; return 0; }
    local answer
    read -rp "  ${C2}?${R} $1 ${D}[y/N]${R} " answer
    [[ "$answer" == [yY]* ]]
}
ask() {   # ask "question" -> 0 for yes
    $assume_yes && return 0
    $dry_run && { printf '  %s?%s %s %s(dry run: assuming yes)%s\n' "$C2" "$R" "$1" "$D" "$R"; return 0; }
    local answer
    read -rp "  ${C2}?${R} $1 ${D}[Y/n]${R} " answer
    [[ -z "$answer" || "$answer" == [yY]* ]]
}

# ---------------------------------------------------------------- checks

if [[ $EUID -eq 0 ]]; then
    echo "Run this as your normal user, not as root (it uses sudo where needed)." >&2
    exit 1
fi

STEPS=3
$do_packages && STEPS=$((STEPS + 1))
$do_import && STEPS=$((STEPS + 1))
$do_system && STEPS=$((STEPS + 1))

banner

if $do_packages || $do_system; then
    info "Some steps need root, asking for your password once:"
    $dry_run || sudo -v
fi

# ================================================================ 1. packages
if $do_packages; then
    step "Installing packages"
    pkgs=("${PACMAN_PACKAGES[@]}")
    $do_system && pkgs+=("${SYSTEM_PACKAGES[@]}")
    info "${#pkgs[@]} packages from the official repos (already installed ones are skipped)"
    run sudo pacman -S --needed "${pkgs[@]}"

    aur_helper=""
    for h in yay paru; do command -v "$h" >/dev/null && { aur_helper=$h; break; }; done
    if [[ -z "$aur_helper" ]] && ask "No AUR helper found. Install yay (needed for Helium and the kitty font)?"; then
        info "Building yay-bin from the AUR"
        tmp=$(mktemp -d)
        run git clone https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
        $dry_run || (cd "$tmp/yay-bin" && makepkg -si --noconfirm)
        rm -rf "$tmp"
        command -v yay >/dev/null && aur_helper=yay
    fi
    if [[ -n "$aur_helper" ]] || $dry_run; then
        info "AUR packages with ${aur_helper:-yay}: ${AUR_PACKAGES[*]}"
        run "${aur_helper:-yay}" -S --needed "${AUR_PACKAGES[@]}"
    else
        warn "Skipped the AUR packages: ${AUR_PACKAGES[*]}"
        todo "Install from the AUR: ${AUR_PACKAGES[*]}"
    fi
    ok "Packages done"
fi

if ! command -v stow >/dev/null; then
    fail "GNU stow is missing: sudo pacman -S stow (or run with --packages)"
    $dry_run || exit 1
fi

# ================================================================ 2. links
step "Linking the dotfiles"

for dir in "${PARENT_DIRS[@]}"; do
    [[ -d "$dir" ]] || run mkdir -p "$dir"
done

moved=0
present=()
for pkg in "${STOW_PACKAGES[@]}"; do
    if [[ ! -d "$DOTFILES/$pkg" ]]; then skip "$pkg: not in the repo"; continue; fi
    present+=("$pkg")
    while IFS= read -r -d '' src; do
        rel="${src#"$DOTFILES/$pkg/"}"
        target="$HOME/$rel"
        # Nothing there, or it already resolves to this repo's file (directly or via a linked folder)
        [[ -e "$target" || -L "$target" ]] || continue
        [[ "$(realpath -m "$target")" == "$(realpath -m "$src")" ]] && continue
        warn "In the way, moving to the backup: ~/$rel"
        run mkdir -p "$BACKUP/home/$(dirname "$rel")"
        run mv "$target" "$BACKUP/home/$rel"
        moved=$((moved + 1))
    done < <(find "$DOTFILES/$pkg" \( -type f -o -type l \) -print0)
done

if (( ${#present[@]} )); then
    info "stow ${present[*]}"
    run stow --restow --dir="$DOTFILES" --target="$HOME" "${present[@]}"
fi
info "Making the scripts executable"
run chmod +x "$DOTFILES"/hypr/.config/hypr/scripts/*.sh "$DOTFILES"/hypr/.config/hypr/scripts/*.py "$DOTFILES"/scripts/*.sh \
    "$DOTFILES"/tuxblox/.local/bin/*
(( moved > 0 )) && warn "$moved existing file(s) moved to $BACKUP/home"
info "Enabling the user services: ${USER_SERVICES[*]}"
run systemctl --user daemon-reload
run systemctl --user enable "${USER_SERVICES[@]}"
ok "Dotfiles linked"

# ================================================================ 3. Noctalia plugins
step "Noctalia plugins"

noctalia_settings="$DOTFILES/noctalia/settings.toml"
mapfile -t plugin_ids < <(
    [[ -f "$noctalia_settings" ]] &&
    awk '/^\[plugins\]/ { p = 1; next } /^\[/ { p = 0 } p && /^enabled[[:space:]]*=/' "$noctalia_settings" |
    grep -o '"[^"]*"' | tr -d '"'
)

noctalia_was_running=false
pgrep -x noctalia >/dev/null && noctalia_was_running=true

noctalia_ready() { noctalia msg plugins list >/dev/null 2>&1; }

if (( ${#plugin_ids[@]} == 0 )); then
    skip "No plugins listed in noctalia/settings.toml"
elif ! command -v noctalia >/dev/null; then
    warn "Noctalia isn't installed"
    todo "Install Noctalia, then run this script again from Hyprland to install its plugins"
else
    info "Plugins to install: ${plugin_ids[*]}"
    if ! pgrep -x noctalia >/dev/null && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && ! $dry_run; then
        info "Starting Noctalia (plugins are installed through the running shell)"
        setsid -f noctalia >/dev/null 2>&1
        for _ in $(seq 30); do noctalia_ready && break; sleep 0.5; done
    fi
    if $dry_run || noctalia_ready; then
        for id in "${plugin_ids[@]}"; do
            info "Fetching and enabling $id"
            if $dry_run; then
                printf '    %s$ noctalia msg plugins enable %s%s\n' "$D" "$id" "$R"
            elif noctalia msg plugins enable "$id" >/dev/null 2>&1; then
                ok "$id"
            else
                fail "$id could not be enabled"
                todo "Enable the Noctalia plugin by hand: noctalia msg plugins enable $id"
            fi
        done
    else
        warn "Noctalia isn't running (it needs a Hyprland session)"
        todo "Log in to Hyprland and run this script again to install the Noctalia plugins: ${plugin_ids[*]}"
    fi
fi

# ================================================================ 4. KDE + Noctalia settings
if $do_import; then
    step "KDE + Noctalia settings"
    if [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* ]]; then
        warn "This is a Plasma session: Plasma would overwrite the imported files when you log out"
        todo "Import the KDE + Noctalia settings from Hyprland or a TTY: $DOTFILES/scripts/desktop-sync.sh import"
    else
        # How many of the current settings files differ from the repo's copies?
        changed=0
        for f in "$DOTFILES"/kde/config/*; do
            [[ -e "$f" ]] || continue
            [[ -e "$HOME/.config/${f##*/}" ]] && ! cmp -s "$f" "$HOME/.config/${f##*/}" && changed=$((changed + 1))
        done
        for d in "$DOTFILES"/kde/local-share/*; do
            [[ -e "$d" && -e "$HOME/.local/share/${d##*/}" ]] || continue
            diff -rq "$d" "$HOME/.local/share/${d##*/}" >/dev/null 2>&1 || changed=$((changed + 1))
        done
        live_noctalia="$HOME/.local/state/noctalia/settings.toml"
        [[ -e "$live_noctalia" && -e "$noctalia_settings" ]] && ! cmp -s "$live_noctalia" "$noctalia_settings" && changed=$((changed + 1))
        if (( changed > 0 )); then
            warn "$changed of your current KDE/Noctalia settings files differ from the repo's copies."
            info "If this PC has the newer settings, keep them and save them to the repo instead:"
            info "  $DOTFILES/scripts/desktop-sync.sh export"
            import_question=ask_no
        else
            import_question=ask
        fi
        do_it=false
        $import_question "Replace the KDE + Noctalia settings (bar layout, plugins, theme, panels, shortcuts) with the repo's?" && do_it=true
    fi
    if [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* ]]; then
        :
    elif $do_it; then
        if pgrep -x noctalia >/dev/null; then
            info "Stopping Noctalia for a moment, so it doesn't overwrite the new settings"
            run pkill -x noctalia
            $dry_run || { for _ in $(seq 20); do pgrep -x noctalia >/dev/null || break; sleep 0.25; done; }
            noctalia_was_running=true
        fi
        info "Copying (your current files are backed up to ~/.cache first)"
        run "$DOTFILES/scripts/desktop-sync.sh" import
        if $noctalia_was_running || [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
            info "Starting Noctalia with the new settings"
            run setsid -f noctalia
        fi
        ok "Settings imported"
    else
        skip "Skipped. Later: $DOTFILES/scripts/desktop-sync.sh import"
    fi
fi

# ================================================================ 5. system config
if $do_system; then
    step "System config"

    sys="$DOTFILES/system"
    root_partuuid=$(findmnt -no PARTUUID / 2>/dev/null || true)
    root_uuid=$(findmnt -no UUID / 2>/dev/null || true)
    ts_uuid=$(sudo cat /etc/timeshift/timeshift.json 2>/dev/null |
        sed -n 's/.*"backup_device_uuid"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 || true)
    [[ -n "$ts_uuid" ]] || ts_uuid="$root_uuid"
    info "This machine: root PARTUUID ${root_partuuid:-?}, Timeshift device ${ts_uuid:-?}"

    rebuild_boot=false reload_sysctl=false restart_zram=false reload_udev=false
    tmpdir=$(mktemp -d); trap 'rm -rf "$tmpdir"' EXIT

    # Copy one file from system/ to /, filling in the placeholders. Returns 0 if it was changed.
    install_system_file() {
        local rel="$1" src="$sys/$1" dest="/$1" new="$tmpdir/new"
        if grep -q '@ROOT_PARTUUID@' "$src" && [[ -z "$root_partuuid" ]]; then
            warn "/$rel: couldn't find the root partition, skipped"; return 1
        fi
        sed -e "s|@ROOT_PARTUUID@|$root_partuuid|g" \
            -e "s|@TIMESHIFT_DEVICE_UUID@|$ts_uuid|g" \
            -e "s|@HOME@|$HOME|g" "$src" > "$new"

        # Timeshift writes its own statistics into its config: ignore those when comparing
        local cur="$tmpdir/cur"
        sudo cat "$dest" 2>/dev/null | grep -v -e '"snapshot_size"' -e '"snapshot_count"' > "$cur" || true
        if sudo test -f "$dest" && cmp -s "$new" "$cur"; then
            ok "$dest is up to date"; return 1
        fi
        if sudo test -f "$dest"; then
            info "$dest differs:"
            diff -u --color=always --label "$dest (now)" --label "$dest (repo)" "$cur" "$new" |
                sed 's/^/      /' || true
        else
            info "$dest is new:"
            sed 's/^/      + /' "$new"
        fi
        if ask "Apply $dest?"; then
            if sudo test -f "$dest"; then
                run sudo install -D -m 644 "$dest" "$BACKUP/system$dest"
                run sudo chown "$USER:" "$BACKUP/system$dest"
            fi
            run sudo install -D -m 644 "$new" "$dest"
            ok "$dest applied"
            return 0
        fi
        skip "$dest left as it is"; return 1
    }

    while IFS= read -r -d '' file; do
        rel="${file#"$sys/"}"
        case "$rel" in README.md) continue ;; esac
        if install_system_file "$rel"; then
            case "$rel" in
                etc/kernel/cmdline|etc/mkinitcpio.d/*) rebuild_boot=true ;;
                etc/sysctl.d/*) reload_sysctl=true ;;
                etc/systemd/zram-generator.conf) restart_zram=true ;;
                etc/udev/rules.d/*) reload_udev=true ;;
            esac
        fi
    done < <(find "$sys" -type f -print0 | sort -z)

    if $rebuild_boot && ask "Kernel cmdline or boot presets changed. Rebuild the boot images now (mkinitcpio -P)?"; then
        info "Rebuilding the unified kernel images (takes a minute)"
        run sudo mkinitcpio -P
        if command -v sbctl >/dev/null && sudo sbctl status 2>/dev/null | grep -q 'Installed:.*sbctl is installed'; then
            info "Signing for Secure Boot"
            run sudo sbctl sign-all
        fi
    fi
    if $reload_sysctl; then info "Loading the new kernel settings"; run sudo sysctl --system --quiet; fi
    if $reload_udev; then
        info "Reloading udev rules (headset mic mute)"
        run sudo udevadm control --reload
        run sudo udevadm trigger --subsystem-match=hidraw
    fi
    if $restart_zram; then
        info "Starting zram swap"
        run sudo systemctl daemon-reload
        run sudo systemctl restart systemd-zram-setup@zram0.service
    fi

    # ---- services
    info "Services"
    unit_exists() { systemctl list-unit-files --no-legend "$1" "$1.service" 2>/dev/null | grep -q .; }
    for svc in "${SERVICES_NOW[@]}" "${SERVICES_ENABLE[@]}"; do
        if ! unit_exists "$svc"; then skip "$svc: not installed"; continue; fi
        if systemctl is-enabled -q "$svc" 2>/dev/null; then ok "$svc enabled"; continue; fi
        if [[ " ${SERVICES_ENABLE[*]} " == *" $svc "* ]]; then
            run sudo systemctl enable "$svc"
        else
            run sudo systemctl enable --now "$svc"
        fi
        ok "$svc enabled"
    done
    if command -v ufw >/dev/null && ! sudo ufw status 2>/dev/null | grep -q 'Status: active'; then
        if ask "Turn on the firewall (ufw: block incoming, allow outgoing)?"; then
            run sudo ufw default deny incoming
            run sudo ufw default allow outgoing
            run sudo ufw --force enable
        fi
    fi

    # ---- hide the "Hyprland (uwsm-managed)" login entry
    if grep -q "$UWSM_SESSION" /etc/pacman.conf 2>/dev/null; then
        ok "uwsm login entry already hidden"
    elif ask "Hide the extra \"Hyprland (uwsm-managed)\" entry on the login screen?"; then
        run sudo sed -i "/^\[options\]/a NoExtract = $UWSM_SESSION" /etc/pacman.conf
        run sudo rm -f "/$UWSM_SESSION"
        ok "Hidden (pacman won't bring it back on updates)"
    fi

    # ---- Windows entry in systemd-boot (Windows on its own disk, started via the EFI shell)
    if sudo test -f /boot/loader/entries/windows.conf; then
        ok "Windows boot entry exists"
    elif [[ -f /usr/share/edk2-shell/x64/Shell.efi ]]; then
        info "A Windows boot entry needs the Windows EFI partition's name in the EFI shell (e.g. HD1d65535a1)."
        info "Find it with 'map -c' in the \"EFI Shell\" boot entry. Leave it empty to skip."
        alias_name=""
        $assume_yes || $dry_run || read -rp "  ${C2}?${R} Windows EFI shell name: " alias_name
        if [[ -n "$alias_name" ]]; then
            run sudo install -m 644 /usr/share/edk2-shell/x64/Shell.efi /boot/shellx64.efi
            entry="title   Windows
efi     /shellx64.efi
options -nointerrupt -nomap -noversion ${alias_name}:EFI\\Microsoft\\Boot\\Bootmgfw.efi"
            $dry_run || printf '%s\n' "$entry" | sudo tee /boot/loader/entries/windows.conf >/dev/null
            if command -v sbctl >/dev/null && sudo sbctl status 2>/dev/null | grep -q 'sbctl is installed'; then
                run sudo sbctl sign -s /boot/shellx64.efi
            fi
            ok "Windows boot entry added"
        else
            todo "Windows in the boot menu: boot the \"EFI Shell\" entry, find the Windows partition with 'map -c', then run this script again with --system"
        fi
    else
        skip "edk2-shell not installed, no Windows boot entry"
    fi

    # ---- Timeshift schedule
    if ls /etc/cron.d/timeshift-* >/dev/null 2>&1; then
        ok "Timeshift schedule active"
    else
        todo "Timeshift: open it once (sudo timeshift-launcher), check the settings and click Finish, that creates the schedule"
    fi
fi

# ================================================================ summary
step "Done"
[[ -d "$BACKUP" ]] && info "Backups of everything replaced: $BACKUP"

TODO+=(
    "Check the Hyprland config: hyprctl configerrors"
    "Monitors: adjust the connector names in hypr/.config/hypr/conf/monitor.lua (see hyprctl monitors)"
)
if $do_system; then
    TODO+=("Reboot, so the new kernel command line, boot images and services take effect")
else
    TODO+=("System config (sleep, boot images, zram, Timeshift, services): run again with --system")
fi
TODO+=(
    "Secure Boot (keys are never in this repo): put the firmware into Setup Mode, then
      sudo sbctl create-keys && sudo sbctl enroll-keys -m
      sudo sbctl sign -s /boot/EFI/systemd/systemd-bootx64.efi /boot/EFI/BOOT/BOOTX64.EFI /boot/shellx64.efi
      sudo mkinitcpio -P    (signs the kernel images too)
      sudo sbctl verify     then turn Secure Boot on, and back up /var/lib/sbctl somewhere safe"
    "Windows drive: add an /etc/fstab line for /mnt/windows (ntfs3, uid=1000,gid=1000,umask=022,windows_names,nofail) with its UUID from lsblk -f"
    "Hostname (if this is a new machine): sudo hostnamectl set-hostname NAME"
    "OpenLinkHub: set up your Corsair devices (RGB, profiles) again in its web UI"
)

printf '\n  %s%sLeft to do by hand:%s\n' "$B" "$C2" "$R"
n=0
for item in "${TODO[@]}"; do
    n=$((n + 1))
    printf '  %s%2d.%s %s\n' "$C" "$n" "$R" "$item"
done
printf '\n  %s✦ Enjoy your desktop!%s\n\n' "$C2" "$R"
