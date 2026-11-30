local _, ns = ...

---------------------------------------------------------------------------
-- Flight points: which ones this character has, read whenever a flight master's map is open.
-- Routes (the Untamed_Routes module) plan trips with them. Nothing is changed in Blizzard's flight map: this
-- reads the list the game shows, after the game's own event.
--  * ns.cdb.flights[nodeID] = true      a point you can fly to or from
--  * ns.cdb.flightsSeen[nodeID] = true  a point the game has listed at all (so its continent has been read)
-- A point is yours when the flight master's list marks it as where you are or as reachable. One the list marks
-- distant is either not learned, or learned but not linked to this flight master, so a known point is never
-- taken away again.
---------------------------------------------------------------------------
local function Scan()
  local cdb = ns.cdb
  if not cdb or not (C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and GetTaxiMapID and NumTaxiNodes and TaxiNodeGetType) then return end
  local ui = GetTaxiMapID()
  if not ui or ns.IsSecret(ui) then return end
  local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, ui)
  if not ok or type(nodes) ~= "table" then return end
  cdb.flights, cdb.flightsSeen = cdb.flights or {}, cdb.flightsSeen or {}
  local count = NumTaxiNodes() or 0
  local learned = 0
  -- (for the flight timer: which flight master each button of this map is, and where you stand)
  ns.taxiSlots, ns.taxiHere = {}, nil
  for _, node in ipairs(nodes) do
    local id, slot = node.nodeID, node.slotIndex
    if type(id) == "number" and type(slot) == "number" and slot >= 1 and slot <= count then
      cdb.flightsSeen[id] = true
      ns.taxiSlots[slot] = id
      local kind = TaxiNodeGetType(slot)
      if kind == "CURRENT" then ns.taxiHere = id end
      if kind == "CURRENT" or kind == "REACHABLE" then
        if not cdb.flights[id] then learned = learned + 1 end
        cdb.flights[id] = true
      end
    end
  end
  if learned > 0 then ns.Fire("FLIGHTS_CHANGED") end
end

local f = CreateFrame("Frame")
f:RegisterEvent("TAXIMAP_OPENED")
f:SetScript("OnEvent", function()
  -- a moment later, outside the game's own handling of the event
  if C_Timer and C_Timer.After then C_Timer.After(0.2, function() pcall(Scan) end) else pcall(Scan) end
end)
