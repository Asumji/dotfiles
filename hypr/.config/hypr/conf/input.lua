hl.config({
    input = {
        kb_layout  = "de",
        kb_variant = "",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",

        follow_mouse = 1,

        sensitivity = -0.3, -- -1.0 - 1.0, 0 means no modification
        accel_profile = "flat", -- flat: no mouse acceleration

        touchpad = {
            natural_scroll = false,
        },
    },
})

-- Example per-device config
-- See https://wiki.hypr.land/configuring/core/devices/ for more
hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})

-- ROCCAT Vulcan AIMO: the keyboard shows up as several input devices. The extra "-1"
-- interface isn't needed for typing, but it can get a stuck Caps Lock of its own (LED off,
-- everything typed in uppercase after switching windows). Turning it off prevents that.
-- Tested: typing, FN, media and macro keys still work without it.
hl.device({
    name    = "roccat-roccat-vulcan-aimo-1",
    enabled = false,
})
