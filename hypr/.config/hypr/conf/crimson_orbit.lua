-- Crimson Orbit for Hyprland
-- Colors taken from ~/.local/share/color-schemes/CrimsonOrbit.colors. They follow Noctalia's
-- palette: scripts/theme-apply.py writes conf/theme_colors.lua (loaded at the end, overrides
-- the colors below); without that file (fresh install) these original colors are used.
-- Loaded after the other modules, so these settings override general.lua,
-- decoration.lua, animations.lua and misc.lua. Noctalia is not touched.
-- To revert: remove the require("conf.crimson_orbit") line in hyprland.lua.

---- Palette ----
-- deep     #0a1520  View / Complementary background
-- base     #0e1a28  Window / Header background
-- surface  #1a2536  Button background
-- crimson  #d73f4e  DecorationFocus (accent)
-- coral    #ff6b78  DecorationHover
-- blush    #ff9a96  ForegroundActive
-- ember    #a1313f  Selection background
-- text     #e4e7ee  ForegroundNormal
-- muted    #8d96a8  ForegroundInactive

---- Borders and gaps ----
-- Thin, soft borders: a crimson-to-coral gradient on the focused window that
-- slowly circles around it (the "orbit", see borderangle below), and a nearly
-- invisible navy edge on unfocused windows.
hl.config({
    general = {
        gaps_in  = 5,
        gaps_out = 14,

        border_size = 2,

        col = {
            active_border   = { colors = {"rgba(d73f4e99)", "rgba(ff6b7877)", "rgba(a1313f33)", "rgba(ff9a9677)"}, angle = 45 }, -- toned down (was ee/cc/55/cc)
            inactive_border = "rgba(1a253666)",
        },
    },
})

---- Glass, rounding and glow ----
hl.config({
    decoration = {
        rounding       = 12,
        rounding_power = 2.5,

        -- Focused window fully opaque; unfocused ones slightly see-through so the blur shows
        -- (games are kept opaque below)
        active_opacity   = 1.0,
        inactive_opacity = 0.90,

        -- Crimson glow on the focused window, a dark navy shadow on the others
        shadow = {
            enabled        = true,
            range          = 14,
            render_power   = 3,
            color          = 0x2ad73f4e, -- toned down (was 0x55, range 18)
            color_inactive = 0x880a1520,
        },

        -- Frosted glass behind windows and Noctalia's blurred surfaces
        blur = {
            enabled    = true,
            size       = 6,
            passes     = 3,
            noise      = 0.02,
            contrast   = 1.0,
            brightness = 0.85,
            vibrancy   = 0.2,
            popups     = true,
        },
    },
})

---- Background behind the wallpaper ----
-- Only visible for a moment before Noctalia draws its wallpaper.
hl.config({
    misc = {
        background_color        = 0x0a1520,
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
    },
})

---- Animations ----
-- Smooth, slightly springy movement, plus the slowly rotating border.
hl.curve("orbit",   { type = "bezier", points = { {0.22, 1}, {0.36, 1} } })
hl.curve("orbitIn", { type = "spring", mass = 1, stiffness = 200, damping = 22 })

hl.animation({ leaf = "windows",     enabled = true, speed = 4.5, spring = "orbitIn" })
hl.animation({ leaf = "windowsIn",   enabled = true, speed = 4,   spring = "orbitIn", style = "popin 90%" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 2,   bezier = "orbit",   style = "popin 90%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4,   spring = "orbitIn" })
hl.animation({ leaf = "border",      enabled = true, speed = 6,   bezier = "orbit" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 80,  bezier = "linear",  style = "loop" }) -- the orbit; set enabled = false to stop it
hl.animation({ leaf = "fade",        enabled = true, speed = 3,   bezier = "orbit" })
hl.animation({ leaf = "workspaces",  enabled = true, speed = 3.5, bezier = "orbit",   style = "slidefade 15%" })

---- Keep games solid ----
-- Steam/Proton games shouldn't be see-through or blurred.
hl.window_rule({
    name   = "crimson-orbit-games-opaque",
    match  = { class = "^steam_app_.*$" },
    opaque  = true,
    no_blur = true,
})

---- Qt apps follow the Crimson Orbit look ----
-- qt6ct sets the style (Kvantum, Crimson Orbit theme), icons and fonts for Qt apps;
-- KDE apps like EasyEffects also read their colors from kdeglobals. GTK apps: adw-gtk3-dark.
-- All of it lives in the dotfiles under apptheme/ (copied by desktop-sync.sh).
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")

---- Colors from Noctalia's palette ----
-- Generated from ~/dotfiles/theme/hypr-colors.lua (not in git). Keep this last.
pcall(require, "conf.theme_colors")
