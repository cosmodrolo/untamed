local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- The dungeon tracker's window (World/RunTracker.lua has the numbers), shown while you're in a dungeon or raid. Built with
-- the Kit's own window pieces (OneForAll's look: the dark rounded panel, the bronze frame line, gold buttons, round
-- boss portraits with a gold ring), laid out like OneForAll's tracker:
--   * the dungeon's loading screen picture across the top, its name, the dungeons entered this hour (n/5), the quest
--     button (the dungeon's quests below the bosses, on or off) and X;
--   * Time (your best next to it, or the gap to it once cleared) | Mobs | XP, or Gold at your level cap;
--   * a portrait per boss (rare ones smaller, under "Rare"): a red X when dead; a green arrow when it drops an upgrade
--     for you, a star for your wishlist, "!" when a quest needs it. Hover: when it died against your best, the exact
--     upgrades, wishlist items, the quest, the rest of its loot;
--   * Quests (like Dungeon Journal's): this dungeon's quests in your log with each goal's progress; hover the quest
--     button for the ones you could still pick up.
-- Our own frame on UIParent (gamepad safe). Drag to move; the corner scales it.
---------------------------------------------------------------------------

local RT = ns.RunTracker
local GOLD, MUTED, WHITE, GREEN, RED = "|cffffd140", "|cff9a9aa8", "|cffffffff", "|cff40ff60", "|cffff6060"
local W, PIC_H, GAP = 236, 62, 4
local MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

local FLT, UI, ASSET
local frame
local buttons = {}
local questLines = {}
local hidden = false

local function Opt(k, d) local v = ns.db["runTracker" .. k]; if v == nil then return d end return v end
local function NewFS(parent, font, size)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  if size then local f, _, fl = fs:GetFont(); if f then fs:SetFont(f, size, fl) end end
  fs:SetShadowColor(0, 0, 0, 1); fs:SetShadowOffset(1, -1)
  fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
  return fs
end
local function Diff(d)
  return (d <= 0 and (GREEN .. "-") or (RED .. "+")) .. RT.Clock(math.abs(d)) .. "|r"
end
local function Portrait(tex, boss)
  local display = boss and boss[3]
  if type(display) == "number" and display > 0 and SetPortraitTextureFromCreatureDisplayID then
    if pcall(SetPortraitTextureFromCreatureDisplayID, tex, display) then
      local t = tex:GetTexture()
      if t and t ~= 0 and t ~= "" then tex:SetTexCoord(0.04, 0.96, 0.04, 0.96) return end
    end
  end
  tex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
  tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end
local function Short(c)
  c = c or 0
  if c >= 10000 then return string.format("%dg %ds", math.floor(c / 10000), math.floor(c % 10000 / 100)) end
  if c >= 100 then return string.format("%ds %dc", math.floor(c / 100), c % 100) end
  return c .. "c"
end
local function Corner(owner)
  GameTooltip:SetOwner(owner, "ANCHOR_NONE")
  GameTooltip:ClearAllPoints()
  GameTooltip:SetPoint("BOTTOMLEFT", owner, "TOPRIGHT", 2, 2)
end

---------------------------------------------------------------------------
-- tooltips
---------------------------------------------------------------------------
local function ItemLine(id, extra)
  local icon = ns.ItemIcon and ns.ItemIcon(id)
  local name = ns.ItemName and ns.ItemName(id) or ("item " .. id)
  return (icon and ("|T" .. icon .. ":16:16:0:0:64:64:5:59:5:59|t ") or "") .. (ns.QualityColor and ns.QualityColor(id) or WHITE) .. name .. "|r" .. (extra or "")
end

local function BossTip(b)
  local run, boss = RT.current, b.boss
  if not (run and boss) then return end
  Corner(b)
  GameTooltip:AddLine(boss[1] .. (boss[4] and (MUTED .. "  (" .. L["rare"] .. ")|r") or ""), 1, 0.82, 0.2)
  local best = ns.cdb.runBest and ns.cdb.runBest[run.wing or run.name]
  local t = run.kills[boss[1]]
  local bs = best and best.splits and best.splits[boss[1]]
  if t then
    GameTooltip:AddLine(string.format(L["Died at %s"], RT.Clock(t)) .. (bs and ("   " .. MUTED .. L["best"] .. " " .. RT.Clock(bs) .. "|r  " .. Diff(t - bs)) or ""), 1, 1, 1)
  elseif bs then
    GameTooltip:AddLine(MUTED .. string.format(L["Your best run: %s"], RT.Clock(bs)) .. "|r", 1, 1, 1)
  end
  local up, wish = RT.BossLoot(boss)
  local shown = {}
  if #up > 0 then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["Upgrades for you"], 0.3, 1, 0.38)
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

local function QuestTip(b)
  local run = RT.current
  Corner(b)
  GameTooltip:AddLine(L["Quests"], 1, 0.82, 0.2)
  local have, open, done = RT.Quests(run)
  if #have > 0 then
    GameTooltip:AddLine(string.format(L["%d in your log (listed under the bosses)"], #have), 0.85, 0.85, 0.85)
  end
  if #open > 0 then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["You could still pick up"], 1, 0.82, 0.2)
    for _, q in ipairs(open) do GameTooltip:AddLine("  [" .. q.level .. "] " .. q.name, 0.85, 0.85, 0.85) end
  end
  if done > 0 then GameTooltip:AddLine(" "); GameTooltip:AddLine(string.format(L["%d done already"], done), 0.5, 0.9, 0.5) end
  if #have == 0 and #open == 0 and done == 0 then GameTooltip:AddLine(L["No quests known for this dungeon."], 0.7, 0.7, 0.7) end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine(Opt("Quests", true) and L["Click: hide the quest list"] or L["Click: show the quest list"], 0.7, 0.7, 0.7)
  if RT.ShareOpen then GameTooltip:AddLine(L["Right-click: share quests with your group"], 0.7, 0.7, 0.7) end
  GameTooltip:Show()
end

local function CapTip(b)
  local n, free = RT.HourCount()
  Corner(b)
  GameTooltip:AddLine(L["Dungeons this hour"], 1, 0.82, 0.2)
  GameTooltip:AddLine(string.format(L["You've entered %d of the 5 the game allows an hour."], n), 0.9, 0.9, 0.9, true)
  if free then GameTooltip:AddLine(string.format(L["The next one frees up in %s."], RT.Clock(free)), 1, 0.4, 0.4) end
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- building
---------------------------------------------------------------------------
local function BossButton(i)
  local bb = buttons[i]
  if bb then return bb end
  bb = CreateFrame("Button", nil, frame)
  bb:SetSize(32, 32)
  local bg = bb:CreateTexture(nil, "BACKGROUND")
  bg:SetPoint("TOPLEFT", 1, -1); bg:SetPoint("BOTTOMRIGHT", -1, 1)
  bg:SetTexture(MASK); bg:SetVertexColor(0.05, 0.05, 0.06, 1)
  bb.portrait = bb:CreateTexture(nil, "ARTWORK")
  bb.portrait:SetPoint("TOPLEFT", 2, -2); bb.portrait:SetPoint("BOTTOMRIGHT", -2, 2)
  if bb.CreateMaskTexture then
    local m = bb:CreateMaskTexture()
    m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(bb.portrait)
    bb.portrait:AddMaskTexture(m)
  end
  bb.ring = bb:CreateTexture(nil, "OVERLAY", nil, 1)
  bb.ring:SetAllPoints(); FLT.SetTex(bb.ring, ASSET .. "ring_plain")
  local ov = CreateFrame("Frame", nil, bb); ov:SetAllPoints(); ov:SetFrameLevel(bb:GetFrameLevel() + 2)
  bb.x = ov:CreateTexture(nil, "OVERLAY", nil, 3); bb.x:SetPoint("CENTER"); bb.x:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
  bb.up = ov:CreateTexture(nil, "OVERLAY", nil, 4); bb.up:SetPoint("BOTTOMRIGHT", 3, -3); FLT.SetTex(bb.up, ASSET .. "icon_arrow_up")
  bb.star = ov:CreateTexture(nil, "OVERLAY", nil, 4); bb.star:SetPoint("TOPRIGHT", 3, 3); FLT.SetTex(bb.star, ASSET .. "icon_star")
  bb.quest = ov:CreateTexture(nil, "OVERLAY", nil, 4); bb.quest:SetPoint("TOPLEFT", -4, 4); bb.quest:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
  local hl = bb:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 2, -2); hl:SetPoint("BOTTOMRIGHT", -2, 2)
  hl:SetTexture(MASK); hl:SetVertexColor(1, 0.85, 0.4, 0.25)
  bb:SetScript("OnEnter", BossTip)
  bb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  buttons[i] = bb
  return bb
end

local function QuestLine(i)
  local q = questLines[i]
  if q then return q end
  q = NewFS(frame, "GameFontHighlightSmall", 11)
  q:SetWidth(W - 20)
  questLines[i] = q
  return q
end

local function SavePlace()
  local l, t = frame:GetLeft(), frame:GetTop()
  if l and t then
    frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
    ns.db.runTrackerPos = { l, t }
  end
end

local function Build()
  FLT = ns.Kit
  UI = FLT and FLT.UI
  if not (UI and UI.FramedPanel) then return end
  ASSET = UI.ASSET_ROOT or FLT.ASSET_ROOT
  frame = CreateFrame("Frame", "UntamedRunTracker", UIParent)
  frame:SetSize(W, 120); frame:SetFrameStrata("MEDIUM"); frame:SetClampedToScreen(true)
  frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePlace() end)
  local p = ns.db.runTrackerPos
  if p then frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2]) else frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -220) end
  local sc = tonumber(ns.db.runTrackerScale); if sc and sc >= 0.6 and sc <= 2 then frame:SetScale(sc) end
  frame._ofaNoBG = true
  frame.bg = UI.UnmarkBG and UI.UnmarkBG(UI.FramedPanel(frame)) or UI.FramedPanel(frame)
  if frame.bg and frame.bg.SetAlpha then frame.bg:SetAlpha(Opt("Opacity", 0.85)) end
  frame.pic = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
  frame.pic:SetPoint("TOPLEFT", 4, -4); frame.pic:SetSize(W - 8, PIC_H)
  frame.pic:SetVertexColor(0.55, 0.55, 0.55)
  frame.picFade = frame:CreateTexture(nil, "BACKGROUND", nil, 3)
  frame.picFade:SetPoint("BOTTOMLEFT", frame.pic, "BOTTOMLEFT"); frame.picFade:SetPoint("BOTTOMRIGHT", frame.pic, "BOTTOMRIGHT"); frame.picFade:SetHeight(24)
  if not (ns.Gradient and ns.Gradient(frame.picFade, "VERTICAL", 0.045, 0.045, 0.055, 1, 0.045, 0.045, 0.055, 0)) then frame.picFade:Hide() end
  local deco = CreateFrame("Frame", nil, frame); deco:SetAllPoints(frame); deco:SetFrameLevel(frame:GetFrameLevel() + 15)
  if UI.WindowFrame then UI.WindowFrame(deco, frame, { ring = { 0.26, 0.20, 0.12 }, acc = { 0.40, 0.30, 0.16 } }) end

  frame.title = NewFS(frame, "GameFontNormal")
  frame.title:SetPoint("LEFT", frame, "TOPLEFT", 10, -16)
  frame.title:SetTextColor(1, 0.82, 0.2)
  local close = UI.CloseButton(frame, function() hidden = true; frame:Hide() end)
  close:SetSize(18, 16); close:SetPoint("TOPRIGHT", -5, -6)
  frame.qBtn = UI.GoldButton(frame, "", 18, 16, "Interface\\GossipFrame\\AvailableQuestIcon", 10)
  frame.qBtn.iconGap = 0
  if frame.qBtn.icon then frame.qBtn.icon:SetSize(12, 12); frame.qBtn.icon:ClearAllPoints(); frame.qBtn.icon:SetPoint("CENTER") end
  frame.qBtn:SetPoint("RIGHT", close, "LEFT", -2, 0)
  frame.qBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  frame.qBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then if RT.ShareOpen then RT.ShareOpen(true) end return end
    ns.db.runTrackerQuests = not Opt("Quests", true); RT.Paint()
  end)
  frame.qBtn:SetScript("OnEnter", QuestTip); frame.qBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame.cap = CreateFrame("Button", nil, frame); frame.cap:SetSize(26, 16); frame.cap:SetPoint("RIGHT", frame.qBtn, "LEFT", -3, 0)
  frame.cap.text = NewFS(frame.cap); frame.cap.text:SetPoint("RIGHT"); frame.cap.text:SetJustifyH("RIGHT")
  frame.cap:SetScript("OnEnter", CapTip); frame.cap:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame.title:SetPoint("RIGHT", frame.cap, "LEFT", -4, 0)

  local function Column(x, label)
    local l = NewFS(frame); l:SetPoint("TOPLEFT", x, -30); l:SetText(label); l:SetTextColor(0.90, 0.82, 0.62)
    local v = NewFS(frame, "GameFontHighlightLarge"); v:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -2)
    return l, v
  end
  frame.timeL, frame.time = Column(10, L["Time"])
  frame.best = NewFS(frame); frame.best:SetTextColor(0.85, 0.85, 0.85); frame.best:SetPoint("LEFT", frame.timeL, "RIGHT", 4, 0)
  frame.mobsL, frame.mobs = Column(118, L["Mobs"])
  frame.xpL, frame.xp = Column(166, L["XP"])
  frame.line = frame:CreateTexture(nil, "ARTWORK"); frame.line:SetColorTexture(0.50, 0.38, 0.19, 0.55); frame.line:SetHeight(1)
  frame.line:SetPoint("TOPLEFT", 9, -64); frame.line:SetPoint("TOPRIGHT", -9, -64)
  frame.rareL = NewFS(frame); frame.rareL:SetText(L["Rare"]); frame.rareL:SetTextColor(0.90, 0.82, 0.62)
  frame.questL = NewFS(frame); frame.questL:SetText(L["Quests"]); frame.questL:SetTextColor(0.90, 0.82, 0.62)
  frame.qline = frame:CreateTexture(nil, "ARTWORK"); frame.qline:SetColorTexture(0.50, 0.38, 0.19, 0.55); frame.qline:SetHeight(1)

  -- the corner: drag to scale (60 - 200 %), the top left corner stays put
  local grip = CreateFrame("Button", nil, frame); grip:SetSize(14, 14); grip:SetPoint("BOTTOMRIGHT", -2, 2)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetFrameLevel(deco:GetFrameLevel() + 1)
  grip:SetScript("OnMouseDown", function(self)
    local eff, pe = frame:GetEffectiveScale(), UIParent:GetEffectiveScale() or 1
    local left, top = (frame:GetLeft() or 0) * eff, (frame:GetTop() or 0) * eff
    local s0, x0, y0 = frame:GetScale(), GetCursorPosition()
    local dx, dy = math.max(1, x0 - left), math.max(1, top - y0)
    self:SetScript("OnUpdate", function()
      local x, y = GetCursorPosition()
      local s = math.max(0.6, math.min(2, s0 * math.max((x - left) / dx, (top - y) / dy)))
      frame:SetScale(s); frame:ClearAllPoints()
      frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / (s * pe), top / (s * pe))
    end)
  end)
  grip:SetScript("OnMouseUp", function(self)
    self:SetScript("OnUpdate", nil)
    ns.db.runTrackerScale = frame:GetScale()
    SavePlace()
  end)
