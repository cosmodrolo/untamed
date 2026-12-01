-- Untamed Routes: trips. Works out the quickest way to a place when walking isn't the whole answer: a flight path,
-- a boat or zeppelin, the Deeprun Tram, a lift, a city portal, with the walks between them over the real ground.
--
-- The planner (Engine/Planner.lua, Savings, PlanBounds, Model) and the travel data it plans over (Data/Routes,
-- Transports, Taxi, Portals, Walks) are Shortest Path Forever's, unchanged (GPL-3.0-or-later, by cjber; SOURCE.txt).
-- This file is Untamed's own: it measures the walks from where you stand and to where you're going (one many-target
-- search each way), tells the planner what your character can use, and words the legs. Routes.lua follows them.
--
-- Since 2.59: your Hearthstone (and a mage's or druid's teleports) when they get you there sooner, and the real
-- departures of boats, zeppelins, lifts and the tram once Untamed has timed them (Timetable.lua; a route not timed
-- yet still counts half its loop).
local ADDON, R = ...
local ns = _G.UntamedNS
if not (ns and R.Path and R.Path.FindMany and R.Planner and R.Planner.Plan and R.TaxiNodes and R.Docks) then return end
local L = ns.L
local Path, Planner = R.Path, R.Planner

local Travel = {}
R.Travel = Travel

local EMPTY = {}
local cache = {}          -- the planner's graph of places, kept between plans
local seq = 0             -- the plan being worked on; an older one's answers are dropped
local jobs = {}

---------------------------------------------------------------------------
-- What this character can use
---------------------------------------------------------------------------
local routesFor = {}
-- boats, zeppelins, the tram and lifts; a lift whose landing is guarded by the other side is left out
local function RoutesFor(faction)
  local list = routesFor[faction or ""]
  if not list then
    list = {}
    for id, route in pairs(R.Routes or EMPTY) do
      if not route.guardedFaction or route.guardedFaction == faction then list[id] = route end
    end
    routesFor[faction or ""] = list
  end
  return list
end

-- Flight points you have. Untamed reads them whenever a flight master's map is open (World/Flights.lua). A continent
-- whose flight map it has never seen is taken as known (ns.db.routeAssumeFlights, on by default): right for a
-- character who has been around, and the first flight master you open there sets it straight.
function Travel.Known()
  local cdb = ns.cdb or EMPTY
  local have, seen = cdb.flights or EMPTY, cdb.flightsSeen or EMPTY
  local scanned = {}
  for id in pairs(seen) do
    local node = R.TaxiNodes[id]
    if node then scanned[node.map] = true end
  end
  local assume = ns.db.routeAssumeFlights ~= false
  local known = {}
  for id, node in pairs(R.TaxiNodes) do
    if have[id] or (assume and not scanned[node.map]) then known[id] = true end
  end
  return known, scanned
end

