local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- The map marker (2.75.1): the game's own map pin, the one OpenMap's "Marker" button (and Blizzard's map, and the
-- left stick on the controller map) places, becomes the arrow's destination, with a route there like any other.
-- A marker you place takes over from whatever the arrow followed (a RestedXP step comes back once the marker is
-- gone); taking the marker off clears the arrow if it was the marker's. Read only: Untamed never sets the marker.
-- Setting: followMarker (on unless turned off).
---------------------------------------------------------------------------

local last          -- "map:x:y" of the marker the arrow was last given
local dismissed     -- a marker whose arrow you cleared yourself: not given again until the marker moves

local function Mine(t) return t and t.fromMarker end

local function Marker()
  if not (C_Map and C_Map.HasUserWaypoint and C_Map.GetUserWaypoint) then return end
  local ok, has = pcall(C_Map.HasUserWaypoint)
  if not ok or ns.IsSecret(has) or not has then return end
  local okP, point = pcall(C_Map.GetUserWaypoint)
  if not okP or type(point) ~= "table" then return end
  local map, pos = point.uiMapID, point.position
  if not map or ns.IsSecret(map) or not pos then return end
  local x, y
  if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
  if type(x) ~= "number" or type(y) ~= "number" or ns.IsSecret(x) or ns.IsSecret(y) then return end
  return map, x, y
end

local function Check()
  if not ns.db or ns.db.followMarker == false then return end
  local cur = ns.Arrow_Target and ns.Arrow_Target()
  local map, x, y = Marker()
  if not map then
    if Mine(cur) then ns.Arrow_Clear() end
    last, dismissed = nil, nil
    return
  end
  local key = string.format("%d:%.4f:%.4f", map, x, y)
  if Mine(cur) and key == last then return end
  -- the arrow was the marker's and now it's empty: you cleared it, so leave this marker alone
  if not cur and key == last then dismissed = key end
  if key == dismissed then return end
  dismissed = nil
  if key == last and cur then return end          -- something else took the arrow over since: let it be
  last = key
  if not (ns.ToWorld and ns.ToWorld(map, x, y)) then return end
  local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  ns.Arrow_Set(map, x, y, string.format(L["Map marker (%s)"], info and info.name or "?"))
  local t = ns.Arrow_Target and ns.Arrow_Target()
  if t then t.fromMarker = true end
end
ns.FollowMarkerCheck = Check

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "USER_WAYPOINT_UPDATED")
pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
local function Safe()
  local ok, err = pcall(Check)
  if not ok then ns.followMarkerError = tostring(err) end
end
ev:SetScript("OnEvent", Safe)
-- (an event can arrive before the arrow exists, or be missed: look again now and then)
local acc = 0
ev:SetScript("OnUpdate", function(_, e)
  acc = acc + e
  if acc < 1 then return end
  acc = 0
  Safe()
end)

-- /ut marker: what Untamed sees of the map marker, to find why the arrow isn't on it
function ns.MarkerCommand()
  local P = ns.Print
  P("Follow the map marker: " .. (ns.db.followMarker == false and "off" or "on"))
  local okH, has = pcall(C_Map.HasUserWaypoint)
  P("Game marker: " .. (not okH and ("error " .. tostring(has)) or ns.IsSecret(has) and "secret" or tostring(has)))
  local okP, point = pcall(C_Map.GetUserWaypoint)
  if okP and type(point) == "table" then
    local pos, x, y = point.position
    if pos then if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end end
    local info = point.uiMapID and C_Map.GetMapInfo and C_Map.GetMapInfo(point.uiMapID)
    P(string.format("  on map %s (%s) at %s, %s", tostring(point.uiMapID), info and info.name or "?",
      ns.IsSecret(x) and "secret" or tostring(x), ns.IsSecret(y) and "secret" or tostring(y)))
    local okW, cont, v = pcall(C_Map.GetWorldPosFromMapPos, point.uiMapID, CreateVector2D(x, y))
    if okW and v then
      local wx, wy = v:GetXY()
      P(string.format("  world: continent %s, %.1f, %.1f", tostring(cont), wx, wy))
    else
      P("  world: none")
    end
  else
    P("  no marker read" .. (okP and "" or (": " .. tostring(point))))
  end
  local t = ns.Arrow_Target and ns.Arrow_Target()
  P("Arrow: " .. (t and ((t.label or "?") .. (t.fromMarker and " (the marker)" or t.fromRXP and " (RestedXP)" or "")) or "none"))
  local okU, ua, ub, _, inst = pcall(UnitPosition, "player")
  if okU and type(ua) == "number" and not ns.IsSecret(ua) and not ns.IsSecret(ub) then
    P(string.format("You: continent %s, %.1f, %.1f", tostring(inst), ua, ub))
  end
  if ns.Routes and ns.Routes.Status then
    local st, why = ns.Routes.Status()
    P("Route: " .. tostring(st) .. (why and (" (" .. why .. ")") or ""))
  end
  P("Last marker taken: " .. tostring(last) .. ", left alone: " .. tostring(dismissed))
  if ns.followMarkerError then P("Last error: " .. ns.followMarkerError) end
end
