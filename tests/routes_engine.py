"""Offline check of Untamed_Routes: loads the engine, terrain, trip planner and travel data in Lua 5.1, walks a few
routes, plans a few trips (flights, boats, portals) and follows one leg by leg.
    python3 tests/routes_engine.py            (needs: pip install lupa)
"""
import base64, os, sys, time, zlib
from lupa import lua51 as lupa

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
mod = os.path.join(root, "Untamed_Routes")
lua = lupa.LuaRuntime(encoding="latin-1", unpack_returned_tuples=True)
G = lua.globals()

def b64(s):
    try: return base64.b64decode(s.encode("latin-1")).decode("latin-1")
    except Exception: return None
def inflate(s, method=None):
    try: return zlib.decompress(s.encode("latin-1")).decode("latin-1")
    except Exception: return None
G.PY_b64, G.PY_inflate, G.PY_clock = b64, inflate, lambda: time.perf_counter() * 1000
lua.execute("""
C_EncodingUtil = { DecodeBase64 = PY_b64, DecompressString = PY_inflate }
Enum = { CompressionMethod = { Zlib = 1 } }
debugprofilestop = PY_clock
TIMERS = {}
C_Timer = { After = function(s, fn) TIMERS[#TIMERS + 1] = fn end }
function geterrorhandler() return function(e) error(e, 0) end end
function CreateFrame() return setmetatable({}, { __index = function() return function() end end }) end
NS = { core = { RecordError = function(what, err) print("ERROR", what, err) end } }
function LOAD(src, name)
  local f, err = loadstring(src, name)
  if not f then error(err) end
  return f("Untamed_Routes", NS)
end
function PUMP(limit)
  local n = 0
  while #TIMERS > 0 and n < limit do
    local t = TIMERS; TIMERS = {}
    for _, fn in ipairs(t) do fn() end
    n = n + 1
  end
  return n
end
""")
MOCK = r"""
-- a small stand-in for the game and for Untamed's core, for Routes.lua and Draw.lua
NOW, POS, LINES = 0, { -10628.9, 1036.7, 0 }, {}
function GetTime() return NOW end
function GetServerTime() return 1800000000 + math.floor(NOW) end
UntamedDB = {}
BAGS = {}
C_Item = { GetItemCount = function(id) return BAGS[id] or 0 end, GetItemCooldown = function() return 0, 0, 1 end }
function UnitPosition() return POS[1], POS[2], 0, POS[3] end
ONTAXI, CHAT = false, {}
function UnitOnTaxi() return ONTAXI end
function UnitFactionGroup() return "Alliance" end
function UnitClass() return "Hunter", "HUNTER" end
function GetUnitSpeed() return 0, 7, 7, 4.7 end
function GetPlayerFacing() return 0 end
function GetCVar() return "0" end
function IsIndoors() return false end
function CreateVector2D(x, y) return { x = x, y = y } end
C_Map = { GetMapPosFromWorldPos = function(map, v, ui) return ui, { x = (v.y + 12000) / 24000, y = (v.x + 12000) / 24000 } end }
local function Obj(kind)
  local o = { kind = kind, shown = false }
  return setmetatable(o, { __index = function(t, k)
    if k == "CreateLine" then return function(self) local l = Obj("line"); LINES[#LINES + 1] = l; return l end end
    if k == "GetWidth" or k == "GetHeight" then return function() return 140 end end
    if k == "GetScale" then return function() return 1 end end
    if k == "GetZoom" or k == "GetFrameLevel" then return function() return 0 end end
    if k == "Show" then return function(self) self.shown = true end end
    if k == "Hide" then return function(self) self.shown = false end end
    if k == "SetScript" then return function(self, what, fn) self[what] = fn end end
    if k == "SetStartPoint" then return function(self, _, _, x, y) self.x1, self.y1 = x, y end end
    if k == "SetEndPoint" then return function(self, _, _, x, y) self.x2, self.y2 = x, y end end
    return function() end
  end })
end
FRAMES = {}
function CreateFrame(kind) local f = Obj("frame"); FRAMES[#FRAMES + 1] = f; return f end
Minimap = Obj("frame")
UntamedNS = { L = setmetatable({}, { __index = function(_, k) return k end }), db = {}, cdb = {}, IsSecret = function() return false end,
  PlayerWorld = function() return nil end, Pins_Refresh = function() REFRESHED = (REFRESHED or 0) + 1 end,
  Print = function(msg) CHAT[#CHAT + 1] = msg end,
  FormatDistance = function(d) if d < 1000 then return string.format("%d yd", d) end return string.format("%.1fk yd", d / 1000) end }
function FRAME(seconds)   -- one game frame: timers, then every frame's OnUpdate
  NOW = NOW + seconds
  PUMP(1)
  for _, f in ipairs(FRAMES) do if f.shown and f.OnUpdate then f.OnUpdate(f, seconds) end end
end
function SHOWN_LINES() local n = 0 for _, l in ipairs(LINES) do if l.shown then n = n + 1 end end return n end
"""
t0 = time.time()
for line in open(os.path.join(mod, "Files.txt")).read().split() + ["Timetable.lua", "Travel.lua", "Routes.lua", "Draw.lua"]:
    if line == "Timetable.lua": lua.execute(MOCK)
    path = os.path.join(mod, line.replace("\\", os.sep))
    G.LOAD(open(path, encoding="latin-1", newline="").read(), "@" + line)
