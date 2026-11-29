-- Roll window (was the Roll Mover add-on, part of Untamed since 2.52): put WoW Forever's controller loot roll
-- window (GamepadGroupLootRollFrame) where you can see it. Blizzard pins it near the top left of the screen.
--
-- Everything is set from its own small window: Untamed's Today tab, or /rm. It only moves and scales the
-- window. It never shows or hides it, and it does its work outside Blizzard's own code paths (a short timer
-- after the window opens), so it can't pass "taint" into the gamepad UI.

local ADDON, ns = ...
local L = ns.L

-- The default is the right side: the top middle is where quest, group invite and quest share popups
-- appear, and the controller cursor picks buttons by screen position, so the roll window stays clear of it.
local POSITIONS = {
  { key = "right",  label = L["Right side (recommended)"],           point = { "RIGHT", "RIGHT", -120, 0 } },
  { key = "center", label = L["Center of the screen"],               point = { "CENTER", "CENTER", 0, -60 } },
  { key = "upper",  label = L["Upper middle"],                       point = { "CENTER", "CENTER", 0, 220 } },
  { key = "lower",  label = L["Lower middle (above action bars)"],   point = { "BOTTOM", "BOTTOM", 0, 240 } },
  { key = "left",   label = L["Blizzard default (left side)"],       point = { "TOPLEFT", "TOPLEFT", 38, -347 } },
  { key = "custom", label = L["Custom (use the sliders below)"] },
}
local INDEX = {}
for i, p in ipairs(POSITIONS) do INDEX[p.key] = i end

local DEFAULTS = { position = "right", x = 0, y = 0, scale = 1.15, version = 2 }
local db

local function Point()
  local p = POSITIONS[INDEX[db.position] or 1]
  if p.key == "custom" then return "CENTER", "CENTER", db.x, db.y end
  return p.point[1], p.point[2], p.point[3], p.point[4]
end

-- Move a frame to the chosen spot. Offsets are in screen units, so divide by the frame's scale.
local function Place(frame)
  local point, rel, x, y = Point()
  local s = frame:GetScale() or 1
  frame:ClearAllPoints()
  frame:SetPoint(point, UIParent, rel, x / s, y / s)
end

local pending
local function Apply()
  local f = _G.GamepadGroupLootRollFrame
  if not f then return end
  if InCombatLockdown() and f:IsProtected() then pending = true return end
  pending = false
  f:SetScale(db.scale)
  Place(f)
end

-- Preview: an outline the size of the roll window, shown for a few seconds.
local preview
local function ShowPreview()
  if not preview then
    preview = CreateFrame("Frame", "UntamedRollPreview", UIParent, "BackdropTemplate")
    preview:SetSize(300, 345)
    preview:SetFrameStrata("DIALOG")
    preview:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
    preview:SetBackdropColor(0.1, 0.1, 0.1, 0.55)
    preview:SetBackdropBorderColor(1, 0.82, 0, 0.9)
    local t = preview:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    t:SetPoint("CENTER")
    t:SetText(L["Loot rolls will appear here"])
    preview:EnableMouse(false)
    preview:Hide()
  end
  preview:SetScale(db.scale)
  Place(preview)
  preview:Show()
  preview.until_ = GetTime() + 6
  preview:SetScript("OnUpdate", function(self)
    if GetTime() >= self.until_ then self:Hide(); self:SetScript("OnUpdate", nil) end
  end)
end

local function Changed()
  Apply()
  ShowPreview()
end

-- Options window. Roll Mover keeps its options in its own small window, not in Blizzard's Settings:
-- on WoW Forever's controller UI an addon page in Settings poisons the face buttons when Settings
-- closes, and opening Settings from addon code does the same.
local options
local function Button(parent, text, w, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 22); b:SetText(text); b:SetScript("OnClick", onClick)
  return b
end

local function RefreshOptions()
  if not options then return end
  for _, b in ipairs(options.posButtons) do
    local fs = b:GetFontString()
    if fs then
      if b.key == db.position then fs:SetTextColor(1, 0.82, 0) else fs:SetTextColor(1, 1, 1) end
    end
  end
  options.size:SetText(string.format(L["Size: %d%%"], math.floor(db.scale * 100 + 0.5)))
end

