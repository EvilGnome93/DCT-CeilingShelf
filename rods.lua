-- Repairs wires that do not reach the ceiling. The game makes them too short in two cases (16.12.2026):
-- a shelf that was moved gets wires of 1 m, and a wire next to another shelf stops at that shelf.
-- Only visual, nothing is saved. A wire also gets shorter when something that is not a shelf comes in its way,
-- like the floor of the Second Floor mod bought after the shelf was built (18.12.2026).
local M = {}

local ABOVE = 25         -- cm above the foot of a wire: look for the ceiling from there, past the shelves next to it
local PER_LOOK = 20      -- shelves per look, so a big hall costs no time
local ROD = 100          -- cm: length of the wire model at scale 1
local BLACK = { R = 0, G = 0, B = 0, A = 0 }

local at = 0

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

local function transform(comp, i, world)
  local out = {}
  if not comp:GetInstanceTransform(i, out, world) then return nil end
  return out.OutInstanceTransform or out
end

-- Is the thing a look hit a cable shelf? nil when the hit can not be read: then a wire is never made shorter.
local function hit_shelf(h)
  local ok, a = pcall(function() return h.Component:Get():GetOwner() end)   -- HitObjectHandle.Actor is nil in UE4SS
  if not (ok and valid(a)) then return nil end
  local okc, name = pcall(function() return a:GetClass():GetFName():ToString() end)
  if not okc or type(name) ~= "string" then return nil end
  return name:find("CableTray", 1, true) ~= nil
end

-- Height of the ceiling above a point and what was hit, or nil. The same kind of look the game itself uses.
local function ceiling(world, p, reach)
  local lib, hit = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"), {}
  local from, to = { X = p.X, Y = p.Y, Z = p.Z + ABOVE }, { X = p.X, Y = p.Y, Z = p.Z + reach }
  if not lib:LineTraceSingle(world, from, to, 0, false, {}, 0, hit, true, BLACK, BLACK, 0) then return nil end
  local h = hit.OutHit or hit
  return h.Time and from.Z + h.Time * (to.Z - from.Z), h
end

local function repair(tray, world)
  local rods = tray.Rods
  if not valid(rods) then return 0 end
  local n, count = 0, rods:GetInstanceCount()
  for i = 0, count - 1 do
    local w = transform(rods, i, true)
    if w then
      local length = w.Scale3D.Z * ROD
      local top, h = ceiling(world, w.Translation, tray.MaxRodLength)
      local want = top and top - w.Translation.Z
      local longer = want and length < tray.MaxRodLength - 1 and want > length + 2
      local shorter = want and want < length - 2 and hit_shelf(h) == false
      if longer or shorter then
        local l = transform(rods, i, false)
        rods:UpdateInstanceTransform(i, {
          Rotation = { X = l.Rotation.X, Y = l.Rotation.Y, Z = l.Rotation.Z, W = l.Rotation.W },
          Translation = { X = l.Translation.X, Y = l.Translation.Y, Z = l.Translation.Z },
          Scale3D = { X = l.Scale3D.X, Y = l.Scale3D.Y, Z = want / ROD },
        }, false, true, true)
        n = n + 1
      end
    end
  end
  return n
end

function M.refresh()
  local pc = DCT.player()
  if not valid(pc) or not valid(pc.Pawn) then return end
  if valid(pc.Builder) and pc.Builder:IsSessionActive() then return end     -- not while a shelf is in hand
  local list = {}
  for _, t in pairs(FindAllOf("DCTCableTray") or {}) do
    if valid(t) and (t.Level == 1 or t.Level == 2) and not t.bGone and not t:GetFullName():find("Default__", 1, true) then
      list[#list + 1] = t
    end
  end
  for _ = 1, math.min(PER_LOOK, #list) do
    at = at % #list + 1
    repair(list[at], pc.Pawn)
  end
end

return M
