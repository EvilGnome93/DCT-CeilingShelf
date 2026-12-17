-- Cables in the ceiling shelves.
-- The game puts every cable on the middle line of a tray, inside each other, and drops a cable that comes from a
-- wall shelf to the floor and back first. This gives each cable its own place and takes the drop out, by changing
-- the cable's corners. Corners are part of the save, and the host sends them to the other players.
--
-- Every stretch through the shelves keeps one distance to the middle line, seen in the direction of the cable.
-- So cables next to each other stay parallel in a corner and do not cross. The place is read back from the corners:
-- nothing else is stored, and a cable that has a place keeps it when others are added.
local M = {}

local ABOVE = 0.6         -- cm: a cable in a shelf lies this much above the shelf's height setting
local LOW, HIGH = 250, 280 -- cm: corners between these heights can be in a shelf
local FLOOR = 50          -- cm: corners below this height lie on the floor
local INSIDE = 9.7        -- cm from the middle line to the side rail
local GAP = 0.4           -- cm between cables (the game's BundleGap)
local LAYERS = 1          -- the game draws every cable in a shelf at the same height, so stacking cannot be seen (16.12.2026)
local EASE = 0.05         -- cm: smaller differences do not count
local MAX_FIXES = 10      -- per cable per minute, then wait a minute
local TRAYS_EVERY = 3     -- seconds

-- EDCTUtilityKind -> cable radius in cm (DCTCableRouteComponent)
local RADIUS = { [0] = 1.4, [1] = 3.0, [2] = 0.9, [3] = 1.6, [4] = 2.0, [5] = 2.0, [6] = 2.6 }

local DIST = { { prop = "InputCablePoints", src = "InputSource", rep = "OnRep_Input" } }
local RACK = {
  { prop = "PowerCablePoints", src = "PowerSource", rep = "OnRep_CablePoints", kind = 0 },
  { prop = "CoolingCablePoints", src = "CoolingSource", rep = "OnRep_CablePoints", kind = 1 },
  { prop = "DataCablePoints", src = "DataSource", rep = "OnRep_CablePoints", kind = 2 },
}

local abs, floor, min, max = math.abs, math.floor, math.min, math.max

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end
-- Sold objects stay in memory for up to a minute and IsValid still accepts them, so placed things are checked with this.
local alive = DCT.valid
local function name(o) return o:GetFName():ToString() end
local function copy(p)
  local q = {}
  for i, v in ipairs(p) do q[i] = { X = v.X, Y = v.Y, Z = v.Z } end
  return q
end
local function equal(p, q, ease)
  if #p ~= #q then return false end
  for i, v in ipairs(p) do
    local w = q[i]
    if abs(v.X - w.X) > ease or abs(v.Y - w.Y) > ease or abs(v.Z - w.Z) > ease then return false end
  end
  return true
end
function M.str(p)
  local s = {}
  for i, v in ipairs(p) do s[i] = string.format("(%.1f,%.1f,%.1f)", v.X, v.Y, v.Z) end
  return #p .. ": " .. table.concat(s, " ")
end

-- Shelves -------------------------------------------------------------------------------------------------------
-- Map of shelf cells: cells[key] = { x, y, z } = middle of the cell, and the height of a cable on its bed

local function new_map() return { cells = {}, size = 25, ox = nil, oy = nil, sig = {} } end
local function key_of(map, x, y) return floor((x - map.ox) / map.size) .. "," .. floor((y - map.oy) / map.size) end

function M.add_tray(map, x, y, yaw, cells, size, height)
  if not map.ox then                                      -- cell borders, from the first shelf
    map.size = size
    local along = (cells % 2 == 0) and size / 2 or 0
    local turned = abs(math.sin(math.rad(yaw))) > 0.5
    map.ox = (x + (turned and 0 or along) - size / 2) % size
    map.oy = (y + (turned and along or 0) - size / 2) % size
  end
  local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
  for i = 1, cells do
    local d = (i - (cells + 1) / 2) * size
    local cx, cy = x + c * d, y + s * d
    map.cells[key_of(map, cx, cy)] = { x = cx, y = cy, z = height + ABOVE }
  end
  map.sig[#map.sig + 1] = string.format("%.0f,%.0f,%.0f,%.1f", x, y, yaw, height)
end

local function cell_at(map, v)
  if not map.ox or v.Z < LOW or v.Z > HIGH then return nil end
  return map.cells[key_of(map, v.X, v.Y)]
end

-- Corners -------------------------------------------------------------------------------------------------------

-- Takes out "down to the floor and back up at the same spot" between two heights above the floor.
function M.undip(p)
  local n, i = 0, 2
  while i < #p do
    local a = p[i - 1]
    if a.Z > FLOOR and p[i].Z < FLOOR then
      local j = i
      while j < #p and p[j].Z < FLOOR and abs(p[j].X - a.X) < 1 and abs(p[j].Y - a.Y) < 1 do j = j + 1 end
      local b = p[j]
      if j > i and b.Z > FLOOR and abs(b.X - a.X) < 1 and abs(b.Y - a.Y) < 1
         and (a.Z > LOW and a.Z < HIGH or b.Z > LOW and b.Z < HIGH) then
        for _ = i, j - 1 do table.remove(p, i) end
        n = n + 1
      else i = i + 1 end
    else i = i + 1 end
  end
  return n
end

-- The stretches of a cable through the shelves. Each: { first, last = corners, runs = { { axis, line, lo, hi, nx, ny } },
-- s = distance to the middle line (left of the cable's direction), layer }
function M.stretches(p, map)
  local list, cur = {}, nil
  for i = 1, #p - 1 do
    local a, b = p[i], p[i + 1]
    local ca, cb = cell_at(map, a), cell_at(map, b)
    local run
    if ca and cb and ca.z == cb.z and abs(a.Z - b.Z) < 1 then
      local dx, dy = cb.x - ca.x, cb.y - ca.y
      local steps = floor((abs(dx) + abs(dy)) / map.size + 0.5)
      if steps > 0 and (abs(dx) < 1 or abs(dy) < 1) then
        local covered = true
        for k = 1, steps - 1 do
          if not cell_at(map, { X = ca.x + dx * k / steps, Y = ca.y + dy * k / steps, Z = a.Z }) then covered = false break end
        end
        if covered then
          local ux, uy = dx > 1 and 1 or dx < -1 and -1 or 0, dy > 1 and 1 or dy < -1 and -1 or 0
          run = { from = i, nx = -uy, ny = ux }
          if uy ~= 0 then run.axis, run.line, run.lo, run.hi = "Y", ca.x, min(a.Y, b.Y), max(a.Y, b.Y)
          else run.axis, run.line, run.lo, run.hi = "X", ca.y, min(a.X, b.X), max(a.X, b.X) end
        end
      end
    end
    if run then
      if not cur then
        cur = { first = i, runs = {}, base = ca.z, z = a.Z }
        cur.s = (a.X - ca.x) * run.nx + (a.Y - ca.y) * run.ny
        list[#list + 1] = cur
      end
      cur.runs[#cur.runs + 1] = run
      cur.last = i + 1
    else cur = nil end
  end
  return list
end

-- Puts stretch t at distance s and height z. Returns the new corners.
-- A cable in the second layer bends down just beyond the one below it, or they would be inside each other there.
function M.place(p, map, t, s, z)
  local q = copy(p)
  local function goes_down(at, foot)
    local c, f = cell_at(map, p[at]), p[foot]
    return c and f and f.Z < LOW and abs(f.X - c.x) < map.size / 2 and abs(f.Y - c.y) < map.size / 2
  end
  for i = t.first, t.last do
    local before, after = t.runs[i - t.first], t.runs[i - t.first + 1]
    local c = cell_at(map, p[i])
    local x, y
    if before and after and before.nx * after.nx + before.ny * after.ny == 0 then     -- a corner: shifted both ways
      x, y = c.x + (before.nx + after.nx) * s, c.y + (before.ny + after.ny) * s
    else
      local r = after or before
      if r.nx ~= 0 then x, y = c.x + r.nx * s, p[i].Y else x, y = p[i].X, c.y + r.ny * s end
      local foot, out
      if i == t.first then foot, out = i - 1, -1 elseif i == t.last then foot, out = i + 1, 1 end
      if foot and goes_down(i, foot) then
        local d = out * (z - t.base)                        -- the cable's direction is (ny, -nx)
        if r.nx ~= 0 then y = c.y - r.nx * d else x = c.x + r.ny * d end
      end
    end
    q[i] = { X = x, Y = y, Z = z }
  end
  -- The straight piece up or down at an end moves along, if the cable lies crosswise there. Otherwise it leans a little.
  for _, e in ipairs({ { t.first, -1 }, { t.last, 1 } }) do
    local at, foot, beyond = e[1], e[1] + e[2], e[1] + 2 * e[2]
    local f, b = p[foot], p[beyond]
    if f and b and goes_down(at, foot) and abs(f.Z - b.Z) < 1 then
      if abs(b.Y - f.Y) < 1 and abs(b.X - f.X) > INSIDE * 2 then q[foot].X = q[at].X
      elseif abs(b.X - f.X) < 1 and abs(b.Y - f.Y) > INSIDE * 2 then q[foot].Y = q[at].Y end
    end
  end
  return q
end

-- Places --------------------------------------------------------------------------------------------------------

-- others: list of { r, t = stretch, layer }. Calls fn(distance seen from t, other) for each one that shares a piece of shelf.
local function neighbours(t, others, fn)
  for _, o in ipairs(others) do
    for _, a in ipairs(t.runs) do
      for _, b in ipairs(o.t.runs) do
        if a.axis == b.axis and abs(a.line - b.line) < 1 and a.lo < b.hi + 5 and b.lo < a.hi + 5 then
          fn(o.t.s * (a.nx * b.nx + a.ny * b.ny), o)
        end
      end
    end
  end
end

-- A free distance and layer for stretch t of a cable with radius r. Keeps the place it has when that is free.
function M.find_place(t, r, others)
  local near = {}
  neighbours(t, others, function(s, o) near[#near + 1] = { s = s, need = r + o.r + GAP, layer = o.layer } end)
  local function free(s, layer)
    if abs(s) + r > INSIDE + EASE then return false end
    for _, n in ipairs(near) do
      if n.layer == layer and abs(s - n.s) < n.need - EASE then return false end
    end
    return true
  end
  if t.placed and free(t.s, t.layer) then return t.s, t.layer end
  -- Start on the same side of the shelf for both directions.
  local first = t.runs[1]
  local side = (first.nx + first.ny) > 0 and 1 or -1
  local edge = INSIDE - r
  if edge < 0 then return 0, 1 end
  for layer = 1, LAYERS do
    local tries = { -edge }
    for _, n in ipairs(near) do
      if n.layer == layer then tries[#tries + 1] = n.s * side + n.need end
    end
    table.sort(tries)
    for _, v in ipairs(tries) do
      if free(v * side, layer) then return v * side, layer end
    end
  end
  return nil
end

-- How many of the cables run through the piece of shelf (25 cm) at point p, or nil when there is no shelf.
-- skip = the object whose own cable does not count.
function M.count_at(p, map, cables, skip)
  local cell = cell_at(map, p)
  if not cell then return nil end
  local n, half = 0, map.size / 2
  for _, c in pairs(cables) do
    local here = false
    for _, t in ipairs(c.list) do
      for _, r in ipairs(t.runs) do
        local across, along = cell.x, cell.y
        if r.axis == "X" then across, along = cell.y, cell.x end
        here = here or (abs(r.line - across) < 1 and along > r.lo - half and along < r.hi + half)
      end
    end
    if here and alive(c.o) and not (skip and c.o:GetFullName() == skip) then n = n + 1 end
  end
  return n
end

-- The worker ----------------------------------------------------------------------------------------------------

-- opt: log(fmt, ...), detail(fmt, ...) or nil, dry = only report, authority() -> may this PC change cables
-- tick() does one small part, so the game never waits long. No coroutines: UE4SS refuses its functions inside them.
function M.new(opt)
  local S = { cables = {}, fixes = {}, map = new_map(), sig = "", trays_at = -1e9, passes = 0, fixed = 0 }
  local detail = opt.detail or function() end
  local phase, list, at, pass, dirty

  function S.reset()
    S.cables, S.fixes, S.map, S.sig, S.trays_at, phase = {}, {}, new_map(), "", -1e9, nil
  end

  local function may_fix(key, now)
    local t = S.fixes[key] or {}
    S.fixes[key] = t
    while t[1] and now - t[1] > 60 do table.remove(t, 1) end
    if #t >= MAX_FIXES then
      if not t.told then t.told = true; opt.log("%s: the game keeps changing this cable, waiting a minute", key) end
      return false
    end
    t.told = nil
    t[#t + 1] = now
    return true
  end

  local function read(o, prop)
    local p, arr = {}, o[prop]
    for i = 1, #arr do
      local v = arr[i]
      p[i] = { X = v.X, Y = v.Y, Z = v.Z }
    end
    return p
  end

  -- Height of a layer: the thickest cable below decides.
  local function layer_z(t, layer, thick) return t.base + (layer - 1) * (2 * thick + GAP) end

  local function understand(c)
    c.list = M.stretches(c.points, S.map)
    for _, t in ipairs(c.list) do
      t.layer = t.z > t.base + 1.5 and 2 or 1
      t.placed = abs(t.s) > EASE or t.layer > 1           -- on the middle line = as the game left it
    end
  end

  local function solve(c)
    if not alive(c.o) then return end
    local p = copy(c.points)
    local dips = M.undip(p)
    if dips > 0 then
      local was = c.points
      c.points = p
      understand(c)
      c.points = was
    end
    local full = false
    for i, t in ipairs(c.list) do
      local others, thick = {}, 1.4
      for _, d in pairs(S.cables) do
        for k, u in ipairs(d.list) do
          if not (d == c and k == i) and u.placed then others[#others + 1] = { r = d.r, t = u, layer = u.layer } end
        end
      end
      neighbours(t, others, function(_, o) if o.layer == 1 then thick = max(thick, o.r) end end)
      local s, layer = M.find_place(t, c.r, others)
      if s then
        p = M.place(p, S.map, t, s, layer_z(t, layer, thick))
        t.s, t.layer, t.placed = s, layer, true
      else full = true end
    end
    if full and not c.full then opt.log("%s: no free place left in the shelf", c.key) end
    c.full = full
    if equal(p, c.points, EASE) then return end
    detail("%s%s: %d dips\n    was %s\n    new %s", opt.dry and "DRY " or "", c.key, dips, M.str(c.points), M.str(p))
    if opt.dry or not may_fix(c.key, os.time()) then return end
    c.o[c.l.prop] = p
    c.o[c.l.rep](c.o)
    c.points = read(c.o, c.l.prop)
    understand(c)
    S.fixed = S.fixed + 1
  end

  local function start_cables()
    phase, at, list, dirty = "cables", 0, {}, {}
    pass = { seen = {} }
    for _, o in pairs(FindAllOf("DCTDistributor") or {}) do list[#list + 1] = { o, DIST } end
    for _, o in pairs(FindAllOf("DCTServerRack") or {}) do list[#list + 1] = { o, RACK } end
  end

  local function part()
    if not phase then
      if not opt.authority() then return end
      if os.time() - S.trays_at >= TRAYS_EVERY then
        S.trays_at = os.time()
        phase, at, list, pass = "trays", 0, {}, new_map()
        for _, t in pairs(FindAllOf("DCTCableTray") or {}) do list[#list + 1] = t end
      else start_cables() end
    elseif phase == "trays" then
      local heights = DCT.settings("DCTCableSettings").TrayLevelHeights
      for _ = 1, 15 do
        at = at + 1
        if at > #list then
          table.sort(pass.sig)
          local s = table.concat(pass.sig, ";")
          if s ~= S.sig then
            S.map, S.sig = pass, s
            S.changed = true
          end
          start_cables()
          return
        end
        local t = list[at]
        -- Wall shelves are of the same class, but have no rails.
        if alive(t) and valid(t.Rails) and not t.bGone and not name(t):find("Default__", 1, true) then
          local l = t:K2_GetActorLocation()
          M.add_tray(pass, l.X, l.Y, t:K2_GetActorRotation().Yaw, t.Cells, t.CellSize, heights[t.Level])
        end
      end
    elseif phase == "cables" then
      for _ = 1, 10 do
        at = at + 1
        if at > #list then
          for key in pairs(S.cables) do if not pass.seen[key] then S.cables[key] = nil end end
          if S.changed then
            S.changed = nil
            for _, c in pairs(S.cables) do understand(c); dirty[#dirty + 1] = c end
          end
          phase, at = "solve", 0
          return
        end
        local o = list[at][1]
        if alive(o) then
          for _, l in ipairs(list[at][2]) do
            if alive(o[l.src]) then
              local p = read(o, l.prop)
              if #p >= 2 then
                local key = name(o) .. "." .. l.prop
                pass.seen[key] = true
                local c = S.cables[key]
                if not c or not equal(p, c.points, 0) then
                  c = { key = key, o = o, l = l, points = p, r = RADIUS[l.kind or tonumber(o.Kind) or 0] or 2 }
                  S.cables[key] = c
                  understand(c)
                  dirty[#dirty + 1] = c
                end
              end
            end
          end
        end
      end
    else
      for _ = 1, 3 do
        at = at + 1
        if at > #dirty then phase, S.passes = nil, S.passes + 1; return end
        if S.cables[dirty[at].key] == dirty[at] then solve(dirty[at]) end
      end
    end
  end

  function S.count_at(p, skip) return M.count_at(p, S.map, S.cables, skip) end

  -- Errors go to the log once, then it tries again after a few seconds
  function S.tick()
    if S.wait then
      if os.time() < S.wait then return end
      S.wait = nil
    end
    local ok, err = pcall(part)
    if ok then return end
    phase, S.wait = nil, os.time() + 5
    err = tostring(err)
    if err ~= S.err then S.err = err; opt.log("cables: %s", err) end
  end
  return S
end

return M
