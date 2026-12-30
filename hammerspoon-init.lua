-- Ghostty: double-click a pane to maximise it, double-click again to restore.
--
-- Ghostty has no mouse bindings, so this watches for a plain double-click
-- inside a Ghostty window and presses Cmd+Shift+Enter (toggle_split_zoom).
-- Hold any modifier (e.g. Option) while double-clicking to get Ghostty's
-- normal behaviour (select word) instead.

require("hs.ipc")    -- lets the `hs` command line tool talk to Hammerspoon
hs.autoLaunch(true) -- start at login
hs.dockIcon(false)  -- menu-bar icon only

-- Load everything up front; lazy loading inside a click handler is slow.
for _, m in ipairs({ "application", "axuielement", "canvas", "eventtap", "hotkey", "inspect", "mouse",
                     "osascript", "timer", "window" }) do require("hs." .. m) end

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

-- Red button / tab "x": close one terminal at a time instead of every pane.
-- Closes the focused pane; the tab or window goes when its last pane does.
-- Cmd+Shift+W still closes the whole window.
function ghosttyCloseOne(tabIndex)
  local tab = tabIndex and ("tab " .. tabIndex) or "selected tab"
  hs.osascript.applescript(string.format([[
    tell application "Ghostty"
      perform action "close_surface" on (focused terminal of %s of front window)
    end tell]], tab))
end

