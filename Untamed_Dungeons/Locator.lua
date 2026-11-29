-- Where you are inside a dungeon. The game hides your position in instances, but its navigation arrow still tells the
-- distance to a tracked flight master on any continent, measured in the instance's own coordinates. We track a few flight
-- masters in turn, read the distance to each and work out x, y, z from them (least squares).
-- The method and most of this code come from OneForAll 6.5.0 (DungeonLocator.lua, GPL-3.0-or-later, by Smoergi).
-- Untamed's guards, because changing what's tracked from add-on code has led to blocked actions on the controller:
--   * it only runs while one of Untamed's dungeon maps of the dungeon you are in is on screen;
--   * it pauses (and hands the tracking back) while the world map is open, and in combat;
--   * what you had tracked is put back the moment it stops; setting "dungeonPosition" turns it off.
local _, D = ...
local ns = _G.UntamedNS

local Loc = {}
D.Locator = Loc
Loc.C = 32 * 1600 / 3

local ACTIVE, SETTLE, TIMEOUT = 6, 0.1, 0.7
local MAX_AGE_MOVING, MAX_AGE_STILL, MAX_RMS = 1.2, 6, 12
local START_Z = { 0, 600, -600, 300, -300 }

local running, paused, mapId, onFix
local pool, anchors
local current, switchedAt, lastRead, lastReadAnchor
local moving = false
local fix, saved, markerAlpha
local owners = {}

local driver = CreateFrame("Frame")
driver:Hide()

local function PinType() return (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode) or 2 end

function Loc.Available()
  return type(C_SuperTrack) == "table" and type(C_SuperTrack.SetSuperTrackedMapPin) == "function"
    and type(C_Navigation) == "table" and type(C_Navigation.GetDistance) == "function" and D.ANCHORS ~= nil
end
function Loc.On() return not (ns.db and ns.db.dungeonPosition == false) end

function Loc.InstanceMap()
  if not (IsInInstance and IsInInstance()) then return nil end
  return tonumber((select(8, GetInstanceInfo())))
end
function Loc.CanRun(id) return Loc.Available() and Loc.On() and id ~= nil and Loc.InstanceMap() == id and D.ANCHORS.maps[id] ~= nil end

local function Remember()
  local s, ST = {}, C_SuperTrack
  if ST.GetSuperTrackedMapPin then s.kind, s.id = ST.GetSuperTrackedMapPin() end
  if ST.GetSuperTrackedQuestID then s.quest = ST.GetSuperTrackedQuestID() end
  if ST.IsSuperTrackingUserWaypoint then s.waypoint = ST.IsSuperTrackingUserWaypoint() end
  return s
end
local function Restore(s)
  local ST = C_SuperTrack
  if ST.ClearSuperTrackedMapPin then pcall(ST.ClearSuperTrackedMapPin) end
  if not s then return end
  if s.kind and s.id then pcall(ST.SetSuperTrackedMapPin, s.kind, s.id) end
  if s.quest and s.quest ~= 0 and ST.SetSuperTrackedQuestID then pcall(ST.SetSuperTrackedQuestID, s.quest) end
  if s.waypoint and ST.SetSuperTrackedUserWaypoint then pcall(ST.SetSuperTrackedUserWaypoint, true) end
end
-- the game's on-screen marker would jump between flight masters: see-through while we run
local function HideMarker(hide)
  local m = _G.SuperTrackedFrame
  if not (m and m.SetAlpha) then return end
  if hide then
    if markerAlpha == nil then markerAlpha = m:GetAlpha() or 1 end
    pcall(m.SetAlpha, m, 0)
  elseif markerAlpha ~= nil then
    pcall(m.SetAlpha, m, markerAlpha); markerAlpha = nil
  end
end

local function SwitchTo(i, now)
  current, switchedAt = i, now
  local a = anchors[i]
  if not pcall(C_SuperTrack.SetSuperTrackedMapPin, PinType(), a.id) then a.misses = a.misses + 1 end
end
local function Missed(a)
  a.misses = a.misses + 1
  if a.misses >= 3 and not a.ok and #pool > 0 then
    local id = table.remove(pool, 1)
    local n = D.ANCHORS.nodes[id]
    a.id, a.x, a.y, a.z, a.d, a.t, a.misses = id, n[1], n[2], n[3], nil, nil, 0
  end
