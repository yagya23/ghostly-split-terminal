-- Ghostty: double-click a pane to maximise it, double-click again to restore.
--
-- Ghostty has no mouse bindings, so this watches for a plain double-click
-- inside a Ghostty window and presses Cmd+Shift+Enter (toggle_split_zoom).
-- Hold any modifier (e.g. Option) while double-clicking to get Ghostty's
-- normal behaviour (select word) instead.

require("hs.ipc")    -- lets the `hs` command line tool talk to Hammerspoon
hs.autoLaunch(true) -- start at login
hs.dockIcon(false)  -- menu-bar icon only

local GHOSTTY = "com.mitchellh.ghostty"
local TITLEBAR = 28 -- px at the top of the window that are never a pane

-- Things in a Ghostty window that are not a terminal pane.
local NOT_A_PANE = {
  AXToolbar = true, AXTabGroup = true, AXButton = true, AXRadioButton = true,
  AXSplitter = true, AXMenuBar = true, AXMenuItem = true, AXTextField = true,
}

local types = hs.eventtap.event.types
local props = hs.eventtap.event.properties
local swallowUp = false

local function isPlain(flags)
  return not (flags.cmd or flags.alt or flags.ctrl or flags.shift or flags.fn)
end

local function onPane(app, pos)
  local win = hs.window.frontmostWindow()
  if not win then return false end
  local owner = win:application()
  if not owner or owner:bundleID() ~= GHOSTTY then return false end
  local ok, f = pcall(function() return win:frame() end)
  if not ok or not f then return false end
  if pos.x < f.x or pos.x > f.x + f.w then return false end
  if pos.y < f.y + TITLEBAR or pos.y > f.y + f.h then return false end

  -- Walk up from whatever is under the pointer; bail on tabs, dividers, etc.
  local hit, el = pcall(hs.axuielement.systemElementAtPosition, pos)
  local depth = 0
  while hit and el and depth < 12 do
    local role = el:attributeValue("AXRole")
    if role == "AXWindow" then break end
    if NOT_A_PANE[role] then return false end
    el = el:attributeValue("AXParent")
    depth = depth + 1
  end
  return true
end

ghosttyZoomTap = hs.eventtap.new({ types.leftMouseDown, types.leftMouseUp }, function(e)
  local t = e:getType()

  if t == types.leftMouseUp then
    if swallowUp then
      swallowUp = false
      return true
    end
    return false
  end

  if e:getProperty(props.mouseEventClickState) ~= 2 then return false end
  if not isPlain(e:getFlags()) then return false end

  local app = hs.application.frontmostApplication()
  if not app or app:bundleID() ~= GHOSTTY then return false end
  if not onPane(app, e:location()) then return false end

  -- The first click already focused the pane; eat the second so Ghostty
  -- does not select (and copy) the word under the pointer.
  swallowUp = true
  hs.eventtap.keyStroke({ "cmd", "shift" }, "return", 0, app)
  return true
end)
ghosttyZoomTap:start()

-- macOS can silently disable event taps; switch it back on if that happens.
ghosttyZoomWatchdog = hs.timer.doEvery(5, function()
  if not ghosttyZoomTap:isEnabled() then ghosttyZoomTap:start() end
end)

-- Cmd+N in Ghostty: add a terminal and keep the panes in a grid.
--   2 = left | right        3 = left | right-top / right-bottom
--   4 = 2 x 2 squares       5-8 fill towards 4 x 2, and so on.
-- Rule: always halve the biggest pane along its longer side. The layout is
-- replayed from the pane count, so it assumes panes were opened with Cmd+N.
local function planSplit(n, W, H)
  local leaves = { { w = W, h = H } }
  local function pick()
    local best, idx = -1, 1
    for i, r in ipairs(leaves) do
      if r.w * r.h >= best - 1e-6 then best, idx = r.w * r.h, i end
    end
    local r = leaves[idx]
    return idx, (r.w >= r.h) and "right" or "down"
  end
  for _ = 1, n - 1 do
    local idx, dir = pick()
    local r = leaves[idx]
    local half = (dir == "right") and { w = r.w / 2, h = r.h } or { w = r.w, h = r.h / 2 }
    leaves[idx] = half
    table.insert(leaves, idx + 1, { w = half.w, h = half.h })
  end
  return pick()
end

local function ghosttyNewTile()
  local ok, n = hs.osascript.applescript(
    'tell application "Ghostty" to return count of terminals of selected tab of front window')
  if not ok or type(n) ~= "number" or n < 1 then
    -- No window (or scripting unavailable): fall back to a plain new window.
    hs.osascript.applescript('tell application "Ghostty" to new window')
    return
  end
  local W, H = 16, 9
  local win = hs.window.frontmostWindow()
  if win then
    local okf, f = pcall(function() return win:frame() end)
    if okf and f and f.w > 0 and f.h > 0 then W, H = f.w, f.h end
  end
  local idx, dir = planSplit(n, W, H)
  if idx > n then idx = n end
  hs.osascript.applescript(string.format([[
    tell application "Ghostty"
      set t to terminal %d of selected tab of front window
      set nt to split t direction %s
      focus nt
    end tell]], idx, dir))
end

ghosttyNewTileKey = hs.hotkey.new({ "cmd" }, "n", ghosttyNewTile)

-- Only take over Cmd+N while Ghostty is the active app.
ghosttyAppWatcher = hs.application.watcher.new(function(_, event, app)
  if not app or app:bundleID() ~= GHOSTTY then return end
  if event == hs.application.watcher.activated then
    ghosttyNewTileKey:enable()
  elseif event == hs.application.watcher.deactivated
      or event == hs.application.watcher.terminated then
    ghosttyNewTileKey:disable()
  end
end)
ghosttyAppWatcher:start()
do
  local front = hs.application.frontmostApplication()
  if front and front:bundleID() == GHOSTTY then ghosttyNewTileKey:enable() end
end
