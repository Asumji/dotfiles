-- Hyprland config, split into modules under conf/
-- Full documentation: https://wiki.hypr.land

require("conf.monitor")
require("conf.autostart")
require("conf.environments")
require("conf.input")
require("conf.general")
require("conf.decoration")
require("conf.animations")
require("conf.layouts")
require("conf.gestures")
require("conf.misc")
require("conf.windowrules")
require("conf.binds")
require("conf.crimson_orbit") -- theme: colors, glass, borders, animations (remove this line to revert)

-- HyprMod managed settings (keep last so it overrides the above)
require("hyprland-gui")


