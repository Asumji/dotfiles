--!nonstrict
-- Minimized Windows - hover preview layer.
-- Full-screen, click-through overlay (one copy per monitor). Draws a small card with the
-- window snapshot and title below the bar, only on the monitor whose bar is hovered.
-- The widget publishes { path, title, output } in the "preview" state key.

local PREVIEW_KEY = "preview"
local CARD_WIDTH = 360
local IMAGE_HEIGHT = 210
local MARGIN_LEFT = 12
local MARGIN_TOP = 52   -- leaves room for the bar at the top

local function render()
  local preview = noctalia.state.get(PREVIEW_KEY)
  local onThisOutput = type(preview) == "table"
    and preview.path ~= nil
    and (preview.output == nil or preview.output == layer.outputName())

  if not onThisOutput then
    layer.render(ui.column({}))
    return
  end

  local card = ui.column({
    width = CARD_WIDTH,
    padding = 8,
    gap = 6,
    fill = "surface",
    radius = 12,
  }, {
    ui.image({
      path = preview.path,
      width = CARD_WIDTH - 16,
      height = IMAGE_HEIGHT,
      fit = "contain",
      radius = 8,
    }),
    ui.label({ text = preview.title or "", color = "on_surface" }),
  })

  layer.render(ui.column({}, {
    ui.box({ height = MARGIN_TOP }),
    ui.row({}, {
      ui.box({ width = MARGIN_LEFT }),
      card,
    }),
  }))
end

noctalia.state.watch(PREVIEW_KEY, render)
render()