print("loaded in %.1fs" % (time.time() - t0))
lua.execute("""
function ROUTE(map, x1, y1, x2, y2)
  local out
  NS.Path.Find(map, { map = map, x = x1, y = y1 }, { map = map, x = x2, y = y2 }, function(points, cost) out = { points, cost } end, false, nil, true)
  local frames = PUMP(100000)
  if not out then return "no answer", frames end
  local pts, cost = out[1], out[2]
  if not pts then return "failed: " .. tostring(cost), frames end
  local len, first, last = 0, pts[1], pts[#pts]
  for i = 2, #pts do
    local a, b = pts[i - 1], pts[i]
    len = len + math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
  end
  return string.format("%d points, cost %.0f yd, drawn %.0f yd, straight %.0f yd; first {%s} last {%s}", #pts, cost, len,
    math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2), string.format("%.0f, %.0f, %s", first.x, first.y, tostring(first.z)), string.format("%.0f, %.0f, %s", last.x, last.y, tostring(last.z))), frames
end
""")
CASES = [
    ("Sentinel Hill -> Lakeshire", 0, -10628.9, 1036.7, -9429.1, -2231.4),
    ("Stormwind -> Ironforge", 0, -8832.8, 478.6, -4821.8, -1155.4),
    ("Thelsamar -> Menethil Harbor", 0, -5421.9, -2930.0, -3792.3, -783.3),
    ("short hop in Elwynn", 0, -9464.0, 62.0, -9300.0, 300.0),
]
bad = 0
for name, m, a, b, c, d in CASES:
    t = time.time()
    res, frames = G.ROUTE(m, a, b, c, d)
    print("%-30s %s  [%d frames, %.1fs]" % (name, res, frames, time.time() - t))
    if not res[0].isdigit(): bad += 1
