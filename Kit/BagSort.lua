local _, FLT = ...; FLT = FLT.Kit; if not FLT then return end

-- Sort bags on open (Quality of Life > Interface, "autoSort", user 29.11.): the moment your bags open, the game's own
-- "Clean Up Bags" (C_Container.SortBags, what Blizzard's bag menu calls on the controller) tidies them. The game's own
-- "Ignore this bag" choices on each bag are kept. Nothing of Blizzard's bags is touched: a frame of our own looks every
-- 0.25 s whether a bag is open (IsAnyBagOpen only reads), and the sort is a request to the server.
-- Not in combat, not while an item is on the cursor, and at most once every 5 seconds (closing and reopening at once
-- does not sort again). Holding Shift as the bags open skips it, like the other automations.

local QoL = FLT.QoL
if not QoL then return end

local wasOpen, lastSort = false, -100
local function BagsOpen()
  if type(IsAnyBagOpen) == "function" then
    local ok, open = pcall(IsAnyBagOpen)
    if ok then return open and true or false end
  end
  local f = _G.ContainerFrameCombinedBags
  if type(f) == "table" and f.IsShown and f:IsShown() then return true end
  local one = _G.ContainerFrame1
  return type(one) == "table" and one.IsShown and one:IsShown() or false
end

local function Sort()
  if not (C_Container and C_Container.SortBags) then return end
  if InCombatLockdown and InCombatLockdown() then return end
  if IsShiftKeyDown and IsShiftKeyDown() then return end
  if GetCursorInfo and GetCursorInfo() then return end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return end
  local now = GetTime()
  if now - lastSort < 5 then return end
  lastSort = now
  pcall(C_Container.SortBags)
end
QoL.SortBagsNow = Sort

local driver = CreateFrame("Frame")
local tick = 0
driver:SetScript("OnUpdate", function(_, e)
  tick = tick + e
  if tick < 0.25 then return end
  tick = 0
  local open = BagsOpen()
  if open and not wasOpen and QoL.Get("autoSort") then Sort() end
  wasOpen = open
end)
