-- Ceiling Shelf: two cable shelves that hang from the ceiling, one for power and one for network.
local items = require("items")
local looks = require("looks")
local grid = require("grid")
local cards = require("cards")
local cables = require("cables")
local rules = require("rules")
local rods = require("rods")
local level = require("level")
local headroom = require("headroom")

-- Height -------------------------------------------------------------------------
-- A tray reads its height once, when it appears. So it is set right away, and checked again per map.
local height_ok = false
local function height(when)
  local ok, r = pcall(items.set_height)
  if ok and r then
    if not height_ok then DCT.log("shelf heights %d and %d cm set (%s)", items.HEIGHTS[1], items.HEIGHTS[2], when) end
    height_ok = true
  elseif not ok or when == "game ready" then
    DCT.warn("shelf height not set (%s): %s", when, tostring(r))
  end
end

-- Fewer wires -------------------------------------------------------------------
DCT.on_spawn("DCTCableTray", function(tray) items.set_hangers(tray) end)

-- Shop ---------------------------------------------------------------------------
-- The build page makes one card per item of the catalog, once, while a save loads. An item that is added later gets
-- no card, or pushes the last ones out of the shop. So the shelves go in when the player enters the map, about 0.1 s
-- earlier (16.12.2026). The timer puts them back if the game loads its catalog again.
-- In the main menu nothing is loaded or changed: that froze the game in another mod of mine.
local failed
local function shop(when, entered)
  if not (entered or items.can_load()) or items.in_shop() then return end
  height(when)
  local ok, e = pcall(items.ensure)
  if ok then DCT.log("both shelves are in the shop (%s)", when)
  elseif tostring(e) ~= failed then
    failed = tostring(e)
    DCT.warn("not in the shop (%s): %s", when, failed)
  end
end

height("mod load")
DCT.every(50, function()
  if not height_ok then height("timer") end
  shop("save loading")
end)
DCT.hook("/Script/Engine.PlayerController:ClientRestart", nil, function()
  if items.in_menu() then return end
  shop("entering the map", true)
end)
DCT.on("map_loaded", function() height("map loaded") end)
DCT.on("game_ready", function()
  height("game ready")
  shop("game ready")
end)

-- Look ---------------------------------------------------------------------------
-- An error is logged once and never stops the others.
local function every(ms, name, fn)
  local warned = false
  DCT.every(ms, function()
    local ok, e = pcall(fn)
    if not ok and not warned then
      warned = true
      DCT.warn("%s: %s", name, tostring(e))
    end
  end)
end
every(500, "shelf look", looks.refresh)
every(500, "wires", rods.refresh)
every(100, "build grid and aim", grid.refresh)
every(500, "shop picture", cards.refresh)

-- Low ceilings ----------------------------------------------------------------------
-- No shelf where the ceiling is lower than 3.5 m, like the room of The Office mod.
DCT.on_can_place(headroom.veto)

-- Unlock level -------------------------------------------------------------------
level.tell = rules.tell
every(100, "unlock level", level.refresh)

-- Cables -------------------------------------------------------------------------
-- Only the host changes cables. It waits until the game is done building the world.
local CABLE_DELAY = 10      -- seconds after a save has loaded
local worker = cables.new({
  log = DCT.warn,
  authority = function() return DCT.has_authority() end,
})
local running, load = false, 0
local function stop()
  running, load = false, load + 1
  worker.reset()
end
DCT.on("map_loaded", stop)
DCT.on("game_ready", function()
  stop()
  local this = load
  DCT.after(CABLE_DELAY * 1000, function()
    if this ~= load then return end            -- another world was loaded meanwhile
    running = true
    DCT.log("cables started")
  end)
end)
DCT.every(50, function() if running then worker.tick() end end)

-- Power only in the power shelf, network only in the network shelf
rules.count_at = worker.count_at
rules.start()
every(100, "cable rules", rules.refresh)
