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

-- When RestedXP's arrow is hidden (a "Travel to Winterspring" step has no spot to point at): the first spot in
-- the guide's next few steps, so the arrow (and its route) already heads there.
local function Ahead()
  local R = _G.RXP
  local guide = type(R) == "table" and R.currentGuide
  if type(guide) ~= "table" or type(guide.steps) ~= "table" then return nil end
  local first
  local frame = R.RXPFrame
  if type(frame) == "table" and type(frame.activeSteps) == "table" then
    for _, st in pairs(frame.activeSteps) do
      if type(st) == "table" and st.index and (not first or st.index < first) then first = st.index end
    end
  end
  if not first and R.GetGuideProgress then
    local ok, n = pcall(R.GetGuideProgress)
    if ok then first = tonumber(n) end
  end
  if not first then return nil end
  for i = first, math.min(#guide.steps, first + 8) do
    local st = guide.steps[i]
    if type(st) == "table" and not st.completed and not st.skip and type(st.elements) == "table" then
      for _, el in ipairs(st.elements) do
        if type(el) == "table" and el.arrow and not el.completed and not el.skip and tonumber(el.zone) and tonumber(el.x) and tonumber(el.y) then
          return el, i > first
        end
      end
    end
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
  local label = Clean(el.title) or (step and (Clean(step.arrowtext) or Clean(step.title))) or Clean(el.text)
  if label and #label > 60 then label = label:sub(1, 57) .. "..." end
  if not label and not ahead and af.text and af.text.GetText then label = Clean(af.text:GetText()) end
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
