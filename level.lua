-- The shelves unlock at company level 10. The level is the company's, so it is the same for all players in a co-op game.
--
-- The game keeps a list of what unlocks when, but this mod leaves that list alone. So it does two things itself:
-- the shop shows the lock (cards.lua), and a player can't hold a locked shelf. Shelves that already hang stay, and can
-- still be moved.
-- No hook on placing: see the note in rules.lua.
local M = {}

local items = require("items")

M.UNLOCK_LEVEL = 10
M.tell = nil                    -- fn(player controller, text)

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

-- The company level, or nil while it is not known (no save open).
function M.now()
  local state = DCT.game_state()
  if not valid(state) then return nil end
  local progression = state.Progression
  return valid(progression) and progression:GetLevel() or nil
end

function M.locked()
  local level = M.now()
  return level ~= nil and level < M.UNLOCK_LEVEL
end

-- The text on the shop card, the same as on the game's own locked cards.
function M.label() return "Level " .. M.UNLOCK_LEVEL end

local function item_of(def)
  if not valid(def) then return nil end
  local name = def:GetFName():ToString()
  for _, item in ipairs(items.LIST) do
    if item.path:match("[^.]+$") == name then return item end
  end
  return nil
end

local function message(item) return string.format("%s unlocks at level %d", item.name, M.UNLOCK_LEVEL) end

-- Takes a locked shelf out of the player's hand: picked in the shop, or copied from a shelf that hangs already.
function M.refresh()
  local pc = DCT.player()
  if not valid(pc) then return end
  local builder = pc.Builder
  if not valid(builder) or not builder:IsSessionActive() or builder:IsMoveSession() then return end
  local item = item_of(builder.Definition)
  if not item or not M.locked() then return end
  builder:EndSession()
  M.tell(pc, message(item))
end

return M
