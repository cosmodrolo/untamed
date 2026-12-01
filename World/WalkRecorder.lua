local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- Walk recorder (2.72.0): the route finder's ground (Shortest Path Forever's terrain) is the outdoor ground only, so
-- inside Ironforge, Undercity, caves and anything else under a roof its line crosses walls (in Ironforge it runs over
-- the mountain above the city). This writes down where you actually walk there, so those walks can be turned into
-- paths later (offline, by Claude, from the saved file).
--   * on by itself while you're indoors and not in a dungeon (setting "walkRecord"); /ut record on records anywhere
--     (an open-air canyon, a city that routes badly), /ut record off stops that, /ut record shows what's kept,
--     /ut record clear forgets it.
--   * kept in UntamedDB.walks (account wide): segments of world positions (UnitPosition, yards, the route finder's own
--     coordinates) with the continent and the map you were on: { inst, map, "x,y;x,y;..." }. A point every 3 yards; a
--     new segment after a jump (hearth, flight, a loading screen) or when recording pauses. At most 40000 points.
---------------------------------------------------------------------------

local STEP, JUMP, MAX_POINTS = 3, 25, 40000
local seg, lastX, lastY, lastInst
local forced = false
local told = {}

local function Store()
  ns.db.walks = ns.db.walks or { v = 1, segs = {}, points = 0 }
  return ns.db.walks
end

local function Recording()
  if forced then return true end
  if ns.db.walkRecord == false then return false end
  if IsInInstance and select(1, IsInInstance()) then return false end
  return IsIndoors and IsIndoors() or false
end

local function Close()
  seg, lastX, lastY, lastInst = nil, nil, nil, nil
end

local function Sample()
  if UnitOnTaxi and UnitOnTaxi("player") then Close() return end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then Close() return end
  if not Recording() then Close() return end
  if not UnitPosition then return end
  local x, y, _, inst = UnitPosition("player")
  if not x or ns.IsSecret(x) or ns.IsSecret(y) then Close() return end
  local w = Store()
  if (w.points or 0) >= MAX_POINTS then return end
  if lastX then
    local d = math.sqrt((x - lastX) ^ 2 + (y - lastY) ^ 2)
    if d < STEP then return end
    if d > JUMP or inst ~= lastInst then Close() end
  end
  if not seg then
    local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or 0
    seg = { inst, map, "" }
    w.segs[#w.segs + 1] = seg
    -- said once a session, not every time a building or inn in a new zone starts a segment
    if map and map ~= 0 and not told.any then
      told.any = true
      local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
      if ns.db.walkRecordQuiet ~= true then
        ns.Print(string.format(L["Recording your walk in %s, so routes here can follow real hallways later."], info and info.name or "?"))
      end
    end
  end
  seg[3] = seg[3] .. (seg[3] == "" and "" or ";") .. string.format("%.0f,%.0f", x, y)
  w.points = (w.points or 0) + 1
  lastX, lastY, lastInst = x, y, inst
end

local acc = 0
local f = CreateFrame("Frame")
f:SetScript("OnUpdate", function(_, e)
  acc = acc + e
  if acc < 0.25 then return end
  acc = 0
  pcall(Sample)
end)
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function() Close() end)

function ns.RecordCommand(arg)
  arg = (arg or ""):lower()
  local w = Store()
  if arg == "on" then
    forced = true
    ns.Print(L["Recording your walk everywhere until you type /ut record off (or reload)."])
  elseif arg == "off" then
    forced = false; Close()
    ns.Print(L["Recording only indoors again."])
  elseif arg == "clear" then
    ns.db.walks = nil; Close()
    ns.Print(L["Recorded walks forgotten."])
  else
    local maps, n = {}, 0
    for _, s in ipairs(w.segs) do
      local _, c = s[3]:gsub(";", "")
      maps[s[2] or 0] = (maps[s[2] or 0] or 0) + c + 1
    end
    for map, c in pairs(maps) do
      local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
      ns.Print(string.format("  %s: %d", info and info.name or tostring(map), c))
      n = n + 1
    end
    ns.Print(string.format(L["Walk recorder: %d points in %d places (%s)."], w.points or 0, n,
      forced and L["recording everywhere"] or (ns.db.walkRecord == false and L["off"] or L["recording indoors"])))
  end
end