end

---------------------------------------------------------------------------
-- painting
---------------------------------------------------------------------------
function RT.Paint()
  if not frame then return end
  local run = RT.current
  if not run or hidden or ns.db.runTracker == false then frame:Hide() return end
  frame:Show()
  local d, name = RT.Dungeon(run)
  if d and d.ls and Opt("Picture", true) then
    local ls = d.ls
    frame.pic:SetTexture(ls[1]); frame.pic:SetTexCoord(ls[2], ls[3], ls[4], ls[5]); frame.pic:Show(); frame.picFade:Show()
  else frame.pic:Hide(); frame.picFade:Hide() end
  frame.title:SetText(run.wing or name or run.name)
  local key = run.wing or run.name
  local best = ns.cdb.runBest and ns.cdb.runBest[key]
  local secs = RT.Elapsed(run)
  frame.time:SetText(RT.Clock(secs))
  frame.time:SetTextColor(run.t1 and 0.45 or 1, 1, run.t1 and 0.5 or 1)
  if run.t1 and best then frame.best:SetText(best.time == secs and (GREEN .. L["best!"] .. "|r") or Diff(secs - best.time))
  elseif best then frame.best:SetText(string.format(L["best %s"], RT.Clock(best.time)))
  elseif run.late then frame.best:SetText(MUTED .. L["(joined late)"] .. "|r")
  else frame.best:SetText("") end
  frame.mobs:SetText(tostring(run.mobs or 0))
  local level, cap = UnitLevel("player"), (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  if level >= cap then
    frame.xpL:SetText(L["Gold"]); frame.xp:SetText(Short(run.gold))
  else
    frame.xpL:SetText(L["XP"]); frame.xp:SetText((ns.Meter and ns.Meter.Num and ns.Meter.Num(run.xp or 0)) or tostring(run.xp or 0))
  end
  local n, free = RT.HourCount()
  frame.cap.text:SetText(n .. "/5")
  frame.cap.text:SetTextColor(n >= 5 and 1 or 0.88, n >= 5 and 0.35 or 0.88, n >= 5 and 0.3 or 0.88)
  local have = RT.Quests(run)
  frame.qBtn:SetAlpha((#have > 0) and 1 or 0.55)

  -- the bosses
  local list = RT.Bosses(run)
  local main, rare = {}, {}
  for _, b in ipairs(list) do if b[4] then rare[#rare + 1] = b else main[#main + 1] = b end end
  local known = {}
  for _, b in ipairs(list) do known[b[1]] = true end
  for _, nm in ipairs(run.order) do if not known[nm] then main[#main + 1] = { nm, 0, 0, false, loot = {} } end end
  local perRow = math.max(4, math.min(6, tonumber(ns.db.runTrackerPerRow) or 5))
  local size = math.floor((W - 16 - (perRow - 1) * GAP) / perRow)
  local rsize = math.floor(size * 0.75)
  local rPerRow = math.max(1, math.floor((W - 16 + GAP) / (rsize + GAP)))
  local y = -70
  local used = 0
  local function Place(b, x, top, sz, isRare)
    used = used + 1
    local bb = BossButton(used)
    bb.boss = b
    bb:SetSize(sz, sz)
    bb:ClearAllPoints(); bb:SetPoint("TOPLEFT", x, top)
    if bb.forBoss ~= b then Portrait(bb.portrait, b); bb.forBoss = b end
    if isRare then bb.ring:SetVertexColor(0.78, 0.80, 0.86, 1) else bb.ring:SetVertexColor(0.86, 0.66, 0.28, 1) end
    local dead = run.kills[b[1]] ~= nil
    bb.portrait:SetDesaturated(dead)
    bb.portrait:SetAlpha(dead and 0.55 or 1)
    bb.x:SetSize(sz * 0.7, sz * 0.7); bb.x:SetShown(dead)
    local up, wish = RT.BossLoot(b)
    local ms = math.max(12, math.floor(sz * 0.42))
    bb.up:SetSize(ms, ms); bb.star:SetSize(ms, ms); bb.quest:SetSize(ms + 2, ms + 2)
    bb.up:SetShown(not dead and #up > 0)
    bb.star:SetShown(not dead and #wish > 0)
    bb.quest:SetShown(not dead and RT.BossQuest(b[1]) ~= nil)
    bb:Show()
  end
  for i, b in ipairs(main) do
    local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
    Place(b, 8 + col * (size + GAP), y - row * (size + GAP), size, false)
  end
  if #main > 0 then y = y - math.ceil(#main / perRow) * (size + GAP) end
  frame.rareL:SetShown(#rare > 0)
  if #rare > 0 then
    frame.rareL:ClearAllPoints(); frame.rareL:SetPoint("TOPLEFT", 10, y - 2)
    y = y - 16
    for i, b in ipairs(rare) do
      local col, row = (i - 1) % rPerRow, math.floor((i - 1) / rPerRow)
      Place(b, 8 + col * (rsize + GAP), y - row * (rsize + GAP), rsize, true)
    end
    y = y - math.ceil(#rare / rPerRow) * (rsize + GAP)
  end
  for i = used + 1, #buttons do buttons[i]:Hide() end

  -- the quests in your log, with their goals (like Dungeon Journal)
  local ql = 0
  local showQ = Opt("Quests", true) and #have > 0
  frame.questL:SetShown(showQ); frame.qline:SetShown(showQ)
  if showQ then
    y = y - 4
    frame.qline:ClearAllPoints(); frame.qline:SetPoint("TOPLEFT", 9, y); frame.qline:SetPoint("TOPRIGHT", -9, y)
    y = y - 4
    frame.questL:ClearAllPoints(); frame.questL:SetPoint("TOPLEFT", 10, y)
    y = y - 14
    for _, q in ipairs(have) do
      ql = ql + 1
      local line = QuestLine(ql)
      line:ClearAllPoints(); line:SetPoint("TOPLEFT", 10, y)
      line:SetText((q.complete and GREEN or "|cffffd100") .. q.name .. "|r" .. (q.complete and (GREEN .. "  " .. L["(done)"] .. "|r") or ""))
      line:Show()
      y = y - 13
      if not q.complete then
        for _, g in ipairs(q.goals) do
          ql = ql + 1
          local gl = QuestLine(ql)
          gl:ClearAllPoints(); gl:SetPoint("TOPLEFT", 18, y)
          gl:SetText((g.done and "|cff6a9a6a" or "|cffc8c8c8") .. g.text .. "|r")
          gl:Show()
          y = y - 12
        end
      end
    end
  end
  for i = ql + 1, #questLines do questLines[i]:Hide() end
  frame:SetHeight(-y + 10)
end

-- the clock ticks once a second while the window shows an open run
local acc = 0
local tick = CreateFrame("Frame")
tick:SetScript("OnUpdate", function(_, e)
  acc = acc + e
  if acc < 1 then return end
  acc = 0
  if frame and frame:IsShown() and RT.current and not RT.current.t1 then frame.time:SetText(RT.Clock(RT.Elapsed(RT.current))) end
end)
-- the quests' goals change: repaint (throttled)
local qev = CreateFrame("Frame")
qev:RegisterEvent("QUEST_LOG_UPDATE")
local qPending = false
qev:SetScript("OnEvent", function()
  if qPending or not (frame and frame:IsShown()) then return end
  qPending = true
  C_Timer.After(0.5, function() qPending = false; RT.questsAt = nil; if RT.Paint then pcall(RT.Paint) end end)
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
  if run and run ~= seen then hidden = false; if RT.OnNewRun then RT.OnNewRun(run) end end
  seen = run
  RT.Paint()
end

-- /ut runs: show or hide the window (in a dungeon), else open the runs page; /ut runs reset: back to its place
function ns.RunsCommand(arg)
  if arg == "reset" then
    ns.db.runTrackerPos, ns.db.runTrackerScale = nil, nil
    if frame then frame:SetScale(1); frame:ClearAllPoints(); frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -220) end
    return
  end
  if arg == "share" then if RT.ShareOpen then RT.ShareOpen(true) end return end
  if RT.current then
    hidden = not hidden
    RT.Paint()
  elseif ns.UI_Show then ns.UI_Show("runs") end
end
