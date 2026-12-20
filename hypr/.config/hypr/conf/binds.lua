-- See https://wiki.hypr.land/configuring/core/binds/ for more
--
-- Every "---- Name ----" line starts a section; `shortcuts` (scripts/keybinds.sh) shows the
-- binds grouped and ordered like this file, with the "-- comment" at the end of each
-- hl.bind(...) line as its description.

local terminal    = "kitty"
local fileManager = "dolphin"
local browser     = "helium-browser"

local mainMod = "SUPER" -- Sets "Windows" key as main modifier
local ipc = "noctalia msg "

---- Apps ----
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal))    -- Terminal
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd(fileManager)) -- File manager
hl.bind(mainMod .. " + B",      hl.dsp.exec_cmd(browser))     -- Browser

---- Shell (Noctalia) ----
hl.bind(mainMod .. " + Space", hl.dsp.exec_cmd(ipc .. "panel-toggle launcher"))           -- App launcher
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd(ipc .. 'panel-toggle launcher "/calc "'))      -- Calculator (launcher in /calc mode)
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd(ipc .. "panel-toggle control-center"))         -- Control center
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd(ipc .. "panel-toggle clipboard"))              -- Clipboard history
hl.bind(mainMod .. " + comma", hl.dsp.exec_cmd(ipc .. "settings-toggle"))                 -- Noctalia settings
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd(ipc .. "color-pick"))                  -- Color picker (pick a pixel anywhere)
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(ipc .. "session lock"))                        -- Lock screen

---- Screenshots ----
hl.bind("Print", hl.dsp.exec_cmd(ipc .. "screenshot-region"))                             -- Screenshot a region
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd(ipc .. "screenshot-region"))           -- Screenshot a region (like Windows' Win+Shift+S)
hl.bind("SHIFT + Print", hl.dsp.exec_cmd(ipc .. "screenshot-fullscreen"))                 -- Screenshot the whole monitor

---- Media keys ----
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd(ipc .. "media toggle"))                          -- Play / pause media
hl.bind("XF86AudioNext", hl.dsp.exec_cmd(ipc .. "media next"))                            -- Next track
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd(ipc .. "media previous"))                        -- Previous track
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(ipc .. "volume-up"))                      -- Volume up
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(ipc .. "volume-down"))                    -- Volume down
hl.bind("XF86AudioMute", hl.dsp.exec_cmd(ipc .. "volume-mute"))                           -- Mute / unmute output
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd(ipc .. "mic-mute"))                           -- Mute / unmute microphone

---- Windows ----
hl.bind(mainMod .. " + Q", hl.dsp.window.close())                       -- Close current window
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())                  -- Fullscreen
hl.bind(mainMod .. " + T", hl.dsp.window.float({ action = "toggle" }))  -- Toggle floating / tiling
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))                -- Flip split direction (side-by-side <-> stacked)
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())                      -- Pseudo-tile (keep window's own size inside its tile)

---- Focus & switch windows ----
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))                     -- Focus the window to the left
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))                    -- Focus the window to the right
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))                       -- Focus the window above
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))                     -- Focus the window below
hl.bind("ALT + Tab", hl.dsp.exec_cmd(ipc .. "window-switcher hold"))                     -- Switch windows (hold Alt, Tab to cycle)
hl.bind("ALT + SHIFT + Tab", hl.dsp.exec_cmd(ipc .. "window-switcher hold reverse"))     -- Switch windows, backwards

---- Move & resize windows ----
-- mainMod + SHIFT + arrow keys: swaps places with its neighbours, and at the edge of a screen
-- it moves on to the monitor in that direction. Which monitor is "up/down/left/right" comes
-- from the positions in monitor.lua; there is no wrap-around, at the outer edge nothing
-- happens. A window moved onto a monitor with a fullscreen app takes that app out of
-- fullscreen (handled in scripts/move-window.sh, so popups/notifications don't affect it).
hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.exec_cmd("~/.config/hypr/scripts/move-window.sh l"))  -- Move window left (or to the left screen)
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.exec_cmd("~/.config/hypr/scripts/move-window.sh r"))  -- Move window right (or to the right screen)
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.exec_cmd("~/.config/hypr/scripts/move-window.sh u"))  -- Move window up (or to the screen above)
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.exec_cmd("~/.config/hypr/scripts/move-window.sh d"))  -- Move window down (or to the screen below)

-- mainMod + ALT + arrow keys resize (hold to keep resizing)
hl.bind(mainMod .. " + ALT + left",  hl.dsp.window.resize({ x = -40, y = 0,   relative = true }), { repeating = true })  -- Resize: narrower
hl.bind(mainMod .. " + ALT + right", hl.dsp.window.resize({ x = 40,  y = 0,   relative = true }), { repeating = true })  -- Resize: wider
hl.bind(mainMod .. " + ALT + up",    hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), { repeating = true })  -- Resize: shorter
hl.bind(mainMod .. " + ALT + down",  hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), { repeating = true })  -- Resize: taller

