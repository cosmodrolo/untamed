local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- Move Untamed's windows: /ut move (or Settings > Window > Move Untamed's windows) puts a blue box over every
-- Untamed window on the screen, shown or not. Drag a box to move its window, mouse wheel on it to make it bigger or
-- smaller, right-click to give it back its own place (after a /reload). "Done" (or /ut move again) ends it.
-- Positions are kept in UntamedDB.framePos[name] = { left, top, scale } in screen pixels, so they don't change when
-- the UI scale does, and are put back each time a window shows (its own code may place it first).
-- Only our own frames, only ones that sit on the screen itself (anchored to UIParent): a window that follows
-- another one (the range meter under the hunter display) moves with that one. Not in combat.
---------------------------------------------------------------------------

local FRAMES = {
  { "UntamedArrow", L["Arrow"] },
  { "UntamedRunTracker", L["Dungeon tracker"] },
  { "UntamedQuestShare", L["Share dungeon quests"] },
  { "UntamedDungeonMini", L["Small dungeon map"] },
  { "UntamedDamageMeter", L["Damage meter"] },
  { "UntamedPetMeter", L["Pet meter"] },
  { "UntamedHUD", L["Hunter display"] },
  { "UntamedRange", L["Range meter"] },
  { "UntamedFlightTimer", L["Flight timer"] },
  { "UntamedLootCard", L["Loot card"] },
  { "UntamedNeed", L["Need alert"] },
  { "UntamedRareToast", L["Rare alert"] },
  { "UntamedKitLootFeed", L["Loot feed"] },
  { "UntamedKitBuffReminder", L["Buff reminder"] },
  { "UntamedKitBagsFull", L["Bags full warning"] },
}

local function Saved()
  ns.db.framePos = ns.db.framePos or {}
  return ns.db.framePos
end

local function OnScreen(f)
  local n = f:GetNumPoints()
  if n == 0 then return true end
  local _, rel = f:GetPoint(1)
  return rel == nil or rel == UIParent
end

local applying = false
local function Apply(name)
  local f, p = _G[name], Saved()[name]
  if not (f and p) or applying then return end
  if InCombatLockdown() and f:IsProtected() then return end
  applying = true
  if p[3] then f:SetScale(p[3]) end
  if p[1] and p[2] then
    local eff = (f:GetEffectiveScale() or 1)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1] / eff, p[2] / eff)
  end
  applying = false
end

local function Record(name)
  local f = _G[name]
  if not f then return end
  local l, t = f:GetLeft(), f:GetTop()
  if not (l and t) then return end
  local eff = (f:GetEffectiveScale() or 1)
  local p = Saved()[name] or {}
  p[1], p[2] = l * eff, t * eff
  Saved()[name] = p
end

-- each window is hooked once, when it first exists: put back on show, remembered when dragged its own way
local hooked = {}
local function Hook(name)
  local f = _G[name]
  if not f or hooked[name] then return end
  hooked[name] = true
  f:HookScript("OnShow", function() Apply(name) end)
  if f:IsMovable() then
    f:HookScript("OnDragStop", function() if Saved()[name] then C_Timer.After(0, function() Record(name) end) end end)
  end
  Apply(name)
end
local function HookAll() for _, e in ipairs(FRAMES) do Hook(e[1]) end end
ns.MoversApply = Apply   -- (tests)

---------------------------------------------------------------------------
-- the boxes
---------------------------------------------------------------------------
local boxes, bar = {}, nil
local active = false

local function PlaceBox(b, i)
  local f = _G[b.name]
  local ue = UIParent:GetEffectiveScale() or 1
  local l, t, w, h = f:GetLeft(), f:GetTop(), f:GetWidth(), f:GetHeight()
  local eff = (f:GetEffectiveScale() or 1)
  b:ClearAllPoints()
  if l and t and w and w > 4 then
    b:SetSize(math.max(60, w * eff / ue), math.max(24, h * eff / ue))
    b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * eff / ue, t * eff / ue)
  else
    -- never placed yet: somewhere in the middle, one under the other
    b:SetSize(160, 30)
    b:SetPoint("TOP", UIParent, "TOP", 0, -140 - i * 36)
  end
end