# the route follower: arrow target Lakeshire from Sentinel Hill, walk along the line, then step off it
lua.execute(r"""
function FOLLOW()
  local ns, out = UntamedNS, {}
  local R = ns.Routes
  ns.db.routeTravel = false     -- (on foot only here: a flight is quicker, and the trips have their own test below)
  R.Start({ cont = 0, east = 2231.4, north = -9429.1, label = "Lakeshire" })
  for i = 1, 400 do FRAME(0.02) if R.Status() == "ok" then break end end
  out[#out + 1] = "status " .. tostring(R.Status())
  local r = R.Active()
  local n = #r.pts
  FRAME(0.2)
  local e, nn, left = R.Steer()
  out[#out + 1] = string.format("at start: %.0f yd left of %.0f, steer %.0f yd ahead, %d minimap lines", left, r.total,
    math.sqrt((-e - POS[2]) ^ 2 + (nn - POS[1]) ^ 2), SHOWN_LINES())
  -- jump a third of the way along the line: too far ahead for the follower, so it searches again from there
  local p = r.pts[math.floor(n / 3)]
  POS[1], POS[2] = p[1] + 60, p[2] + 60
  local searched = false
  for i = 1, 400 do FRAME(0.05) if r.job then searched = true end if searched and not r.job then break end end
  local _, _, left3 = R.Steer()
  out[#out + 1] = string.format("jumped a third of the way and 85 yd off: searched again %s, %.0f yd left, %d points, %d minimap lines",
    tostring(searched), left3 or -1, #r.pts, SHOWN_LINES())
  -- step by step along the new line: the yards left must fall, with no new search
  local searches, lastLeft, ok = 0, left3, true
  for i = 2, math.min(#r.pts, 30) do
    POS[1], POS[2] = r.pts[i][1], r.pts[i][2]
    FRAME(0.1)
    if r.job then searches = searches + 1 end
    local _, _, l = R.Steer()
    if l > lastLeft + 1 then ok = false end
    lastLeft = l
  end
  out[#out + 1] = string.format("walked 29 points: %.0f yd left, falling %s, searches %d, %d minimap lines", lastLeft, tostring(ok), searches, SHOWN_LINES())
  local d = {}
  ns.Routes.DrawMap(Minimap, Minimap, 1433)
  out[#out + 1] = "world map lines " .. SHOWN_LINES()
  R.Stop()
  out[#out + 1] = "after stop: lines " .. SHOWN_LINES() .. ", active " .. tostring(R.Active())
  return table.concat(out, "\n")
end
""")
print(G.FOLLOW())

# trips: the planner over the travel data, with the walks measured on the real terrain
lua.execute(r"""
function PLAN(m1, x1, y1, m2, x2, y2, label)
  local out
  NS.Travel.Plan({ map = m1, x = x1, y = y1 }, { map = m2, x = x2, y = y2 }, function(plan, opts, why) out = { plan or false, opts, why } end)
  local frames = 0
  while not out and frames < 20000 do FRAME(0.011); frames = frames + 1 end
  if not out then return "no answer", frames end
  if not out[1] then return "no way: " .. tostring(out[3]), frames end
  local lines = NS.Travel.Steps(out[1].legs, label)
  lines = { unpack(lines) }
  return NS.Travel.Clock(out[1].arrive - out[2].now) .. ": " .. table.concat(lines, "; "), frames
end
""")
TRIPS = [
    ("Auberdine -> Ironforge", (1, 6343, 561, 0, -4821.8, -1155.4), ["Take the boat to Menethil Harbor", "Fly to Ironforge"]),
    ("Darnassus -> Stormwind", (1, 9947, 2600, 0, -8832.8, 478.6), ["Go through the Portal to Rut'theran Village", "Take the boat to"]),
    ("Stormwind -> Lakeshire", (0, -8832.8, 478.6, 0, -9429.1, -2231.4), ["Fly to Lakeshire"]),
    ("Menethil -> Feathermoon", (0, -3792, -783, 1, -4370, 3340), ["Take the boat to", "Fly to Feathermoon"]),
    ("short hop in Elwynn", (0, -9464.0, 62.0, 0, -9300.0, 300.0), ["On foot to"]),
]
# the Hearthstone: bound in Stormwind, standing in Menethil Harbor, going to Stormwind
lua.execute(r"""
function HEARTH(on)
  BAGS[6948] = on and 1 or nil
  UntamedNS.HearthSpot = function() return on and { name = "Stormwind City", map = 0, x = -8867.8, y = 673.7 } or nil end
end
function TIMED(on)
  UntamedDB.routeAnchors = {}
  if on then for id in pairs(NS.Routes) do UntamedDB.routeAnchors[id] = { epoch = 0, seen = 1 } end end
end
""")
TRIPS.append(("Hearth: Menethil -> Stormwind", (0, -3792, -783, 0, -8832.8, 478.6), ["Hearthstone to Stormwind City"]))
TRIPS.append(("Hearth: Auberdine -> Stormwind", (1, 6343, 561, 0, -8832.8, 478.6), ["Hearthstone to Stormwind City"]))
for name, args, want in TRIPS:
    G.HEARTH(name.startswith("Hearth:"))
    t = time.time()
    res, frames = G.PLAN(*args, name.split(" -> ")[-1])
    ok = all(w in res for w in want) and ("short" not in name or ";" not in res)
    if not ok: bad += 1
    print("%-26s %s  [%d frames, %.1fs]%s" % (name, res, frames, time.time() - t, "" if ok else "   <-- expected " + ", ".join(want)))
