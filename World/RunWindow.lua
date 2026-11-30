local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- The dungeon tracker's window (World/RunTracker.lua has the numbers), shown while you're in a dungeon or raid:
--   * the dungeon's own loading screen picture behind it, dimmed;
--   * the dungeon, its clock, your best time there and how far ahead or behind your best run you are;
--   * a portrait per boss, in order (rare ones smaller, in a row of their own): a tick and the time it died once it
--     is dead; a green arrow when it drops an upgrade for you, a star for your wishlist, "!" when a quest in your log
--     needs it. Hover one: when it died against your best, the exact upgrades (how much better than what you wear),
--     wishlist items, the quest, and the rest of its loot;
--   * mobs, XP (or gold), deaths, items, and the dungeons you've entered this hour.
-- Our own frame on UIParent (gamepad safe). Drag to move; "-" folds it; "x" hides it until the next dungeon.
---------------------------------------------------------------------------

local RT = ns.RunTracker
local GOLD, MUTED, WHITE, GREEN, RED = "|cffffd140", "|cff9a9aa8", "|cffffffff", "|cff40ff60", "|cffff6060"
local W, SIZE, GAP, RARE = 236, 32, 6, 24
local MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

local win
local faces = {}
local hidden = false

local function Text(parent, size, justify, font)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  local file = fs:GetFont()
  fs:SetFont(file or STANDARD_TEXT_FONT, size or 11, "")
  fs:SetShadowColor(0, 0, 0, 1); fs:SetShadowOffset(1, -1)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

local function Diff(d)
  if not d then return "" end
  return (d <= 0 and (GREEN .. "-") or (RED .. "+")) .. RT.Clock(math.abs(d)) .. "|r"
end

local function Portrait(tex, boss)
  local display = boss and boss[3]
  if type(display) == "number" and display > 0 and SetPortraitTextureFromCreatureDisplayID then
    if pcall(SetPortraitTextureFromCreatureDisplayID, tex, display) then
      local t = tex:GetTexture()
      if t and t ~= 0 and t ~= "" then tex:SetTexCoord(0.05, 0.95, 0.05, 0.95) return end
    end
  end
  tex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
  tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

---------------------------------------------------------------------------
-- the boss's tooltip
---------------------------------------------------------------------------
local function ItemLine(id, extra)
  local icon = ns.ItemIcon and ns.ItemIcon(id)
  local name = ns.ItemName and ns.ItemName(id) or ("item " .. id)
  return (icon and ("|T" .. icon .. ":16:16:0:0:64:64:5:59:5:59|t ") or "") .. (ns.QualityColor and ns.QualityColor(id) or WHITE) .. name .. "|r" .. (extra or "")
end

