local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- Quest sharing in a dungeon (the idea follows OneForAll's quest share popup, GPL; our own code).
-- When a run starts (or someone joins the group during one), we look for this dungeon's quests (Data/RunDungeons.lua)
-- that are in your log, can be shared, and that a party member doesn't have yet and could take (level, side, class,
-- and not already refused as done or not eligible). A small window lists them; each Share button shares one quest.
-- The game only lets an addon share straight from a click and never in combat, so one quest per click.
-- The game's replies ("has completed that quest", "accepted", ...) show under each quest and are remembered for the
-- run, so a member who can't take a quest stops being counted. Close it and it stays closed until something changes.
-- Our own frame on UIParent (gamepad safe). /ut runs share opens it by hand.
---------------------------------------------------------------------------

local RT = ns.RunTracker
local GOLD, MUTED, GREEN = "|cffffd140", "|cff9a9aa8", "|cff40ff60"
local W, ROW_H, MAX_ROWS = 300, 40, 8

local frame
local rows = {}
local list = {}          -- { quest = {id, name, level, side, class}, missing = {names} }
local replies = {}       -- [questID][name] = text
local blocked = {}       -- [questID][name] = true (done already / not eligible)
local lastShare          -- questID of the last share
local dismissed          -- signature the player closed
local forRun             -- the run these replies belong to

local function On() return ns.db.runTrackerShare ~= false end

