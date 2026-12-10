-- Monitor layout
-- The positions decide which monitor is left/right/above/below another one, which is what
-- SUPER + SHIFT + arrow keys use to move windows between screens (no wrap-around at the edges).
--
--            [ 4th? ]
--   [ DELL ] [ MSI  ] [ HP ]
--     DP-1  HDMI-A-2  DP-2
--
-- The MSI is the main monitor and sits at 0x0; the others are placed around it.
-- "auto-center-..." lines monitors up by their centres, so screens of different sizes still
-- sit next to each other sensibly. To place them pixel-exactly, use coordinates instead,
-- e.g. position = "-1920x0" (see https://wiki.hypr.land/Configuring/Basics/Monitors/).

-- MSI, middle: main monitor
hl.monitor({
    output   = "HDMI-A-2",
    mode     = "preferred",
    position = "0x0",
    scale    = "auto",
})

-- DELL, left of the MSI
hl.monitor({
    output   = "DP-1",
    mode     = "preferred",
    position = "auto-center-left",
    scale    = "auto",
})

-- HP, right of the MSI
hl.monitor({
    output   = "DP-2",
    mode     = "preferred",
    position = "auto-center-right",
    scale    = "auto",
})

-- Example: a 4th monitor above the MSI. Replace "HDMI-A-1" with its name from
-- `hyprctl monitors`, then remove the -- in front of the lines.
-- hl.monitor({
--     output   = "HDMI-A-1",
--     mode     = "preferred",
--     position = "auto-center-up",
--     scale    = "auto",
-- })

-- Any other monitor that gets plugged in: place it automatically
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-- Starting workspace of each monitor: 1 on the MSI (main), 2 on the DELL, 3 on the HP
hl.workspace_rule({ workspace = "1", monitor = "HDMI-A-2", default = true })
hl.workspace_rule({ workspace = "2", monitor = "DP-1",     default = true })
hl.workspace_rule({ workspace = "3", monitor = "DP-2",     default = true })