local function ShowTip(face)
  local run, boss = RT.current, face.boss
  if not (run and boss) then return end
  GameTooltip:SetOwner(face, "ANCHOR_RIGHT")
  GameTooltip:AddLine(boss[1] .. (boss[4] and (MUTED .. "  (" .. L["rare"] .. ")|r") or ""), 1, 0.82, 0)
  local key = run.wing or run.name
  local best = ns.cdb.runBest and ns.cdb.runBest[key]
  local t = run.kills[boss[1]]
  local b = best and best.splits and best.splits[boss[1]]
  if t then
    GameTooltip:AddLine(string.format(L["Died at %s"], RT.Clock(t)) .. (b and ("   " .. MUTED .. L["best"] .. " " .. RT.Clock(b) .. "|r  " .. Diff(t - b)) or ""), 1, 1, 1)
  elseif b then
    GameTooltip:AddLine(MUTED .. string.format(L["Your best run: %s"], RT.Clock(b)) .. "|r", 1, 1, 1)
  end
  local up, wish = RT.BossLoot(boss)
  local shown = {}
  if #up > 0 then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["Upgrades for you"], 0.25, 1, 0.38)
    for _, u in ipairs(up) do
      shown[u.id] = true
      GameTooltip:AddLine(ItemLine(u.id, GREEN .. "  +" .. u.gain .. "|r" .. (u.slot and (MUTED .. " " .. (L[u.slot] or u.slot) .. "|r") or "")))
    end
  end
  if #wish > 0 then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["On your wishlist"], 1, 0.88, 0.38)
    for _, id in ipairs(wish) do shown[id] = true; GameTooltip:AddLine(ItemLine(id)) end
  end
  local quest = RT.BossQuest(boss[1])
  if quest then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(string.format(L["Needed for: %s"], quest), 1, 0.82, 0)
  end
  local rest = {}
  for _, id in ipairs(boss.loot or {}) do if not shown[id] then rest[#rest + 1] = id end end
  if #rest > 0 then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["Also drops"], 0.6, 0.6, 0.66)
    for i, id in ipairs(rest) do
      if i > 8 then GameTooltip:AddLine(MUTED .. string.format(L["and %d more"], #rest - 8) .. "|r") break end
      GameTooltip:AddLine(ItemLine(id))
    end
  end
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- building
---------------------------------------------------------------------------
local function Face(i)
  local f = faces[i]
  if f then return f end
  f = CreateFrame("Button", nil, win)
  f:SetSize(SIZE, SIZE)
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints(); f.bg:SetTexture(MASK); f.bg:SetVertexColor(0, 0, 0, 0.85)
  f.pic = f:CreateTexture(nil, "ARTWORK")
  f.pic:SetPoint("TOPLEFT", 2, -2); f.pic:SetPoint("BOTTOMRIGHT", -2, 2)
  if f.CreateMaskTexture then
    local m = f:CreateMaskTexture()
    m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(f.pic)
    f.pic:AddMaskTexture(m)
  end
  f.ring = f:CreateTexture(nil, "OVERLAY")
  f.ring:SetPoint("TOPLEFT", -6, 6); f.ring:SetPoint("BOTTOMRIGHT", 6, -6)
  f.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); f.ring:SetTexCoord(0, 0.6, 0, 0.6)
  f.marks = CreateFrame("Frame", nil, f)
  f.marks:SetAllPoints(); f.marks:SetFrameLevel(f:GetFrameLevel() + 3)
  f.tick = f.marks:CreateTexture(nil, "OVERLAY")
  f.tick:SetSize(20, 20); f.tick:SetPoint("CENTER"); f.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  f.up = f.marks:CreateTexture(nil, "OVERLAY")
  f.up:SetSize(14, 14); f.up:SetPoint("BOTTOMRIGHT", 4, -3); f.up:SetTexture("Interface\\Buttons\\UI-MicroStream-Green")
  f.up:SetTexCoord(0, 1, 1, 0)   -- (the stream arrow points down: turned up)
  f.star = f.marks:CreateTexture(nil, "OVERLAY")
  f.star:SetSize(13, 13); f.star:SetPoint("TOPRIGHT", 4, 3); f.star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
  f.quest = f.marks:CreateTexture(nil, "OVERLAY")
  f.quest:SetSize(14, 14); f.quest:SetPoint("TOPLEFT", -4, 3); f.quest:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
  f.time = Text(f, 9, "CENTER")
  f.time:SetPoint("TOP", f, "BOTTOM", 0, -1)
  local hl = f:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(); hl:SetTexture(MASK); hl:SetVertexColor(1, 0.85, 0.4, 0.3)
  f:SetScript("OnEnter", ShowTip)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  faces[i] = f
  return f
end

local function Build()
  win = CreateFrame("Frame", "UntamedRunTracker", UIParent)
  win:SetSize(W, 100)
  win:SetFrameStrata("MEDIUM")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  ns.Skin(win, { 0.03, 0.03, 0.04 }, 0.92, { 0.45, 0.36, 0.20 }, 0.9)
  -- the dungeon's loading screen, dimmed, behind everything
  win.pic = win:CreateTexture(nil, "BACKGROUND", nil, 1)
  win.pic:SetPoint("TOPLEFT", 1, -1); win.pic:SetPoint("BOTTOMRIGHT", -1, 1)
  win.pic:SetAlpha(0.32)
  win.shade = win:CreateTexture(nil, "BACKGROUND", nil, 2)
  win.shade:SetPoint("TOPLEFT", 1, -1); win.shade:SetPoint("BOTTOMRIGHT", -1, 1)
  if not ns.Gradient(win.shade, "VERTICAL", 0, 0, 0, 0.75, 0, 0, 0, 0.15) then win.shade:SetColorTexture(0, 0, 0, 0.4) end
  local p = ns.db.runTrackerPos
  if p then win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2]) else win:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -260) end
  win:SetScript("OnDragStart", function(self) self:StartMoving() end)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    ns.db.runTrackerPos = { self:GetLeft(), self:GetTop() }
    self:ClearAllPoints(); self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", ns.db.runTrackerPos[1], ns.db.runTrackerPos[2])
  end)
  win.name = Text(win, 13, "LEFT", "GameFontNormal"); win.name:SetPoint("TOPLEFT", 8, -7); win.name:SetPoint("RIGHT", win, "RIGHT", -84, 0)
  win.clock = Text(win, 14, "RIGHT", "GameFontNormal"); win.clock:SetPoint("TOPRIGHT", -34, -6)
  win.best = Text(win, 10); win.best:SetPoint("TOPLEFT", 8, -24); win.best:SetPoint("RIGHT", win, "RIGHT", -8, 0)
  local function Btn(text, x, fn, tip)
    local b = CreateFrame("Button", nil, win)
    b:SetSize(14, 14); b:SetPoint("TOPRIGHT", x, -6)
    b.t = Text(b, 12, "CENTER"); b.t:SetPoint("CENTER"); b.t:SetText(MUTED .. text .. "|r")
    b:SetScript("OnClick", fn)
    b:SetScript("OnEnter", function(self) ns.ShowTooltip(self, tip) end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  Btn("x", -4, function() hidden = true; win:Hide() end, { L["Hide"], L["Until the next dungeon. /ut runs brings it back."] })
  win.fold = Btn("-", -19, function() ns.db.runTrackerFolded = not ns.db.runTrackerFolded; RT.Paint() end, { L["Fold"], L["Just the dungeon and its clock, or everything."] })
  win.rareLabel = Text(win, 9); win.rareLabel:SetText(MUTED .. L["Rare"] .. "|r")
  win.stats = Text(win, 10)
  win.hour = Text(win, 10)
end

function RT.Paint()
  if not win then return end
  local run = RT.current
  if not run or hidden or ns.db.runTracker == false then win:Hide() return end
  win:Show()
  local d = RT.Dungeon(run)
  if d and d.ls then
    local ls = d.ls
    win.pic:SetTexture(ls[1]); win.pic:SetTexCoord(ls[2], ls[3], ls[4], ls[5]); win.pic:Show()
  else win.pic:Hide() end
  local key = run.wing or (select(2, RT.Dungeon(run))) or run.name
  local best = ns.cdb.runBest and ns.cdb.runBest[run.wing or run.name]
  win.name:SetText(GOLD .. key .. "|r")
  win.clock:SetText((run.t1 and GREEN or WHITE) .. RT.Clock(RT.Elapsed(run)) .. "|r")
  local pace
  if best and best.splits then
    local last = run.order[#run.order]
    if last and best.splits[last] then pace = run.kills[last] - best.splits[last] end
  end
  win.best:SetText(best and (MUTED .. L["best"] .. " |r" .. WHITE .. RT.Clock(best.time) .. "|r" .. (pace and ("   " .. MUTED .. (pace <= 0 and L["ahead"] or L["behind"]) .. "|r " .. Diff(pace)) or ""))
    or (MUTED .. (run.late and L["joined mid-run: the clock started when Untamed did"] or L["first run here"]) .. "|r"))
  local folded = ns.db.runTrackerFolded
  win.fold.t:SetText(MUTED .. (folded and "+" or "-") .. "|r")
  local y = -40
  local used = 0
  if not folded then
    local list = RT.Bosses(run)
    local main, rare = {}, {}
    for _, b in ipairs(list) do if b[4] then rare[#rare + 1] = b else main[#main + 1] = b end end
    -- the bosses the game named that aren't on the list (an extra fight)
    local known = {}
    for _, b in ipairs(list) do known[b[1]] = true end
    for _, n in ipairs(run.order) do if not known[n] then main[#main + 1] = { n, 0, 0, false, loot = {} } end end
    local function Grid(bosses, size, top)
      local per = math.max(1, math.floor((W - 12 + GAP) / (size + GAP)))
      local rowH = size + 14
      for i, b in ipairs(bosses) do
        used = used + 1
        local f = Face(used)
        f:SetSize(size, size)
        local col, row = (i - 1) % per, math.floor((i - 1) / per)
        local count = math.min(per, #bosses - row * per)
        local left = (W - (count * size + (count - 1) * GAP)) / 2
        f:ClearAllPoints(); f:SetPoint("TOPLEFT", left + col * (size + GAP), top - row * rowH)
        f.boss = b
        Portrait(f.pic, b)
        local t = run.kills[b[1]]
        f.pic:SetDesaturated(t ~= nil)
        f.pic:SetAlpha(t and 0.45 or 1)
        f.tick:SetShown(t ~= nil)
        f.time:SetText(t and (MUTED .. RT.Clock(t) .. "|r") or "")
        local up, wish = RT.BossLoot(b)
        f.up:SetShown(not t and #up > 0)
        f.star:SetShown(not t and #wish > 0)
        f.quest:SetShown(not t and RT.BossQuest(b[1]) ~= nil)
        f.ring:SetVertexColor(b[4] and 0.75 or 1, b[4] and 0.75 or 0.85, b[4] and 0.8 or 0.5)
        f:Show()
      end
      return top - math.ceil(#bosses / per) * rowH
    end
    if #main == 0 and #rare == 0 then
      win.stats:ClearAllPoints(); win.stats:SetPoint("TOPLEFT", 8, y)
      win.stats:SetText(MUTED .. L["Bosses show as they die."] .. "|r")
      y = y - 16
    else
      y = Grid(main, SIZE, y)
      if #rare > 0 then
        win.rareLabel:ClearAllPoints(); win.rareLabel:SetPoint("TOPLEFT", 8, y + 2); win.rareLabel:Show()
        y = Grid(rare, RARE, y - 10)
      else win.rareLabel:Hide() end
    end
    y = y - 2
    local level, cap = UnitLevel("player"), (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
    local bits = { L["mobs"] .. " " .. WHITE .. run.mobs .. "|r" }
    if (run.xp or 0) > 0 or level < cap then bits[#bits + 1] = L["XP"] .. " " .. WHITE .. ((ns.Meter and ns.Meter.Num and ns.Meter.Num(run.xp or 0)) or run.xp or 0) .. "|r" end
    if (run.gold or 0) > 0 then bits[#bits + 1] = (ns.Money and ns.Money(run.gold) or (math.floor(run.gold / 10000) .. "g")) end
    if (run.deaths or 0) > 0 then bits[#bits + 1] = RED .. string.format(L["%d deaths"], run.deaths) .. "|r" end
    if #run.loot > 0 then bits[#bits + 1] = string.format(L["%d items"], #run.loot) end
    win.stats:ClearAllPoints(); win.stats:SetPoint("TOPLEFT", 8, y)
    win.stats:SetText(MUTED .. table.concat(bits, "  ·  ") .. "|r")
    win.stats:Show()
    y = y - 14
    local count, free = RT.HourCount()
    win.hour:ClearAllPoints(); win.hour:SetPoint("TOPLEFT", 8, y)
    win.hour:SetText(MUTED .. string.format(L["Dungeons this hour: %d of 5"], count) .. (free and (" " .. RED .. string.format(L["(next in %s)"], RT.Clock(free)) .. "|r") or "") .. "|r")
    win.hour:Show()
    y = y - 14
  else
    win.stats:Hide(); win.hour:Hide(); win.rareLabel:Hide()
    y = -38
  end
  for i = used + 1, #faces do faces[i]:Hide() end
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
    win.clock:SetText(WHITE .. RT.Clock(RT.Elapsed(RT.current)) .. "|r")
  end
end)

ns.On("LOGIN", function()
  Build()
  C_Timer.After(2, function() pcall(RT.Place) end)
end)
-- a new dungeon shows the window again
local seen
local oldPlace = RT.Place
RT.Place = function()
  oldPlace()
  local run = RT.current
  if run and run ~= seen then hidden = false end
  seen = run
  RT.Paint()
end

-- /ut runs: show or hide the window (in a dungeon), else open the runs page
function ns.RunsCommand(arg)
  if arg == "reset" then ns.db.runTrackerPos = nil; if win then win:ClearAllPoints(); win:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -260) end return end
  if RT.current then
    hidden = not hidden
    RT.Paint()
  elseif ns.UI_Show then ns.UI_Show("runs") end
end
