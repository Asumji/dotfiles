# dotfiles

My Arch Linux desktop: **Hyprland** with the **Noctalia** shell, themed in **Crimson Orbit**,
from the login screen to the apps. Dual boot with Windows on a separate SSD, NVIDIA RTX 3060,
three monitors.

![Preview: Hyprland with the glass Noctalia bar, desktop widgets and fastfetch in kitty](assets/preview.webp)

## Overview

| Area | What's set up |
|---|---|
| Hyprland | Lua config split into modules, Crimson Orbit theme (subtle rotating crimson border and glow, glass blur, springy animations), 3-monitor layout, virtual desktops, smart gaps (a lone window fills its screen), window moves across screens, minimize to a hidden drawer |
| Noctalia | Glass look (see-through blurred bar with translucent widget pills, glass panels), bar always on the main monitor and auto-hidden on the side monitors, desktop widgets, launcher, notifications, lock screen, wallpaper; plugins for screen recording and a custom "Minimized Windows" taskbar |
| Login screen | greetd + Noctalia Greeter: same wallpaper, colors and monitor layout as the shell; unlocks KWallet with the login password |
| Colors from the wallpaper | The Crimson Orbit colors of the apps, Hyprland borders and the cursor follow Noctalia's palette: change the wallpaper (with wallpaper colors on) and everything is recolored; pick the `CrimsonOrbit` palette for the original look (see [Colors from Noctalia's palette](#colors-from-noctalias-palette)) |
| Cursor | Crimson Orbit: near-black glass cursors with a faint crimson edge (`cursors/`, built by `scripts/build-cursors.py`), used by Hyprland, GTK, Qt and XWayland; rebuilt in the palette's colors as `CrimsonOrbit-Live` |
| App theming | Qt apps in Crimson Orbit through qt6ct + Kvantum, GTK apps dark with adw-gtk3; no Plasma involved (copied, see [Noctalia, app theming and EasyEffects](#noctalia-app-theming-and-easyeffects-copied-not-linked)) |
| kitty | MesloLGS NF 10, 40 % transparent, cursor trail, right click pastes |
| Neovim | Minimal `init.lua`: 4-wide indentation with spaces, see-through background with a trace of grey (its opacity, 0.8, is set in kitty.conf: `transparent_background_colors`) |
| fastfetch | Boxed layout with hardware / software / desktop / uptime sections and OS age (based on [harilvfs](https://github.com/harilvfs/fastfetch), `old-days` branch; disks moved above memory so the tree stays connected with any number of drives) |
| zsh | Powerlevel10k prompt, zsh-autosuggestions (grey suggestions from history, accept with →), fastfetch on start, aliases (`nv`, `ll`, `py`, `shortcuts`, `desktops`, `mntWin`, `sTailscale`) |
| Extras | Bongo Cat overlay, Steam games in the launcher (start Steam silently), minimized windows muted, KWallet as keyring in Hyprland, TuxBlox (Roblox Studio) window fix |

## Repo layout

```
dotfiles/
├── hypr/               stow package -> ~/.config/hypr, ~/.config/xdg-desktop-portal (file picker)
│   └── .config/hypr/
│       ├── hyprland.lua          entry point, loads conf/*
│       ├── conf/                 monitor, autostart, binds, windowrules, theme, ...
│       └── scripts/              helper scripts (see below)
├── kitty/              stow package -> ~/.config/kitty
├── nvim/               stow package -> ~/.config/nvim
├── zsh/                stow package -> ~/.zshrc, ~/.p10k.zsh
├── fastfetch/          stow package -> ~/.config/fastfetch/config.jsonc
├── helium/             stow package -> ~/.config/helium-browser-flags.conf (KWallet as keyring)
├── systemd/            stow package -> ~/.config/systemd/user: background services (see Autostart)
├── cursors/            stow package -> ~/.local/share/icons/CrimsonOrbit (cursor theme), ~/.icons/default
├── noctalia-theme/     stow package -> ~/.config/noctalia: CrimsonOrbit palette, palette template + hook
├── tuxblox/            stow package -> ~/.local/bin/tuxblox-mapwindows
├── wallpapers/         stow package -> ~/Pictures/Wallpapers
├── noctalia-plugins/   stow package -> ~/.local/share/noctalia/plugins/minimized-windows
├── assets/            README images (preview.webp)
├── system/             files for /etc, applied by install.sh --system (see system/README.md)
├── apptheme/           Qt/GTK app theming: qt6ct, Kvantum, kdeglobals, GTK settings (desktop-sync.sh,
│                       the color files are templates for theme-apply.py)
├── theme/              hypr-colors.lua, luciole-colors.toml: Hyprland and Luciole colors, templates
│                       for theme-apply.py
├── noctalia/           copy of Noctalia's settings     (desktop-sync.sh), per-wallpaper/: widget
│                       layout and palette style per wallpaper (theme-apply.py --wallpaper)
├── easyeffects/        copy of EasyEffects' settings  (desktop-sync.sh)
├── scripts/
│   ├── install.sh      installs everything (packages, links, plugins, settings, system)
│   ├── keybinds.sh     lists every Hyprland shortcut and what it runs (alias: shortcuts)
│   ├── build-cursors.py rebuilds the cursor theme in cursors/ (needs librsvg)
│   ├── theme-apply.py  recolors apps, Hyprland and cursor with Noctalia's palette
│   └── desktop-sync.sh export/import for Qt app theming + Noctalia + EasyEffects
└── LICENSE
```

### Hyprland modules (`hypr/.config/hypr/conf/`)

| File | Contents |
|---|---|
| `monitor.lua` | Monitor layout DELL (DP-1) / MSI (HDMI-A-2, main) / HP (DP-2), workspaces of the virtual desktops |
| `autostart.lua` | Everything started at login (see [Autostart](#autostart)) |
| `binds.lua` | Keybinds (see [Keybinds](#keybinds)) |
| `windowrules.lua` | Noctalia settings window, file picker, blur layers, Bongo Cat overlay |
| `crimson_orbit.lua` | Theme: colors, borders, gaps, blur, shadows, animations, Qt apps use qt6ct (Kvantum style); loads `theme_colors.lua` (colors from Noctalia's palette, generated) last. Remove its `require` in `hyprland.lua` to revert |
| `misc.lua`, `general.lua`, `decoration.lua`, `animations.lua`, `input.lua`, `layouts.lua`, `gestures.lua`, `environments.lua` | Base settings |

### Helper scripts (`hypr/.config/hypr/scripts/`)

| Script | Purpose |
|---|---|
| `move-window.sh` | SUPER + SHIFT + arrows: move a window, across monitors at the edges; un-fullscreens the target monitor |
| `minimize-window.sh` | SUPER + M: silent snapshot for the hover preview, then minimize |
| `restore-window.sh` | Restores a minimized window to the screen it was minimized on and focuses it |
| `desktop.sh` | Virtual desktops: switches all monitors together (new / next / prev / go N / move N); `list` shows all desktops and their windows (alias `desktops`); `reset` moves every window back to desktop 1 |
| `recording-trim.sh` | Post-save script of Noctalia's screen recorder: cuts the first 1.5 s (gpu-screen-recorder's audio stutters while starting), re-encoded on the GPU; replays untouched, log in `~/.cache/recording-trim.log` |
| `hs80-micmute.py` | Background helper for the Corsair HS80 MAX: flipping the mic up/down mutes/unmutes it in PipeWire, pressing the volume wheel plays/pauses media, turning it on evens out the left/right volume (see Notes) |
| `webcam-proxy.py` | Virtual camera "Webcam Proxy" for Discord & co., turns the real webcam on only while an app uses it (see Notes) |
| `minimized-windows.sh` | Background helper: mutes minimized windows, deletes their snapshots on restore/close/logout, cleans leftovers at login |
| `bongocat-fit.sh` | Stretches the Bongo Cat window over a monitor (by name or left-to-right number) |
| `xwayland-primary.sh` | Makes a monitor the XWayland primary (X11 games open there; fixes Bongo Cat's monitor list) |
| `steam-silent-shortcuts.sh` | Adds `-silent` to Steam's game shortcuts so launching a game keeps Steam in the tray |
| `steam-desktop-sync.sh` | Only for Flatpak Steam (disabled): creates launcher entries for games |

## Dependencies

All from the official repos unless marked **AUR** (or, for clickr, built from my fork).

**Core**

```bash
sudo pacman -S --needed hyprland noctalia kitty neovim git stow \
    zsh zsh-theme-powerlevel10k fastfetch \
    xdg-desktop-portal-hyprland xdg-desktop-portal-gtk

# zsh plugin (sourced in .zshrc)
git clone --depth 1 https://github.com/zsh-users/zsh-autosuggestions ~/.config/.zsh/plugins/zsh-autosuggestions
```

**App theming**

```bash
sudo pacman -S --needed qt6ct kvantum breeze-icons adw-gtk-theme librsvg
```

`qt6ct` (`QT_QPA_PLATFORMTHEME=qt6ct` in `crimson_orbit.lua`) gives Qt apps the Kvantum
style with the Crimson Orbit theme, Breeze Dark icons and Inter. KDE apps like EasyEffects also
read their colors and "kitty as terminal" from `kdeglobals`. GTK apps use `adw-gtk3-dark`
(install.sh also sets it with `gsettings` for GTK 4 and portal apps). install.sh also makes Luciole the default for folders
(`xdg-mime default dev.noctalia.luciole.desktop inode/directory`); without it apps open folders in kitty.

**Login screen** (installed and switched to by `install.sh --system`)

```bash
sudo pacman -S --needed greetd noctalia-greeter
```

**Used by the scripts**

```bash
sudo pacman -S --needed jq socat grim xorg-xrandr libpulse procps-ng xdotool xorg-xwininfo python alsa-utils \
    v4l2loopback-dkms linux-headers ffmpeg
```

| Package | Needed for |
|---|---|
| `jq` | Reading Hyprland's JSON (`hyprctl -j`) in every script |
| `socat` | Listening to Hyprland events (minimized windows helper, Noctalia plugins) |
| `grim` | Snapshots of minimized windows |
| `xorg-xrandr` | Setting the XWayland primary monitor |
| `libpulse` | `pactl`, muting minimized windows (works with PipeWire) |
| `procps-ng` | `ps`, finding a window's child processes |
| `xdotool`, `xorg-xwininfo` | `tuxblox-mapwindows`, showing TuxBlox's hidden Wine windows |
| `python` | `hs80-micmute.py`, the headset's flip-to-mute; `webcam-proxy.py` |
| `alsa-utils` | `amixer`, `hs80-micmute.py` sets the headset's hardware volume with it |
| `v4l2loopback-dkms`, `linux-headers`, `ffmpeg` | `webcam-proxy.py`, the virtual camera (`linux-lts-headers` too for the LTS kernel) |

**Apps referenced in the config**

```bash
sudo pacman -S --needed luciole gvfs steam easyeffects kwallet kwallet-pam libsecret
yay -S helium-browser-bin openlinkhub gpu-screen-recorder   # AUR: Helium browser (default browser), Corsair device service, screen recorder
```

- `luciole`: file manager by the Noctalia team; `gvfs` gives it the trash, drives and network
  folders. It hides fstab drives outside `/media`; the option `x-gvfs-show` shows them.
  It is also the Open / Save dialog of apps that use the desktop portal
  (`hypr/.config/xdg-desktop-portal/hyprland-portals.conf`; GTK's dialog is the fallback).
- `kwallet-pam`: unlocks KWallet with the login password (greetd's PAM file in `system/`,
  `pam_kwallet_init` in Hyprland), so apps (e.g. Claude) find a keyring. Helium is told to
  always use it (`helium/`), otherwise it may pick another keyring and log you out of every site
- `easyeffects`: started in the background (systemd user service)
- `steam`: native Steam; Bongo Cat is a Steam game (app id 3419430)
- `openlinkhub`: Corsair devices (RGB, headset) without iCUE; runs as the `openlinkhub` system service

**Other apps**

```bash
sudo pacman -S --needed avidemux-qt tailscale
```

- `avidemux-qt`: cutting videos and exporting them smaller. On Wayland + NVIDIA the preview
  stays transparent until you set Edit → Preferences → Display → Video Display to **Qt**
  (if needed, also turn off VDPAU under HW Accel)
- `tailscale`: VPN between my devices; `tailscaled` is enabled by the install script, connect
  with `sudo tailscale up`
- `clickr`: autoclicker for the terminal, [my fork](https://github.com/Asumji/clickr) with any
  key or mouse button as the hotkey and saved settings. Not in the repos or the AUR: the install
  script builds it, by hand:

  ```bash
  git clone https://github.com/Asumji/clickr.git && cd clickr/packaging/arch && makepkg -si
  sudo usermod -aG input $USER   # then log out and back in
  ```

  The `input` group is needed for the global hotkey. It also lets every program you run read
  all key presses.

**Fonts**

```bash
yay -S ttf-meslo-nerd-font-powerlevel10k   # AUR: "MesloLGS NF", used by kitty
```

**Noctalia plugins**

| Plugin | Source | Extra packages |
|---|---|---|
| `noctalia/screen_recorder` | official (built in) | `gpu-screen-recorder` (AUR), `slurp`, `ffmpeg`; to record your voice too set the plugin's Audio source to "both"; Post-save Script: `~/.config/hypr/scripts/recording-trim.sh` (full path) |
| Minimized Windows | this repo (`noctalia-plugins/`) | `socat`, `jq`, `grim` |

Enable them under Noctalia Settings (SUPER + ,) → Plugins, then add their widgets to the bar.

## Installation

```bash
git clone https://github.com/Asumji/dotfiles.git ~/dotfiles
cd ~/dotfiles
./scripts/install.sh --packages --system
```

Best run from a Hyprland session (Noctalia has to be running to install its plugins). The
script works in stages: each one first lists exactly what it will do, then asks once
**[Y/n]** (Enter = yes, any case; anything else asks again; `--yes` answers everything).
Skipping a stage also skips the stages that need it, with a note which one (dotfiles → plugins
→ settings; packages only if `stow` / Noctalia aren't installed yet). `--dry-run` walks through
the same stages and questions but changes nothing, it only prints the commands. The stages:

1. **Packages** (`--packages`): everything from [Dependencies](#dependencies); offers to build
   `yay` if no AUR helper is installed. With `--system` also the kernel, driver, boot and
   service packages
2. **Dotfiles**: creates the parent folders, moves files in the way of a link to
   `~/.cache/dotfiles-backup-<date>/`, links every stow package, makes the scripts executable
3. **Noctalia plugins**: installs and enables every plugin listed in
   `noctalia/settings.toml` (`noctalia msg plugins enable …`), before the settings are applied
4. **Qt app, Noctalia + EasyEffects settings**: copies them into place (`desktop-sync.sh import`),
   then restarts Noctalia. Warns first if your current settings differ from the repo (on the PC
   they come from, export instead)
5. **System config** (`--system`): the files in [`system/`](system/README.md) with a diff and a
   question per file, then rebuilds the boot images, enables the services, switches the login
   screen to greetd + Noctalia Greeter, hides the uwsm and Plasma login entries, offers a Windows boot entry
   and checks the Timeshift schedule
6. **To-do list** of what can't or shouldn't be automated (Secure Boot keys, fstab, hostname, ...)

Options: `--no-import`, `--yes` (don't ask), `--dry-run` (only show what would happen).
Running it again is safe.

<details>
<summary>Manual installation</summary>

```bash
# Create the parent folders first, so stow links only these folders and not their parents
mkdir -p ~/.config/nvim ~/.config/fastfetch ~/.config/noctalia ~/Pictures ~/.local/share/noctalia/plugins ~/.local/bin ~/.config/systemd/user ~/.local/share/icons ~/.icons

stow hypr kitty nvim zsh fastfetch helium systemd wallpapers noctalia-plugins tuxblox cursors noctalia-theme
systemctl --user enable easyeffects.service hs80-micmute.service steam-silent-shortcuts.service webcam-proxy.service
chmod +x hypr/.config/hypr/scripts/*.sh hypr/.config/hypr/scripts/*.py scripts/*.sh tuxblox/.local/bin/*

# Qt app theming, Noctalia + EasyEffects settings (also runs scripts/theme-apply.py)
./scripts/desktop-sync.sh import
```

</details>

Then log in to Hyprland and check:

```bash
hyprctl configerrors
```

### Machine-specific bits to adjust

- **Monitors** (`conf/monitor.lua`, `conf/autostart.lua`, `scripts/xwayland-primary.sh`): connector
  names `DP-1`, `HDMI-A-2`, `DP-2`. Find yours with `hyprctl monitors`.
- **Bongo Cat** (`conf/windowrules.lua`): opens on screen 3 (counted from the left).
- **Wallpaper** path in Noctalia's settings: `~/Pictures/Wallpapers/CrimsonOrbit.jpg` (also in `WALLPAPER_PALETTES` in `scripts/theme-apply.py`).
- **Login screen**: after the first login run `noctalia msg greeter-sync` (and again after
  changing the wallpaper or colors). It copies the look and monitor layout to the greeter;
  the Sync button under Settings → Security doesn't show up in Noctalia 5.7, the command works.

## Noctalia, app theming and EasyEffects: copied, not linked

These apps rewrite their config files whenever a setting changes, which would replace
stow's symlinks with plain files. So their files are **copied** by `scripts/desktop-sync.sh`:

```bash
./scripts/desktop-sync.sh export   # current settings -> repo (then review with git diff)
./scripts/desktop-sync.sh import   # repo -> system, backs up the old files to ~/.cache first
```

Covered: Noctalia's `settings.toml` (bar, theme, plugins, wallpaper, desktop widgets, lock
screen), the app theming (`apptheme/`: qt6ct, Luciole, EasyEffects' window colors, GTK 3/4
settings), and EasyEffects' effects and presets (`easyeffects/`: mic high-pass + noise
reduction against the 50 Hz hum). Not covered on purpose: monitor arrangement
(machine-specific), KWallet.

The color files (`kdeglobals`, the Crimson Orbit color scheme and Kvantum theme) are not
copied either way: `scripts/theme-apply.py` writes them from the repo's copies, see below.
Edit those copies in the repo directly.

## Colors from Noctalia's palette

The Crimson Orbit colors follow Noctalia's palette (Settings → Theme). Pick
**Wallpaper** as the source and every new wallpaper recolors the desktop; pick the custom
palette **CrimsonOrbit** and you get the original colors back exactly.

How it works:

1. `noctalia-theme/.config/noctalia/crimson-theme.toml` adds a user template to Noctalia. On
   every palette change Noctalia writes the palette to `~/.config/noctalia/crimson-palette.json`
   and runs `scripts/theme-apply.py`.
2. `theme-apply.py` takes the hand-made Crimson Orbit files as templates and recolors them:
   reds and pinks follow the palette's primary color (keeping their own lightness, so text on
   them stays readable), the navy greys follow the palette's surface colors. Pure greys and
   the success / warning / error colors stay as they are. It writes:
   - `~/.config/kdeglobals` and `~/.local/share/color-schemes/CrimsonOrbit.colors` (KDE apps)
   - `~/.config/Kvantum/CrimsonOrbit/` (Qt apps)
   - `~/.config/luciole/colors.toml` (Luciole, changes live; from `theme/luciole-colors.toml`)
   - `~/.config/hypr/conf/theme_colors.lua` (borders, glow, shadows; from `theme/hypr-colors.lua`,
     not in git) and reloads Hyprland
   - the cursor theme `~/.local/share/icons/CrimsonOrbit-Live` (rebuilt only when its colors
     change, takes a few seconds)
3. Open Qt/KDE apps only pick up the new colors after a restart.
4. Some wallpapers keep fixed app colors: `WALLPAPER_PALETTES` in the script maps the
   `CrimsonOrbit.jpg` wallpaper to the CrimsonOrbit palette, so it always gets the original
   red look (Noctalia's own generated palette for it is steel blue).

```bash
python3 scripts/theme-apply.py            # apply the current palette again
python3 scripts/theme-apply.py --check    # the CrimsonOrbit palette must reproduce every file exactly
```

### Desktop widgets and palette style per wallpaper

The desktop widgets are made for each wallpaper, and each wallpaper has its own palette style
(Settings → Theme → Wallpaper: M3 Tonal Spot, Monochrome, ...), so every wallpaper keeps both.
Noctalia's `wallpaper_changed` hook (in `crimson-theme.toml`) runs
`theme-apply.py --wallpaper`: it saves the current widgets (the `[desktop_widgets]` part of
Noctalia's `settings.toml`) and palette style (`theme.wallpaper_scheme`) to
`noctalia/per-wallpaper/<old wallpaper>.widgets` and `.theme`, and puts the ones saved for the
new wallpaper in their place. A wallpaper without a saved layout starts with no widgets
(`NEW_WALLPAPER_LAYOUT = "keep"` in the script copies the current ones instead); without a
saved palette style it keeps the current one. More settings can be saved per wallpaper by
adding them to `PER_WALLPAPER_KEYS`. Everything is keyed by file name, so renaming a wallpaper
loses its settings (rename its files too). With different wallpapers per monitor, the last one changed decides.

To change a color of the theme itself, edit it in the repo's file (`apptheme/...`,
`theme/...`) and run `theme-apply.py`. Not affected: kitty (default colors),
GTK apps (adw-gtk3's own colors), the login screen (run `noctalia msg greeter-sync` after
changing the wallpaper) and the colors picked for Noctalia's desktop widgets.

## Keybinds

`SUPER` is the Windows key.

**Virtual desktops** switch all three monitors at once: desktop N is workspace N on the MSI,
10+N on the DELL and 20+N on the HP. They aren't saved; every login starts on desktop 1, and
empty desktops disappear when you leave them. `desktops` (zsh alias for `desktop.sh list`)
shows which desktops exist and what's open on them, and
`~/.config/hypr/scripts/desktop.sh reset` closes all extra desktops by moving every window back
to desktop 1 on its own monitor (no keybind); every workspace is named after its desktop,
so the bar shows "2" for desktop 2 on all three monitors.

The full, current list with the command behind each bind: `shortcuts` (an alias in `.zshrc`
for `scripts/keybinds.sh`, which reads them from the running Hyprland). `shortcuts <text>`
filters, e.g. `shortcuts minim`.

**Noctalia**

| Keys | Action |
|---|---|
| SUPER + Space | App launcher |
| SUPER + S | Control center |
| SUPER + , | Noctalia settings |
| SUPER + V | Clipboard history |
| SUPER + C | Calculator (launcher opened in `/calc` mode) |
| SUPER + SHIFT + C | Color picker (Noctalia, pick any pixel on screen) |
| ALT + Tab / ALT + SHIFT + Tab | Window switcher |
| SUPER + L | Lock screen |
| Print / SUPER + SHIFT + S | Screenshot of a region |
| SHIFT + Print | Screenshot of the whole monitor |

**Apps**

| Keys | Action |
|---|---|
| SUPER + Return | kitty |
| SUPER + E | Luciole (file manager) |
| SUPER + B | Helium |

**Windows**

| Keys | Action |
|---|---|
| SUPER + Q | Close window |
| SUPER + T | Toggle floating / tiling |
| SUPER + F | Fullscreen |
| SUPER + J | Flip split direction |
| SUPER + P | Pseudo-tile |
| SUPER + arrows | Move focus |
| SUPER + SHIFT + arrows | Move window; continues onto the next monitor at the edge, no wrap-around |
| SUPER + ALT + arrows | Resize window (hold to repeat) |
| SUPER + left / right mouse drag | Move / resize window |

**Minimize**

| Keys | Action |
|---|---|
| SUPER + M | Minimize window; on a window in the drawer: restore it to the screen it came from |
| SUPER + SHIFT + M | Show / hide the drawer with all minimized windows |
| SUPER + CTRL + M | Restore the focused window to the current workspace |

Minimized windows are muted. The Minimized Windows bar widget shows one icon per window:
hover for a snapshot, left click to restore, right click to close, SHIFT + left click to
unmute / mute again (a small speaker next to the icon shows the state).

**Virtual desktops**

| Keys | Action |
|---|---|
| SUPER + PLUS | New virtual desktop (a new workspace on every monitor) |
| SUPER + CTRL + ← / → | Previous / next virtual desktop (wraps around) |
| SUPER + 1 … 0 | Switch to desktop 1 … 10 |
| SUPER + SHIFT + 1 … 0 | Move window to desktop 1 … 10, same monitor (Bongo Cat: move it to screen N instead) |
| SUPER + mouse wheel | Next / previous desktop |

## Autostart

**systemd user services** from `systemd/`, enabled by the install script. They hang off
`graphical-session.target`, which plain Hyprland doesn't start by itself; `conf/autostart.lua`
starts it through `hyprland-session.target`.

| Service | What |
|---|---|
| `easyeffects.service` | EasyEffects in the background (`--hide-window`) |
| `hs80-micmute.service` | Corsair HS80 MAX flip-to-mute, volume-wheel play/pause and even left/right volume (`hs80-micmute.py`) |
| `webcam-proxy.service` | Virtual camera "Webcam Proxy" (`webcam-proxy.py`); starts right before WirePlumber instead of with the Hyprland session |
| `steam-silent-shortcuts.service` | Adds `-silent` to Steam's game shortcuts |

Check them with `systemctl --user status <name>`, logs with `journalctl --user -u <name>`.
The unit files are stow symlinks, which systemd treats as "linked" units: `systemctl --user
disable` (and `reenable`) deletes the symlink itself. Use `enable` / `stop` only; if one is
gone, `stow --restow systemd` brings it back.

**`conf/autostart.lua`**:

1. Focus the main monitor (MSI), so the following apps open there
2. `pam_kwallet_init`: unlock KWallet with the login password
3. Noctalia (also the polkit agent for password prompts: Settings → Security → Polkit Agent)
4. Start `hyprland-session.target` (the user services above)
5. `xwayland-primary.sh HDMI-A-2`, then Steam silently with Bongo Cat
6. kitty
7. `minimized-windows.sh`

## Notes

- **Bongo Cat** runs through XWayland. Native Wayland apps can't receive clicks through its
  transparent window; XWayland apps (e.g. Spotify) can. Steam launch option
  `%command% -monitor 3`: Unity otherwise puts its window back on the X11 primary (the MSI)
  after focus changes. `desktop.sh` also puts it back on its screen after every desktop switch
  (the screen `bongocat-fit.sh` last used), so a jump only flickers briefly.
- **Sleep** uses `s2idle` (`mem_sleep_default=s2idle` in `system/etc/kernel/cmdline`) because
  this board doesn't wake from S3 under Linux.
- **Secure Boot** is set up with `sbctl` (own keys + Microsoft's). The keys are never part of
  this repo; the install script prints the steps. Keep a backup of `/var/lib/sbctl` elsewhere.
- **Headset controls**: the Corsair HS80 MAX only reports its flip-to-mute boom and the press
  on its volume wheel (iCUE's profile switch) in its own HID data. `hypr/.../scripts/hs80-micmute.py`
  (user service `hs80-micmute.service`) reads them: the boom mutes / unmutes the mic in
  PipeWire, including EasyEffects' processed mic, and releasing a wheel press plays / pauses
  media (`noctalia msg media toggle`). Needs
  `system/etc/udev/rules.d/70-corsair-hs80.rules` (read access to the receiver), applied by `install.sh --system`. `hs80-micmute.py --debug` prints the raw reports.
- **Headset louder on one ear**: after turning on, the HS80 MAX sometimes plays one ear louder
  although Linux has the same volume for both; any volume change fixes it. `hs80-micmute.py`
  does that by itself: when the headset turns on, it sets the volume 1 dB down and back up.
- **Webcam**: pick "Webcam Proxy" in Discord instead of the real camera. It reads the webcam's
  compressed format (MJPG, 1280x720 at 30 fps), which many webcams need for a smooth picture.
  `webcam-proxy.service` keeps the virtual camera listed all the time, but the real webcam (and
  its light) is only on while an app streams from it, plus 2 seconds. One app at a time, like
  a real webcam. Other webcam or size: `systemctl --user edit webcam-proxy.service`, settings
  at the top of `webcam-proxy.py`. Needs the v4l2loopback config in `system/etc`. New Discord
  versions list PipeWire's cameras, and WirePlumber only recognizes the virtual one if the proxy
  was running first. If it's missing: `systemctl --user restart wireplumber`, then restart Discord.
- **Keyboard**: the ROCCAT Vulcan AIMO's extra `-1` interface is disabled in `conf/input.lua`,
  it could get a stuck Caps Lock of its own.

- **TuxBlox / Roblox Studio** with virtual desktop on: Wine creates the desktop window but
  never shows it. `tuxblox-mapwindows <pid>` (pid of the Studio process, shown by TuxBlox)
  maps all of the session's hidden windows. Needs `xdotool` and `xorg-xwininfo`.

- **Look**:
  - Focused windows are fully opaque, unfocused ones 90 % so the blur shows (`crimson_orbit.lua`).
  - **Smart gaps** (`windowrules.lua`): a lone tiled or maximized window keeps only a 2 px gap
    (the border width) so its focus border stays visible; with two windows the normal gaps return.
  - **Noctalia bar**: always visible on the MSI (covered by fullscreen apps); on the DELL and HP
    it's hidden until the cursor touches the top edge and doesn't reserve space, so windows
    there use the full height.
  - Noctalia's panel cards stay fairly opaque even in glass mode: that's built in (no setting).

## License

[MIT](LICENSE). Files from other projects keep their own licenses: the wallpaper, the kitty
config (based on [ML4W dotfiles](https://github.com/mylinuxforwork/dotfiles)), the fastfetch
config ([harilvfs/fastfetch](https://github.com/harilvfs/fastfetch), MIT), the downloaded
Crimson Orbit color scheme and Kvantum theme.
