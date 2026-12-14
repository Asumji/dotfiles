hl.on("hyprland.start", function () 
    -- Focus the main monitor (MSI) first, so the apps below open there
    hl.dispatch(hl.dsp.focus({ monitor = "HDMI-A-2" }))

    hl.exec_cmd("/usr/lib/pam_kwallet_init") -- unlock KWallet with the login password (keyring for Claude, browsers etc.)
    hl.exec_cmd("noctalia") -- also the polkit agent (password prompts), Settings → Security → Authentication
    -- Background helpers run as systemd user services (systemd/ in the dotfiles: EasyEffects,
    -- HS80 mic mute, Steam shortcut fix), started with graphical-session.target. Plain Hyprland
    -- doesn't start that target, so hyprland-session.target does it here.
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE && systemctl --user start hyprland-session.target")
    -- hl.exec_cmd("~/.config/hypr/scripts/steam-desktop-sync.sh") -- only needed for Flatpak Steam; native Steam makes its own menu entries
    -- Make the MSI the primary monitor for X11 apps too, so Steam games (incl. Bongo Cat) open there.
    -- Bongo Cat is then moved to the HP by bongocat-fit.sh (same resolution, see windowrules.lua).
    hl.exec_cmd("~/.config/hypr/scripts/xwayland-primary.sh HDMI-A-2; steam -silent steam://rungameid/3419430") -- Bongo Cat (starts Steam in the tray)
    hl.exec_cmd("kitty")
    hl.exec_cmd("~/.config/hypr/scripts/minimized-windows.sh") -- minimized windows: mute them, clean up their preview snapshots
end)