-- mainMod + left/right mouse button and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })              -- Drag to move the window
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })              -- Drag to resize the window

---- Minimize ----
-- Hyprland has no real minimize, so "minimized" windows go to a hidden special
-- workspace called "minimized". Show it to see all of them at once.
-- Super+M toggles: a normal window gets minimized, a window in the drawer gets restored to
-- the screen it was minimized on (restore-window.sh) and focused
local function is_minimized(w)
    local ws = w.workspace
    if ws and ws.name then
        return ws.name:find("minimized", 1, true) ~= nil
    end
    -- Fallback: the focused window is in the drawer if the drawer is the open special workspace
    local sp = hl.get_active_special_workspace()
    return sp ~= nil and sp.name ~= nil and sp.name:find("minimized", 1, true) ~= nil
end

hl.bind(mainMod .. " + M", function()                                                              -- Minimize / restore focused window
    local w = hl.get_active_window()
    if not w then return end
    if is_minimized(w) then
        hl.exec_cmd("~/.config/hypr/scripts/restore-window.sh") -- the focused window
    else
        -- Takes a silent snapshot for the bar's hover preview, then minimizes
        hl.exec_cmd("~/.config/hypr/scripts/minimize-window.sh")
    end
end)
hl.bind(mainMod .. " + SHIFT + M", hl.dsp.workspace.toggle_special("minimized"))                 -- Show / hide minimized windows
hl.bind(mainMod .. " + CTRL + M", function()                                                      -- Restore focused window to the current workspace
    hl.dispatch(hl.dsp.window.move({ workspace = hl.get_active_workspace() }))
end)

---- Desktops ----
-- A desktop is one workspace per monitor that always switches together (scripts/desktop.sh,
-- workspaces pinned in monitor.lua): desktop N = workspace N on the MSI, 10+N on the DELL,
-- 20+N on the HP. Empty desktops disappear by themselves when you leave them.
local desktop = "~/.config/hypr/scripts/desktop.sh "
hl.bind(mainMod .. " + CTRL + right", hl.dsp.exec_cmd(desktop .. "next"))  -- Next desktop
hl.bind(mainMod .. " + CTRL + left",  hl.dsp.exec_cmd(desktop .. "prev"))  -- Previous desktop
hl.bind(mainMod .. " + mouse_down",   hl.dsp.exec_cmd(desktop .. "next"))  -- Next desktop
hl.bind(mainMod .. " + mouse_up",     hl.dsp.exec_cmd(desktop .. "prev"))  -- Previous desktop
hl.bind(mainMod .. " + plus",         hl.dsp.exec_cmd(desktop .. "new"))   -- New desktop (on all monitors)

-- mainMod + [0-9] switches to desktop 1-10 (0 = 10), mainMod + SHIFT + [0-9] moves the active
-- window to that desktop (it stays on its monitor).
-- Bongo Cat is pinned to every workspace, so for it mainMod + SHIFT + [N] instead moves it
-- to screen N (counted from left to right) and resizes it to fill that screen.
for i = 1, 10 do
    local k = tostring(i % 10) -- desktop 10 is on key 0
    hl.bind(mainMod .. " + " .. k, hl.dsp.exec_cmd(desktop .. "go " .. i))
    hl.bind(mainMod .. " + SHIFT + " .. k, function()
        local w = hl.get_active_window()
        if w and w.class == "BongoCat.x86_64" then
            hl.exec_cmd("~/.config/hypr/scripts/bongocat-fit.sh " .. i)
        else
            hl.exec_cmd(desktop .. "move " .. i)
        end
    end)
end

---- Bongo Cat ----
-- Super + AltGr (ISO_Level3_Shift, Hyprland calls it MOD5) + . toggles no_focus on the
-- Bongo Cat window, no matter which window is focused, so clicks and keyboard focus can't
-- land on it by accident. Press it again to make it interactive again.
-- Does nothing if Bongo Cat isn't running.
local bongocat = "class:^(BongoCat\\.x86_64)$"
local bongo_nofocus = false -- resets to "interactive" on hyprctl reload / login
hl.bind(mainMod .. " + MOD5 + period", function()  -- Toggle click-through (no_focus)
    if not hl.get_window(bongocat) then
        bongo_nofocus = false -- a freshly started Bongo Cat is focusable again
        return
    end
    bongo_nofocus = not bongo_nofocus
    hl.dispatch(hl.dsp.window.set_prop({ prop = "no_focus", value = bongo_nofocus and "1" or "0", window = bongocat }))
end)
