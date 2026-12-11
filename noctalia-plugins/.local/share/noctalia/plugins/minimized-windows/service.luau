--!nonstrict
-- Minimized Windows - service.
-- Publishes the windows in Hyprland's special:minimized workspace to the plugin state
-- key "minimized" as a list of { address, class, title, icon, snapshot, muted, unmuted }.
-- muted   = its audio is muted while minimized ("<address>.audio" marker file)
-- unmuted = unmuted by hand with Shift + click ("<address>.unmuted" marker file)
-- Both markers are written by minimized-windows.sh.
-- Hyprland's event socket triggers a refresh after relevant changes.

local STATE_KEY = "minimized"
local WORKSPACE = "special:minimized"
local SEPARATOR = "__MINIMIZED_WINDOWS_SNAPSHOTS__"
local AUDIO_SEPARATOR = "__MINIMIZED_WINDOWS_AUDIO__"
local STREAM_REFRESH_MARKER = "__MINIMIZED_WINDOWS_STREAM_REFRESH__"
local ICON_SIZE = 32

local runtimeDir = noctalia.getenv("XDG_RUNTIME_DIR") or "/tmp"
local snapDir = runtimeDir .. "/minimized-windows"
local audioDir = runtimeDir .. "/minimized-windows-audio"

local refreshInFlight = false
local refreshPending = false
local loggedError = false

local function logError(message)
  if not loggedError then
    noctalia.log("Minimized windows: " .. message .. "; keeping last state")
    loggedError = true
  end
end

local function shellQuote(value)
  return "'" .. string.gsub(value, "'", "'\"'\"'") .. "'"
end

-- Snapshot file per window: "<address without 0x>-<timestamp>.jpg"
local function snapshotsByAddress(listing)
  local result = {}
  for line in string.gmatch(listing, "[^\n]+") do
    local addr = string.match(line, "^(%x+)%-%d+%.jpg$")
    if addr then
      result[addr] = snapDir .. "/" .. line
    end
  end
  return result
end

-- Marker files "<address without 0x>.<suffix>" in the audio state folder
local function markersByAddress(listing, suffix)
  local result = {}
  for line in string.gmatch(listing, "[^\n]+") do
    local addr = string.match(line, "^(%x+)%." .. suffix .. "$")
    if addr then
      result[addr] = true
    end
  end
  return result
end

local function publish(clientsJson, listing, audioListing)
  local clients, err = noctalia.json.decode(clientsJson)
  if type(clients) ~= "table" then
    logError("invalid Hyprland JSON" .. (err and (": " .. err) or ""))
    return
  end
  loggedError = false

  local snapshots = snapshotsByAddress(listing)
  local muted = markersByAddress(audioListing, "audio")
  local unmuted = markersByAddress(audioListing, "unmuted")
  local windows = {}
  for _, client in ipairs(clients) do
    local workspace = client.workspace
    if workspace and workspace.name == WORKSPACE and type(client.address) == "string" then
      local class = client.class or ""
      local short = string.gsub(client.address, "^0x", "")
      table.insert(windows, {
        address = client.address,
        class = class,
        title = (client.title ~= nil and client.title ~= "") and client.title or class,
        icon = (class ~= "") and noctalia.appIconPath(class, ICON_SIZE) or nil,
        snapshot = snapshots[short],
        muted = muted[short] == true,
        unmuted = unmuted[short] == true,
        focusHistory = tonumber(client.focusHistoryID) or 0,
      })
    end
  end

  -- Stable order: by class, then title
  table.sort(windows, function(a, b)
    if a.class ~= b.class then return a.class < b.class end
    return a.title < b.title
  end)

  noctalia.state.set(STATE_KEY, windows)
end

local function refresh()
  if refreshInFlight then
    refreshPending = true
    return
  end
  refreshInFlight = true

  local command = "clients=$(hyprctl -j clients) || exit 1; printf '%s\\n" .. SEPARATOR .. "\\n' \"$clients\"; "
    .. "ls -1 " .. shellQuote(snapDir) .. " 2>/dev/null; printf '\\n" .. AUDIO_SEPARATOR .. "\\n'; "
    .. "ls -1 " .. shellQuote(audioDir) .. " 2>/dev/null; exit 0"
  local started = noctalia.runAsync(command, function(result)
    -- pcall: an error while publishing must not leave refreshInFlight stuck, which
    -- would silently stop every later update
    local ok, err = pcall(function()
      if result.exitCode ~= 0 then
        logError("hyprctl failed")
      else
        -- No trailing newline required: the host may trim the output, and when there are
        -- no snapshots nothing follows the separator
        local out = result.stdout
        local s, e = string.find(out, "\n" .. SEPARATOR, 1, true)
        if s then
          local rest = string.sub(out, e + 1)
          local snapListing, audioListing = rest, ""
          local a, b = string.find(rest, "\n" .. AUDIO_SEPARATOR, 1, true)
          if a then
            snapListing = string.sub(rest, 1, a - 1)
            audioListing = string.sub(rest, b + 1)
          end
          publish(string.sub(out, 1, s - 1), snapListing, audioListing)
        else
          logError("incomplete hyprctl output")
        end
      end
    end)
    if not ok then
      noctalia.log("Minimized windows: refresh failed: " .. tostring(err))
    end

    refreshInFlight = false
    if refreshPending then
      refreshPending = false
      refresh()
    end
  end)
  if not started then
    refreshInFlight = false
    logError("could not run hyprctl")
  end
end

local refreshEvents = {
  openwindow = true,
  closewindow = true,
  movewindow = true,
  movewindowv2 = true,
  windowtitle = true,
  windowtitlev2 = true,
}

local function startEventStream()
  if not noctalia.commandExists("socat") then
    noctalia.log("Minimized windows: socat is not installed; the widget won't update automatically")
    return
  end
  local signature = noctalia.getenv("HYPRLAND_INSTANCE_SIGNATURE")
  if not signature then
    noctalia.log("Minimized windows: not running under Hyprland")
    return
  end

  local socket = runtimeDir .. "/hypr/" .. signature .. "/.socket2.sock"
  -- One helper that survives temporary socket failures; Noctalia stops it with the service.
  local command = "while true; do while [ ! -S " .. shellQuote(socket)
    .. " ]; do sleep 5; done; printf '" .. STREAM_REFRESH_MARKER
    .. "\\n'; socat -u UNIX-CONNECT:" .. shellQuote(socket)
    .. " - 2>&1; sleep 5; done"
  local started = noctalia.runStream(command, function(line)
    if line == STREAM_REFRESH_MARKER then
      refresh()
      return
    end
    local event = string.match(line, "^([%a%d_]+)>>")
    if event and refreshEvents[event] then
      refresh()
    end
  end)
  if not started then
    noctalia.log("Minimized windows: could not start the Hyprland event stream")
  end
end

refresh()
startEventStream()

-- Safety net: re-check every 2 seconds in case an event was missed
noctalia.setUpdateInterval(2000)
function update()
  refresh()
end