local function Units()
  local out = {}
  if IsInRaid and IsInRaid() then return out end
  local n = GetNumSubgroupMembers and GetNumSubgroupMembers() or 0
  for i = 1, n do out[#out + 1] = "party" .. i end
  return out
end

local function Pushable(id)
  if not (C_QuestLog and C_QuestLog.IsPushableQuest) then return false end
  local ok, v = pcall(C_QuestLog.IsPushableQuest, id)
  return ok and v and true or false
end
local function UnitHas(unit, id)
  if not (C_QuestLog and C_QuestLog.IsUnitOnQuest) then return false end
  local ok, v = pcall(C_QuestLog.IsUnitOnQuest, unit, id)
  return ok and v and true or false
end
local function CanTake(unit, name, q)
  if blocked[q[1]] and blocked[q[1]][name] then return false end
  local lvl = UnitLevel(unit)
  -- dungeon quests can be taken a few levels under the quest's own level
  if lvl and lvl > 0 and q[3] and lvl < q[3] - 8 then return false end
  local side = UnitFactionGroup and UnitFactionGroup(unit)
  if side and q[4] ~= "Both" and q[4] ~= side then return false end
  if q[5] then local _, cls = UnitClass(unit); if cls and cls ~= q[5] then return false end end
  return true
end

local function Scan()
  wipe(list)
  local run = RT.current
  local d = run and RT.Dungeon(run)
  if not d then return end
  if forRun ~= run then forRun = run; wipe(replies); wipe(blocked) end
  local units = Units()
  if #units == 0 then return end
  for _, q in ipairs(d.quests or {}) do
    local id = q[1]
    if C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) and Pushable(id) then
      local missing = {}
      for _, u in ipairs(units) do
        local name = UnitName(u)
        if name and UnitIsConnected(u) ~= false and not UnitHas(u, id) and CanTake(u, name, q) then missing[#missing + 1] = name end
      end
      if #missing > 0 or (replies[id] and next(replies[id])) then
        local title = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
        list[#list + 1] = { quest = q, name = title or q[2], missing = missing }
      end
    end
  end
end

local function Signature()
  local parts = {}
  for _, c in ipairs(list) do if #c.missing > 0 then parts[#parts + 1] = c.quest[1] .. ":" .. table.concat(c.missing, ",") end end
  return table.concat(parts, ";")
end
local function Wanted()
  for _, c in ipairs(list) do if #c.missing > 0 then return true end end
  return false
end

local function Share(c)
  if InCombatLockdown() then ns.Print(L["Quests can't be shared in combat."]) return end
  local id = c.quest[1]
  if C_QuestLog.SetSelectedQuest then C_QuestLog.SetSelectedQuest(id) end
  if not QuestLogPushQuest then return end
  lastShare = id
  replies[id] = replies[id] or {}
  QuestLogPushQuest()
end

---------------------------------------------------------------------------
-- the window
---------------------------------------------------------------------------
local Paint
local function Row(i)
  if rows[i] then return rows[i] end
  local UI = ns.Kit.UI
  local r = CreateFrame("Frame", nil, frame)
  r:SetSize(W - 16, ROW_H)
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  r.name:SetPoint("TOPLEFT", 2, -3); r.name:SetPoint("RIGHT", -74, 0); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
  r.who = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.who:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3); r.who:SetPoint("RIGHT", -74, 0); r.who:SetJustifyH("LEFT"); r.who:SetWordWrap(false)
  r.btn = UI.GoldButton(r, L["Share"], 64, 22)
  r.btn:SetPoint("RIGHT", 0, 0)
  r.btn:SetScript("OnClick", function() if r.c then Share(r.c) end end)
  r.line = r:CreateTexture(nil, "ARTWORK"); r.line:SetColorTexture(0.50, 0.38, 0.19, 0.35); r.line:SetHeight(1)
  r.line:SetPoint("BOTTOMLEFT", 0, 0); r.line:SetPoint("BOTTOMRIGHT", 0, 0)
  rows[i] = r
  return r
end

local function Build()
  local FLT = ns.Kit
  local UI = FLT and FLT.UI
  if not (UI and UI.FramedPanel and UI.GoldButton) then return end
  frame = CreateFrame("Frame", "UntamedQuestShare", UIParent)
  frame:SetSize(W, 80); frame:SetFrameStrata("DIALOG"); frame:SetClampedToScreen(true)
  frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local l, t = self:GetLeft(), self:GetTop()
    if l and t then ns.db.questSharePos = { l, t } end
  end)
  local p = ns.db.questSharePos
  if p then frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2]) else frame:SetPoint("CENTER", UIParent, "CENTER", 0, 140) end
  frame._ofaNoBG = true
  local bg = UI.FramedPanel(frame)
  if UI.UnmarkBG then UI.UnmarkBG(bg) end
  local deco = CreateFrame("Frame", nil, frame); deco:SetAllPoints(); deco:SetFrameLevel(frame:GetFrameLevel() + 15)
  if UI.WindowFrame then UI.WindowFrame(deco, frame, { ring = { 0.26, 0.20, 0.12 }, acc = { 0.40, 0.30, 0.16 } }) end
  local icon = frame:CreateTexture(nil, "OVERLAY"); icon:SetSize(16, 16); icon:SetPoint("TOPLEFT", 10, -9)
  icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.title:SetPoint("LEFT", icon, "RIGHT", 4, 0); frame.title:SetTextColor(1, 0.82, 0.2)
  frame.title:SetText(L["Share dungeon quests"])
  local close = UI.CloseButton(frame, function() dismissed = Signature(); frame:Hide() end)
  close:SetSize(18, 16); close:SetPoint("TOPRIGHT", -5, -6)
  frame.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  frame.hint:SetPoint("BOTTOMLEFT", 10, 8); frame.hint:SetPoint("BOTTOMRIGHT", -10, 8); frame.hint:SetJustifyH("LEFT")
  frame.hint:SetText(L["One quest per press; the game doesn't allow sharing in combat."])
  frame:Hide()
end

