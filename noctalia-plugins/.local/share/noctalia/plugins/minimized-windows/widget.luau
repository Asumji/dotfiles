--!nonstrict
-- Minimized Windows - bar widget.
-- One icon per minimized window. Hover: snapshot preview (drawn by the "preview" layer).
-- Click: bring the window back to the current workspace and focus it.

local STATE_KEY = "minimized"
local PREVIEW_KEY = "preview"
local ICON_SIZE = 16
local GAP = 6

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

local function restore(address)
  hidePreview()
  -- Same as SUPER + M on a minimized window: move it to the current workspace and focus it.
  -- minimized-windows.sh then deletes its snapshot and unmutes it.
  local lua = "hl.dispatch(hl.dsp.window.move({ workspace = hl.get_active_workspace(), window = \"address:"
    .. address .. "\" })); hl.dispatch(hl.dsp.focus({ window = \"address:" .. address .. "\" }))"
  noctalia.runAsync({ "hyprctl", "eval", lua }, function(result)
    if result.exitCode ~= 0 then
      noctalia.log("Minimized windows: restoring " .. address .. " failed: " .. (result.stderr or ""))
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
  local props = {
    key = window.address,
    tooltip = window.title,
    onHover = "onIconHover",
    onClick = function() restore(window.address) end,
  }
  if window.icon then
    props.path = window.icon
    props.width = ICON_SIZE
    props.height = ICON_SIZE
    props.fit = "contain"
    return ui.image(props)
  end
  -- No icon found for this app: a generic window glyph in a hoverable row
  props.align = "center"
  props.justify = "center"
  props.width = ICON_SIZE
  props.height = ICON_SIZE
  return ui.row(props, { ui.glyph({ name = "app-window", size = ICON_SIZE - 2 }) })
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
