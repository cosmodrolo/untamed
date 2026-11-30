-- Untamed Routes: the way to wherever Untamed's arrow points. A walking route over the game's real ground (around
-- mountains, along roads, through passes), redone as you move, drawn on the minimap and the world map, with the arrow
-- leading you along it. When walking isn't the quickest (or there's a sea in between), a trip: flight paths, boats,
-- zeppelins, the tram, lifts and city portals, one leg at a time (Travel.lua works it out; this file follows it).
-- The path finder, its terrain, the trip planner and the travel data are Shortest Path Forever's (Engine/, Nav/,
-- Data/; GPL-3.0-or-later, by cjber; see SOURCE.txt). Everything here is Untamed's own: no window of Blizzard's is
-- touched, nothing is added to Blizzard's Settings or quest tracker, and the searches wait while you're in combat
-- (the engine's own rule).
local ADDON, R = ...
local ns = _G.UntamedNS
if not (ns and R.Path and R.Path.Find) then return end
local L = ns.L
local Path = R.Path
R.core = { RecordError = function(_, err) R.lastError = tostring(err) end }

local OFF_PATH = 30      -- yards off the line before a new search
local RETRY = 2.5        -- seconds between searches at the least
local LOOK = 28          -- the arrow points this many yards ahead along the line
local STALE = 45         -- a search older than this is redone once you've moved on (roads, a shorter way)
local TRIP_MIN = 800     -- yards (straight) before a ride is even considered: nothing beats walking a shorter way
local REPLAN = 6         -- seconds between two plans of the same trip, at the least

-- { target, final = the journey's end, map, goal = what the walking line leads to now (the end, or a leg's end),
--   pts = { {x, y}, ... }, cum = { yards from the start }, at, i, status, job,
--   legs = the trip's legs (Travel.Plan), li = the leg you're on, planning, steps }
local route
local Routes = {}
ns.Routes = Routes

-- Untamed's east / north yards <-> the engine's x (north), y (west)
local function Player()
  if UnitPosition then
    local x, y, _, map = UnitPosition("player")
    if x and not ns.IsSecret(x) and not ns.IsSecret(map) and (x ~= 0 or y ~= 0) then return map, x, y end
  end
  local c, e, n = ns.PlayerWorld()
  if c then return c, n, -e end
end

local function Changed()
  route.version = (route.version or 0) + 1
  if ns.Pins_Refresh then ns.Pins_Refresh() end
end

