hl.window_rule({
    match = { class = "dev.noctalia.Noctalia" },
    float = true,
    size = "monitor_w*0.5625 monitor_h*0.85",
})

hl.layer_rule({
    name = "noctalia-blur",
    match = {
        namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$",
    },
    ignore_alpha = 0.5,
    blur = true,
    blur_popups = true,
})

hl.layer_rule({
    name = "noctalia-no-anim",
    match = {
        namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$",
    },
    no_anim = true,
})

-- Bongo Cat (Steam): keep it as a floating desktop overlay on every workspace
hl.window_rule({
    name  = "bongocat-overlay",
    match = { class = "^BongoCat\\.x86_64$" },
    float       = true,
    pin         = true,  -- visible on all workspaces
    monitor     = "DP-2", -- belongs to the HP from the start (it opens on the MSI, the X11 primary)
    border_size = 0,
    no_shadow   = true,
    no_blur     = true,
    rounding    = 0,
    no_anim     = true,
    opacity = "1.0 override 1.0 override"
})

-- When Bongo Cat opens, fill screen 3 (counted from left to right) with it
-- (move it to screen N later with SUPER + SHIFT + N while it's focused, see binds.lua).
-- Waits a moment first: Unity still sets its own size/position right after opening and
-- would otherwise undo the fit (and leave the window belonging to the MSI)
hl.on("window.open", function(w)
    if w and w.class == "BongoCat.x86_64" then
        hl.exec_cmd("sleep 2; ~/.config/hypr/scripts/bongocat-fit.sh 3")
    end
end)