G.HEARTH(False)
# bound in Ironforge, at Cenarion Hold going to Winterspring, a boat about to leave (2.74.2): hearthing to
# Ironforge, flying to Menethil, the boat and a flight saved 2 minutes of 18; the plain flight wins
G.TIMED(True)
lua.execute('BAGS[6948] = 1; UntamedNS.HearthSpot = function() return { name = "Ironforge", map = 0, x = -4841.8, y = -859.8 } end')
res, frames = G.PLAN(1, -6761.8, 772.0, 1, 4888, -4593, "Vi'el")
ok = res.startswith("18 min: Fly to Everlook")
if not ok: bad += 1
print("%-26s %s%s" % ("Hearth IF: Silithus -> WS", res, "" if ok else "   <-- expected the flight to Everlook"))
G.HEARTH(False)
# a boat Untamed has timed: the trip waits for its real departure
res, frames = G.PLAN(0, -3792, -783, 1, -4370, 3340, "Feathermoon")
ok = "(leaves in" in res or "Take the boat to Theramore, " in res
print("%-26s %s%s" % ("timed: Menethil -> Feathermoon", res, "" if ok else "   <-- expected a timed boat"))
if not ok: bad += 1
G.TIMED(False)

# following a trip: Auberdine to Ironforge, moved along leg by leg
lua.execute(r"""
function TRIP()
  local ns, out = UntamedNS, {}
  local R = ns.Routes
  local function say(what) local g = R.Guide(); out[#out + 1] = what .. ": " .. (g and (g.line .. (g.next and (" | then " .. g.next) or "") .. (g.east and " [arrow]" or "")) or "(no guide: the arrow leads to the end)") end
  local function run(n) for i = 1, n do FRAME(0.05) end end
  ns.db.routeTravel = nil
  POS[1], POS[2], POS[3] = 6343, 561, 1
  R.Start({ cont = 0, east = 1155.4, north = -4821.8, label = "Ironforge" })
  for i = 1, 2000 do FRAME(0.02) if R.Active().legs then break end end
  local r = R.Active()
  if not r.legs then return "no trip planned" end
  out[#out + 1] = #r.legs .. " legs, chat lines " .. #CHAT
  run(40); say("start")
  local e, n, left = R.Steer()
  out[#out + 1] = "walking line to the boat: " .. tostring(left and math.floor(left)) .. " yd, " .. SHOWN_LINES() .. " minimap lines"
  local function at(pt) POS[1], POS[2], POS[3] = pt.x, pt.y, pt.map end
  at(r.legs[1].to); run(10); say("on the pier")
  at(r.legs[2].to); run(10); say("off the boat in Menethil")
  for i = 1, 400 do FRAME(0.05) if r.pts then break end end
  out[#out + 1] = "walking line to the flight master: " .. tostring(r.pts and #r.pts) .. " points, leg " .. tostring(r.li)
  at(r.legs[3].to); run(10); say("at the flight master")
  ONTAXI = true; run(10); say("in the air")
  at(r.legs[4].to); run(5); ONTAXI = false; run(10); say("landed")
  out[#out + 1] = "leg " .. tostring(r.li) .. " of " .. tostring(r.legs and #r.legs) .. ", walking goal is the end: " .. tostring(r.goal.x == r.final.x and r.goal.y == r.final.y)
  -- a flight that lands somewhere else: the trip is worked out again from there
  POS[1], POS[2], POS[3] = 6343, 561, 1
  R.Start({ cont = 0, east = 1155.4, north = -4821.8, label = "Ironforge" })
  for i = 1, 2000 do FRAME(0.02) if R.Active().legs then break end end
  r = R.Active()
  POS[1], POS[2], POS[3] = -8832.8, 478.6, 0      -- carried to Stormwind instead
  for i = 1, 3000 do FRAME(0.05) if r.legs and r.legs[1].from.map == 0 then break end end
  say("carried to Stormwind")
  R.Stop()
  return table.concat(out, "\n")
end
""")
res = G.TRIP()
print(res)
for want in ("start: To the boat (Auberdine) | then Take the boat to Menethil Harbor [arrow]", "on the pier: Take the boat to Menethil Harbor",
             "off the boat in Menethil: To the flight master (Menethil Harbor)", "at the flight master: Fly to Ironforge",
             "in the air: Flying to Ironforge", "landed: (no guide", "walking goal is the end: true", "carried to Stormwind: To the flight master (Stormwind)"):
    if want not in res:
        bad += 1
        print("   <-- expected:", want)