-- The path finder walks a grid, so its line comes in small stair steps. For the line you see and follow: the steps
-- straightened (points within TOL yards of a straight stretch go), then the corners rounded (Chaikin, two passes),
-- never moving the line more than a couple of yards from the way the path finder found.
local TOL = 2.5
local function Simplify(pts)
  local n = #pts
  if n < 3 then return pts end
  local keep = { [1] = true, [n] = true }
  local stack = { { 1, n } }
  while #stack > 0 do
    local seg = table.remove(stack)
    local a, b = seg[1], seg[2]
    local ax, ay, bx, by = pts[a][1], pts[a][2], pts[b][1], pts[b][2]
    local dx, dy = bx - ax, by - ay
    local len = math.sqrt(dx * dx + dy * dy)
    local far, at = 0, nil
    for i = a + 1, b - 1 do
      local px, py = pts[i][1] - ax, pts[i][2] - ay
      local d = len > 0.001 and math.abs(px * dy - py * dx) / len or math.sqrt(px * px + py * py)
      if d > far then far, at = d, i end
    end
    if at and far > TOL then
      keep[at] = true
      stack[#stack + 1] = { a, at }
      stack[#stack + 1] = { at, b }
    end
  end
  local out = {}
  for i = 1, n do if keep[i] then out[#out + 1] = pts[i] end end
  return out
end
local function Round(pts)
  if #pts < 3 then return pts end
  local out = { pts[1] }
  for i = 1, #pts - 1 do
    local a, b = pts[i], pts[i + 1]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    -- short pieces stay as they are (a doorway, a bridge's end)
    if dx * dx + dy * dy < 9 then
      if i > 1 then out[#out + 1] = a end
    else
      if i > 1 then out[#out + 1] = { a[1] + dx * 0.25, a[2] + dy * 0.25 } end
      if i < #pts - 1 then out[#out + 1] = { a[1] + dx * 0.75, a[2] + dy * 0.75 } end
    end
  end
  out[#out + 1] = pts[#pts]
  return out
end
R.Smooth = function(pts) return Round(Round(Simplify(pts))) end

local function Adopt(points, cost)
  local raw = {}
  for i, p in ipairs(points) do raw[i] = { p.x, p.y } end
  local pts = R.Smooth(raw)
  local cum, total = {}, 0
  for i = 1, #pts do
    if i > 1 then total = total + math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2) end
    cum[i] = total
  end
  route.pts, route.cum, route.total, route.i = pts, cum, total, 1
  route.status, route.cost, route.fail = "ok", cost, nil
  Changed()
end

local REASON = {
  nodata = L["no ground data for this area"], outside = L["outside the mapped ground"], offmesh = L["you're off the mapped ground"],
  unreachable = L["no way there on foot"], error = L["the search failed"],
}

local function Search()
  local r = route
  if not r or r.job then return end
  local map, x, y = Player()
  if not map then return end
  r.at = GetTime()
  if map ~= r.map then r.status = "elsewhere"; r.pts = nil; Changed() return end
  if not Path.HasData(map) then r.status = "nodata"; r.pts = nil; Changed() return end
  r.from = { x, y }
  local job
  job = Path.Find(map, { map = map, x = x, y = y }, r.goal, function(points, cost)
    if route ~= r or r.job ~= job then return end
    r.job = nil
    if points and #points >= 2 then
      Adopt(points, cost)
    else
      -- keep a line that still works while a new search fails; otherwise the arrow goes straight
      if not r.pts then r.status = type(cost) == "string" and cost or "unreachable" end
      r.why = type(cost) == "string" and cost or nil
      -- where it failed from: the same search isn't run again until you've moved on (Tick)
      r.fail = r.from
      Changed()
    end
  end, false, nil, true)
  r.job = job
  -- (a search that failed before keeps saying why while it is tried again)
  if not r.pts and not r.fail then r.status = "searching" end
end

-- where you are along the line: the nearest spot on it from a little behind the last one onwards
local function Project(x, y)
  local r = route
  local pts = r.pts
  local best, bi, bt
  local last = math.min(#pts - 1, r.i + 40)
  for i = math.max(1, r.i - 2), last do
    local a, b = pts[i], pts[i + 1]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local len2 = dx * dx + dy * dy
    local t = len2 > 0 and ((x - a[1]) * dx + (y - a[2]) * dy) / len2 or 0
    t = t < 0 and 0 or (t > 1 and 1 or t)
    local px, py = a[1] + dx * t, a[2] + dy * t
    local d = (x - px) ^ 2 + (y - py) ^ 2
    if not best or d < best then best, bi, bt = d, i, t end
  end
  return math.sqrt(best), bi, bt
end

-- the spot `ahead` yards further along the line from segment i at fraction t
local function Along(i, t, ahead)
  local pts, cum = route.pts, route.cum
  local at = cum[i] + (cum[i + 1] - cum[i]) * t + ahead
  local n = #pts
  if at >= cum[n] then return pts[n][1], pts[n][2] end
  local j = i
  while j < n - 1 and cum[j + 1] < at do j = j + 1 end
  local seg = cum[j + 1] - cum[j]
  local f = seg > 0 and (at - cum[j]) / seg or 0
  return pts[j][1] + (pts[j + 1][1] - pts[j][1]) * f, pts[j][2] + (pts[j + 1][2] - pts[j][2]) * f
end

local TripTick   -- (below: the trip's legs)
-- once a moment: follow the player along the line, search again when they've left it
local function Tick()
  local r = route
  if not r then return end
  local map, x, y = Player()
  -- no position (inside a dungeon, or the game is keeping it to itself): the line waits, undrawn
  if not map then r.pmap = nil return end
  r.px, r.py, r.pmap = x, y, map
  local now = GetTime()
  TripTick(r, map, x, y, now)
  if route ~= r or r.status == "ride" then return end
  if r.pts and map == r.map then
    local off, i, t = Project(x, y)
    r.i, r.t, r.off = i, t, off
    r.left = r.total - (r.cum[i] + (r.cum[i + 1] - r.cum[i]) * t) + off
    local moved = r.from and math.sqrt((x - r.from[1]) ^ 2 + (y - r.from[2]) ^ 2) or 0
    if not r.job and now - (r.at or 0) > RETRY and (off > OFF_PATH or (now - r.at > STALE and moved > 60)) then Search() end
  elseif not r.job then
    -- No line. A search that found no way from here (a cliff top, an island, no ground data) costs a lot and would
    -- find the same again: it waits until you've moved a good way, or a couple of minutes. Standing off the mapped
    -- ground (a jump, a boat) passes by itself, so that is tried again soon.
    local wait = RETRY * 2
    if r.fail and r.status ~= "offmesh" then
      local moved = math.sqrt((x - r.fail[1]) ^ 2 + (y - r.fail[2]) ^ 2)
      wait = moved > 120 and RETRY * 2 or 120
    end
    if now - (r.at or 0) > wait then Search() end
  end
end

---------------------------------------------------------------------------
-- Trips: the legs Travel.Plan found, one at a time
---------------------------------------------------------------------------
local Travel = R.Travel
local PlanTrip

local function Near(pt, map, x, y, yards)
  return pt.map == map and (pt.x - x) ^ 2 + (pt.y - y) ^ 2 <= yards * yards
end

-- the walking line now leads to this spot
local function WalkTo(r, pt)
  if r.job then pcall(Path.Cancel, r.job); r.job = nil end
  r.map, r.goal = pt.map, { map = pt.map, x = pt.x, y = pt.y }
  r.pts, r.cum, r.total, r.i, r.t, r.left, r.from, r.why, r.fail = nil, nil, nil, nil, nil, nil, nil, nil, nil
  r.status = nil
end

local function EnterLeg(r)
  local leg = r.legs and r.legs[r.li]
  r.flew, r.aboard, r.legAt = nil, nil, GetTime()
  if not leg then
    -- past the last leg: the rest is the plain walk to the end
    r.legs, r.li, r.steps, r.lineOf, r.nearTrip = nil, nil, nil, nil, nil
    WalkTo(r, r.final)
    Search()
  elseif leg.mode == "walk" then
    WalkTo(r, (r.li == #r.legs and not r.nearTrip) and r.final or leg.to)
    Search()
  else
    -- a ride: nothing to walk, the arrow says what to board
    WalkTo(r, leg.from)
    r.status = "ride"
  end
  Changed()
end

local function NextLeg(r)
  r.li = r.li + 1
  EnterLeg(r)
end

-- Work the trip out (again) from where you stand. A plain walk comes back as no legs at all.
-- near: no way was found all the way (the end is up a cliff, on an island, past a teleporter the data doesn't
-- know), so this plans to the flight point nearest the end instead; the last stretch is the arrow, straight.
PlanTrip = function(r, near)
  if not Travel or ns.db.routeTravel == false then return end
  local map, x, y = Player()
  if not map then r.wantPlan = true return end
  r.wantPlan, r.planning, r.planAt = nil, true, GetTime()
  local here = { map = map, x = x, y = y }
  Travel.Plan(here, near or r.final, function(plan, options, why)
    if route ~= r then return end
    r.planning = nil
    local legs = plan and plan.legs
    if not near and (not legs or #legs == 0) then
      local node = Travel.NearPlace(r.final, here)
      if node then return PlanTrip(r, node) end
    end
    if not legs or #legs == 0 then
      r.legs, r.li, r.steps, r.lineOf, r.nearTrip = nil, nil, nil, nil, nil
      r.noway = map ~= r.final.map and (why or "unreachable") or nil
      if r.goal.x ~= r.final.x or r.goal.y ~= r.final.y or r.map ~= r.final.map then WalkTo(r, r.final); Search() end
    elseif not near and #legs == 1 and legs[1].mode == "walk" then
      r.legs, r.li, r.steps, r.lineOf, r.noway, r.nearTrip = nil, nil, nil, nil, nil, nil
      if r.goal.x ~= r.final.x or r.goal.y ~= r.final.y or r.map ~= r.final.map then WalkTo(r, r.final); Search() end
    else
      r.legs, r.li, r.noway, r.nearTrip = legs, 1, nil, near and true or nil
      r.arrive = GetTime() + (plan.arrive - options.now) / 1000
      r.steps, r.lineOf = Travel.Steps(legs, near and Travel.TaxiName(near.id) or (r.target and r.target.label))
      if near then r.steps[#r.steps + 1] = L["Then straight on: no path is known for the last stretch"] end
      EnterLeg(r)
      if ns.db.routeSay ~= false and r.said ~= r.steps[1] .. #legs then
        r.said = r.steps[1] .. #legs
        ns.Print(string.format(L["Quickest way to %s (about %s):"], r.target and r.target.label or "?", Travel.Clock(plan.arrive - options.now)))
        for i, line in ipairs(r.steps) do ns.Print("  " .. i .. ". " .. line) end
      end
    end
    Changed()
  end)
end

local function Replan(r)
  if r.planning or GetTime() - (r.planAt or 0) < REPLAN then r.wantPlan = true return end
  PlanTrip(r)
end

-- once a moment: has the leg you're on ended?
TripTick = function(r, map, x, y, now)
  -- (a plan that never answers, which only a fault in the search could cause, must not hold the arrow up for good)
  if r.planning and now - (r.planAt or now) > 60 and not (InCombatLockdown and InCombatLockdown()) then
    r.planning = nil
    Travel.Cancel()
  end
  if r.wantPlan and not r.planning and now - (r.planAt or 0) >= REPLAN then PlanTrip(r) end
  local legs = r.legs
  if not legs then return end
  local leg, after = legs[r.li], legs[r.li + 1]
  local onTaxi = UnitOnTaxi and UnitOnTaxi("player") and true or false
  if leg.mode == "walk" then
    if not after then
      -- the last walk: the arrow's own arrival ends it (a trip that only gets you near ends at its flight point)
      if r.nearTrip and Near(leg.to, map, x, y, 30) then NextLeg(r) end
      return
    end
    if after.mode == "flight" and onTaxi then NextLeg(r); r.flew = true return end
    if Near(leg.to, map, x, y, after.mode == "flight" and 10 or 14) then NextLeg(r) return end
    -- boarded without stepping on the exact spot, and already at the ride's far end: on to the leg after it
    if after.mode ~= "flight" and after.mode ~= "lift" and not Near(after.from, map, x, y, 200) and Near(after.to, map, x, y, 50) then
      r.li = r.li + 1
      NextLeg(r)
      return
    end
    if map ~= leg.to.map and now - r.legAt > 5 then Replan(r) end     -- carried somewhere else
  elseif leg.mode == "flight" then
    if onTaxi then r.flew = true return end
    if r.flew then
      if Near(leg.to, map, x, y, 200) then NextLeg(r) else r.legs = nil; Replan(r) end   -- landed
    elseif not Near(leg.from, map, x, y, 150) and now - r.legAt > 10 then
      Replan(r)                                        -- walked off instead
    end
  elseif leg.mode == "lift" then
    -- the same spot on the map, another floor (the game gives no height): done once you've stood on it and walked off
    if Near(leg.from, map, x, y, 9) then r.aboard = true
    elseif r.aboard and not Near(leg.from, map, x, y, 22) then NextLeg(r)
    elseif not r.aboard and not Near(leg.from, map, x, y, 120) and now - r.legAt > 10 then Replan(r) end
  else
    -- a boat, zeppelin, the tram, a portal: done when you're at its far end
    local reach = (leg.mode == "portal" or leg.mode == "passage") and 120 or (leg.mode == "teleport" and 200) or 50
    if Near(leg.to, map, x, y, reach) then NextLeg(r)
    elseif map ~= leg.from.map and map ~= leg.to.map and now - r.legAt > 8 then r.legs = nil; Replan(r) end
  end
end

-- the flight master's map opening is as good as standing on the spot: on to "Fly to ..."
local taxi = CreateFrame("Frame")
taxi:RegisterEvent("TAXIMAP_OPENED")
taxi:SetScript("OnEvent", function()
  local r = route
  local leg, after = r and r.legs and r.legs[r.li], r and r.legs and r.legs[r.li + 1]
  if leg and after and leg.mode == "walk" and after.mode == "flight" and r.pmap and r.px and Near(leg.to, r.pmap, r.px, r.py, 60) then
    NextLeg(r)
  end
end)

function Routes.Start(target)
  Routes.Stop(true)
  if not (target and target.cont and target.east) then return end
  local final = { map = target.cont, x = target.north, y = -target.east }
  route = { target = target, final = final, map = final.map, goal = { map = final.map, x = final.x, y = final.y }, version = 0 }
  Search()
  -- far, or over the sea: see whether riding beats walking
  local map, x, y = Player()
  if not map then route.wantPlan = true
  elseif map ~= final.map or (final.x - x) ^ 2 + (final.y - y) ^ 2 > TRIP_MIN * TRIP_MIN then PlanTrip(route) end
  if R.Show then R.Show() end
end

function Routes.Stop(quiet)
  if route and route.job then pcall(Path.Cancel, route.job) end
  if Travel then Travel.Cancel() end
  route = nil
  if R.Hide then R.Hide() end
  if not quiet and ns.Pins_Refresh then ns.Pins_Refresh() end
end

-- Work the trip out again from here (/ut route again).
function Routes.Again()
  local r = route
  if not r then return false end
  r.planAt, r.said = nil, nil
  PlanTrip(r)
  return true
end

-- For the arrow: where to point (east, north) and how far is left along the line; nil while there's no line.
function Routes.Steer()
  local r = route
  if not (r and r.pts and r.i and r.pmap == r.map) then return nil end
  local x, y = Along(r.i, r.t or 0, LOOK)
  return -y, x, r.left
end

-- For the arrow, while a trip is on: what to do now. { line = words, east, north = where to point (nil: nothing to
-- walk to), left = yards along the line, dist = yards straight, next = the leg after, eta = seconds to the end }.
-- nil when the arrow should simply lead to the journey's end (no trip, or its last walk).
function Routes.Guide()
  local r = route
  if not r then return nil end
  local legs = r.legs
  if not legs then
    local away = r.pmap and r.pmap ~= r.final.map
    if r.planning and (away or r.fail) then
      -- (same continent: keep pointing straight at it meanwhile)
      local g = { line = L["working out the trip ..."] }
      if not away and r.px then
        g.pe, g.pn, g.east, g.north = -r.py, r.px, -r.final.y, r.final.x
        g.dist = math.sqrt((r.final.x - r.px) ^ 2 + (r.final.y - r.py) ^ 2)
      end
      return g
    end
    if r.noway and away then return { line = L["no way found from here"] } end
    return nil
  end
  local leg, after = legs[r.li], legs[r.li + 1]
  if not leg or (leg.mode == "walk" and not after and not r.nearTrip) then return nil end
  local g = { eta = r.arrive and math.max(0, r.arrive - GetTime()) or nil }
  if r.px and r.pmap then g.pe, g.pn = -r.py, r.px end
  local label = r.target and r.target.label
  g.line = Travel.LegText(leg, after, label)
  if r.nearTrip and leg.mode == "walk" and not after then g.line = L["As near as the paths go"] end
  if after and not Travel.Trivial(after) then g.next = Travel.LegText(after, legs[r.li + 2], label) end
  local spot = leg.mode == "walk" and leg.to or leg.from
  if leg.mode == "walk" then
    local e, n, left = Routes.Steer()
    if e then g.east, g.north, g.left = e, n, left end
  end
  if not g.east and r.px and r.pmap == spot.map and not r.flew then
    local d = math.sqrt((spot.x - r.px) ^ 2 + (spot.y - r.py) ^ 2)
    if leg.mode == "walk" or d > 12 then g.east, g.north, g.dist = -spot.y, spot.x, d end
  end
  if leg.mode ~= "walk" then
    local way = leg.route and R.Routes[leg.route]
    if r.flew then g.line = string.format(L["Flying to %s"], Travel.TaxiName(leg.to.id))
    elseif leg.mode == "teleport" then
      -- (the arrow has nothing to point at: cast it where you stand)
      g.east, g.north, g.dist = nil, nil, nil
      local left = leg.ready and R.Timetable and (leg.ready - R.Timetable.NowMs()) or 0
      g.wait = left > 1000 and string.format(L["ready in %s"], Travel.Clock(left)) or L["use it now"]
    elseif way and leg.mode ~= "lift" then
      -- a timed route: its real next departure, counted down
      local T = R.Timetable
      local timed = T and T.Anchor(leg.route)
      -- aboard (away from where it leaves): when it gets there; at the dock: when the next one leaves
      local aboard = r.px and r.pmap and not (r.pmap == leg.from.map and (leg.from.x - r.px) ^ 2 + (leg.from.y - r.py) ^ 2 < 60 * 60)
      local arriveIn = timed and aboard and leg.to and leg.to.id and T.ArriveIn(leg.route, leg.to.id)
      local departIn = timed and not aboard and leg.boarding and T.DepartIn(leg.route, leg.boarding)
      if arriveIn then g.wait = string.format(L["arrives in %s"], Travel.Clock(arriveIn))
      elseif departIn then g.wait = string.format(L["leaves in %s"], Travel.Clock(departIn))
      else g.wait = string.format(L["one leaves about every %s (not timed yet: ride it once)"], Travel.Clock(way.period)) end
    end
  end
  return g
end
-- the trip's lines, and which one you're on
function Routes.Steps()
  local r = route
  if not (r and r.legs and r.steps) then return nil end
  return r.steps, r.lineOf and r.lineOf[r.li] or r.li
end
-- "searching", "ok", or why there's no line (already worded)
function Routes.Status()
  local r = route
  if not r then return nil end
  if r.status == "ok" or r.status == "searching" or r.status == "elsewhere" then return r.status end
  return "none", REASON[r.status] or REASON.unreachable
end
function Routes.Active() return route end
R.Tick = Tick
R.Player = Player
R.Route = function() return route end
