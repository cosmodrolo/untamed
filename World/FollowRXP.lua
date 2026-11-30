local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- RestedXP's destination on Untamed's arrow (setting "followRXP", on until switched off). When RestedXP shows no
-- arrow (a "Travel to <zone>" step), the arrow already heads for the first spot of the guide's next steps.
-- While a RestedXP guide shows its arrow, Untamed's arrow points at the same spot and plans a route there (on foot,
-- flights, boats, the Hearthstone), and moves on when RestedXP's step does. Read only: RestedXP's arrow frame
-- (RXPG_ARROW) keeps its target in .element: zone (the map), x and y (0 to 100) and its title.
-- Something you send the arrow to yourself (a beast, a search, a trainer) comes first: RestedXP takes the arrow back
-- once you clear it (right-click the arrow) or reach it.
---------------------------------------------------------------------------

local following       -- the RestedXP element the arrow is on
local lastKey
local dismissed       -- a spot you cleared the arrow from: not taken again until RestedXP moves on

local function On() return ns.db and ns.db.followRXP ~= false end

-- RestedXP's text without its colour tokens ("RXP_FRIENDLY_Thrall_" and |c codes)
local function Clean(s)
  if type(s) ~= "string" then return nil end
  s = s:gsub("RXP_%u+_", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
  s = s:match("^[^\n]*") or s
  s = s:gsub("^%s+", ""):gsub("%s+$", "")
  return s ~= "" and s or nil
end

-- Where a creature RestedXP names stands ("Kill Shardtooth Bears"): Untamed's own creature data, one spot per kind.
-- The spot on the step's zone if it gives one, else the nearest one (on your continent) or any.
local byName
local function CreatureSpot(names, map)
  local db = ns.SearchDB and ns.SearchDB()
  if not (db and db.N) then return nil end
  if not byName then
    byName = {}
    for _, n in pairs(db.N) do
      if type(n[1]) == "string" and n[5] and n[5] ~= 0 and n[6] and (n[10] == nil or n[10] == "") then
        local k = n[1]:lower()
        local list = byName[k]
        if not list then list = {}; byName[k] = list end
        list[#list + 1] = n
      end
    end
  end
  local pc, pe, pn
  if ns.PlayerWorld then pc, pe, pn = ns.PlayerWorld() end
  local best, bestD, bestName
  for _, name in ipairs(names) do
    local list
    local id = tonumber(name)
    if id then list = { db.N[id] }   -- (RestedXP may list a creature by its number)
    elseif type(name) == "string" then list = byName[Clean(name) and Clean(name):lower() or ""] end
    if list then
      for _, n in ipairs(list) do
        if not (n[5] and n[5] ~= 0 and n[6]) then break end
        local d = (pc and ns.DistTo and ns.DistTo(n[5], n[6], n[7], pc, pe, pn)) or 1e9
        if map and n[5] == map then d = d - 1e8 end   -- the step's own zone first
        if not best or d < bestD then best, bestD, bestName = n, d, n[1] end
      end
    end
  end
  if best then return best[5], best[6], best[7], bestName end
end

local function Steps(R, guide)
  local idx = {}
  local frame = R.RXPFrame
  if type(frame) == "table" and type(frame.activeSteps) == "table" then
    for _, st in pairs(frame.activeSteps) do
      if type(st) == "table" and st.index then idx[#idx + 1] = st.index end
    end
  end
  if #idx == 0 and R.GetGuideProgress then
    local ok, n = pcall(R.GetGuideProgress)
    if ok and tonumber(n) then idx[1] = tonumber(n) end
  end
  table.sort(idx)
  return idx
end

-- What a set of steps points at, in this order: a spot of theirs; the creatures they name (the nearest, on their zone
-- first; RestedXP's "Talk to Mux Manascrambler" and "Kill Shardtooth Bears"); the zone they send you to (its middle).
-- Where a quest's giver stands (Untamed's quest data knows the giver of the quests it lists): for "Accept ..." lines,
-- and as a last try for "Turn in ..." (many quests go back to the one who gave them).
local function QuestGiverSpot(ids)
  local db = ns.SearchDB and ns.SearchDB()
  if not (db and db.Q and db.N) then return nil end
  for _, id in ipairs(ids) do
    local q = db.Q[id]
    local n = q and q[3] and q[3] ~= 0 and db.N[q[3]]
    if n and n[5] and n[5] ~= 0 and n[6] and (n[10] == nil or n[10] == "") then return n[5], n[6], n[7], n[1] end
  end
end

local function Resolve(guide, indices)
  local zone, mobs, accepts, turnins = nil, {}, {}, {}
  for _, i in ipairs(indices) do
    local st = guide.steps[i]
    if type(st) == "table" and not st.completed and not st.skip and type(st.elements) == "table" then
      for _, el in ipairs(st.elements) do
        if type(el) == "table" and not el.completed and not el.skip then
          if el.arrow and tonumber(el.zone) and tonumber(el.x) and tonumber(el.y) then return el end
          if tonumber(el.map) and not zone then zone = tonumber(el.map) end
          local qid = tonumber(el.questId)
          if qid and el.tag == "accept" then accepts[#accepts + 1] = qid
          elseif qid and el.tag == "turnin" then turnins[#turnins + 1] = qid end
          -- (not ipairs over { el.mobs, el.unitlist, el.targets }: a nil first field ends ipairs right there)
          for _, field in ipairs({ "mobs", "unitlist", "targets" }) do
            local list = el[field]
            if type(list) == "table" then for _, m in ipairs(list) do mobs[#mobs + 1] = m end end
          end
        end
      end
    end
  end
  if #mobs > 0 then
    local map, x, y, name = CreatureSpot(mobs, zone)
    if map then return { zone = map, x = x, y = y, title = name } end
  end
  for _, ids in ipairs({ accepts, turnins }) do
    local map, x, y, name = QuestGiverSpot(ids)
    if map then return { zone = map, x = x, y = y, title = name } end
  end
  if zone then
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(zone)
    return { zone = zone, x = 50, y = 50, title = info and info.name or nil }
  end
end

-- When RestedXP's arrow is hidden: what the steps you're on point at (Resolve); if they give nothing at all (a
-- "Travel to Gadgetzan" step: RestedXP keeps a town as a name, not a place), the next steps one by one, the same way,
-- the first that gives a place. Before 2.71.3 the next steps counted only with a spot of their own, so "Talk to Mux
-- Manascrambler" (in Gadgetzan) was passed over for a spot two steps on, in Burning Steppes.
local function Ahead()
  local R = _G.RXP
  local guide = type(R) == "table" and R.currentGuide
  if type(guide) ~= "table" or type(guide.steps) ~= "table" then return nil end
  local active = Steps(R, guide)
  if #active == 0 then return nil end
  local hit = Resolve(guide, active)
  if hit then return hit, false end
  local last = active[#active]
  for i = last + 1, last + 8 do
    hit = Resolve(guide, { i })
    if hit then return hit, true end
  end
end

local function RXPTarget()
  local af = _G.RXPG_ARROW
  if type(af) ~= "table" or not af.IsShown then return nil end
  local ok, shown = pcall(af.IsShown, af)
  local el, ahead
  if ok and shown then el = af.element else el, ahead = Ahead() end
  if type(el) ~= "table" then return nil end
  local zone, x, y = tonumber(el.zone), tonumber(el.x), tonumber(el.y)
  if not (zone and x and y) then return nil end
  local step = type(el.step) == "table" and el.step or nil
  -- a label needs a letter in it: RestedXP gives some spots the title "~" (2.72.0)
  local function Word(t) t = Clean(t); return t and t:find("%a") and t or nil end
  local label = Word(el.title) or (step and (Word(step.arrowtext) or Word(step.title))) or Word(el.text)
  if not label then
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(zone)
    label = info and info.name or nil
  end
  if label and #label > 60 then label = label:sub(1, 57) .. "..." end
  if not label and not ahead and af.text and af.text.GetText then label = Word(af.text:GetText()) end
  if ahead then label = L["ahead:"] .. " " .. (label or L["next step"]) end
  return el, zone, x, y, label
end
ns.RXPTarget = RXPTarget

local function Mine(t) return t and t.fromRXP end

local function Tick()
  if not On() then
    if Mine(ns.Arrow_Target and ns.Arrow_Target()) then ns.Arrow_Clear() end
    following, lastKey = nil, nil
    return
  end
  local cur = ns.Arrow_Target and ns.Arrow_Target()
  local el, zone, x, y, label = RXPTarget()
  if not el then
    if Mine(cur) then ns.Arrow_Clear() end
    following, lastKey = nil, nil
    return
  end
  -- your own destination comes first
  if cur and not Mine(cur) then return end
  local key = zone .. ":" .. math.floor(x * 10) .. ":" .. math.floor(y * 10)
  if cur and Mine(cur) and key == lastKey then return end
  -- the arrow was ours on this spot and now it's gone: you cleared it
  if not cur and key == lastKey then dismissed = key end
  if key == dismissed then return end
  dismissed = nil
  following, lastKey = el, key
  if not ns.ToWorld(zone, x, y) then return end   -- (a place the map can't place: nothing to point at)
  ns.Arrow_Set(zone, x, y, "|cff4de6ffRestedXP:|r " .. (label or L["next step"]))
  local t = ns.Arrow_Target and ns.Arrow_Target()
  if t then t.fromRXP = true end
end

local driver = CreateFrame("Frame")
local acc = 0
driver:SetScript("OnUpdate", function(_, e)
  acc = acc + e
  if acc < 0.5 then return end
  acc = 0
  if not ns.db then return end
  local ok, err = pcall(Tick)
  if not ok then ns.followRXPError = tostring(err) end
end)

-- /ut rxp: on or off
function ns.FollowRXPCommand()
  ns.db.followRXP = ns.db.followRXP == false
  ns.Print(ns.db.followRXP and L["The arrow follows RestedXP's destination."] or L["The arrow no longer follows RestedXP."])
  lastKey = nil
  if ns.UI_Refresh then ns.UI_Refresh() end
end
