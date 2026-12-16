-- The two shop items.
--
-- The game ships two hanging cable trays that are not in the shop. This mod puts them there,
-- with its own texts and price. The definitions stay the game's own, so a save
-- points to content that also exists without this mod.
local M = {}

local DATA = "/Game/DCT/Data/"
local CATALOG = DATA .. "DA_DCT_BuildCatalog.DA_DCT_BuildCatalog"
-- The game loads this one a moment before it makes the build page, and not in the main menu.
local SIGNAL = DATA .. "DA_Build_WallSign.DA_Build_WallSign"

-- cm above the floor: network, power. The game finds a shelf by the nearest height, so with two equal heights
-- cables never go into the second one. 1 cm apart is enough for that and cannot be seen.
M.HEIGHTS = { 260, 261 }
M.PRICE = 200        -- per piece of 1 m

M.LIST = {
  { id = "power", path = DATA .. "DA_Build_CableTrayHigh.DA_Build_CableTrayHigh",
    name = "Power ceiling shelf",
    description = "1 m of cable shelf at 2.6 m, hanging from the ceiling. For power cables. Pieces join." },
  { id = "network", path = DATA .. "DA_Build_CableTray.DA_Build_CableTray",
    name = "Network ceiling shelf",
    description = "1 m of cable shelf at 2.6 m, hanging from the ceiling. For network cables. Pieces join." },
}

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

local function find(path)
  local ok, o = pcall(StaticFindObject, path)
  return ok and valid(o) and o or nil
end

local function find_or_load(path)
  local o = find(path)
  if o then return o end
  pcall(LoadAsset, path)
  return find(path) or error("not found: " .. path, 0)
end

local function same(a, b) return valid(a) and valid(b) and a:GetFullName() == b:GetFullName() end

local function index_of(list, obj)
  for i = 1, #list do
    if same(list[i], obj) then return i end
  end
  return nil
end

-- Both trays hang at (nearly) the same height. Has to be set before a save with trays loads.
function M.set_height()
  local s = DCT.settings("DCTCableSettings")
  if not valid(s) then return false end
  local h = s.TrayLevelHeights
  if #h < 2 then error("the game's tray heights look different than expected", 0) end
  local ok = true
  for i, want in ipairs(M.HEIGHTS) do
    if math.abs(h[i] - want) > 0.01 then h[i] = want end
    ok = ok and math.abs(h[i] - want) < 0.01
  end
  return ok
end

-- One hanger (two wires) per piece of 1 m, the game has two. Called for a tray at the moment it is created: it makes
-- its wires right after that. (On the class defaults it has no effect, every tray starts with its own 2.)
M.HANGER_EVERY = 4   -- cells of 25 cm
function M.set_hangers(tray)
  if not tray:GetClass():GetFName():ToString():find("CableTray", 1, true) then return false end   -- wall shelves too
  tray.HangerEvery = M.HANGER_EVERY
  return true
end

-- At the end of the list: the same way as in PosterMod, which has never given trouble.
local function add_to_catalog(catalog, def)
  local list = catalog.Entries
  if index_of(list, def) then return end
  local n = #list
  list[n + 1] = def
  if #list ~= n + 1 or not same(list[n + 1], def) then error("not in the build catalog after adding", 0) end
end

function M.in_menu()
  local w = DCT.world()
  return not valid(w) or w:GetFullName():find("MainMenu", 1, true) ~= nil
end

-- True once a save is being loaded (or is open): from then on the mod may load assets itself. Back in the main menu
-- the signal can still be there from the last save, so then the map decides.
local been_in_save = false
function M.can_load() return find(SIGNAL) ~= nil and not (been_in_save and M.in_menu()) end

-- Puts both trays in the shop. Safe to call again. Raises an error when something is not as expected.
-- Nothing is kept in memory by force, and the game's own level list is not touched (level.lua does the lock).
-- While the trays are in the catalog, the game keeps them.
function M.ensure()
  local catalog = find_or_load(CATALOG)
  local defs = {}
  for i, item in ipairs(M.LIST) do defs[i] = find_or_load(item.path) end
  for i, item in ipairs(M.LIST) do
    local def = defs[i]
    def.DisplayName = FText(item.name)
    def.Description = FText(item.description)
    def.Cost = M.PRICE
    add_to_catalog(catalog, def)
  end
  M.at = index_of(catalog.Entries, defs[1])
  been_in_save = true
end

-- Quick look whether the trays are still in the shop. Between two maps the game drops its catalog and loads it again.
function M.in_shop()
  local catalog = find(CATALOG)
  if not catalog or not M.at or #catalog.Entries < M.at + 1 then return false end
  for i, item in ipairs(M.LIST) do
    local def = find(item.path)
    if not def or def.Cost ~= M.PRICE or not same(catalog.Entries[M.at + i - 1], def) then return false end
  end
  return true
end

return M
