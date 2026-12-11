--!nonstrict
-- Minimized Windows - bar widget.
-- One icon per minimized window. Hover: snapshot preview (drawn by the "preview" layer).
-- Click: bring the window back to the current workspace and focus it.
-- Shift + click: unmute a muted window without restoring it, or mute it again.
-- A small speaker glyph shows the state: red crossed-out = muted, plain = unmuted by hand.
-- Right click: close the window.

local STATE_KEY = "minimized"
local PREVIEW_KEY = "preview"
local ICON_SIZE = 16
local MUTE_GLYPH_SIZE = 10
local GAP = 6
local HELPER = "~/.config/hypr/scripts/minimized-windows.sh"

local windows = noctalia.state.get(STATE_KEY) or {}
local hovered = nil        -- icon whose preview is showing
local hoveredIcon = nil    -- icon under the pointer (with or without preview)
local renderedVertical = nil

local function findWindow(address)
  for _, w in ipairs(windows) do
    if w.address == address then return w end
  end
  return nil
end

local function hidePreview()
  hovered = nil
  noctalia.state.set(PREVIEW_KEY, false)
  noctalia.layer.hide("preview")
end

local function showPreview(window)
  hovered = window.address
  noctalia.state.set(PREVIEW_KEY, {
    path = window.snapshot,
    title = window.title,
    output = barWidget.outputName(),
  })
  noctalia.layer.show("preview")
end

-- Left click. Noctalia doesn't pass modifier keys to click callbacks, so the decision is
-- made inside Hyprland, which knows whether Shift is held right now:
--   Shift held -> toggle the window's mute (minimized-windows.sh toggle-mute), it stays minimized
--   otherwise  -> same as SUPER + M on a minimized window: move it to the current workspace
--                 and focus it (minimized-windows.sh then deletes its snapshot and unmutes it)
-- If hl.is_key_down isn't available, held() is false and a click simply restores.
local function clicked(address)
  local short = string.gsub(string.gsub(address, "^0x", ""), "[^%x]", "")
  local target = "address:" .. address
  local lua = "local function held(k) local ok, v = pcall(hl.is_key_down, k) return ok and v == true end "
    .. "if held(\"Shift_L\") or held(\"Shift_R\") then "
    .. "hl.exec_cmd(\"" .. HELPER .. " toggle-mute " .. short .. "\") "
    .. "else "
    .. "hl.dispatch(hl.dsp.window.move({ workspace = hl.get_active_workspace(), window = \"" .. target .. "\" })); "
    .. "hl.dispatch(hl.dsp.focus({ window = \"" .. target .. "\" })) "
    .. "end"
  noctalia.runAsync({ "hyprctl", "eval", lua }, function(result)
    if result.exitCode ~= 0 then
      noctalia.log("Minimized windows: click on " .. address .. " failed: " .. (result.stderr or ""))
    end
  end)
end

local function close(address)
  hidePreview()
  -- Graceful close, like clicking the window's X. minimized-windows.sh then deletes its snapshot.
  local lua = "hl.dispatch(hl.dsp.window.close({ window = \"address:" .. address .. "\" }))"
  noctalia.runAsync({ "hyprctl", "eval", lua }, function(result)
    if result.exitCode ~= 0 then
      noctalia.log("Minimized windows: closing " .. address .. " failed: " .. (result.stderr or ""))
    end
  end)
end

-- Right click on an icon closes that window. Icons have no right-click prop, so this is
-- handled at widget level using the icon under the pointer.
local lastClosed, lastClosedAt = nil, 0
local function closeOnce(address)
  local now = noctalia.nowMs()
  if address == lastClosed and now - lastClosedAt < 500 then return end
  lastClosed, lastClosedAt = address, now
  close(address)
end

function onRightClick()
  if hoveredIcon then closeOnce(hoveredIcon) end
end

function onIconHover(state, key)
  if state == "true" then
    hoveredIcon = key
  elseif hoveredIcon == key then
    hoveredIcon = nil
  end

  if state == "true" then
    local window = findWindow(key)
    if window and window.snapshot then
      showPreview(window)
    else
      hidePreview()
    end
  elseif hovered == key then
    hidePreview()
  end
end

local function iconFor(window)
  local tooltip = window.title
  if window.muted then
    tooltip = tooltip .. "\nMuted - Shift + click to unmute"
  elseif window.unmuted then
    tooltip = tooltip .. "\nUnmuted - Shift + click to mute"
  end

  local icon
  if window.icon then
    icon = ui.image({
      path = window.icon,
      width = ICON_SIZE,
      height = ICON_SIZE,
      fit = "contain",
    })
  else
    -- No icon found for this app: a generic window glyph
    icon = ui.glyph({ name = "app-window", size = ICON_SIZE - 2 })
  end

  local children = { icon }
  -- Audio indicator next to the icon (Noctalia has no overlay container for a badge)
  if window.muted then
    table.insert(children, ui.glyph({ name = "volume-off", size = MUTE_GLYPH_SIZE, color = "error" }))
  elseif window.unmuted then
    table.insert(children, ui.glyph({ name = "volume", size = MUTE_GLYPH_SIZE }))
  end

  -- Hover, tooltip and click live on the row, so the mute glyph is part of the button
  return ui.row({
    key = window.address,
    tooltip = tooltip,
    onHover = "onIconHover",
    onClick = function() clicked(window.address) end,
    gap = 1,
    align = "center",
    justify = "center",
    minWidth = ICON_SIZE,
    height = ICON_SIZE,
  }, children)
end

local function render(vertical)
  renderedVertical = vertical
  local container = vertical and ui.column or ui.row
  local icons = {}
  for _, window in ipairs(windows) do
    table.insert(icons, iconFor(window))
  end
  barWidget.setVisible(#icons > 0)
  barWidget.render(container({ gap = GAP, align = "center" }, icons))
end

function update()
  local vertical = barWidget.isVertical()
  if vertical ~= renderedVertical then
    render(vertical)
  end
end

noctalia.state.watch(STATE_KEY, function(value)
  windows = type(value) == "table" and value or {}
  -- The hovered window was restored or closed: drop its preview
  if hovered and not findWindow(hovered) then
    hidePreview()
  end
  if hoveredIcon and not findWindow(hoveredIcon) then
    hoveredIcon = nil
  end
  render(renderedVertical)
end)

render(barWidget.isVertical())
