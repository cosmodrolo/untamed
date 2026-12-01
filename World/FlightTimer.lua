local _, ns = ...
local L, C = ns.L, ns.C

---------------------------------------------------------------------------
-- Flight timer: while you're on a flight path, a small bar at the top of the screen says where you're flying and
-- how long is left. How long a flight takes: your own last flight between the same two flight masters when Untamed
-- has timed one, else the sum of its hops (Data/FlightTimes_Forever.lua: InFlight's measured times, by way of
-- Shortest Path Forever). Every flight you finish is timed and kept (UntamedDB.flightTimes), so they get exact.
-- Where you're flying: the flight master's map says which button is which flight master (World/Flights.lua), and
-- the game's TakeTaxiNode is watched (hooksecurefunc: after the game's own call, nothing of it changed).
-- The bar is Untamed's own frame; no Blizzard window is touched. Off: Settings, Map and minimap.
-- Since 2.72.0 its Stop button asks the game to land at the next flight master on the way (TaxiRequestEarlyLanding,
-- the call behind the game's own "Request Stop"; the idea from OneForAll 6.3.0).
---------------------------------------------------------------------------
local flight       -- { from, to, name, start, total (seconds, or nil), timed = true when it's your own time }
local pending      -- the flight master picked, until the game puts you on the taxi

local function Key(a, b) return a .. ":" .. b end

-- the quickest chain of hops between two flight masters, over the ones you know (all of them when that finds none)
local function HopTime(from, to, known)
  local hops = ns.FlightHops
  if not hops then return nil end
  local dist, done = { [from] = 0 }, {}
  for _ = 1, 80 do
    local best, bestD
    for id, d in pairs(dist) do if not done[id] and (not bestD or d < bestD) then best, bestD = id, d end end
    if not best then return nil end
    if best == to then return bestD end
    done[best] = true
    for key, s in pairs(hops) do
      local a, b = key:match("^(%d+):(%d+)$")
      a, b = tonumber(a), tonumber(b)
      if a == best and (not known or known[b] or b == to) then
        local nd = bestD + s
        if not dist[b] or nd < dist[b] then dist[b] = nd end
      end
    end
  end
  return nil
end

local function Duration(from, to)
  local timed = UntamedDB and UntamedDB.flightTimes and UntamedDB.flightTimes[Key(from, to)]
  if timed then return timed, true end
  local known = ns.cdb and ns.cdb.flights
  local t = (known and next(known) and HopTime(from, to, known)) or HopTime(from, to)
  -- (each landing and take-off between hops adds a little)
  return t and math.floor(t + 0.5), false
end

local function NodeName(id)
  local n = ns.FlightNodes and ns.FlightNodes[id]
  return n and (n[4]:gsub(",.*$", "")) or "?"
end

local function Clock(s)
  s = math.max(0, math.floor(s + 0.5))
  return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local bar
local Show
local function Build()
  bar = CreateFrame("Frame", "UntamedFlightTimer", UIParent)
  bar:SetSize(330, 30)
  bar:SetPoint("TOP", 0, -150)
  bar:SetFrameStrata("MEDIUM")
  if ns.Skin and ns.Theme then ns.Skin(bar, ns.Theme.deep, 0.85, ns.Theme.line, 0.8) end
  bar.fill = bar:CreateTexture(nil, "ARTWORK")
  bar.fill:SetPoint("BOTTOMLEFT", 2, 2)
  bar.fill:SetHeight(3)
  local a = ns.Theme and ns.Theme.accent or { 1, 0.8, 0.2 }
  bar.fill:SetColorTexture(a[1], a[2], a[3], 0.9)
  bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  bar.text:SetPoint("LEFT", 10, 1)
  bar.text:SetJustifyH("LEFT")
  bar.text:SetWordWrap(false)
  bar.stop = ns.MakeButton(bar, L["Stop"], 46, function()
    if not (flight and TaxiRequestEarlyLanding) then return end
    TaxiRequestEarlyLanding()
    flight.stopping = true
    if ns.FlightTimerSave then ns.FlightTimerSave() end
    Show()
  end)
  bar.stop:SetPoint("RIGHT", -4, 0)
  if bar.stop.SetHeight then bar.stop:SetHeight(22) end
  bar.stop:SetScript("OnEnter", function(self) if ns.ShowTooltip then ns.ShowTooltip(self, { L["Request stop"], L["Land at the next flight master on the way."] }) end end)
  bar.stop:SetScript("OnLeave", function() GameTooltip:Hide() end)
  bar.time = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  bar.time:SetPoint("RIGHT", bar.stop, "LEFT", -8, 1)
  bar.text:SetPoint("RIGHT", bar.time, "LEFT", -6, 0)
  bar:Hide()
end

Show = function()
  if ns.db and ns.db.flightTimer == false then if bar then bar:Hide() end return end
  if not bar then Build() end
  local elapsed = GetTime() - flight.start
  bar.text:SetText(string.format(L["Flying to %s"], flight.name))
  bar.stop:SetShown(TaxiRequestEarlyLanding ~= nil and not flight.stopping)
  if flight.stopping then
    bar.text:SetText(L["Landing at the next flight master"])
    bar.time:SetText("")
    bar.fill:Hide()
    bar:Show()
    return
  end
  if flight.total and flight.total > 0 then
    local left = flight.total - elapsed
    bar.time:SetText(left > 0 and Clock(left) or (C.GREY .. L["landing"] .. "|r"))
    bar.fill:SetWidth(math.max(1, (bar:GetWidth() - 4) * math.min(1, elapsed / flight.total)))
    bar.fill:Show()
  else
    bar.time:SetText(C.GREY .. Clock(elapsed) .. "|r")
    bar.fill:Hide()
  end
  bar:Show()
end

-- The flight is kept in the character's saved data (2.74.3), so a /reload or a relog in the air picks it up again:
-- ns.cdb.flightNow = { from, to, name, total, timed, stopping, began = server time it took off }
local function ServerNow() return GetServerTime and GetServerTime() or nil end
local function Save()
  if not ns.cdb then return end
  local f, now = flight, ServerNow()
  if not (f and now) then ns.cdb.flightNow = nil return end
  ns.cdb.flightNow = { from = f.from, to = f.to, name = f.name, total = f.total, timed = f.timed, stopping = f.stopping,
    began = math.floor(now - (GetTime() - f.start) + 0.5) }
end
ns.FlightTimerSave = Save

local function Resume()
  local saved, now = ns.cdb and ns.cdb.flightNow, ServerNow()
  if type(saved) ~= "table" or not (now and saved.began) then return end
  local ago = now - saved.began
  -- a saved flight longer ago than it could last is a stale one (logged out on the ground, the game crashed...)
  if ago < 0 or ago > math.max((saved.total or 0) + 120, 60 * 60) then return end
  return { from = saved.from, to = saved.to, name = saved.name or L["your flight's end"], total = saved.total,
    timed = saved.timed, stopping = saved.stopping, start = GetTime() - ago }
end

local function Start()
  local p = pending
  pending = nil
  if not (p and p.to) then
    flight = Resume() or { name = L["your flight's end"], start = GetTime() }
    Save()
    return
  end
  local total, timed
  if p.from then total, timed = Duration(p.from, p.to) end
  flight = { from = p.from, to = p.to, name = NodeName(p.to), start = GetTime(), total = total, timed = timed }
  Save()
end

-- landed: a whole flight to the flight master it was for is kept as that flight's time
local function Land()
  local f = flight
  flight = nil
  if ns.cdb then ns.cdb.flightNow = nil end
  if bar then bar:Hide() end
  if not (f and f.from and f.to) then return end
  local took = GetTime() - f.start
  if took < 10 then return end
  local node = ns.FlightNodes and ns.FlightNodes[f.to]
  local x, y, _, map
  if UnitPosition then x, y, _, map = UnitPosition("player") end
  if node and x and not ns.IsSecret(x) and not ns.IsSecret(map) and map == node[1]
    and (x - node[2]) ^ 2 + (y - node[3]) ^ 2 < 300 * 300 then
    UntamedDB.flightTimes = UntamedDB.flightTimes or {}
    UntamedDB.flightTimes[Key(f.from, f.to)] = math.floor(took + 0.5)
  end
end

if hooksecurefunc and _G.TakeTaxiNode then
  hooksecurefunc("TakeTaxiNode", function(slot)
    pending = { from = ns.taxiHere, to = ns.taxiSlots and ns.taxiSlots[slot], at = GetTime() }
  end)
end

local onTaxi, tick = false, 0
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, e)
  tick = tick + e
  if tick < 0.2 then return end
  tick = 0
  local now = UnitOnTaxi and UnitOnTaxi("player") and true or false
  if now and not onTaxi then Start() elseif onTaxi and not now then Land() end
  onTaxi = now
  if flight then Show() end
  -- a pick that never took off (closed the map, combat) is forgotten after a while
  if pending and GetTime() - pending.at > 20 then pending = nil end
end)

-- for /ut and tests
ns.FlightTimerDuration = Duration
ns.FlightTimerState = function() return flight, bar end