# a place no path reaches (Archmage Xylem's cliff in Azshara, from Gadgetzan): the trip gets you to the nearest
# flight point, and the failed walking search is not run over and over while you stand still
lua.execute(r"""
function NOWAY()
  local ns, out = UntamedNS, {}
  local R = ns.Routes
  local finds = 0
  local Find = NS.Path.Find
  NS.Path.Find = function(...) finds = finds + 1; return Find(...) end
  POS[1], POS[2], POS[3] = -7180, -3785, 1
  ONTAXI = false
  R.Start({ cont = 1, east = 4757.7, north = 3982.4, label = "Archmage Xylem" })
  for i = 1, 6000 do FRAME(0.02) if R.Active().legs then break end end
  local r = R.Active()
  local steps = R.Steps()
  out[#out + 1] = "steps: " .. (steps and table.concat(steps, "; ") or "none")
  local g = R.Guide()
  out[#out + 1] = "guide: " .. tostring(g and g.line)
  -- carried to the flight point: the trip is over, the rest is straight
  local last = r.legs and r.legs[#r.legs]
  if last then POS[1], POS[2], POS[3] = last.to.x, last.to.y, last.to.map end
  ONTAXI = true; FRAME(0.1); FRAME(0.1); ONTAXI = false
  for i = 1, 3000 do FRAME(0.02) if not r.legs and not r.job and r.fail then break end end
  local st, why = R.Status()
  out[#out + 1] = "at the flight point: legs " .. tostring(r.legs ~= nil) .. ", status " .. tostring(st) .. " " .. tostring(why)
  local before = finds
  for i = 1, 600 do FRAME(0.1) end        -- a minute standing there
  out[#out + 1] = "searches in a minute standing still: " .. (finds - before)
  NS.Path.Find = Find
  R.Stop()
  return table.concat(out, "\n")
end
""")
res = G.NOWAY()
print(res)
for want in ("Fly to Talrendis Point", "Then straight on", "status none no way there on foot", "searches in a minute standing still: 0"):
    if want not in res:
        bad += 1
        print("   <-- expected:", want)
print("FAIL" if bad else "PASS")
sys.exit(1 if bad else 0)
