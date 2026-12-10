hl.on("hyprland.start", function () 
    -- Focus the main monitor (MSI) first, so the apps below open there
    hl.dispatch(hl.dsp.focus({ monitor = "HDMI-A-2" }))

    hl.exec_cmd("/usr/lib/pam_kwallet_init") -- unlock KWallet with the login password (keyring for Claude, browsers etc.)
    hl.exec_cmd("noctalia")
    -- hl.exec_cmd("~/.config/hypr/scripts/steam-desktop-sync.sh") -- only needed for Flatpak Steam; native Steam makes its own menu entries
    hl.exec_cmd("steam -silent steam://rungameid/3419430") -- Bongo Cat (starts Steam in the tray)
    hl.exec_cmd("kitty")
    hl.exec_cmd("/usr/lib/hyprpolkitagent/hyprpolkitagent")
    hl.exec_cmd("easyeffects --hide-window") -- audio effects, runs in the background without opening its window
end)
