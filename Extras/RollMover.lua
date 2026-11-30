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

-- Its settings are a page under the gear in Untamed's window (never a page in Blizzard's Settings: on the
-- controller UI an add-on page there poisons the face buttons when Settings closes).
local page
local function RefreshOptions()
  if not (page and db) then return end
  for _, b in ipairs(page.posButtons) do
    if b.SetPrimary then b:SetPrimary(b.key == db.position) end
  end
  page.size:SetText(string.format(L["Size: %d%%"], math.floor(db.scale * 100 + 0.5)))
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

local function BuildPage(panel)
  page = panel
  local note = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  note:SetPoint("TOPLEFT", 12, -10)
  note:SetText(L["Where loot rolls appear:"])
  local y = -36
  panel.posButtons = {}
  for _, p in ipairs(POSITIONS) do
    if p.key ~= "custom" then
      local b = ns.MakeButton(panel, p.label, 300, function() db.position = p.key; Changed(); RefreshOptions() end)
      b.key = p.key
      b:SetPoint("TOPLEFT", 12, y)
      panel.posButtons[#panel.posButtons + 1] = b
      y = y - 30
    end
  end
  local drag = ns.MakeButton(panel, L["Drag to place it yourself (mouse)"], 300, StartDragPlace)
  drag.key = "custom"
  drag:SetPoint("TOPLEFT", 12, y)
  panel.posButtons[#panel.posButtons + 1] = drag
  y = y - 44
  panel.size = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  panel.size:SetPoint("TOPLEFT", 12, y - 5)
  local minus = ns.MakeButton(panel, "-", 40, function() db.scale = math.max(0.8, db.scale - 0.05); Changed(); RefreshOptions() end)
  minus:SetPoint("TOPLEFT", 150, y)
  local plus = ns.MakeButton(panel, "+", 40, function() db.scale = math.min(1.6, db.scale + 0.05); Changed(); RefreshOptions() end)
  plus:SetPoint("LEFT", minus, "RIGHT", 6, 0)
  y = y - 44
  local prev = ns.MakeButton(panel, L["Preview"], 147, ShowPreview)
  prev:SetPoint("TOPLEFT", 12, y)
  local reset = ns.MakeButton(panel, L["Reset"], 147, function()
    for k, v in pairs(DEFAULTS) do db[k] = v end
    Changed(); RefreshOptions()
  end)
  reset:SetPoint("LEFT", prev, "RIGHT", 6, 0)
  local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", 12, y - 40)
  hint:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
  hint:SetJustifyH("LEFT")
  hint:SetText(L["A gold outline shows the spot for a few seconds after each change. The right side is the default: the top middle is where quest and group popups appear, and the controller picks buttons by where they are on screen."])
end
ns.RegisterTab("rolls", L["Loot roll window"], BuildPage, RefreshOptions)
ns.RollWindowToggle = function() ns.UI_Show("rolls") end

local function Setup(old)
  db = ns.db.rollMover
  for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
  -- (while the old Roll Mover still runs this one last session, /rm stays its own)
  if not old then
    SLASH_UNTAMEDROLLS1 = "/rollmover"
    SLASH_UNTAMEDROLLS2 = "/rm"
    SlashCmdList.UNTAMEDROLLS = function(msg)
      msg = (msg or ""):lower():match("^%s*(.-)%s*$")
      if INDEX[msg] then
        db.position = msg
        Changed()
        ns.Print(string.format(L["Roll window set to %s."], POSITIONS[INDEX[msg]].label))
      elseif msg == "preview" then ShowPreview()
      else ns.UI_Show("rolls") end
    end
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
    -- the standalone Roll Mover still on: its settings are copied, and it is off from the next /reload
    local old = ns.TakeOver("RollMover", "RollMoverDB", "rollMover")
    ns.db.rollMover = ns.db.rollMover or {}
    local ok, err = pcall(Setup, old)
    if not ok then ns.Print("Roll window: " .. tostring(err)) end
  elseif event == "PLAYER_REGEN_ENABLED" and pending and db then
    Apply()
  end
end)
