-- Which cables may lie in which ceiling shelf: power only in the power shelf, network only in the network shelf.
-- A shelf is full at 6 power or 8 network cables (more do not fit next to each other).
-- The game has a check like this for its pipe shelves only. So the host looks at every point a player puts down: a point in
-- the wrong shelf is taken back, and a change of a laid cable is refused. Cables that already lie there stay.
local M = {}

local NETWORK, POWER = 1, 2     -- tray level of the two shelves (items.lua)
local LOW, HIGH = 250, 280      -- cm: points between these heights can be in a shelf
local STALE = -1                -- a revision that never exists: the game refuses the change and shows the cable as it was

-- EDCTUtilityKind: 0 power, 1 cooling, 2 network, 3 water, 4 drain, 5 medium voltage, 6 high voltage
local KIND = { POWER = 0, NETWORK = 2, MEDIUM = 5, HIGH = 6 }

local FULL = { [NETWORK] = { 8, "This shelf is full (8 network cables)" }, [POWER] = { 6, "This shelf is full (6 power cables)" } }

local abs = math.abs

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end
-- Sold objects stay in memory for up to a minute and IsValid still accepts them, so placed things are checked with this.
local alive = DCT.valid

-- Why a cable may not lie in a shelf, or nil when it may.
function M.refuse(kind, level)
  if level ~= NETWORK and level ~= POWER then return nil end
  if kind == KIND.MEDIUM or kind == KIND.HIGH then return "This line is too heavy for a ceiling shelf" end
  if kind ~= KIND.POWER and kind ~= KIND.NETWORK then return "Water and cooling lines can't go on a ceiling shelf" end
  if level == NETWORK and kind ~= KIND.NETWORK then return "The network ceiling shelf takes network cables only" end
  if level == POWER and kind ~= KIND.POWER then return "The power ceiling shelf takes power cables only" end
  return nil
end

-- The level of the ceiling shelf at a point, or nil.
function M.level_at(p)
  if p.Z < LOW or p.Z > HIGH then return nil end
  for _, t in pairs(FindAllOf("DCTCableTray") or {}) do
    if valid(t) and not t.bGone and (t.Level == NETWORK or t.Level == POWER) then
      local at, yaw = t:K2_GetActorLocation(), math.rad(t:K2_GetActorRotation().Yaw)
      local dx, dy = p.X - at.X, p.Y - at.Y
      local along, across = dx * math.cos(yaw) + dy * math.sin(yaw), dy * math.cos(yaw) - dx * math.sin(yaw)
      if abs(along) < t.Cells * t.CellSize / 2 and abs(across) < t.CellSize / 2 and alive(t) then return t.Level end
    end
  end
  return nil
end

