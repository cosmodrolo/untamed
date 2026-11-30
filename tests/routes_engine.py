"""Offline check of Untamed_Routes' path finder: loads the engine and terrain in Lua 5.1 and walks a few routes.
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
function UnitPosition() return POS[1], POS[2], 0, POS[3] end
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
UntamedNS = { L = setmetatable({}, { __index = function(_, k) return k end }), db = {}, IsSecret = function() return false end,
  PlayerWorld = function() return nil end, Pins_Refresh = function() REFRESHED = (REFRESHED or 0) + 1 end }
function FRAME(seconds)   -- one game frame: timers, then every frame's OnUpdate
  NOW = NOW + seconds
  PUMP(1)
  for _, f in ipairs(FRAMES) do if f.shown and f.OnUpdate then f.OnUpdate(f, seconds) end end
end
function SHOWN_LINES() local n = 0 for _, l in ipairs(LINES) do if l.shown then n = n + 1 end end return n end
"""
t0 = time.time()
for line in open(os.path.join(mod, "Files.txt")).read().split() + ["Routes.lua", "Draw.lua"]:
    if line == "Routes.lua": lua.execute(MOCK)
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
print("FAIL" if bad else "PASS")
sys.exit(1 if bad else 0)