-- Your Hearthstone and teleports, as the planner takes them: where each lands, and when it can be cast (ms, in the
-- planner's clock). The Hearthstone lands where Untamed last saw you bind or land (World/Hearth.lua); while that is
-- unknown it isn't used. A teleport that needs a rune you don't carry isn't used either.
local HEARTHSTONE = 6948
local GCD = 1.5
local function Plain(v) if v == nil or ns.IsSecret(v) then return nil end return v end
local function Known(t)
  if t.item then
    local n = C_Item and C_Item.GetItemCount and Plain(C_Item.GetItemCount(t.item)) or (GetItemCount and Plain(GetItemCount(t.item)))
    return (n or 0) > 0
  end
  if C_SpellBook and C_SpellBook.IsSpellKnown then local ok, k = pcall(C_SpellBook.IsSpellKnown, t.spell); if ok and k then return true end end
  if IsSpellKnown then local ok, k = pcall(IsSpellKnown, t.spell); return ok and k or false end
  return false
end
local function Stocked(t)
  for item, count in pairs(t.reagents or EMPTY) do
    local n = C_Item and C_Item.GetItemCount and Plain(C_Item.GetItemCount(item)) or (GetItemCount and Plain(GetItemCount(item)))
    if (n or 0) < count then return false end
  end
  return true
end
-- seconds until it can be cast (0: now), nil while the game keeps it to itself
local function CooldownLeft(t)
  local start, duration
  if t.item then
    local get = (C_Item and C_Item.GetItemCooldown) or (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if get then local ok, a, b = pcall(get, t.item); if ok then start, duration = a, b end end
  elseif C_Spell and C_Spell.GetSpellCooldown then
    local ok, info = pcall(C_Spell.GetSpellCooldown, t.spell)
    if ok and type(info) == "table" then start, duration = info.startTime, info.duration end
  end
  start, duration = Plain(start), Plain(duration)
  if not (start and duration) then return nil end
  if start > 0 and duration > GCD then return math.max(0, start + duration - GetTime()) end
  return 0
end
local function CastTime(t)
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, info = pcall(C_Spell.GetSpellInfo, t.spell)
    local cast = ok and type(info) == "table" and Plain(info.castTime)
    if cast and cast > 0 then return cast end
  end
  return t.cast or 10000
end
function Travel.Teleports(now, noHearth)
  local places, ready = {}, {}
  if ns.db.routeHearth == false then return places, ready end
  local hearth = ns.HearthSpot and ns.HearthSpot()
  for _, t in ipairs(R.Teleports or EMPTY) do
    local to = t.to or (t.bind and not noHearth and hearth)
    if to and Known(t) then
      places[#places + 1] = { map = to.map, x = to.x, y = to.y, z = to.z, label = t.bind and hearth and hearth.name or nil,
        bind = t.bind, spell = t.spell, item = t.item, cast = CastTime(t) }
      local left = Stocked(t) and CooldownLeft(t)
      if left then ready[#places] = now + left * 1000 end
    end
  end
  return places, ready
end

-- The speed walks are planned at: the fastest you can reach, not only what you're doing now (as Shortest Path
-- Forever 1.51.4 does): standing in a city or just off a flight, a character with riding or Aspect of the Cheetah
-- plans the same route as one already riding. Riding skills and travel forms from the Forever client's tables
-- (SPF's Data/TravelSpeeds.lua: riding 60 % and 100 %, Cheetah 30 %, Travel Form 40 %).
local MOUNT_SKILLS = { [86458] = 100, [86457] = 60 }
local TRAVEL_FORMS = { [5118] = 30, [2645] = 40 }
local function Known(id)
  if IsPlayerSpell then local ok, yes = pcall(IsPlayerSpell, id); return ok and yes end
  if IsSpellKnown then local ok, yes = pcall(IsSpellKnown, id); return ok and yes end
end
local function Reachable()
  local best = 7
  for id, pct in pairs(MOUNT_SKILLS) do if Known(id) then best = math.max(best, 7 * (1 + pct / 100)) end end
  for id, pct in pairs(TRAVEL_FORMS) do if Known(id) then best = math.max(best, 7 * (1 + pct / 100)) end end
  return best
end
local lastSpeed = 7
function Travel.Speed()
  if GetUnitSpeed then
    local ok, _, run = pcall(GetUnitSpeed, "player")
    if ok and type(run) == "number" and not ns.IsSecret(run) and run >= 7 and run < 60 then lastSpeed = run end
  end
  return math.max(lastSpeed, Reachable())
end

---------------------------------------------------------------------------
-- Planning
---------------------------------------------------------------------------
function Travel.Cancel()
  seq = seq + 1
  for _, job in ipairs(jobs) do pcall(Path.Cancel, job) end
  jobs = {}
end

-- from, to: { map =, x =, y = } in the path finder's yards. done(plan, options, reason) once, later: plan.legs in
-- order, each { mode = "walk" | "flight" | "boat" | "zeppelin" | "tram" | "lift" | "portal" | "passage", from =, to =,
-- depart =, arrive =, wait =, yards =, route =, portal =, hops = }, or nil when there's no way.
--
-- Two searches measure the walks: from where you stand out to every dock, flight master and portal on your
-- continent, and from every one on the goal's continent in to the goal. They spread outwards, so the near places
-- are known first. Every little while the planner is asked with what is known so far, the rest counted as no
-- shorter than a straight line and no nearer than the search has reached. As soon as the best trip it finds uses
-- only walks that are measured, nothing still unmeasured can beat it: that is the answer, and the searches stop.
local CONSIDER_EVERY = 0.1   -- seconds between asking the planner while the searches run
-- Cities built under the ground, where the walking terrain (outdoor ground only) runs over the top
local UNDERGROUND = {
  { map = 0, x = -4890, y = -980, r = 420 },  -- Ironforge
  { map = 0, x = 1600, y = 240, r = 260 },    -- Undercity
}
function Travel.Underground(p)
  for _, c in ipairs(UNDERGROUND) do
    if p.map == c.map and (p.x - c.x) ^ 2 + (p.y - c.y) ^ 2 <= c.r * c.r then return c.r * 1.2 end
  end
end

local planOnce
-- The Hearthstone has an hour's cooldown: a trip spends it only when it gets you there at least 3 minutes and a quarter
-- of the trip sooner than the best trip without it (2.74.2; 2 minutes off 18 through a hearth, a flight, a boat and
-- another flight wasn't worth it).
local HEARTH_WORTH_MS, HEARTH_WORTH_SHARE = 3 * 60 * 1000, 0.25
local function UsesHearth(plan)
  for _, leg in ipairs(plan and plan.legs or EMPTY) do
    if leg.mode == "teleport" and leg.teleport and leg.teleport.bind then return true end
  end
end
function Travel.Plan(from, to, done)
  planOnce(from, to, function(plan, options, why)
    if not UsesHearth(plan) then return done(plan, options, why) end
    planOnce(from, to, function(plain, plainOptions, plainWhy)
      local gain = plain and plain.arrive and plan.arrive and (plain.arrive - plainOptions.now) - (plan.arrive - options.now)
      local plainTime = plain and plain.arrive and plain.arrive - plainOptions.now
      if plain and gain and (gain < HEARTH_WORTH_MS or gain < (plainTime or 0) * HEARTH_WORTH_SHARE) then
        return done(plain, plainOptions, plainWhy)
      end
      done(plan, options, why)
    end, true)
  end)
end

planOnce = function(from, to, done, noHearth)
  Travel.Cancel()
  local my = seq
  local faction = UnitFactionGroup and UnitFactionGroup("player") or nil
  local class = UnitClass and select(2, UnitClass("player")) or nil
  local Timetable = R.Timetable
  local clock = Timetable and Timetable.NowMs or function() return GetTime() * 1000 end
  local teleports, teleportReady = Travel.Teleports(clock(), noHearth)
  local anchors = Timetable and Timetable.Anchors() or EMPTY
  local places = Planner.Places({ docks = R.Docks, taxiNodes = R.TaxiNodes, portals = R.Portals, faction = faction, class = class,
    teleports = teleports })
  local batches, exact, failed = {}, {}, nil
  local known = Travel.Known()
  local routes = RoutesFor(faction)
  local solving, again, lastAsk, finished = false, false, 0, false

  local function Finish(plan, options)
    if finished then return end
    finished = true
    for _, job in ipairs(jobs) do if not job.done then pcall(Path.Cancel, job) end end
    jobs = {}
    done(plan, options, failed)
  end

  local Consider
  local function Solve()
    if my ~= seq or finished then return end
    solving, again, lastAsk = true, false, GetTime()
    local walks, settled = {}, true
    for _, batch in ipairs(batches) do
      settled = settled and batch.done
      local job, point = batch.job, batch.point
      local radius = job and job.radius or 0
      for i, target in ipairs(batch.reason ~= "nodata" and batch.targets or EMPTY) do
        local cost = job.costs[i]
        local estimated = cost == nil
        if estimated then
          if batch.done then cost, estimated = false, false
          else cost = math.max(Path.LowerBound(point.map, point, target), radius) end
        end
        walks[#walks + 1] = {
          from = batch.reverse and target or point, to = batch.reverse and point or target,
          cost = cost, estimated = estimated, apart = estimated and job.snapped or nil,
        }
      end
    end
    local options = {
      class = class, faction = faction, otherFaction = false,
      from = from, to = to, now = clock(), walkSpeed = Travel.Speed(),
      taxiKnown = known, anchors = anchors,
      docks = R.Docks, routes = routes, taxiNodes = R.TaxiNodes, taxiPaths = R.TaxiPaths, portals = R.Portals,
      teleports = teleports, teleportReady = teleportReady, partyPortals = EMPTY,
      landmasses = R.Landmasses, baked = R.Walks,
      walks = walks, exactMaps = exact, cache = cache,
    }
    jobs[#jobs + 1] = Path.Run(function(job) return Planner.Plan(options, job) end, function(plan)
      solving = false
      if my ~= seq or finished then return end
      local proven = plan and not plan.needsStart and not plan.needsGoal and #(plan.pendingWalks or EMPTY) == 0
      if proven or settled then Finish(plan, options)
      elseif again then Consider(true) end
    end)
  end
  Consider = function(now)
    if my ~= seq or finished then return end
    if solving then again = true return end
    if not now and GetTime() - lastAsk < CONSIDER_EVERY then again = true return end
    Solve()
  end

  -- every place on the point's continent, measured in one search: from the point out, or (reverse) from them to it
  local function Batch(point, reverse, also, within)
    if not Path.HasData(point.map) then return end
    local targets = {}
    for _, place in ipairs(places) do
      if place.map == point.map and (not within or (place.x - point.x) ^ 2 + (place.y - point.y) ^ 2 <= within * within) then
        targets[#targets + 1] = place
      end
    end
    if also then targets[#targets + 1] = also end
    exact[point.map] = true
    if #targets == 0 then return end
    local batch = { point = point, reverse = reverse, targets = targets }
    batches[#batches + 1] = batch
    batch.job = Path.FindMany(point.map, point, targets, function(_, reason)
      if my ~= seq then return end
      batch.done, batch.reason = true, reason
      if reason == "nodata" then exact[point.map] = nil
      elseif reason and not reverse then failed = reason end
      Consider(true)
    end, false, reverse, function()
      if my == seq then Consider(false) end
    end)
    jobs[#jobs + 1] = batch.job
  end

  Batch(from, false, from.map == to.map and to or nil)
  Batch(to, true)
  -- The Hearthstone lands wherever you bound, so it has no walks baked ahead like the fixed teleports: measure the
  -- walks out of its landing too (2.74.2). Unmeasured, the planner took a straight line, and from Ironforge that went
  -- through the mountain to Menethil Harbor in 1.2k yd.
  -- Landing inside a city under the ground (Ironforge, Undercity), the terrain is the mountain or the field above it:
  -- from there only the city's own places (its flight master, the tram) are walked to.
  for _, t in ipairs(teleports) do
    if t.bind then Batch(t, false, nil, Travel.Underground(t)) end
  end
  if #batches == 0 then C_Timer.After(0, function() Consider(true) end) end
end

-- When there's no way all the way to a spot: the flight point of yours nearest to it (within 5000 yards), to travel
-- to instead. nil when there's none, or when you're already about as near as that.
function Travel.NearPlace(to, from)
  local known = Travel.Known()
  local faction = UnitFactionGroup and UnitFactionGroup("player") or nil
  local best, bestD
  for id, node in pairs(R.TaxiNodes) do
    if node.map == to.map and known[id] and not node.class and (not node.faction or node.faction == faction) then
      local d = math.sqrt((node.x - to.x) ^ 2 + (node.y - to.y) ^ 2)
      if d < 5000 and (not bestD or d < bestD) then best, bestD = { map = node.map, x = node.x, y = node.y, z = node.z, id = id }, d end
    end
  end
  if not best then return nil end
  if from.map == to.map and math.sqrt((from.x - to.x) ^ 2 + (from.y - to.y) ^ 2) < bestD + 600 then return nil end
  return best
end

---------------------------------------------------------------------------
-- Words
---------------------------------------------------------------------------
local function Short(name) return (tostring(name or "?"):gsub(",.*$", "")) end
function Travel.TaxiName(id)
  local node = R.TaxiNodes[id]
  return node and Short(node.name) or "?"
end

-- the zone a spot is in, from the game's own maps
local function ZoneAt(map, x, y)
  if not (C_Map and C_Map.GetMapPosFromWorldPos and C_Map.GetMapInfoAtPosition and CreateVector2D) then return nil end
  local ok, ui, pos = pcall(C_Map.GetMapPosFromWorldPos, map, CreateVector2D(x, y))
  if not (ok and ui and pos) then return nil end
  local okI, info = pcall(C_Map.GetMapInfoAtPosition, ui, pos.x, pos.y)
  if okI and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then return info.name end
end

-- A dock has no name in the data: the flight point beside it names it (Menethil Harbor, Ratchet, Auberdine), else
-- the zone it is in (Feralas, Tanaris). Lifts and the tram carry their own.
local dockNames = {}
function Travel.DockName(id)
  if dockNames[id] then return dockNames[id] end
  local dock = R.Docks[id]
  if not dock then return "?" end
  local name
  if dock.site == "Deeprun Tram" then name = dock.name
  elseif dock.site then name = dock.site
  else
    local best
    for _, node in pairs(R.TaxiNodes) do
      if node.map == dock.map then
        local d = (node.x - dock.x) ^ 2 + (node.y - dock.y) ^ 2
        if d <= 600 * 600 and (not best or d < best) then best, name = d, Short(node.name) end
      end
    end
    name = name or ZoneAt(dock.map, dock.x, dock.y)
  end
  if name then dockNames[id] = name end
  return name or L["the dock"]
end

local RIDE = {
  boat = L["Take the boat to %s"], zeppelin = L["Take the zeppelin to %s"], tram = L["Ride the tram to %s"],
}
local BOARD = {
  boat = L["To the boat (%s)"], zeppelin = L["To the zeppelin (%s)"], tram = L["To the tram (%s)"], lift = L["To the lift (%s)"],
}

function Travel.PlaceName(node)
  if not node then return "?" end
  if node.kind == "taxi" then return Travel.TaxiName(node.id) end
  if node.kind == "dock" then return Travel.DockName(node.id) end
  return node.label or "?"
end

-- one leg in a few words; nextLeg says what a walk leads to, label names the journey's end
function Travel.LegText(leg, nextLeg, label)
  local mode = leg.mode
  if mode == "walk" then
    local to = leg.to
    if to.kind == "taxi" then return string.format(L["To the flight master (%s)"], Travel.TaxiName(to.id)) end
    if to.kind == "dock" then
      return string.format(BOARD[nextLeg and nextLeg.mode or "boat"] or BOARD.boat, Travel.DockName(to.id))
    end
    if to.kind == "portal" then return string.format(L["To the %s"], to.label or L["portal"]) end
    return string.format(L["On foot to %s"], label or L["where you're going"])
  elseif mode == "flight" then
    return string.format(L["Fly to %s"], Travel.TaxiName(leg.to.id))
  elseif mode == "lift" then
    return string.format(L["Ride the lift (%s)"], Travel.DockName(leg.to.id))
  elseif mode == "teleport" then
    local t = leg.teleport or EMPTY
    if t.bind then return string.format(L["Hearthstone to %s"], t.label or (leg.to and leg.to.label) or L["your inn"]) end
    local name = C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(t.spell)) or (GetSpellInfo and Plain(GetSpellInfo(t.spell)))
    return string.format(L["Cast %s"], name or L["your teleport"])
  elseif mode == "portal" or mode == "passage" then
    local portal = R.Portals[leg.portal]
    return string.format(L["Go through the %s"], portal and portal.name or L["portal"])
  end
  return string.format(RIDE[mode] or L["Travel to %s"], Travel.PlaceName(leg.to))
end

local function Clock(ms)
  local s = math.max(0, math.floor(ms / 1000 + 0.5))
  if s < 90 then return string.format(L["%d s"], s) end
  return string.format(L["%d min"], math.floor(s / 60 + 0.5))
end
Travel.Clock = Clock

-- a walk too short to be worth a line: you're as good as there
function Travel.Trivial(leg) return leg ~= nil and leg.mode == "walk" and (leg.yards or 0) < 15 end

-- The whole trip as lines, for the tooltip and /ut route. Also returns which line each leg is on (a few steps'
-- walk gets no line of its own: it shares the line before it, or the one after when it comes first).
function Travel.Steps(legs, label)
  local out, lineOf = {}, {}
  for i = 1, #legs do
    local leg = legs[i]
    if Travel.Trivial(leg) and #legs > 1 then
      lineOf[i] = math.max(1, #out)
    else
      lineOf[i] = #out + 1
    local line = Travel.LegText(leg, legs[i + 1], label)
    if leg.mode == "walk" and leg.yards then
      line = line .. ", " .. ns.FormatDistance(leg.yards)
    elseif leg.mode ~= "walk" then
      line = line .. ", " .. Clock(leg.arrive - leg.depart)
      local route = leg.route and R.Routes[leg.route]
      if leg.mode == "teleport" and (leg.wait or 0) > 1000 then
        line = line .. " " .. string.format(L["(ready in %s)"], Clock(leg.wait))
      elseif route and leg.mode ~= "lift" and (leg.wait or 0) > 0 then
        if leg.estimated then line = line .. " " .. string.format(L["(one leaves about every %s)"], Clock(route.period))
        else line = line .. " " .. string.format(L["(leaves in %s)"], Clock(leg.wait)) end
      end
    end
    out[#out + 1] = line
    end
  end
  return out, lineOf
end
