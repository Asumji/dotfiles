-- Hyprland colours of the Crimson Orbit look, as a template.
--
-- scripts/theme-apply.py recolours this file with Noctalia's current palette and writes the
-- result to ~/.config/hypr/conf/theme_colors.lua (not in git), which crimson_orbit.lua loads
-- last. Edit the colours here (and the same values in crimson_orbit.lua, used until the first
-- run), then run: python3 ~/dotfiles/scripts/theme-apply.py
hl.config({
    general = {
        col = {
            active_border   = { colors = {"rgba(d73f4e99)", "rgba(ff6b7877)", "rgba(a1313f33)", "rgba(ff9a9677)"}, angle = 45 },
            inactive_border = "rgba(1a253666)",
        },
    },
    decoration = {
        shadow = {
            color          = 0x2ad73f4e,
            color_inactive = 0x880a1520,
        },
    },
    misc = {
        background_color = 0x0a1520,
    },
})
