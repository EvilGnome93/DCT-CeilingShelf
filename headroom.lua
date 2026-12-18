-- No ceiling shelf under a low ceiling. A shelf hangs at 2.6 m: under a ceiling of 3 m (the room of The Office mod,
-- 18.12.2026) it looks like a shelf in an office, which is odd. The hall and the space under the floor of the
-- Second Floor mod (4.05 m) are high enough. So the game asks, and this looks up from just above the shelf.
local M = {}

M.TEXT = "The ceiling is too low here for a ceiling shelf"

local FROM = 285          -- cm above the floor: just above the shelves (2.60 and 2.61 m) and the aim surface (2.55 m)
local NEED = 350          -- cm above the floor: the ceiling must be at least this high
local SHELVES = { DA_Build_CableTrayHigh = true, DA_Build_CableTray = true }   -- items.lua
local BLACK = { R = 0, G = 0, B = 0, A = 0 }

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

-- Is the thing a look hit a cable shelf (its wires stand in the way of the look)?
local function hit_shelf(h)
  local ok, name = pcall(function() return h.Component:Get():GetOwner():GetClass():GetFName():ToString() end)
  return ok and type(name) == "string" and name:find("CableTray", 1, true) ~= nil
end

-- The game asks many times a second while the player aims: the answer for the same spot is kept.
local last_key, last_answer = nil, nil

local function too_low(t)
  local key = string.format("%.0f:%.0f:%.0f", t.X / 5, t.Y / 5, t.Z / 5)
  if key == last_key then return last_answer end
  local lib, hit = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"), {}
  local from, to = { X = t.X, Y = t.Y, Z = t.Z + FROM }, { X = t.X, Y = t.Y, Z = t.Z + NEED }
  local answer = false
  if lib:LineTraceSingle(DCT.world(), from, to, 0, false, {}, 0, hit, true, BLACK, BLACK, 0) then
    answer = not hit_shelf(hit.OutHit or hit)
  end
  last_key, last_answer = key, answer
  return answer
end

-- For DCT.on_can_place: the text the player sees, or nil when the shelf may go there.
function M.veto(request)
  local def = request.Definition
  if not valid(def) or not SHELVES[def:GetFName():ToString()] then return nil end
  local ok, low = pcall(too_low, request.Transform.Translation)
  return ok and low and M.TEXT or nil
end

return M
