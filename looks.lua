-- How the trays look: the network tray is green, and the side rails stand a little inwards, so two
-- trays hanging next to each other do not poke through each other. Only visual, nothing is saved.
local M = {}

local MATERIAL = "/Game/DCT/Art/Materials/M_DCT_LowPoly.M_DCT_LowPoly"
-- The rails reach 14 cm to each side, the piece is 12.5 cm to each side.
-- Only the rails as a whole are scaled. Moving the single rails (instances) was followed by a graphics
-- card crash when a tray was picked up (16.12.2026), and the game undoes it when it rebuilds a tray.
local RAIL_WIDTH = 12.4 / 14
local GREEN = 3        -- colour of this wall shelf level (the network level)

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

-- Only the game's normal material is replaced, so any other look the game gives a tray stays.
local function tint(tray)
  local base = StaticFindObject(MATERIAL)
  if not valid(base) then return end
  for _, part in ipairs({ "Rails", "Beds" }) do
    local comp = tray[part]
    if valid(comp) then
      local now = comp:GetMaterial(0)
      if valid(now) and now:GetFName():ToString() == "M_DCT_LowPoly" then
        local c = DCT.settings("DCTCableSettings").ShelfLevelColors[GREEN]
        local mid = comp:CreateDynamicMaterialInstance(0, base, FName("None"))
        if valid(mid) then
          mid:SetVectorParameterValue(FName("Color"), { R = c.R, G = c.G, B = c.B, A = 1 })
        end
      end
    end
  end
end

local function narrow(tray)
  local rails = tray.Rails
  if not valid(rails) or math.abs(rails.RelativeScale3D.Y - RAIL_WIDTH) < 0.001 then return end
  rails:SetRelativeScale3D({ X = 1, Y = RAIL_WIDTH, Z = 1 })
end

local warned = false

-- The game's wall shelves are of this class too; they have no rails or beds and are left alone.
function M.refresh()
  for _, tray in pairs(FindAllOf("DCTCableTray") or {}) do
    local ok, e = pcall(function()
      if not valid(tray) or tray:GetFullName():find("Default__", 1, true) then return end
      if tray.Level == 1 then tint(tray) end
      narrow(tray)
    end)
    if not ok and not warned then
      warned = true
      DCT.warn("tray look: %s", tostring(e))
    end
  end
end

return M