end

local function SqErr(points, x, y, z)
  local sum = 0
  for _, p in ipairs(points) do
    local dx, dy, dz = x - p[1], y - p[2], z - p[3]
    local e = math.sqrt(dx * dx + dy * dy + dz * dz) - p[4]
    sum = sum + e * e
  end
  return sum
end
-- Levenberg-Marquardt for x, y, z from { { x, y, z, distance } }; returns x, y, z, rms
function Loc.Solve(points, x, y, z)
  if #points < 4 then return nil end
  local err, lambda = SqErr(points, x, y, z), 1e-3
  for _ = 1, 60 do
    local a11, a12, a13, a22, a23, a33, b1, b2, b3 = 0, 0, 0, 0, 0, 0, 0, 0, 0
    for _, p in ipairs(points) do
      local dx, dy, dz = x - p[1], y - p[2], z - p[3]
      local r = math.max(math.sqrt(dx * dx + dy * dy + dz * dz), 1e-6)
      local jx, jy, jz, e = dx / r, dy / r, dz / r, r - p[4]
      a11, a12, a13 = a11 + jx * jx, a12 + jx * jy, a13 + jx * jz
      a22, a23, a33 = a22 + jy * jy, a23 + jy * jz, a33 + jz * jz
      b1, b2, b3 = b1 + jx * e, b2 + jy * e, b3 + jz * e
    end
    local d11, d22, d33 = a11 * (1 + lambda) + 1e-9, a22 * (1 + lambda) + 1e-9, a33 * (1 + lambda) + 1e-6
    local det = d11 * (d22 * d33 - a23 * a23) - a12 * (a12 * d33 - a23 * a13) + a13 * (a12 * a23 - d22 * a13)
    if math.abs(det) < 1e-18 then return nil end
    local s1 = (b1 * (d22 * d33 - a23 * a23) - a12 * (b2 * d33 - a23 * b3) + a13 * (b2 * a23 - d22 * b3)) / det
    local s2 = (d11 * (b2 * d33 - a23 * b3) - b1 * (a12 * d33 - a23 * a13) + a13 * (a12 * b3 - b2 * a13)) / det
    local s3 = (d11 * (d22 * b3 - b2 * a23) - a12 * (a12 * b3 - b2 * a13) + b1 * (a12 * a23 - d22 * a13)) / det
    local nx, ny, nz = x - s1, y - s2, z - s3
    local nerr = SqErr(points, nx, ny, nz)
    if nerr < err then
      x, y, z, err = nx, ny, nz, nerr
      lambda = math.max(lambda / 3, 1e-7)
      if math.abs(s1) + math.abs(s2) + math.abs(s3) < 0.005 then break end
    else
      lambda = lambda * 4
      if lambda > 1e6 then break end
    end
  end
  return x, y, z, math.sqrt(err / #points)
end

local pts, center = {}, nil
local function SolveNow(now)
  wipe(pts)
  local maxAge = moving and MAX_AGE_MOVING or MAX_AGE_STILL
  for _, a in ipairs(anchors) do
    if a.d and a.t and now - a.t <= maxAge then pts[#pts + 1] = { a.x, a.y, a.z, a.d } end
  end
  if #pts < 4 then return end
  local x, y, z, rms
  if fix then x, y, z, rms = Loc.Solve(pts, fix.x, fix.y, fix.z) end
  -- the flight masters lie nearly in one plane, so a mirrored answer above or below fits almost as well: try several
  -- starting heights and keep the best
  if not x or rms > MAX_RMS then
    for _, z0 in ipairs(START_Z) do
      local x2, y2, z2, r2 = Loc.Solve(pts, center[1], center[2], z0)
      if x2 and (not x or r2 < rms) then x, y, z, rms = x2, y2, z2, r2 end
    end
  end
  if not x or rms > MAX_RMS then return end
  fix = fix or {}
  fix.x, fix.y, fix.z, fix.t, fix.rms = x, y, z, now, rms
  if onFix then pcall(onFix, Loc.C - y, Loc.C - x, z, rms) end
end

local function Step(now)
  local a = anchors[current]
  local waited = now - switchedAt
  if waited < SETTLE then return end
  local d = C_Navigation.GetDistance()
  if ns.IsSecret(d) then return end
  if type(d) == "number" and d > 0 then
    local same = lastReadAnchor and lastReadAnchor ~= a and lastRead and math.abs(d - lastRead) < 0.05
    if not same then
      a.d, a.t, a.misses, a.ok = d, now, 0, true
      lastRead, lastReadAnchor = d, a
      SolveNow(now)
      SwitchTo((current % #anchors) + 1, now)
      return
    end
  end
  if waited >= SETTLE + TIMEOUT then
    Missed(a)
    SwitchTo((current % #anchors) + 1, now)
  end
end

-- the world map open or a fight: hand the tracking back and wait
local function MustPause()
  return (WorldMapFrame and WorldMapFrame:IsShown()) or (InCombatLockdown and InCombatLockdown()) or false
end
local function Pause(on)
  if on == paused then return end
  paused = on
  if on then Restore(saved); HideMarker(false)
  else saved = Remember(); HideMarker(true); lastRead, lastReadAnchor = nil, nil; SwitchTo(current or 1, GetTime()) end
end

local blockedUntil, lastOK = 0, 0
driver:SetScript("OnUpdate", function()
  local now = GetTime()
  Pause(MustPause())
  if paused or now < blockedUntil then return end
  local ok, err = pcall(Step, now)
  if not ok then Loc.lastError = tostring(err); blockedUntil = now + 1; return end
  if lastReadAnchor and lastReadAnchor.t then lastOK = math.max(lastOK, lastReadAnchor.t) end
  if now - math.max(lastOK, Loc.startedAt or now) > 4 then
    lastOK = now
    for _, a in ipairs(anchors) do a.misses = 0 end
    lastRead, lastReadAnchor = nil, nil
    pcall(SwitchTo, 1, now)
  end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_STARTED_MOVING")
ev:RegisterEvent("PLAYER_STOPPED_MOVING")
ev:RegisterEvent("PLAYER_LEAVING_WORLD")
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LEAVING_WORLD" then wipe(owners); Loc.Stop(true); return end
  moving = event == "PLAYER_STARTED_MOVING"
end)

-- owner: the map view asking; cb(u, v, z, rms) on each new position. Several views share one run.
function Loc.Start(owner, id, cb)
  if not Loc.CanRun(id) then return false end
  owners[owner] = cb
  onFix = function(...) for _, f in pairs(owners) do pcall(f, ...) end end
  if running and mapId == id then
    if fix then onFix(Loc.C - fix.y, Loc.C - fix.x, fix.z, fix.rms) end
    return true
  end
  if running then Loc.Stop(true) end
  anchors, pool = {}, {}
  for _, nid in ipairs(D.ANCHORS.maps[id]) do
    local n = D.ANCHORS.nodes[nid]
    if n then
      if #anchors < ACTIVE then anchors[#anchors + 1] = { id = nid, x = n[1], y = n[2], z = n[3], misses = 0 }
      else pool[#pool + 1] = nid end
    end
  end
  if #anchors < 4 then return false end
  -- start in the middle of the dungeon's map
  local cu, cv
  for _, m in pairs(D.MAPS) do
    if m.map == id then cu, cv = (m.bounds[1] + m.bounds[3]) / 2, (m.bounds[2] + m.bounds[4]) / 2 break end
  end
  center = { Loc.C - (cv or Loc.C), Loc.C - (cu or Loc.C) }
  running, paused, mapId, fix = true, false, id, nil
  saved = Remember()
  HideMarker(true)
  lastRead, lastReadAnchor = nil, nil
  Loc.startedAt = GetTime()
  SwitchTo(1, GetTime())
  driver:Show()
  return true
end

function Loc.Stop(all, owner)
  if owner then owners[owner] = nil end
  if not all and next(owners) then return end
  if not running then return end
  running, onFix = false, nil
  driver:Hide()
  if not paused then Restore(saved) end
  saved, paused = nil, false
  HideMarker(false)
end

function Loc.Running() return running end
function Loc.Fix() return fix end
function Loc.Facing()
  local f = GetPlayerFacing and GetPlayerFacing()
  if ns.IsSecret(f) or type(f) ~= "number" then return nil end
  return f
end
