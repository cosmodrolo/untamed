-- Untamed Routes: boat, zeppelin, lift and tram timetables. Every route runs a fixed loop; once Untamed has seen you
-- ride one, it knows where in its loop it is at any moment, so a trip waits for the real next departure instead of
-- counting half a loop. A ride is timed from your own position while aboard (Model.Phases and Model.FitEpoch:
-- Shortest Path Forever's arithmetic). Timings are kept for the account (UntamedDB.routeAnchors): Forever is one
-- server. If Shortest Path Forever is on too, its timings count as well, whichever is newer.
-- Untamed's own code, the same way Shortest Path Forever's Transport/Observer.lua and Timetable.lua work
-- (GPL-3.0-or-later, by cjber).
local ADDON, R = ...
local ns = _G.UntamedNS
if not (ns and R.Model and R.Routes) then return end
local L = ns.L
local Model = R.Model

local Timetable = {}
R.Timetable = Timetable

-- Server time in ms, smooth: GetServerTime has whole seconds, GetTime runs smoothly.
local offset
function Timetable.NowMs()
  local lead = GetServerTime() - GetTime()
  if not offset or lead > offset or offset - lead > 2 then offset = lead end
  return (GetTime() + offset) * 1000
end

local function Store()
  UntamedDB.routeAnchors = UntamedDB.routeAnchors or {}
  return UntamedDB.routeAnchors
end

-- Timings to start from, so routes know a few boats before you've ridden them with Untamed: Alejandro's own rides,
-- timed by Shortest Path Forever 1.50.4 (its saved ShortestPathForeverDB.anchors, Nov 2026). A route's loop doesn't
-- drift, so an old timing stays right; any newer one (your own ride, or Shortest Path's) replaces it.
local SEEDS = {
  [241] = { epoch = 305183.563369248, seen = 1795825103 },
  [292] = { epoch = 80766.7196080825, seen = 1795933954 },
  [303] = { epoch = 176114.7142267401, seen = 1795408233 },
  [11167] = { epoch = 485823.6503271484, seen = 1795950687 },
  [11391] = { epoch = 143647.0317184861, seen = 1795850518 },
  [11616] = { epoch = 34396.78690769361, seen = 1795848842 },
}

-- A timing is a moment the route was at the start of its loop (ms, reduced to one loop) plus when it was seen. The
-- game's tables give each loop's length to the millisecond, but the server's real loop can be a few hundredths of a
-- second longer or shorter: after a week of loops that adds up to a minute. Two timings of the same route far apart
-- show by how much, and the loop's real length is kept with the newer one (period).
local function AbsEpoch(a, period)
  -- the loop start nearest the moment it was seen
  local seenMs = (a.seen or 0) * 1000
  return a.epoch + math.floor((seenMs - a.epoch) / period + 0.5) * period
end
local function LearnPeriod(id, old, new)
  local route = R.Routes[id]
  if not (route and old and new) or (new.seen - old.seen) < 3600 then return nil end
  local P = route.period
  local eo, en = AbsEpoch(old, old.period or P), AbsEpoch(new, P)
  local loops = math.floor((en - eo) / (old.period or P) + 0.5)
  if loops < 10 then return nil end
  local real = (en - eo) / loops
  if math.abs(real - P) > P * 0.01 then return nil end   -- (a timing that doesn't fit at all: keep the table's)
  return real
end
Timetable.LearnPeriod = LearnPeriod

-- every timing known: Untamed's own, and Shortest Path Forever's when it is loaded, the newer of the two. What it
-- hands out is moved to now (epoch = when the loop started last, by the real loop length), so everything that counts
-- with the table's loop length (the planner, the arrow) gets the right departures.
local function Raw()
  local out = {}
  for id, a in pairs(SEEDS) do if R.Routes[id] then out[id] = a end end
  for id, a in pairs(Store()) do if Model.Newer(a, out[id]) then out[id] = a end end
  local spf = type(_G.ShortestPathForeverDB) == "table" and _G.ShortestPathForeverDB.anchors
  if type(spf) == "table" then
    for id, a in pairs(spf) do
      if type(id) == "number" and type(a) == "table" and a.epoch and a.seen and R.Routes[id] and Model.Newer(a, out[id]) then
        out[id] = { epoch = a.epoch, seen = a.seen }
      end
    end
  end
  return out
end
Timetable.Raw = Raw
function Timetable.Anchors()
  local out, now = {}, Timetable.NowMs()
  for id, a in pairs(Raw()) do
    local route = R.Routes[id]
    local own = Store()[id]
    local real = (own and own.seen == a.seen and own.period) or route.period
    if real == route.period then out[id] = a
    else
      local phase = (now - AbsEpoch(a, route.period)) % real
      out[id] = { epoch = (now - phase) % route.period, seen = a.seen, period = real }
    end
  end
  return out
end

function Timetable.Anchor(id) return Timetable.Anchors()[id] end

-- the next departure of a route from one of its stops, in ms from now; nil while the route isn't timed
function Timetable.DepartIn(routeID, stop)
  local route, anchor = R.Routes[routeID], Timetable.Anchor(routeID)
  if not (route and anchor and stop) then return nil end
  local _, _, departIn = Model.Visit(route, stop, (Timetable.NowMs() - anchor.epoch) % route.period)
  return departIn
end

-- how long until the route reaches a dock (ms), for when you're aboard; nil while the route isn't timed
function Timetable.ArriveIn(routeID, dockID)
  local route, anchor = R.Routes[routeID], Timetable.Anchor(routeID)
  if not (route and anchor) then return nil end
  for _, stop in ipairs(route.stops) do
    if stop.dock == dockID then
      local docked, arriveIn = Model.Visit(route, stop, (Timetable.NowMs() - anchor.epoch) % route.period)
      return docked and 0 or arriveIn
    end
  end
end

---------------------------------------------------------------------------
-- Watching a ride
---------------------------------------------------------------------------
local RIDE_GAP = 30000   -- ms without a moving sample: the ride is over
local MIN_SPEED = 12     -- yd/s; boats cruise at 30, you run at 7
local FIT_EVERY = 10
local MAX_SAMPLES = 300
local ride, prev = nil, {}

local function Record()
  if InCombatLockdown and InCombatLockdown() then return end
  local fits = {}
  for id, samples in pairs(ride.samples) do
    local epoch, support = Model.FitEpoch(R.Routes[id], samples)
    if epoch then fits[id] = { epoch = epoch, support = support } end
  end
  local id = Model.RideRoute(fits)
  if not id then return end
  local anchor = { epoch = fits[id].epoch, seen = GetServerTime() }
  -- the loop's real length, from the last timing a while ago (or the one carried from before)
  local before = Raw()[id]
  if before and before.seen < anchor.seen - 3600 then
    anchor.period = LearnPeriod(id, before, anchor) or before.period
  elseif before then
    anchor.period = before.period
  end
  if Model.Newer(anchor, Store()[id]) then
    local quiet = Store()[id] and anchor.seen - Store()[id].seen < 600
    Store()[id] = anchor
    if not ride.announced and not quiet and ns.Print then
      local route = R.Routes[id]
      ns.Print(string.format(L["Timed the %s from your ride: routes now wait for its real departures."],
        route.site or (route.kind == "zeppelin" and L["zeppelin"]) or (route.kind == "lift" and L["lift"]) or (route.kind == "tram" and L["tram"]) or L["boat"]))
    end
  end
  ride.announced = id
end

local function Sample()
  local now = Timetable.NowMs()
  if not UnitPosition then return end
  local x, y, z, map = UnitPosition("player")
  if not x or ns.IsSecret(x) or ns.IsSecret(map) then return end
  if z and ns.IsSecret(z) then z = nil end
  local speed = 0
  if not (UnitOnTaxi and UnitOnTaxi("player")) and prev.map == map and now > prev.now then
    local d2 = (x - prev.x) ^ 2 + (y - prev.y) ^ 2 + ((z and prev.z) and (z - prev.z) ^ 2 or 0)
    speed = math.sqrt(d2) * 1000 / (now - prev.now)
  end
  prev.now, prev.x, prev.y, prev.z, prev.map = now, x, y, z, map
  if speed > 0 then
    for id, route in pairs(R.Routes) do
      if speed >= (route.fit and route.fit.speed or MIN_SPEED) then
        local phases = Model.Phases(route, map, x, y, z)
        if #phases > 0 then
          ride = ride or { samples = {}, count = 0 }
          local list = ride.samples[id] or {}
          ride.samples[id] = list
          list[#list + 1] = { now = now, phases = phases }
          if #list > MAX_SAMPLES then table.remove(list, 1) end
          ride.last = now
        end
      end
    end
    if ride and ride.last == now then
      ride.count = ride.count + 1
      if not ride.announced and ride.count % FIT_EVERY == 0 then Record() end
    end
  end
  if ride and now - ride.last > RIDE_GAP and not (InCombatLockdown and InCombatLockdown()) then
    Record()
    ride = nil
  end
end

local acc = 0
local watch = CreateFrame("Frame")
watch:SetScript("OnUpdate", function(_, e)
  acc = acc + e
  if acc < 1 then return end
  acc = 0
  local ok, err = pcall(Sample)
  if not ok then R.lastError = tostring(err) end
end)
watch:RegisterEvent("PLAYER_LEAVING_WORLD")
watch:SetScript("OnEvent", function() if ride then pcall(Record) end end)
