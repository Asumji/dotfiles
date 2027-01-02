#!/usr/bin/env bash
# Installs these dotfiles on a fresh (or existing) Arch Linux setup.
#
#   ./scripts/install.sh                      link the dotfiles, Noctalia plugins, Qt app/Noctalia/EasyEffects settings
#   ./scripts/install.sh --packages --system  everything: packages, dotfiles and system config
#
# Works in stages. Each stage lists exactly what it will do, then asks once [Y/n] (Enter = yes).
# A stage that needs a skipped one is skipped too, with a note which stage it needs.
#
# Options:
#   --packages    install the needed packages (pacman + yay/paru; offers to install yay)
#   --system      also apply the system config from system/ (kernel cmdline, boot images,
#                 zram, Timeshift, login screen, services, ...): shows a diff and asks before every file
#   --no-import   don't copy the Qt app / Noctalia / EasyEffects settings into place
#   --yes         don't ask, answer every question with yes
#   --dry-run     same stages and questions, but change nothing (only show the commands)
#
# Nothing gets deleted: files in the way of a link and replaced system files are backed up
# to ~/.cache/dotfiles-backup-<date>/ first. Safe to run again.

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP="$HOME/.cache/dotfiles-backup-$(date +%Y%m%d-%H%M%S)"

# ---------------------------------------------------------------- what gets installed

# Stow packages, each mirrors $HOME
STOW_PACKAGES=(hypr kitty nvim zsh fastfetch helium systemd wallpapers noctalia-plugins tuxblox cursors noctalia-theme)

# systemd user services from the systemd/ package (started with every Hyprland session)
USER_SERVICES=(easyeffects.service hs80-micmute.service steam-silent-shortcuts.service webcam-proxy.service)

# Created before stowing, so stow links only what's below them and doesn't turn these
# folders into symlinks (other programs keep their own files there)
PARENT_DIRS=(
    "$HOME/.config"
    "$HOME/.config/nvim"
    "$HOME/.config/noctalia"
    "$HOME/.config/fastfetch"
    "$HOME/Pictures"
    "$HOME/.local/share/noctalia/plugins"
    "$HOME/.local/bin"
    "$HOME/.local/share/icons"
    "$HOME/.icons"
    "$HOME/.config/systemd/user"
)

PACMAN_PACKAGES=(
    # core
    hyprland noctalia kitty neovim zsh zsh-theme-powerlevel10k fastfetch git stow base-devel
    xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
    # App theming (Crimson Orbit): qt6ct + Kvantum for Qt apps, Breeze icons, adw-gtk3 for GTK
    # apps
    qt6ct kvantum breeze-icons adw-gtk-theme
    # used by the scripts
    jq socat grim xorg-xrandr libpulse procps-ng xdotool xorg-xwininfo python alsa-utils
    # theme-apply.py rebuilds the cursor in the palette's colors (rsvg-convert)
    librsvg
    # Noctalia screen recorder plugin (ffmpeg: recording-trim.sh)
    slurp ffmpeg
    # apps referenced in the config
    luciole gvfs steam easyeffects kwallet kwallet-pam libsecret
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
    # login screen
    greetd noctalia-greeter
    # virtual camera (webcam-proxy.py); the module is built for both kernels, linux-lts-headers is above
    v4l2loopback-dkms linux-headers
)
AUR_PACKAGES=(helium-browser-bin ttf-meslo-nerd-font-powerlevel10k openlinkhub gpu-screen-recorder)

# Autoclicker: my fork of clickr (any key as the hotkey, saved settings), built from its PKGBUILD
CLICKR_PACKAGE=clickr-asumji
CLICKR_REPO=https://github.com/Asumji/clickr.git

