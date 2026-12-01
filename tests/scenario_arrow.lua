-- Arrow spawn hopping: reach a spot, the beast isn't there, the arrow moves to the next spot.
local ns = NS
local function check(cond, label) print((cond and "ok   " or "FAIL ") .. label); if not cond then error("check failed: " .. label) end end
FIRE("ADDON_LOADED", "Untamed")
FIRE("PLAYER_LOGIN")
-- a beast with several spots spread across one zone
local pick, pickMap
for id, b in pairs(ns.Beasts) do
  for m, pts in pairs(b[7]) do
    if #pts >= 8 and math.abs(pts[1] - pts[#pts - 1]) + math.abs(pts[2] - pts[#pts]) > 20 then pick, pickMap = id, m break end
  end
  if pick then break end
end
check(pick ~= nil, "found a beast with spread-out spots")
WorldMapFrame:SetMapID(pickMap)
TARGET_ID = 1   -- target something else
ns.Navigate(pick)
local t = ns.Arrow_Target()
check(t and t.npcId == pick, "arrow on the beast")
local firstX, firstY = t.x, t.y
-- walk to the spot
PLAYERPOS = { x = t.x / 100, y = t.y / 100 }
local now = 1000
GetTime = function() return now end
_G.UntamedArrow:Show(); TICK(1)
check(t.arrivedAt ~= nil, "arrived and looking around")
-- wait: not found, so it moves on
now = now + 9; TICK(1)
check(t.x ~= firstX or t.y ~= firstY, "moved to the next spot")
check(#t.checked >= 1, "first spot checked")
-- skip by hand
local secondX, secondY = t.x, t.y
ns.Arrow_NextSpot()
check(t.x ~= secondX or t.y ~= secondY, "manual skip moves on")
-- at a spot where the beast is: it stops
PLAYERPOS = { x = t.x / 100, y = t.y / 100 }
TARGET_ID = pick
TICK(1)
now = now + 30; TICK(1)
check(t.found, "found it, stays put")
-- the map marker (OpenMap's Marker, Blizzard's map pin) becomes the arrow's destination (2.75.1)
do
  local wp
  C_Map.HasUserWaypoint = function() return wp ~= nil end
  C_Map.GetUserWaypoint = function() return wp end
  C_Map.GetMapInfo = C_Map.GetMapInfo or function() return { name = "Zone" } end
  ns.Arrow_Clear()
  wp = { uiMapID = 1413, position = { x = 0.4, y = 0.6 } }
  ns.FollowMarkerCheck()
  local m = ns.Arrow_Target()
  check(m and m.fromMarker and m.mapID == 1413 and math.abs(m.x - 0.4) < 1e-6, "the marker becomes the arrow")
  wp = { uiMapID = 1413, position = { x = 0.5, y = 0.5 } }
  ns.FollowMarkerCheck()
  m = ns.Arrow_Target()
  check(m and math.abs(m.x - 0.5) < 1e-6, "a moved marker moves the arrow")
  ns.Arrow_Clear(); ns.FollowMarkerCheck()
  check(ns.Arrow_Target() == nil, "an arrow you cleared stays cleared while the marker stays")
  wp = { uiMapID = 1413, position = { x = 0.2, y = 0.2 } }
  ns.FollowMarkerCheck()
  check(ns.Arrow_Target() and ns.Arrow_Target().fromMarker, "a new marker sets it again")
  wp = nil; ns.FollowMarkerCheck()
  check(ns.Arrow_Target() == nil, "taking the marker off clears its arrow")
end
print("DONE")

