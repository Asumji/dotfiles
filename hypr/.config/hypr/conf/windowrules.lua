hl.window_rule({
    match = { class = "dev.noctalia.Noctalia" },
    float = true,
    size = "monitor_w*0.5625 monitor_h*0.85",
})

-- Open / Save dialogs (Luciole as file picker, see xdg-desktop-portal/hyprland-portals.conf)
hl.window_rule({
    name  = "file-picker",
    match = { class = "^dev\\.noctalia\\.luciole-chooser$" },
    float  = true,
    center = true,
    size   = "monitor_w*0.5 monitor_h*0.6",
})

hl.layer_rule({
    name = "noctalia-blur",
    match = {
        namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$",
    },
    ignore_alpha = 0.25, -- blur everything at least 25% opaque (the glass bar/panels are ~45-55%)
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

-- Smart gaps: a lone tiled window (or a maximized one) fills its screen like fullscreen,
-- keeping its rounded corners, with only a 2 px gap: exactly the border width (border_size = 2 in
-- crimson_orbit.lua), so the focus border stays visible around the screen edge.
-- With a second window everything tiles with the normal gaps again.
-- On the side monitors the Noctalia bar doesn't reserve space, so it's the whole screen;
-- on the main monitor the window stops at the bar. Special workspaces (s[false], e.g. the
-- minimized one) are left alone.
hl.workspace_rule({ workspace = "w[tv1]s[false]", gaps_out = 2, gaps_in = 0 })
hl.workspace_rule({ workspace = "f[1]s[false]", gaps_out = 2, gaps_in = 0 })