-- Drag the preview outline to place the roll window anywhere (saved as Custom).
local function StartDragPlace()
  ShowPreview()
  preview.until_ = GetTime() + 600
  preview:EnableMouse(true)
  preview:SetMovable(true)
  preview:RegisterForDrag("LeftButton")
  preview:SetScript("OnDragStart", function(self) self:StartMoving() end)
  preview:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local s = self:GetScale()
    local cx, cy = self:GetCenter()
    local ux, uy = UIParent:GetCenter()
    db.position, db.x, db.y = "custom", math.floor(cx * s - ux + 0.5), math.floor(cy * s - uy + 0.5)
    self:EnableMouse(false)
    self.until_ = GetTime() + 3
    Apply(); RefreshOptions()
    ns.Print(L["Roll window: saved the new spot."])
  end)
  ns.Print(L["Drag the gold outline to where you want loot rolls, then let go."])
end

local function MakeOptions()
  options = CreateFrame("Frame", "UntamedRollOptions", UIParent, "BackdropTemplate")
  options:SetSize(260, 10)
  options:SetPoint("CENTER", 0, 80)
  options:SetFrameStrata("DIALOG")
  options:SetClampedToScreen(true)
  options:EnableMouse(true)
  options:SetMovable(true)
  options:RegisterForDrag("LeftButton")
  options:SetScript("OnDragStart", options.StartMoving)
  options:SetScript("OnDragStop", options.StopMovingOrSizing)
  if options.SetBackdrop then
    options:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
  end
  local title = options:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText(L["Loot roll window"])
  local close = CreateFrame("Button", nil, options, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  local note = options:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  note:SetPoint("TOPLEFT", 12, -28)
  note:SetText(L["Where loot rolls appear:"])
  local y = -46
  options.posButtons = {}
  for _, p in ipairs(POSITIONS) do
    if p.key ~= "custom" then
      local b = Button(options, p.label, 236, function() db.position = p.key; Changed(); RefreshOptions() end)
      b.key = p.key
      b:SetPoint("TOPLEFT", 12, y)
      options.posButtons[#options.posButtons + 1] = b
      y = y - 24
    end
  end
  local drag = Button(options, L["Drag to place it yourself"], 236, StartDragPlace)
  drag.key = "custom"
  drag:SetPoint("TOPLEFT", 12, y)
  options.posButtons[#options.posButtons + 1] = drag
  y = y - 32
  options.size = options:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  options.size:SetPoint("TOPLEFT", 12, y - 4)
  local minus = Button(options, "-", 28, function() db.scale = math.max(0.8, db.scale - 0.05); Changed(); RefreshOptions() end)
  minus:SetPoint("TOPLEFT", 150, y)
  local plus = Button(options, "+", 28, function() db.scale = math.min(1.6, db.scale + 0.05); Changed(); RefreshOptions() end)
  plus:SetPoint("LEFT", minus, "RIGHT", 4, 0)
  y = y - 30
  local prev = Button(options, L["Preview"], 114, ShowPreview)
  prev:SetPoint("TOPLEFT", 12, y)
  local reset = Button(options, L["Reset"], 114, function()
    for k, v in pairs(DEFAULTS) do db[k] = v end
    Changed(); RefreshOptions()
  end)
  reset:SetPoint("LEFT", prev, "RIGHT", 8, 0)
  options:SetHeight(-y + 34)
  options:Hide()
  tinsert(UISpecialFrames, "UntamedRollOptions")   -- Escape closes it
end

local function ToggleOptions()
  if not options then return end
  if options:IsShown() then options:Hide() else RefreshOptions(); options:Show() end
end

ns.RollWindowToggle = function() if options then ToggleOptions() end end

local function Setup()
  db = ns.db.rollMover
  for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
  MakeOptions()
  SLASH_UNTAMEDROLLS1 = "/rollmover"
  SLASH_UNTAMEDROLLS2 = "/rm"
  SlashCmdList.UNTAMEDROLLS = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if INDEX[msg] then
      db.position = msg
      Changed()
      ns.Print(string.format(L["Roll window set to %s."], POSITIONS[INDEX[msg]].label))
    elseif msg == "preview" then ShowPreview()
    else ToggleOptions() end
  end
  Apply()
  -- If anything resets the window when it opens, put it back right after (outside Blizzard's code).
  local f = _G.GamepadGroupLootRollFrame
  if f and f.HookScript then f:HookScript("OnShow", function() C_Timer.After(0, Apply) end) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    -- the standalone Roll Mover is still on: take its settings over, and let it run this one last session
    if ns.TakeOver("RollMover", "RollMoverDB", "rollMover") then return end
    ns.db.rollMover = ns.db.rollMover or {}
    local ok, err = pcall(Setup)
    if not ok then ns.Print("Roll window: " .. tostring(err)) end
  elseif event == "PLAYER_REGEN_ENABLED" and pending and db then
    Apply()
  end
end)
