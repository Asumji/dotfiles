hl.on("hyprland.start", function () 
    hl.exec_cmd("noctalia")
    hl.exec_cmd("~/.config/hypr/scripts/steam-desktop-sync.sh") -- add Steam games to the app menu
    hl.exec_cmd("flatpak run com.valvesoftware.Steam -silent steam://rungameid/3419430") -- Bongo Cat (starts Steam in the tray)
    hl.exec_cmd("kitty")
    hl.exec_cmd("/usr/lib/hyprpolkitagent/hyprpolkitagent")
    hl.exec_cmd("easyeffects --hide-window") -- audio effects, runs in the background without opening its window
end)