Paint = function()
  if not frame then return end
  local y = -30
  local n = 0
  for _, c in ipairs(list) do
    if n >= MAX_ROWS then break end
    n = n + 1
    local r = Row(n)
    r.c = c
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 8, y)
    r.name:SetText(c.name)
    local bits = {}
    local said = replies[c.quest[1]] or {}
    for who, text in pairs(said) do bits[#bits + 1] = who .. ": " .. ((text == L["accepted"] or text == L["already has it"]) and GREEN or MUTED) .. text .. "|r" end
    if #c.missing > 0 then table.insert(bits, 1, GOLD .. L["Needs it:"] .. "|r " .. table.concat(c.missing, ", ")) end
    r.who:SetText(table.concat(bits, "   "))
    r.btn:SetEnabled(#c.missing > 0)
    r.btn:SetAlpha(#c.missing > 0 and 1 or 0.45)
    r:Show()
    y = y - ROW_H
  end
  for i = n + 1, #rows do rows[i]:Hide() end
  frame:SetHeight(-y + 26)
end

-- force: open even if closed before (or nothing new); show a reason in chat when there's nothing
function RT.ShareOpen(force)
  if not frame then return end
  Scan()
  if #list == 0 or not Wanted() then
    if force then
      if not RT.current then ns.Print(L["Quest sharing works inside a dungeon."])
      elseif #Units() == 0 then ns.Print(L["You're not in a group."])
      else ns.Print(L["Nothing to share: your group has this dungeon's quests you can share, or can't take them."]) end
    end
    if #list == 0 then frame:Hide() else Paint() end
    return
  end
  if not force and (not On() or dismissed == Signature()) then return end
  if force then dismissed = nil end
  Paint()
  frame:Show()
end

local function Refresh()
  if not frame then return end
  if frame:IsShown() then
    Scan()
    if #list == 0 then frame:Hide() else Paint() end
  elseif RT.current then
    RT.ShareOpen(false)
  end
end

-- the game's replies, built from its own strings so they work in every language
local REPLIES = {
  { "ERR_QUEST_PUSH_ACCEPTED_S", "accepted" }, { "ERR_QUEST_PUSH_ONQUEST_S", "already has it" },
  { "ERR_QUEST_PUSH_ALREADY_DONE_S", "already done", true }, { "ERR_QUEST_PUSH_INVALID_S", "not eligible", true },
  { "ERR_QUEST_PUSH_DECLINED_S", "declined" }, { "ERR_QUEST_PUSH_LOG_FULL_S", "quest log full" },
  { "ERR_QUEST_PUSH_TOO_FAR_S", "too far away" }, { "ERR_QUEST_PUSH_BUSY_S", "busy" }, { "ERR_QUEST_PUSH_DEAD_S", "dead" },
}
local patterns
local function Reply(text)
  if not lastShare or type(text) ~= "string" then return end
  if issecretvalue and issecretvalue(text) then return end
  if not patterns then
    patterns = {}
    for _, r in ipairs(REPLIES) do
      local fmt = _G[r[1]]
      if type(fmt) == "string" and fmt ~= r[1] then
        local pat = "^" .. fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
        patterns[#patterns + 1] = { pat, r }
      end
    end
  end
  for _, p in ipairs(patterns) do
    local who = text:match(p[1])
    if who then
      who = who:gsub("%-.*$", "")
      replies[lastShare] = replies[lastShare] or {}
      replies[lastShare][who] = L[p[2][2]]
      if p[2][3] then blocked[lastShare] = blocked[lastShare] or {}; blocked[lastShare][who] = true end
      Refresh()
      return
    end
  end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("CHAT_MSG_SYSTEM")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("QUEST_ACCEPTED")
ev:RegisterEvent("QUEST_REMOVED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
local pending = false
ev:SetScript("OnEvent", function(_, e, text)
  if e == "CHAT_MSG_SYSTEM" then pcall(Reply, text) return end
  if pending or not RT.current then return end
  pending = true
  -- a moment later: the party's quest logs and names arrive after the roster does
  C_Timer.After(1.5, function() pending = false; pcall(Refresh) end)
end)

ns.On("LOGIN", Build)
-- a new run: ask a few seconds in, once everyone has zoned in
RT.OnNewRun = function()
  dismissed = nil
  C_Timer.After(4, function() pcall(RT.ShareOpen, false) end)
end
