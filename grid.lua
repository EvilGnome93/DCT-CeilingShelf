-- Placing a shelf while looking up. Only on the screen of the player who is building.
-- 1. The build grid at shelf height. The game draws its grid on the floor, out of sight when you look up
-- at a ceiling shelf. This hangs a second grid on the game's own one, so it follows the preview's
-- place, size and colour by itself.
-- 2. Something to aim at. The game follows the player's view to the first thing it hits: looking up, that is the
-- ceiling, metres higher, so the shelf lands far from where you look. This puts an invisible surface at shelf
-- height. It only stops the game's aim line (nothing else notices it), and only while a shelf is being placed.
local M = {}

local ABOVE_FLOOR = 248      -- cm, just under the crossbars
local PIECES = { SM_DCT_TrayPiece = true, SM_DCT_TrayPiece2 = true }   -- preview models of the two shelves
local PLANE = "/Engine/BasicShapes/Plane.Plane"
local MESH_CLASS = "/Script/Engine.StaticMeshComponent"
local AIM_HEIGHT = 255       -- cm above the floor the player stands on (also upstairs, with the Second Floor mod)
local AIM_MOVE = 30          -- cm: move the surface along when the player is this much higher or lower
local AIM_SIZE = 6000        -- cm to each side
local VISIBILITY, BLOCK, IGNORE = 3, 2, 0     -- the game aims with the Visibility channel
local WORLD_DYNAMIC = 1      -- not WorldStatic: the game looks for the floor among those
local ZERO = { X = 0, Y = 0, Z = 0 }
local IDENTITY = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = ZERO, Scale3D = { X = 1, Y = 1, Z = 1 } }

local ours = {}              -- name of the preview -> our grid

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

local function is_shelf(preview)
  local ghosts = preview.GhostMeshes
  for i = 1, #ghosts do
    local mesh = valid(ghosts[i]) and ghosts[i].StaticMesh
    if mesh and valid(mesh) and PIECES[mesh:GetFName():ToString()] then return true end
  end
  return false
end

local function create(preview)
  local floor, material = preview.GridPlane, preview.GridMID
  if not valid(floor) or not valid(material) then return nil end
  local grid = preview:AddComponentByClass(StaticFindObject(MESH_CLASS), true, IDENTITY, false)
  if not valid(grid) then error("grid not created", 0) end
  grid:SetCollisionEnabled(0)
  grid:SetCastShadow(false)
  grid:K2_AttachToComponent(floor, FName("None"), 0, 0, 0, false)
  grid:K2_SetRelativeLocationAndRotation({ X = 0, Y = 0, Z = ABOVE_FLOOR }, { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true)
  grid:SetRelativeScale3D({ X = 1, Y = 1, Z = 1 })
  grid:SetStaticMesh(StaticFindObject(PLANE))
  grid:SetMaterial(0, material)
  return grid
end

local aim
local function aim_surface(on)
  if not valid(aim) then
    aim = nil
    if not on then return end
    local owner = FindFirstOf("BaquBuildManager")         -- always there, and not skipped by the aim line
    if not valid(owner) then return end
    aim = owner:AddComponentByClass(StaticFindObject("/Script/Engine.BoxComponent"), true, IDENTITY, false)
    if not valid(aim) then error("aim surface not created", 0) end
    aim:SetCollisionEnabled(0)
    aim:SetBoxExtent({ X = AIM_SIZE, Y = AIM_SIZE, Z = 0.5 }, false)
    aim:SetCollisionObjectType(WORLD_DYNAMIC)
    aim:SetCollisionResponseToAllChannels(IGNORE)
    aim:SetCollisionResponseToChannel(VISIBILITY, BLOCK)
    aim:SetGenerateOverlapEvents(false)
  end
  local is_on = aim:GetCollisionEnabled() ~= 0
  if on then
    local pawn = DCT.player().Pawn
    if not valid(pawn) then return end
    local l = pawn:K2_GetActorLocation()
    local half = 90
    pcall(function() half = pawn.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
    local z = l.Z - half + AIM_HEIGHT
    if not is_on or math.abs(aim:K2_GetComponentLocation().Z - z) > AIM_MOVE then
      aim:K2_SetWorldLocation({ X = l.X, Y = l.Y, Z = z }, false, {}, true)
    end
  end
  if is_on == on then return end
  aim:SetCollisionEnabled(on and 1 or 0)                  -- 1 = only for lines and questions, never solid
end

-- The preview of the shelf this player is holding now, or nil. Only the builder knows: an old preview can stay around
-- for minutes after placing, and the aim surface then stayed on and hid the power shelves from the player (16.12.2026).
local function held_preview()
  local pc = DCT.player()
  local builder = valid(pc) and pc.Builder
  if not builder or not valid(builder) or not builder:IsSessionActive() then return nil end
  local preview = builder.Preview
  return valid(preview) and valid(preview.GridPlane) and is_shelf(preview) and preview or nil
end

function M.refresh()
  local preview = held_preview()
  local name = preview and preview:GetFullName()
  for old, grid in pairs(ours) do
    if old ~= name then
      if valid(grid) and grid.bVisible then grid:SetVisibility(false, false) end
      ours[old] = nil
    end
  end
  if preview then
    local grid = ours[name]
    if not valid(grid) then grid = create(preview) end
    if valid(grid) then
      local show = preview.GridPlane.bVisible == true
      if grid.bVisible ~= show then grid:SetVisibility(show, false) end
      ours[name] = grid
    end
  end
  aim_surface(preview ~= nil)
end

return M