local Stop
local function Box(name, label)
  local b = CreateFrame("Frame", nil, UIParent)
  b.name = name
  b:SetFrameStrata("DIALOG")
  b:SetMovable(true); b:EnableMouse(true); b:EnableMouseWheel(true); b:RegisterForDrag("LeftButton")
  b:SetClampedToScreen(true)
  local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.15, 0.45, 0.95, 0.35)
  local edge = b:CreateTexture(nil, "BORDER"); edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1)
  edge:SetColorTexture(0.35, 0.65, 1, 0.9)
  bg:SetDrawLayer("ARTWORK")
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  b.text:SetPoint("CENTER"); b.text:SetText(label)
  b:SetScript("OnDragStart", function(self) self:StartMoving() end)
  b:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local f = _G[self.name]
    if not f then return end
    local ue = UIParent:GetEffectiveScale() or 1
    local p = Saved()[self.name] or {}
    p[1], p[2] = self:GetLeft() * ue, self:GetTop() * ue
    Saved()[self.name] = p
    Apply(self.name)
  end)
  b:SetScript("OnMouseWheel", function(self, delta)
    local f = _G[self.name]
    if not f then return end
    Record(self.name)
    local p = Saved()[self.name] or {}
    Saved()[self.name] = p
    p[3] = math.max(0.5, math.min(2, (p[3] or f:GetScale() or 1) + delta * 0.05))
    Apply(self.name)
    PlaceBox(self, 0)
    self.text:SetText(label .. "  " .. math.floor(p[3] * 100 + 0.5) .. "%")
  end)
  b:SetScript("OnMouseUp", function(self, button)
    if button ~= "RightButton" then return end
    Saved()[self.name] = nil
    ns.Print(string.format(L["%s goes back to its own place after a /reload."], label))
  end)
  return b
end

local function Bar()
  if bar then return bar end
  bar = CreateFrame("Frame", nil, UIParent)
  bar:SetFrameStrata("FULLSCREEN_DIALOG")
  bar:SetSize(560, 54); bar:SetPoint("TOP", 0, -24)
  local bg = bar:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.03, 0.03, 0.05, 0.9)
  local t = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  t:SetPoint("TOPLEFT", 12, -8); t:SetText(L["Moving Untamed's windows"])
  local h = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  h:SetPoint("TOPLEFT", 12, -28); h:SetWidth(440); h:SetJustifyH("LEFT")
  h:SetText(L["Drag a blue box to move it. Mouse wheel: bigger or smaller. Right-click: its own place again."])
  local done = ns.MakeButton(bar, L["Done"], 80, function() Stop() end)
  done:SetPoint("RIGHT", -12, 0)
  return bar
end

Stop = function()
  active = false
  for _, b in ipairs(boxes) do b:Hide() end
  if bar then bar:Hide() end
end

local function Start()
  if InCombatLockdown() then ns.Print(L["Not in combat: try again when the fight is over."]) return end
  HookAll()
  active = true
  local shown, missing = 0, {}
  for i, e in ipairs(FRAMES) do
    local name, label = e[1], e[2]
    local f = _G[name]
    if f and OnScreen(f) then
      boxes[i] = boxes[i] or Box(name, label)
      PlaceBox(boxes[i], shown)
      boxes[i]:Show()
      shown = shown + 1
    elseif not f then
      missing[#missing + 1] = label
    end
  end
  Bar():Show()
  if #missing > 0 then
    ns.Print(L["Not on screen yet this session (they appear once used):"] .. " " .. table.concat(missing, ", "))
  end
end

function ns.MoveCommand(arg)
  if arg == "reset" then
    ns.db.framePos = {}
    ns.Print(L["Every Untamed window goes back to its own place after a /reload."])
    return
  end
  if active then Stop() else Start() end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function() if active then Stop() end end)

-- windows made later (the loot card on the first loot, the dungeon map module): hooked once they exist
ns.On("LOGIN", function()
  C_Timer.After(3, HookAll)
  local w, acc = CreateFrame("Frame"), 0
  w:SetScript("OnUpdate", function(self, e)
    acc = acc + e
    if acc < 5 then return end
    acc = 0
    HookAll()
    for _, x in ipairs(FRAMES) do if not hooked[x[1]] then return end end
    self:SetScript("OnUpdate", nil)
  end)
end)
