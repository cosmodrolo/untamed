-- Untamed Routes: a walking route to wherever Untamed's arrow points, over the game's real ground (around mountains,
-- along roads, through passes), redone as you move. Drawn on the minimap and the world map; the arrow leads you along it.
-- The path finder and its terrain are Shortest Path Forever's (Engine/, Nav/, Data/; GPL-3.0-or-later, by cjber; see
-- SOURCE.txt). Everything here is Untamed's own: no window of Blizzard's is touched, nothing is added to Blizzard's
-- Settings or quest tracker, and the search itself waits while you're in combat (the engine's own rule).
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

local route              -- { target, map, goal, pts = { {x, y}, ... }, cum = { yards from the start }, at, i, status, job }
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

local function Adopt(points, cost)
  local pts, cum, total = {}, {}, 0
  for i, p in ipairs(points) do
    pts[i] = { p.x, p.y }
    if i > 1 then total = total + math.sqrt((p.x - pts[i - 1][1]) ^ 2 + (p.y - pts[i - 1][2]) ^ 2) end
    cum[i] = total
  end
  route.pts, route.cum, route.total, route.i = pts, cum, total, 1
  route.status, route.cost = "ok", cost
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
      Changed()
    end
  end, false, nil, true)
  r.job = job
  if not r.pts then r.status = "searching" end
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

-- once a moment: follow the player along the line, search again when they've left it
local function Tick()
  local r = route
  if not r then return end
  local map, x, y = Player()
  -- no position (inside a dungeon, or the game is keeping it to itself): the line waits, undrawn
  if not map then r.pmap = nil return end
  r.px, r.py, r.pmap = x, y, map
  local now = GetTime()
  if r.pts and map == r.map then
    local off, i, t = Project(x, y)
    r.i, r.t, r.off = i, t, off
    r.left = r.total - (r.cum[i] + (r.cum[i + 1] - r.cum[i]) * t) + off
    local moved = r.from and math.sqrt((x - r.from[1]) ^ 2 + (y - r.from[2]) ^ 2) or 0
    if not r.job and now - (r.at or 0) > RETRY and (off > OFF_PATH or (now - r.at > STALE and moved > 60)) then Search() end
  elseif not r.job and now - (r.at or 0) > RETRY * 2 then
    Search()
  end
end

function Routes.Start(target)
  Routes.Stop(true)
  if not (target and target.cont and target.east) then return end
  route = { target = target, map = target.cont, goal = { map = target.cont, x = target.north, y = -target.east }, version = 0 }
  Search()
  if R.Show then R.Show() end
end

function Routes.Stop(quiet)
  if route and route.job then pcall(Path.Cancel, route.job) end
  route = nil
  if R.Hide then R.Hide() end
  if not quiet and ns.Pins_Refresh then ns.Pins_Refresh() end
end

-- For the arrow: where to point (east, north) and how far is left along the line; nil while there's no line.
function Routes.Steer()
  local r = route
  if not (r and r.pts and r.i and r.pmap == r.map) then return nil end
  local x, y = Along(r.i, r.t or 0, LOOK)
  return -y, x, r.left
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
