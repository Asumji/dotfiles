hl.on("hyprland.start", function () 
    -- Focus the main monitor (MSI) first, so the apps below open there
    hl.dispatch(hl.dsp.focus({ monitor = "HDMI-A-2" }))

    hl.exec_cmd("/usr/lib/pam_kwallet_init") -- unlock KWallet with the login password (keyring for Claude, browsers etc.)
    hl.exec_cmd("noctalia")
    -- hl.exec_cmd("~/.config/hypr/scripts/steam-desktop-sync.sh") -- only needed for Flatpak Steam; native Steam makes its own menu entries
    hl.exec_cmd("~/.config/hypr/scripts/steam-silent-shortcuts.sh") -- launching games from the app menu keeps Steam in the tray
    -- Make the MSI the primary monitor for X11 apps too, so Steam games (incl. Bongo Cat) open there.
    -- Bongo Cat is then moved to the HP by bongocat-fit.sh (same resolution, see windowrules.lua).
    hl.exec_cmd("~/.config/hypr/scripts/xwayland-primary.sh HDMI-A-2; steam -silent steam://rungameid/3419430") -- Bongo Cat (starts Steam in the tray)
    hl.exec_cmd("kitty")
    hl.exec_cmd("/usr/lib/hyprpolkitagent/hyprpolkitagent")
    hl.exec_cmd("easyeffects --hide-window") -- audio effects, runs in the background without opening its window
    hl.exec_cmd("~/.config/hypr/scripts/minimized-windows.sh") -- minimized windows: mute them, clean up their preview snapshots
    hl.exec_cmd("~/.config/hypr/scripts/hs80-micmute.py") -- Corsair HS80 MAX: flipping the mic up really mutes it (no iCUE on Linux)
end)