# zsh plugins, cloned into ZSH_PLUGIN_DIR (sourced in zsh/.zshrc)
ZSH_PLUGIN_DIR="$HOME/.config/.zsh/plugins"
ZSH_PLUGINS=(https://github.com/zsh-users/zsh-autosuggestions)

# Enabled with --system (only the ones that are installed)
SERVICES_NOW=(NetworkManager bluetooth cups avahi-daemon cronie ufw fstrim.timer systemd-timesyncd systemd-boot-update openlinkhub tailscaled)
SERVICES_ENABLE=(nvidia-suspend nvidia-resume nvidia-hibernate)   # only take effect on sleep

# Login entries hidden from the login screen (only plain Hyprland stays). NoExtract in
# /etc/pacman.conf keeps package updates from bringing them back.
HIDDEN_SESSIONS=(
    usr/share/wayland-sessions/hyprland-uwsm.desktop
    usr/share/wayland-sessions/plasma.desktop
)

# ---------------------------------------------------------------- options

do_packages=false do_system=false do_import=true assume_yes=false dry_run=false
for arg in "$@"; do
    case "$arg" in
        --packages)   do_packages=true ;;
        --system)     do_system=true ;;
        --no-import)  do_import=false ;;
        --yes|-y)     assume_yes=true ;;
        --dry-run|-n) dry_run=true ;;
        -h|--help)    sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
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
    printf '   │     %sCrimson Orbit · Hyprland + Noctalia%s%s              │\n' "$D" "$R" "$C"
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
confirm() {   # confirm "question" -> 0 for yes. Enter = yes, y/yes/n/no in any case, asks again otherwise
    $assume_yes && { printf '  %s?%s %s %s(--yes)%s\n' "$C2" "$R" "$1" "$D" "$R"; return 0; }
    local answer
    while true; do
        if ! read -rp "  ${C2}?${R} $1 ${D}[Y/n]${R} " answer; then
            echo; warn "No input (stdin closed), taking that as no"; return 1
        fi
        case "${answer,,}" in
            ''|y|yes) return 0 ;;
            n|no)     return 1 ;;
            *)        printf '    %sPlease answer y or n (Enter = yes)%s\n' "$Y" "$R" ;;
        esac
    done
}

# ---------------------------------------------------------------- stages
# Every stage: header, then (if a stage it needs was skipped) a skip notice, otherwise the
# list of what it will do and one question. Its result is remembered for the stages after it.

declare -A STAGE_NUM=() STAGE_TITLE=() STAGE_DONE=()
plan() { printf '  %s•%s %s\n' "$C2" "$R" "$*"; }