M.count_at = nil                -- fn(point, full name of the cable's own device or nil) -> cables in that piece of shelf

-- Why a cable may not go through this point, or nil when it may.
local function why_not(kind, p, device)
  local level = M.level_at(p)
  if not level then return nil end
  local text = M.refuse(kind, level)
  if text then return text end
  local full, n = FULL[level], M.count_at and M.count_at(p, device)
  return n and n >= full[1] and full[2] or nil
end

-- The same for the straight way from point a to point b: the shelf in between can be full too.
local function why_not_between(kind, a, b, device)
  local text = why_not(kind, b, device)
  if text or not a or abs(a.Z - b.Z) > 1 or (abs(a.X - b.X) > 13 and abs(a.Y - b.Y) > 13) then return text end
  local steps = math.floor(math.max(abs(a.X - b.X), abs(a.Y - b.Y)) / 25 + 0.5)
  for i = 1, steps - 1 do
    text = why_not(kind, { X = a.X + (b.X - a.X) * i / steps, Y = a.Y + (b.Y - a.Y) * i / steps, Z = b.Z }, device)
    if text then return text end
  end
  return nil
end

-- The kind of the cable a player holds, or nil.
function M.carried_kind(pawn)
  if not valid(pawn) or not pawn:IsCarryingCable() then return nil end
  if valid(pawn.CarriedInputOwner) then return tonumber(pawn.CarriedInputKind) end
  local source = pawn.CarriedCableSource
  if not valid(source) then return nil end
  local i = pawn.CarriedOutlet + 1
  if i >= 1 and i <= #source.OutletPorts and valid(source.OutletPorts[i]) then return tonumber(source.OutletPorts[i].Kind) end
  return valid(source.CablePort) and tonumber(source.CablePort.Kind) or nil
end

local told, told_at = nil, 0
local function tell(pc, text)
  if not pc:IsLocalController() then return end
  local now = os.clock()
  if text == told and now - told_at < 1 then return end
  told, told_at = text, now
  DCT.toast(text, "warning")
end
M.tell = tell

-- The points of cables in hand that were checked already: name of the player's pawn -> list
local checked = {}

-- Takes back the points of the cable in hand from the first new one that lies in the wrong shelf.
local function take_back(pc, seen)
  local pawn = pc.Pawn
  local kind = M.carried_kind(pawn)
  if not kind then return end
  local id, arr, points = pawn:GetFullName(), pawn.CarriedCablePoints, {}
  for i = 1, #arr do points[i] = { X = arr[i].X, Y = arr[i].Y, Z = arr[i].Z } end
  local known = checked[id]
  if not known then known = #points > 1 and points or {} end    -- an old cable that was picked up: its points stay
  local from = 1
  while known[from] and points[from] and abs(known[from].X - points[from].X) < 0.1
    and abs(known[from].Y - points[from].Y) < 0.1 and abs(known[from].Z - points[from].Z) < 0.1 do from = from + 1 end
  for i = from, #points do
    local text = why_not_between(kind, points[i - 1], points[i])
    if text then
      for n = #points, i, -1 do
        pc:ServerRemoveCablePoint()
        points[n] = nil
      end
      tell(pc, text)
      break
    end
  end
  seen[id] = points
end

-- Looks at the cables that players hold now. Only the host does this.
function M.refresh()
  local seen = {}
  for _, pc in ipairs(DCT.find_all("DCTPlayerController")) do
    if valid(pc.Pawn) and pc.Pawn:IsCarryingCable() and DCT.has_authority() then take_back(pc, seen) end
  end
  checked = seen
end

-- The points a laid cable has now, so an old cable in the wrong shelf can still be changed elsewhere.
local function points_now(target, kind)
  local prop
  if target:IsA("/Script/AITycoon.DCTDistributor") then prop = "InputCablePoints"
  elseif target:IsA("/Script/AITycoon.DCTServerRack") then
    prop = ({ [0] = "PowerCablePoints", [1] = "CoolingCablePoints", [2] = "DataCablePoints" })[kind]
  end
  local out = {}
  if prop then
    local arr = target[prop]
    for i = 1, #arr do out[i] = { X = arr[i].X, Y = arr[i].Y } end
  end
  return out
end

local function check_edit(pc, target, kind, points, op, revision)
  local old
  for i = 1, #points do
    local p = { X = points[i].X, Y = points[i].Y, Z = points[i].Z }
    local text = why_not(kind, p, target:GetFullName())
    if text then
      old = old or points_now(target, kind)
      local known = false
      for _, q in ipairs(old) do known = known or (abs(p.X - q.X) < 12.5 and abs(p.Y - q.Y) < 12.5) end
      if not known then
        revision:set(STALE)
        tell(pc, text)
        return
      end
    end
  end
end

-- Hooks run at the moment of the player's click. UE4SS 4.0.0 runs the key binds of all mods on a second thread, and a
-- hook does not wait for that. With a mod that binds the left mouse button, a hook on placing or on a new cable point
-- can crash the game at a click (16.12.2026, UE4SS issue 1445). Timers do wait. So only a change of a laid cable has a hook,
-- because that has to be refused before it happens.
function M.start()
  local PC = "/Script/AITycoon.DCTPlayerController:"
  DCT.hook(PC .. "ServerEditCable", function(self, target, kind, points, op, revision)
    if not DCT.has_authority() then return end
    local t = target:get()
    if valid(t) then check_edit(self:get(), t, tonumber(kind:get()), points:get(), op:get(), revision) end
  end)
end

return M
