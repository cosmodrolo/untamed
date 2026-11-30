local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- The dungeon tracker's window (World/RunTracker.lua has the numbers): shows while you're in a dungeon or raid.
--   top:     the dungeon, its clock, and your best time there (or how far ahead or behind your best you are)
--   middle:  each boss in order: crossed off with the moment it died and the gap to your best run's split;
--            a green arrow when it drops an upgrade for you, a star for your wishlist, "!" when a quest in your log
--            needs it (hover a boss to see which)
--   bottom:  mobs, XP (or gold at your level cap), deaths, and the dungeons you've entered this hour
-- Our own frame on UIParent (gamepad safe). Drag it to move; "-" folds it to one line, "x" hides it until the next
-- dungeon (/ut runs brings it back).
---------------------------------------------------------------------------

local RT = ns.RunTracker
local GOLD, MUTED, WHITE, GREEN, RED = "|cffffd140", "|cff8f8f99", "|cffffffff", "|cff40ff60", "|cffff6060"
local W, ROW = 240, 15

local win, rows = nil, {}
local hidden = false   -- closed by you until the next dungeon

local function Text(parent, size, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  local file = fs:GetFont()
  fs:SetFont(file or STANDARD_TEXT_FONT, size or 11, "")
  fs:SetShadowColor(0, 0, 0, 1); fs:SetShadowOffset(1, -1)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

local function Diff(d)
  if not d then return "" end
  local sign = d <= 0 and "-" or "+"
  return (d <= 0 and GREEN or RED) .. sign .. RT.Clock(math.abs(d)) .. "|r"
end

local function Build()
  win = CreateFrame("Frame", "UntamedRunTracker", UIParent)
  win:SetSize(W, 60)
  win:SetFrameStrata("MEDIUM")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  ns.Skin(win, ns.Theme.window, 0.9, ns.Theme.line, 0.9)
  local p = ns.db.runTrackerPos
  if p then win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2]) else win:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -260) end
  win:SetScript("OnDragStart", function(self) self:StartMoving() end)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    ns.db.runTrackerPos = { self:GetLeft(), self:GetTop() }
    self:ClearAllPoints(); self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", ns.db.runTrackerPos[1], ns.db.runTrackerPos[2])
  end)
  local bar = win:CreateTexture(nil, "BORDER")
  bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT"); bar:SetHeight(2)
  bar:SetColorTexture(ns.Theme.accent[1], ns.Theme.accent[2], ns.Theme.accent[3], 0.9)
  win.name = Text(win, 12); win.name:SetPoint("TOPLEFT", 8, -6); win.name:SetPoint("RIGHT", win, "RIGHT", -96, 0)
  win.clock = Text(win, 13, "RIGHT"); win.clock:SetPoint("TOPRIGHT", -38, -5)
  win.best = Text(win, 10); win.best:SetPoint("TOPLEFT", 8, -21); win.best:SetPoint("RIGHT", win, "RIGHT", -8, 0)
  local function Btn(text, x, fn, tip)
    local b = CreateFrame("Button", nil, win)
    b:SetSize(14, 14); b:SetPoint("TOPRIGHT", x, -4)
    b.t = Text(b, 11, "CENTER"); b.t:SetPoint("CENTER"); b.t:SetText(MUTED .. text .. "|r")
    b:SetScript("OnClick", fn)
    b:SetScript("OnEnter", function(self) ns.ShowTooltip(self, tip) end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  Btn("x", -4, function() hidden = true; win:Hide() end, { L["Hide"], L["Until the next dungeon. /ut runs brings it back."] })
  win.fold = Btn("-", -20, function() ns.db.runTrackerFolded = not ns.db.runTrackerFolded; RT.Paint() end, { L["Fold"], L["Just the dungeon and its clock, or everything."] })
  win.stats = Text(win, 10); win.stats:SetWordWrap(true)
  win.hour = Text(win, 10)
end

local function Row(i)
  local r = rows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, win)
  r:SetSize(W - 12, ROW)
  r:EnableMouse(true)
  r.num = Text(r, 10, "CENTER"); r.num:SetPoint("LEFT", 0, 0); r.num:SetWidth(16)
  r.name = Text(r, 11); r.name:SetPoint("LEFT", 18, 0); r.name:SetPoint("RIGHT", r, "RIGHT", -86, 0)
  r.marks = Text(r, 11, "RIGHT"); r.marks:SetPoint("RIGHT", r, "RIGHT", -86, 0)
  r.time = Text(r, 10, "RIGHT"); r.time:SetPoint("RIGHT", -40, 0); r.time:SetWidth(44)
  r.diff = Text(r, 10, "RIGHT"); r.diff:SetPoint("RIGHT", 0, 0); r.diff:SetWidth(40)
  r:SetScript("OnEnter", function(self) if self.tip then ns.ShowTooltip(self, self.tip) end end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = r
  return r
end

function RT.Paint()
  if not win then return end
  local run = RT.current
  if not run or hidden or ns.db.runTracker == false then win:Hide() return end
  win:Show()
  local s = ns.cdb
  local key = run.wing or run.name
  local best = s.runBest and s.runBest[key]
  local secs = RT.Elapsed(run)
  win.name:SetText(GOLD .. key .. "|r")
  win.clock:SetText((run.t1 and GREEN or WHITE) .. RT.Clock(secs) .. "|r")
  -- the latest boss against your best run's split there: ahead or behind
  local pace
  if best and best.splits then
    local last = run.order[#run.order]
    if last and best.splits[last] then pace = run.kills[last] - best.splits[last] end
  end
  win.best:SetText(best and (MUTED .. L["best"] .. " " .. RT.Clock(best.time) .. "|r" .. (pace and ("   " .. (pace <= 0 and L["ahead"] or L["behind"]) .. " " .. Diff(pace)) or ""))
    or (MUTED .. L["first run here"] .. "|r"))
  local folded = ns.db.runTrackerFolded
  win.fold.t:SetText(MUTED .. (folded and "+" or "-") .. "|r")
  local y = -36
  local n = 0
  if not folded then
    local list = RT.Bosses(run)
    local shown = {}
    local function Add(boss, i)
      n = n + 1
      local r = Row(n)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, y)
      local t = run.kills[boss]
      r.num:SetText(t and (GREEN .. "x|r") or (MUTED .. (i or "?") .. "|r"))
      r.name:SetText((t and MUTED or WHITE) .. boss .. "|r")
      local up, wish, quest = RT.BossMarks(run, boss)
      local m = ""
      if quest then m = m .. GOLD .. "!|r " end
      if wish then m = m .. "|cffffe060*|r " end
      if up then m = m .. GREEN .. "^|r" end
      r.marks:SetText(t and "" or m)
      r.time:SetText(t and (WHITE .. RT.Clock(t) .. "|r") or "")
      r.diff:SetText(t and best and best.splits and best.splits[boss] and Diff(t - best.splits[boss]) or "")
      local tip = { boss }
      if t then tip[#tip + 1] = string.format(L["Died at %s."], RT.Clock(t)) end
      if best and best.splits and best.splits[boss] then tip[#tip + 1] = string.format(L["Your best run: %s."], RT.Clock(best.splits[boss])) end
      if up then tip[#tip + 1] = GREEN .. string.format(L["Drops an upgrade for you: %s"], ns.ItemName and ns.ItemName(up) or up) .. "|r" end
      if wish then tip[#tip + 1] = string.format(L["Drops %s from your wishlist."], ns.ItemName and ns.ItemName(wish) or wish) end
      if quest then tip[#tip + 1] = GOLD .. string.format(L["Needed for %s."], quest) .. "|r" end
      r.tip = tip
      r:Show()
      y = y - ROW
      shown[boss] = true
    end
    for i, b in ipairs(list) do Add(b, i) end
    -- bosses the game named that aren't on the list (an extra fight)
    for _, b in ipairs(run.order) do if not shown[b] then Add(b, nil) end end
    if #list == 0 and #run.order == 0 then
      n = n + 1
      local r = Row(n)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, y)
      r.num:SetText(""); r.name:SetText(MUTED .. L["Bosses show as they die."] .. "|r"); r.marks:SetText(""); r.time:SetText(""); r.diff:SetText(""); r.tip = nil
      r:Show()
      y = y - ROW
    end
    y = y - 4
    local level, cap = UnitLevel("player"), (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
    local bits = { L["mobs"] .. " " .. WHITE .. run.mobs .. "|r" }
    if (run.xp or 0) > 0 or level < cap then bits[#bits + 1] = L["XP"] .. " " .. WHITE .. (ns.Meter and ns.Meter.Num and ns.Meter.Num(run.xp) or run.xp) .. "|r" end
    if (run.gold or 0) > 0 then bits[#bits + 1] = (ns.Money and ns.Money(run.gold) or (math.floor(run.gold / 10000) .. "g")) end
    if run.deaths > 0 then bits[#bits + 1] = RED .. string.format(L["%d deaths"], run.deaths) .. "|r" end
    if #run.loot > 0 then bits[#bits + 1] = string.format(L["%d items"], #run.loot) end
    win.stats:ClearAllPoints(); win.stats:SetPoint("TOPLEFT", 8, y); win.stats:SetWidth(W - 16)
    win.stats:SetText(MUTED .. table.concat(bits, "  ·  ") .. "|r")
    win.stats:Show()
    y = y - 14
    local count, free = RT.HourCount()
    win.hour:ClearAllPoints(); win.hour:SetPoint("TOPLEFT", 8, y)
    win.hour:SetText(MUTED .. string.format(L["Dungeons this hour: %d of 5"], count) .. (free and (" " .. RED .. string.format(L["(next in %s)"], RT.Clock(free)) .. "|r") or "") .. "|r")
    win.hour:Show()
    y = y - 14
  else
    win.stats:Hide(); win.hour:Hide()
  end
  for i = n + 1, #rows do rows[i]:Hide() end
  win:SetHeight(-y + 6)
end

-- the clock ticks once a second while the window shows an open run
local acc = 0
local tick = CreateFrame("Frame")
tick:SetScript("OnUpdate", function(_, e)
  acc = acc + e
  if acc < 1 then return end
  acc = 0
  if win and win:IsShown() and RT.current and not RT.current.t1 then
    local secs = RT.Elapsed(RT.current)
    win.clock:SetText(WHITE .. RT.Clock(secs) .. "|r")
  end
end)

ns.On("LOGIN", function()
  Build()
  C_Timer.After(2, function() pcall(RT.Place) end)
end)
-- a new dungeon shows the window again
local seen
local function OnPlace()
  local run = RT.current
  if run and run ~= seen then hidden = false end
  seen = run
end
local oldPlace = RT.Place
RT.Place = function() oldPlace(); OnPlace(); RT.Paint() end

-- /ut runs: show or hide the window (in a dungeon), else open the runs page
function ns.RunsCommand(arg)
  if arg == "reset" then ns.db.runTrackerPos = nil; if win then win:ClearAllPoints(); win:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -260) end return end
  if RT.current then
    hidden = not hidden
    RT.Paint()
  elseif ns.UI_Show then ns.UI_Show("runs") end
end