stage() {   # stage KEY "Title"
    step "$2"
    STAGE_NUM[$1]=$STEP STAGE_TITLE[$1]=$2
}
needs() {   # needs KEY... -> 1 (and marks this stage skipped) if one of them was skipped
    local dep
    for dep in "$@"; do
        if [[ "${STAGE_DONE[$dep]:-}" == skipped ]]; then
            warn "Skipped: this stage needs stage ${STAGE_NUM[$dep]} (${STAGE_TITLE[$dep]}), which was skipped"
            STAGE_DONE[$current]=skipped
            return 1
        fi
    done
}
apply_stage() {   # after the plan list: ask once; remembers the answer
    $dry_run && printf '  %s(dry run: nothing is changed, whatever you answer)%s\n' "$D" "$R"
    if confirm "Apply this stage?"; then
        STAGE_DONE[$current]=applied
        return 0
    fi
    STAGE_DONE[$current]=skipped
    skip "Stage skipped"
    return 1
}
skip_stage() {   # skip_stage "reason": skipped without asking (nothing to do / can't run here)
    skip "$1"
    STAGE_DONE[$current]=skipped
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
printf '   %sEvery stage lists what it will do and asks first (Enter = yes).%s\n' "$D" "$R"

if $do_packages || $do_system; then
    info "Some stages need root, asking for your password once:"
    $dry_run || sudo -v
fi

# ================================================================ 1. packages
if $do_packages; then
    current=packages
    stage packages "Installing packages"
    pkgs=("${PACMAN_PACKAGES[@]}")
    $do_system && pkgs+=("${SYSTEM_PACKAGES[@]}")
    aur_helper=""
    for h in yay paru; do command -v "$h" >/dev/null && { aur_helper=$h; break; }; done

    plan "Install ${#pkgs[@]} packages from the official repos (already installed ones are skipped):"
    printf '    %s%s%s\n' "$D" "${pkgs[*]}" "$R" | fold -s -w 92 | sed '2,$s/^/    /'
    [[ -z "$aur_helper" ]] && plan "No AUR helper found: build yay from the AUR"
    plan "Install from the AUR with ${aur_helper:-yay}: ${AUR_PACKAGES[*]}"
    clickr_missing=true
    pacman -Qq "$CLICKR_PACKAGE" >/dev/null 2>&1 && clickr_missing=false
    input_group=false
    [[ " $(id -nG "$USER") " == *" input "* ]] || input_group=true
    $clickr_missing && plan "Build and install the autoclicker clickr from $CLICKR_REPO"
    $input_group && plan "Add $USER to the input group, needed by clickr (asks again)"
    plan "Clone the zsh plugins into ${ZSH_PLUGIN_DIR/#$HOME/\~} (existing ones are skipped): ${ZSH_PLUGINS[*]##*/}"

    if apply_stage; then
        run sudo pacman -S --needed "${pkgs[@]}"
        if [[ -z "$aur_helper" ]]; then
            info "Building yay-bin from the AUR"
            tmp=$(mktemp -d)
            run git clone https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
            $dry_run || (cd "$tmp/yay-bin" && makepkg -si --noconfirm)
            rm -rf "$tmp"
            command -v yay >/dev/null && aur_helper=yay
        fi
        if [[ -n "$aur_helper" ]] || $dry_run; then
            run "${aur_helper:-yay}" -S --needed "${AUR_PACKAGES[@]}"
        else
            warn "yay couldn't be built, skipped the AUR packages"
            todo "Install from the AUR: ${AUR_PACKAGES[*]}"
        fi
        if $clickr_missing; then
            info "Building clickr"
            tmp=$(mktemp -d)
            # -r: removes Rust again if it was only installed for this build
            if run git clone --depth 1 "$CLICKR_REPO" "$tmp/clickr" &&
                { $dry_run || (cd "$tmp/clickr/packaging/arch" && makepkg -sir --noconfirm); }; then
                $dry_run || ok "clickr installed"
            else
                warn "clickr couldn't be built, skipped"
                todo "Install the autoclicker: git clone $CLICKR_REPO, then makepkg -si in clickr/packaging/arch"
            fi
            rm -rf "$tmp"
        fi
        if $input_group; then
            info "clickr's hotkey needs the input group. It lets every program you run read all key presses."
            if confirm "Add $USER to the input group?"; then
                run sudo usermod -aG input "$USER"
                todo "Log out and back in, so clickr can use the input group"
            else
                skip "Not added: clickr won't start clicking until you do (sudo usermod -aG input $USER)"
            fi
        fi
        run mkdir -p "$ZSH_PLUGIN_DIR"
        for url in "${ZSH_PLUGINS[@]}"; do
            [[ -d "$ZSH_PLUGIN_DIR/${url##*/}" ]] || run git clone --depth 1 "$url" "$ZSH_PLUGIN_DIR/${url##*/}"
        done
        ok "Packages done"
    fi
fi

# ================================================================ 2. links
current=links
stage links "Linking the dotfiles"

link_deps=()
command -v stow >/dev/null || link_deps+=(packages)
if needs "${link_deps[@]}"; then
    if ! command -v stow >/dev/null && ! $dry_run; then
        fail "GNU stow is missing: sudo pacman -S stow (or run with --packages)"
        skip_stage "Can't link without stow"
    else
        # What's in the way of a link (gets moved to the backup)?
        in_the_way=()
        present=()
        for pkg in "${STOW_PACKAGES[@]}"; do
            [[ -d "$DOTFILES/$pkg" ]] || continue
            present+=("$pkg")
            while IFS= read -r -d '' src; do
                rel="${src#"$DOTFILES/$pkg/"}"
                target="$HOME/$rel"
                # Nothing there, or it already resolves to this repo's file (directly or via a linked folder)
                [[ -e "$target" || -L "$target" ]] || continue
                [[ "$(realpath -m "$target")" == "$(realpath -m "$src")" ]] && continue
                in_the_way+=("$rel")
            done < <(find "$DOTFILES/$pkg" \( -type f -o -type l \) -print0)
        done
        missing_dirs=()
        for dir in "${PARENT_DIRS[@]}"; do [[ -d "$dir" ]] || missing_dirs+=("${dir/#$HOME/\~}"); done

        (( ${#missing_dirs[@]} )) && plan "Create folders: ${missing_dirs[*]}"
        plan "Link into your home folder with stow: ${present[*]}"
        if (( ${#in_the_way[@]} )); then
            plan "Move ${#in_the_way[@]} existing file(s) that are in the way to ${BACKUP/#$HOME/\~}/home:"
            for rel in "${in_the_way[@]}"; do printf '      %s~/%s%s\n' "$D" "$rel" "$R"; done
        fi
        plan "Make the scripts executable"
        plan "Enable the systemd user services: ${USER_SERVICES[*]}"

        if apply_stage; then
            for dir in "${PARENT_DIRS[@]}"; do [[ -d "$dir" ]] || run mkdir -p "$dir"; done
            for rel in "${in_the_way[@]}"; do
                run mkdir -p "$BACKUP/home/$(dirname "$rel")"
                run mv "$HOME/$rel" "$BACKUP/home/$rel"
            done
            run stow --restow --dir="$DOTFILES" --target="$HOME" "${present[@]}"
            run chmod +x "$DOTFILES"/hypr/.config/hypr/scripts/*.sh "$DOTFILES"/hypr/.config/hypr/scripts/*.py \
                "$DOTFILES"/scripts/*.sh "$DOTFILES"/tuxblox/.local/bin/*
            run systemctl --user daemon-reload
            run systemctl --user enable "${USER_SERVICES[@]}"
            ok "Dotfiles linked"
        fi
    fi
fi

# ================================================================ 3. Noctalia plugins
current=plugins
stage plugins "Noctalia plugins"

noctalia_settings="$DOTFILES/noctalia/settings.toml"
mapfile -t plugin_ids < <(
    [[ -f "$noctalia_settings" ]] &&
    awk '/^\[plugins\]/ { p = 1; next } /^\[/ { p = 0 } p && /^enabled[[:space:]]*=/' "$noctalia_settings" |
    grep -o '"[^"]*"' | tr -d '"'
)
noctalia_was_running=false
pgrep -x noctalia >/dev/null && noctalia_was_running=true
noctalia_ready() { noctalia msg plugins list >/dev/null 2>&1; }

plugin_deps=(links)
command -v noctalia >/dev/null || plugin_deps+=(packages)
if needs "${plugin_deps[@]}"; then
    if (( ${#plugin_ids[@]} == 0 )); then
        skip_stage "No plugins listed in noctalia/settings.toml"
    elif ! command -v noctalia >/dev/null && ! $dry_run; then
        warn "Noctalia isn't installed"
        todo "Install Noctalia, then run this script again from Hyprland to install its plugins"
        skip_stage "Can't install plugins without Noctalia"
    elif ! $noctalia_was_running && [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && ! $dry_run; then
        warn "Noctalia isn't running and this isn't a Hyprland session"
        todo "Log in to Hyprland and run this script again to install the Noctalia plugins: ${plugin_ids[*]}"
        skip_stage "Plugins are installed through the running shell"
    else
        $noctalia_was_running || plan "Start Noctalia (plugins are installed through the running shell)"
        plan "Fetch and enable: ${plugin_ids[*]}"
        if apply_stage; then
            if ! $noctalia_was_running && ! $dry_run; then
                info "Starting Noctalia"
                setsid -f noctalia >/dev/null 2>&1
                for _ in $(seq 30); do noctalia_ready && break; sleep 0.5; done
            fi
            for id in "${plugin_ids[@]}"; do
                if $dry_run; then
                    printf '    %s$ noctalia msg plugins enable %s%s\n' "$D" "$id" "$R"
                elif noctalia msg plugins enable "$id" >/dev/null 2>&1; then
                    ok "$id"
                else
                    fail "$id could not be enabled"
                    todo "Enable the Noctalia plugin by hand: noctalia msg plugins enable $id"
                fi
            done
        fi
    fi
fi

# ================================================================ 4. Qt app, Noctalia + EasyEffects settings
if $do_import; then
    current=import
    stage import "Qt app, Noctalia + EasyEffects settings"
    if needs plugins; then
        # Which of the current settings differ from the repo's copies?
        # (not the color files: theme-apply.py writes those in the colors of Noctalia's palette)
        differ=()
        while IFS= read -r -d '' f; do
            rel=${f#"$DOTFILES/apptheme/config/"}
            [[ "$rel" == kdeglobals || "$rel" == Kvantum/CrimsonOrbit/* ]] && continue
            [[ -e "$HOME/.config/$rel" ]] && ! cmp -s "$f" "$HOME/.config/$rel" && differ+=("~/.config/$rel")
        done < <(find "$DOTFILES/apptheme/config" -type f -print0 2>/dev/null)
        live_noctalia="$HOME/.local/state/noctalia/settings.toml"
        [[ -e "$live_noctalia" && -e "$noctalia_settings" ]] && ! cmp -s "$live_noctalia" "$noctalia_settings" &&
            differ+=("~/.local/state/noctalia/settings.toml")
        [[ -d "$HOME/.config/easyeffects" && -d "$DOTFILES/easyeffects/config/easyeffects" ]] &&
            ! diff -rq "$DOTFILES/easyeffects/config/easyeffects" "$HOME/.config/easyeffects" >/dev/null 2>&1 &&
            differ+=("~/.config/easyeffects")

        running=()
        pgrep -x noctalia >/dev/null && running+=(Noctalia)
        pgrep -x easyeffects >/dev/null && running+=(EasyEffects)

        plan "Copy the repo's settings into place (desktop-sync.sh import): app theming (qt6ct, Kvantum,"
        printf '    Luciole settings, GTK dark theme), Noctalia (bar, plugins, theme, desktop widgets), EasyEffects (effects, presets)\n'
        plan "Color the Qt/KDE apps, Luciole, Hyprland borders and the cursor from Noctalia's palette (theme-apply.py)"
        plan "Tell GTK 4 / portal apps to use the dark theme (gsettings), open folders in Luciole"
        plan "Back up your current files to ~/.cache/desktop-config-backup-<date> first"
        (( ${#running[@]} )) && plan "Stop ${running[*]} while copying, then start them again"
        if (( ${#differ[@]} )); then
            warn "${#differ[@]} of your current settings differ from the repo's copies and would be replaced:"
            for f in "${differ[@]}"; do printf '      %s%s%s\n' "$D" "$f" "$R"; done
            info "If this PC has the newer settings, answer n and save them to the repo instead:"
            info "  $DOTFILES/scripts/desktop-sync.sh export"
        fi

        if apply_stage; then
            for app in "${running[@]}"; do
                proc=${app,,}
                run pkill -x "$proc"
                $dry_run || { for _ in $(seq 20); do pgrep -x "$proc" >/dev/null || break; sleep 0.25; done; }
            done
            # desktop-sync.sh asks again if something is running; it was stopped above, so answer for it
            if $dry_run; then
                run "$DOTFILES/scripts/desktop-sync.sh" import
            else
                printf '    %s$ %s%s\n' "$D" "$DOTFILES/scripts/desktop-sync.sh import" "$R"
                "$DOTFILES/scripts/desktop-sync.sh" import <<< y
            fi
            for app in "${running[@]}"; do
                case "$app" in
                    Noctalia)    run setsid -f noctalia ;;
                    EasyEffects) run systemctl --user restart easyeffects.service ;;
                esac
            done
            if [[ " ${running[*]} " != *" Noctalia "* && -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
                run setsid -f noctalia
            fi
            if command -v gsettings >/dev/null; then
                run gsettings set org.gnome.desktop.interface gtk-theme adw-gtk3-dark
                run gsettings set org.gnome.desktop.interface color-scheme prefer-dark
                run gsettings set org.gnome.desktop.interface icon-theme breeze-dark
                run gsettings set org.gnome.desktop.interface cursor-theme CrimsonOrbit-Live
            fi
            # Folders opened by apps (xdg-open) go to Luciole, not kitty
            command -v xdg-mime >/dev/null && run xdg-mime default dev.noctalia.luciole.desktop inode/directory
            ok "Settings imported"
        fi
    fi
fi

# ================================================================ 5. system config
if $do_system; then
    current=system
    stage system "System config"

    sys="$DOTFILES/system"
    root_partuuid=$(findmnt -no PARTUUID / 2>/dev/null || true)
    root_uuid=$(findmnt -no UUID / 2>/dev/null || true)
    ts_uuid=$(sudo cat /etc/timeshift/timeshift.json 2>/dev/null |
        sed -n 's/.*"backup_device_uuid"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 || true)
    [[ -n "$ts_uuid" ]] || ts_uuid="$root_uuid"
    tmpdir=$(mktemp -d); trap 'rm -rf "$tmpdir"' EXIT

    # Fill the placeholders of system/REL into $tmpdir/new and the current file into $tmpdir/cur.
    # Prints its state: new / differs / same / no-root
    prepare_system_file() {
        local rel="$1" src="$sys/$1" dest="/$1"
        if grep -q '@ROOT_PARTUUID@' "$src" && [[ -z "$root_partuuid" ]]; then echo no-root; return; fi
        sed -e "s|@ROOT_PARTUUID@|$root_partuuid|g" \
            -e "s|@TIMESHIFT_DEVICE_UUID@|$ts_uuid|g" \
            -e "s|@HOME@|$HOME|g" \
            -e "s|@USER@|$USER|g" "$src" > "$tmpdir/new"
        # Timeshift writes its own statistics into its config: ignore those when comparing
        sudo cat "$dest" 2>/dev/null | grep -v -e '"snapshot_size"' -e '"snapshot_count"' > "$tmpdir/cur" || true
        if ! sudo test -f "$dest"; then echo new
        elif cmp -s "$tmpdir/new" "$tmpdir/cur"; then echo same
        else echo differs
        fi
    }

    # ---- collect what this stage would do
    sys_files=() sys_states=()
    while IFS= read -r -d '' file; do
        rel="${file#"$sys/"}"
        [[ "$rel" == README.md ]] && continue
        sys_files+=("$rel"); sys_states+=("$(prepare_system_file "$rel")")
    done < <(find "$sys" -type f -print0 | sort -z)

    unit_exists() { systemctl list-unit-files --no-legend "$1" "$1.service" 2>/dev/null | grep -q .; }
    to_enable=()
    for svc in "${SERVICES_NOW[@]}" "${SERVICES_ENABLE[@]}"; do
        unit_exists "$svc" && ! systemctl is-enabled -q "$svc" 2>/dev/null && to_enable+=("$svc")
    done
    ufw_off=false
    command -v ufw >/dev/null && ! sudo ufw status 2>/dev/null | grep -q 'Status: active' && ufw_off=true
    # Login screen: greetd + Noctalia Greeter replaces whatever display manager is enabled
    dm_link=$(readlink /etc/systemd/system/display-manager.service 2>/dev/null || true)
    dm_now=${dm_link##*/}
    dm_switch=false
    unit_exists greetd && [[ "$dm_now" != greetd.service ]] && dm_switch=true
    greeter_setup=false
    command -v noctalia-greeter-apply-appearance >/dev/null &&
        ! sudo test -f /var/lib/noctalia-greeter/greeter.toml && greeter_setup=true
    sessions_shown=()
    for s in "${HIDDEN_SESSIONS[@]}"; do
        grep -q "^NoExtract.*$s" /etc/pacman.conf 2>/dev/null || sessions_shown+=("$s")
    done
    win_entry=false
    sudo test -f /boot/loader/entries/windows.conf || { [[ -f /usr/share/edk2-shell/x64/Shell.efi ]] && win_entry=true; }

    info "This machine: root PARTUUID ${root_partuuid:-?}, Timeshift device ${ts_uuid:-?}"
    changes=0
    for i in "${!sys_files[@]}"; do
        case "${sys_states[$i]}" in
            new)     plan "Add /${sys_files[$i]} (new; shows it and asks again)"; changes=$((changes + 1)) ;;
            differs) plan "Update /${sys_files[$i]} (shows the diff and asks again; old file backed up)"; changes=$((changes + 1)) ;;
            no-root) warn "/${sys_files[$i]}: couldn't find the root partition, left alone" ;;
        esac
    done
    plan "Then, depending on what changed: rebuild the boot images (+ Secure Boot signing), reload sysctl / udev, restart zram, load the virtual camera"
    (( ${#to_enable[@]} )) && plan "Enable services: ${to_enable[*]}" && changes=$((changes + 1))
    $greeter_setup && plan "Set up Noctalia Greeter (noctalia-greeter-apply-appearance --setup-system)" && changes=$((changes + 1))
    $dm_switch && plan "Login screen: ${dm_now:-none} -> greetd + Noctalia Greeter, from the next boot (asks again)" && changes=$((changes + 1))
    $ufw_off && plan "Turn on the firewall (ufw: block incoming, allow outgoing; asks again)" && changes=$((changes + 1))
    ((${#sessions_shown[@]})) && plan "Hide extra login entries (uwsm Hyprland, Plasma): ${sessions_shown[*]##*/} (asks again)" && changes=$((changes + 1))
    $win_entry && plan "Offer a Windows entry for systemd-boot (asks for the EFI shell name)" && changes=$((changes + 1))
    plan "Check the Timeshift schedule"

    if (( changes == 0 )); then
        ok "Everything is already up to date"
        STAGE_DONE[$current]=applied
    elif apply_stage; then
        rebuild_boot=false reload_sysctl=false restart_zram=false reload_udev=false load_camera=false
        for i in "${!sys_files[@]}"; do
            rel="${sys_files[$i]}" dest="/${sys_files[$i]}"
            case "${sys_states[$i]}" in
                same)    ok "$dest is up to date"; continue ;;
                no-root) continue ;;
            esac
            prepare_system_file "$rel" >/dev/null
            if [[ "${sys_states[$i]}" == differs ]]; then
                info "$dest differs:"
                diff -u --color=always --label "$dest (now)" --label "$dest (repo)" "$tmpdir/cur" "$tmpdir/new" |
                    sed 's/^/      /' || true
            else
                info "$dest is new:"
                sed 's/^/      + /' "$tmpdir/new"
            fi
            if confirm "Apply $dest?"; then
                if [[ "${sys_states[$i]}" == differs ]]; then
                    run sudo install -D -m 644 "$dest" "$BACKUP/system$dest"
                    run sudo chown "$USER:" "$BACKUP/system$dest"
                fi
                run sudo install -D -m 644 "$tmpdir/new" "$dest"
                ok "$dest applied"
                case "$rel" in
                    etc/kernel/cmdline|etc/mkinitcpio.d/*) rebuild_boot=true ;;
                    etc/sysctl.d/*) reload_sysctl=true ;;
                    etc/systemd/zram-generator.conf) restart_zram=true ;;
                    etc/udev/rules.d/*) reload_udev=true ;;
                    etc/modprobe.d/v4l2loopback.conf|etc/modules-load.d/v4l2loopback.conf) load_camera=true ;;
                esac
            else
                skip "$dest left as it is"
            fi
        done

        if $rebuild_boot && confirm "Kernel cmdline or boot presets changed. Rebuild the boot images now (mkinitcpio -P)?"; then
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
        if $load_camera; then
            info "Loading the virtual camera (v4l2loopback)"
            run sudo modprobe v4l2loopback ||
                warn "Couldn't load it, probably a kernel update is waiting for a reboot: it loads at the next boot"
        fi
        if $restart_zram; then
            info "Starting zram swap"
            run sudo systemctl daemon-reload
            run sudo systemctl restart systemd-zram-setup@zram0.service
        fi

        # ---- services
        for svc in "${to_enable[@]}"; do
            if [[ " ${SERVICES_ENABLE[*]} " == *" $svc "* ]]; then
                run sudo systemctl enable "$svc"
            else
                run sudo systemctl enable --now "$svc"
            fi
            ok "$svc enabled"
        done
        if $ufw_off && confirm "Turn on the firewall (ufw: block incoming, allow outgoing)?"; then
            run sudo ufw default deny incoming
            run sudo ufw default allow outgoing
            run sudo ufw --force enable
        fi

        # ---- login screen: greetd + Noctalia Greeter (its config and PAM file come from system/)
        if $greeter_setup; then
            run sudo noctalia-greeter-apply-appearance --setup-system
            ok "Noctalia Greeter set up"
        fi
        if $dm_switch && confirm "Switch the login screen to greetd + Noctalia Greeter (from the next boot)?"; then
            [[ -n "$dm_now" ]] && run sudo systemctl disable "$dm_now"
            run sudo systemctl enable greetd.service
            ok "greetd enabled, takes over at the next boot"
            todo "After the first login: noctalia msg greeter-sync (copies wallpaper, colors and monitor layout to the login screen)"
        fi

        # ---- hide the extra login entries (only plain Hyprland stays)
        if ((${#sessions_shown[@]})) && confirm "Hide the extra login entries (${sessions_shown[*]##*/})?"; then
            for s in "${sessions_shown[@]}"; do
                run sudo sed -i "/^\[options\]/a NoExtract = $s" /etc/pacman.conf
                run sudo rm -f "/$s"
            done
            ok "Hidden (pacman won't bring them back on updates)"
        fi

        # ---- Windows entry in systemd-boot (Windows on its own disk, started via the EFI shell)
        if $win_entry; then
            info "A Windows boot entry needs the Windows EFI partition's name in the EFI shell (e.g. HD1d65535a1)."
            info "Find it with 'map -c' in the \"EFI Shell\" boot entry. Leave it empty to skip."
            alias_name=""
            $assume_yes || read -rp "  ${C2}?${R} Windows EFI shell name: " alias_name || true
            if [[ -n "$alias_name" ]]; then
                run sudo install -m 644 /usr/share/edk2-shell/x64/Shell.efi /boot/shellx64.efi
                entry="title   Windows
efi     /shellx64.efi
options -nointerrupt -nomap -noversion ${alias_name}:EFI\\Microsoft\\Boot\\Bootmgfw.efi"
                printf '    %s$ (write /boot/loader/entries/windows.conf)%s\n' "$D" "$R"
                $dry_run || printf '%s\n' "$entry" | sudo tee /boot/loader/entries/windows.conf >/dev/null
                if command -v sbctl >/dev/null && sudo sbctl status 2>/dev/null | grep -q 'sbctl is installed'; then
                    run sudo sbctl sign -s /boot/shellx64.efi
                fi
                ok "Windows boot entry added"
            else
                todo "Windows in the boot menu: boot the \"EFI Shell\" entry, find the Windows partition with 'map -c', then run this script again with --system"
            fi
        fi
    fi

    # ---- Timeshift schedule (only checked)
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
    "Windows drive (read-only on purpose, works even when Windows left it marked dirty): add to /etc/fstab
      UUID=<from lsblk -f>  /mnt/windows  ntfs-3g  ro,uid=1000,gid=1000,umask=022,nofail,x-gvfs-show,x-gvfs-name=Windows  0 0
      (needs ntfs-3g; x-gvfs-show lists it in Luciole; remount with the zsh alias mntWin)"
    "Hostname (if this is a new machine): sudo hostnamectl set-hostname NAME"
    "OpenLinkHub: set up your Corsair devices (RGB, profiles) again in its web UI"
    "Bongo Cat: Steam → Properties → Launch Options: %command% -monitor 3 (keeps it on the HP)"
)

printf '\n  %s%sLeft to do by hand:%s\n' "$B" "$C2" "$R"
n=0
for item in "${TODO[@]}"; do
    n=$((n + 1))
    printf '  %s%2d.%s %s\n' "$C" "$n" "$R" "$item"
done
printf '\n  %s✦ Enjoy your desktop!%s\n\n' "$C2" "$R"