-- Is the pointer on a close button of the front Ghostty window?
-- Returns true plus the tab's position (nil for the red window button).
local function closeButtonAt(pos)
  local win = hs.window.frontmostWindow()
  local owner = win and win:application()
  if not owner or owner:bundleID() ~= GHOSTTY then return false end
  local f = win:frame()
  if pos.x < f.x or pos.x > f.x + f.w or pos.y < f.y or pos.y > f.y + 80 then return false end

  local function inside(el)
    local r = el and el:attributeValue("AXFrame")
    return r and pos.x >= r.x and pos.x <= r.x + r.w and pos.y >= r.y and pos.y <= r.y + r.h
  end
  local ax = hs.axuielement.windowElement(win)
  if inside(ax:attributeValue("AXCloseButton")) then return true, nil end

  for _, group in ipairs(ax:attributeValue("AXChildren") or {}) do
    if group:attributeValue("AXRole") == "AXTabGroup" then
      local tabs = {}
      for _, t in ipairs(group:attributeValue("AXChildren") or {}) do
        if t:attributeValue("AXSubrole") == "AXTabButton" then tabs[#tabs + 1] = t end
      end
      table.sort(tabs, function(a, b)
        return a:attributeValue("AXFrame").x < b:attributeValue("AXFrame").x
      end)
      for i, t in ipairs(tabs) do
        for _, b in ipairs(t:attributeValue("AXChildren") or {}) do
          if b:attributeValue("AXRole") == "AXButton" and inside(b) then return true, i end
        end
      end
    end
  end
  return false
end

-- Visible pane rectangles, in the same order as Ghostty's own terminal list.
local function paneFrames(win)
  local panes = {}
  local function walk(el, depth)
    if depth > 14 then return end
    if el:attributeValue("AXRole") == "AXTextArea" then
      panes[#panes + 1] = el:attributeValue("AXFrame")
      return
    end
    for _, c in ipairs(el:attributeValue("AXChildren") or {}) do walk(c, depth + 1) end
  end
  walk(hs.axuielement.windowElement(win), 0)
  return panes
end

-- A red close button in the top-left corner of every pane closes exactly that pane.
-- Drawn as an overlay, and only while Ghostty is in front with 2+ panes.
local X_SIZE = 14 -- same as the macOS window buttons
local X_HIT = 4   -- extra clickable margin around it
local X_LEFT, X_TOP = 12, 6 -- sits in the strip reserved by window-padding-y
local paneX = {}

local function xRect(f)
  return { x = f.x + X_LEFT, y = f.y + X_TOP, w = X_SIZE, h = X_SIZE }
end

local function frontGhosttyWindow()
  local app = hs.application.frontmostApplication()
  if not app or app:bundleID() ~= GHOSTTY then return nil end
  local win = hs.window.frontmostWindow()
  local owner = win and win:application()
  if owner and owner:bundleID() == GHOSTTY then return win end
end

local function inX(r, pos)
  return pos.x >= r.x - X_HIT and pos.x <= r.x + r.w + X_HIT
     and pos.y >= r.y - X_HIT and pos.y <= r.y + r.h + X_HIT
end

-- Drawn like the red macOS window button; the "x" only appears on hover.
local function newX(r)
  local c = hs.canvas.new(r)
  c:level(hs.canvas.windowLevels.floating)
  c:behavior({ "canJoinAllSpaces", "fullScreenAuxiliary" })
  local mid = X_SIZE / 2
  c[1] = { type = "circle", action = "strokeAndFill", center = { x = mid, y = mid },
           radius = mid - 0.5, strokeWidth = 0.5,
           fillColor = { hex = "#FF5F57" }, strokeColor = { hex = "#E0443E" } }
  local a, b = mid - 2.6, mid + 2.6
  for k, pts in ipairs({ { { x = a, y = a }, { x = b, y = b } },
                         { { x = b, y = a }, { x = a, y = b } } }) do
    c[k + 1] = { type = "segments", action = "skip", coordinates = pts,
                 strokeWidth = 1.3, strokeCapStyle = "round",
                 strokeColor = { hex = "#7A0A05" } }
  end
  return c
end

local function setHover(c, on)
  local action = on and "stroke" or "skip"
  if c[2].action ~= action then c[2].action = action; c[3].action = action end
end

ghosttyXHover = hs.timer.doEvery(0.1, function()
  local pos
  for _, c in ipairs(paneX) do
    if c:isShowing() then
      pos = pos or hs.mouse.absolutePosition()
      setHover(c, inX(c:frame(), pos))
    end
  end
end)

function ghosttyRefreshX()
  local ok, panes = pcall(function()
    local win = frontGhosttyWindow()
    return win and paneFrames(win) or {}
  end)
  if not ok or #panes < 2 then panes = {} end
  for i, f in ipairs(panes) do
    local r = xRect(f)
    if not paneX[i] then paneX[i] = newX(r) end
    paneX[i]:frame(r)
    paneX[i]:show()
  end
  for i = #panes + 1, #paneX do paneX[i]:hide() end
end

-- Which pane's "x" is under the pointer? Returns its index and the pane count.
local function paneXAt(pos)
  local near = false -- cheap check first, so normal clicks stay fast
  for _, c in ipairs(paneX) do
    if c:isShowing() and inX(c:frame(), pos) then near = true end
  end
  if not near then return nil end
  local win = frontGhosttyWindow()
  local panes = win and paneFrames(win) or {}
  for i, f in ipairs(panes) do
    if inX(xRect(f), pos) then return i, #panes end
  end
end

-- Only closes if Ghostty agrees on the pane count, so it never hits a wrong one.
function ghosttyClosePane(i, n)
  hs.osascript.applescript(string.format([[
    tell application "Ghostty"
      set tb to selected tab of front window
      if (count of terminals of tb) is %d then
        perform action "close_surface" on terminal %d of tb
      end if
    end tell]], n, i))
end

ghosttyXTimer = hs.timer.doEvery(0.4, ghosttyRefreshX)

ghosttyZoomTap = hs.eventtap.new({ types.leftMouseDown, types.leftMouseUp }, function(e)
  local t = e:getType()

  if t == types.leftMouseUp then
    if swallowUp then
      swallowUp = false
      return true
    end
    return false
  end

  if not isPlain(e:getFlags()) then return false end
  local app = hs.application.frontmostApplication()
  if not app or app:bundleID() ~= GHOSTTY then return false end

  local okx, pane, count = pcall(paneXAt, e:location())
  if okx and pane then
    swallowUp = true
    if e:getProperty(props.mouseEventClickState) == 1 then
      ghosttyCloseTimer = hs.timer.doAfter(0.01, function()
        ghosttyClosePane(pane, count)
        ghosttyRefreshX()
      end)
    end
    return true
  end

  local ok, onClose, tabIndex = pcall(closeButtonAt, e:location())
  if ok and onClose then
    swallowUp = true
    -- One close per click; ignore the second half of a double-click.
    if e:getProperty(props.mouseEventClickState) == 1 then
      ghosttyCloseTimer = hs.timer.doAfter(0.01, function() ghosttyCloseOne(tabIndex) end)
    end
    return true
  end

  if e:getProperty(props.mouseEventClickState) ~= 2 then return false end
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
-- Rule: always halve the biggest pane along its longer side, using the real
-- on-screen sizes, so it still works after panes are closed or dragged around.
local function biggestPane(win, n)
  local panes = paneFrames(win)
  if #panes ~= n then return nil end -- e.g. a maximised pane hides the others
  local best, idx = 0, nil
  for i, r in ipairs(panes) do
    -- 3% tolerance: dividers make "equal" panes differ by a pixel or two.
    if r.w * r.h > best * 0.97 then best, idx = math.max(best, r.w * r.h), i end
  end
  if not idx then return nil end
  return idx, (panes[idx].w >= panes[idx].h) and "right" or "down"
end

-- Fallback when sizes cannot be read: replay the layout from the pane count.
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
  local okb, idx, dir = pcall(biggestPane, win, n)
  if not okb or not idx then idx, dir = planSplit(n, W, H) end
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
  ghosttyRefreshX()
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
