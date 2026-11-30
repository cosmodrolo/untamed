local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- Damage meter, the window: tabs Damage, Taken, Heal, Group and PvP; Total (since the last reset) or Last fight;
-- skill | amount | per second | % columns; your total and damage taken along the bottom (hover it: who hit you).
-- Out of combat it shows Untamed's own totals (Meter/Data.lua); in a fight the game keeps the numbers secret to
-- add-ons, so the running fight is shown straight from the game's meter, updated every half second.
-- Our own frame on UIParent (gamepad safe). Drag the title bar to move it, the corner to make it wider; the mouse
-- wheel scrolls the bars. Compact mode: bars only, right-click for the next tab, Shift + right-click for Total / Last.
---------------------------------------------------------------------------

local M = ns.Meter
local Opt, Set = M.Opt, M.Set
local GOLD, MUTED, WHITE = "|cffffd140", "|cff8f8f99", "|cffffffff"
local TITLE_H, SUB_H, HEAD_H, FOOT_H = 20, 18, 14, 16
local TABS = {
  { key = "dmg", label = L["Damage"] }, { key = "taken", label = L["Taken"] }, { key = "heal", label = L["Heal"] },
  { key = "group", label = L["Group"] }, { key = "pvp", label = L["PvP"] },
}
local PER = { dmg = L["DPS"], taken = L["DTPS"], heal = L["HPS"], group = L["per sec"] }
local FIRST = { dmg = L["Skill"], taken = L["Skill (who)"], heal = L["Skill"], group = L["Player"] }
local COLORS = { dmg = { 0.85, 0.45, 0.25 }, taken = { 0.75, 0.25, 0.25 }, heal = { 0.35, 0.75, 0.35 }, pet = { 0.95, 0.62, 0.25 } }

local win
local scroll = 0
local viewPlace          -- nil: where you are; "world" / "dungeon": the other place's totals
local pvpPick            -- a PvP fight opened from the PvP tab
local lastCombat = 0
local live = false

local function Secret(v) return ns.IsSecret and ns.IsSecret(v) end
local function ClassColor(cls)
  local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
  if c then return c.r, c.g, c.b end
end

local function Text(parent, size, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  local file = fs:GetFont()
  fs:SetFont(file or STANDARD_TEXT_FONT, size or 11, "")
  fs:SetShadowColor(0, 0, 0, 1); fs:SetShadowOffset(1, -1)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

local function TabsShown()
  local out = {}
  for _, t in ipairs(TABS) do
    if (t.key ~= "pvp" or Opt("showPvPTab")) and (t.key ~= "group" or Opt("showGroupTab")) then out[#out + 1] = t end
  end
  return out
end

local function CurrentPlace() return viewPlace or M.Place() end
local function Bucket()
  local m = M.Store()
  if not m then return nil end
  if Opt("sub") == "last" then return M.LastBucket() end
  if CurrentPlace() == "dungeon" then return m.dungeon end
  return m.world
end

---------------------------------------------------------------------------
-- building
---------------------------------------------------------------------------
local function SmallButton(parent, text, w, onClick, tip)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 16)
  b.text = Text(b, 10, "CENTER")
  b.text:SetPoint("CENTER")
  b.text:SetText(text)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(); hl:SetColorTexture(1, 0.82, 0.25, 0.18)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", onClick)
  if tip then
    b:SetScript("OnEnter", function(self) if ns.ShowTooltip then ns.ShowTooltip(self, tip) end; if M.Wake then M.Wake() end end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  return b
end

local function SavePlace()
  local x, y = win:GetLeft(), win:GetTop()
  if x and y then Set("pos", { x, y }) end
end
local function Place()
  win:SetScale(Opt("scale"))
  win:ClearAllPoints()
  local p = Opt("pos")
  if p then win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
  else win:SetPoint("RIGHT", UIParent, "RIGHT", -40, -120) end
end

-- the reset menu: what to reset, then a second click to be sure
local resetMenu
local function ResetMenu(anchor)
  if not resetMenu then
    resetMenu = CreateFrame("Frame", nil, UIParent)
    resetMenu:SetFrameStrata("DIALOG")
    resetMenu:SetSize(170, 108)
    ns.Skin(resetMenu, ns.Theme.deep, 0.97, ns.Theme.line, 1)
    resetMenu.title = Text(resetMenu, 11)
    resetMenu.title:SetPoint("TOPLEFT", 8, -6)
    resetMenu.buttons = {}
    for i, w in ipairs({ { "world", L["Open world"] }, { "dungeon", L["Dungeon"] }, { "all", L["Everything"] }, { nil, L["Cancel"] } }) do
      local b = SmallButton(resetMenu, w[2], 154, function(self)
        if not w[1] then resetMenu:Hide() return end
        if resetMenu.armed ~= w[1] then
          resetMenu.armed = w[1]
          for _, o in ipairs(resetMenu.buttons) do o.text:SetText(o.label) end
          self.text:SetText(GOLD .. L["Click again to reset"] .. "|r")
          return
        end
        M.Reset(w[1]); resetMenu:Hide()
        ns.Print(string.format(L["Damage meter: %s reset."], w[2]))
      end)
      b.label = w[2]
      b:SetPoint("TOPLEFT", 8, -22 - (i - 1) * 20)
      resetMenu.buttons[i] = b
    end
  end
  resetMenu.armed = nil
  for _, o in ipairs(resetMenu.buttons) do o.text:SetText(o.label) end
  resetMenu.title:SetText(GOLD .. L["Reset which numbers?"] .. "|r")
  resetMenu:ClearAllPoints()
  resetMenu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
  resetMenu:Show()
end
M.ResetMenu = ResetMenu

local Refresh

local function NextTab(dir)
  local list = TabsShown()
  local cur = Opt("tab")
  for i, t in ipairs(list) do
    if t.key == cur then Set("tab", list[(i - 1 + (dir or 1)) % #list + 1].key) return end
  end
  Set("tab", list[1].key)
end
M.NextTab = NextTab
local function ToggleSub() Set("sub", Opt("sub") == "last" and "total" or "last") end

local function Build()
  win = CreateFrame("Frame", "UntamedDamageMeter", UIParent)
  win:SetFrameStrata("MEDIUM")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:SetResizable(true)
  win:SetSize(Opt("width"), 200)
  ns.Skin(win, ns.Theme.window, 1, ns.Theme.line, 0.9)
  win:EnableMouse(true)
  win:SetScript("OnEnter", function() if M.Wake then M.Wake() end end)
  win:SetScript("OnMouseWheel", function(_, d) scroll = math.max(0, scroll - d); Refresh() end)
  win:EnableMouseWheel(true)

  -- title bar: the place, the tabs, and the buttons
  local tb = CreateFrame("Frame", nil, win)
  tb:SetPoint("TOPLEFT"); tb:SetPoint("TOPRIGHT"); tb:SetHeight(TITLE_H)
  ns.Skin(tb, ns.Theme.bar, 1)
  tb:EnableMouse(true)
  tb:RegisterForDrag("LeftButton")
  tb:SetScript("OnDragStart", function() win:StartMoving() end)
  tb:SetScript("OnDragStop", function() win:StopMovingOrSizing(); SavePlace(); Place() end)
  tb:SetScript("OnEnter", function() if M.Wake then M.Wake() end end)
  win.titleBar = tb
  win.place = SmallButton(tb, "", 70, function()
    local here = M.Place()
    viewPlace = (CurrentPlace() == here) and (here == "world" and "dungeon" or "world") or nil
    scroll = 0; Refresh()
  end, { L["Place"], L["Click to see the other place's totals: the open world or your dungeon run. Click again to come back."] })
  win.place:SetPoint("LEFT", 2, 0)
  win.tabs = {}
  for i, t in ipairs(TABS) do
    local b = SmallButton(tb, t.label, 44, function() Set("tab", t.key); pvpPick = nil; scroll = 0 end)
    b.key = t.key
    win.tabs[i] = b
  end
  local x = -2
  local function Right(text, w, fn, tip)
    local b = SmallButton(tb, text, w, fn, tip)
    b:SetPoint("RIGHT", x, 0)
    x = x - w - 1
    return b
  end
  Right("x", 16, function() Set("shown", false) end, { L["Close"], L["/ut dmg brings it back."] })
  Right("-", 16, function() Set("compact", true) end, { L["Compact"], L["Bars only. Right-click for the next tab, Shift + right-click for Total / Last fight. Hover it for the buttons."] })
  win.cog = Right("S", 16, function() if ns.UI_Show then ns.UI_Show("meter") end end, { L["Settings"], L["The damage meter's settings, in Untamed's window."] })
  win.reset = Right("R", 16, function(self) ResetMenu(self) end, { L["Reset"], L["Open world, dungeon or everything."] })
  Right("H", 16, function() if ns.UI_Show then ns.UI_Show("meterhist") end end, { L["History"], L["Your last dungeon runs and logins, and PvP."] })

  -- sub tabs: Total | Last fight, and on Group: Damage | Taken | Heal
  local sb = CreateFrame("Frame", nil, win)
  sb:SetPoint("TOPLEFT", 0, -TITLE_H); sb:SetPoint("TOPRIGHT", 0, -TITLE_H); sb:SetHeight(SUB_H)
  win.subBar = sb
  win.subTotal = SmallButton(sb, L["Total"], 50, function() Set("sub", "total") end)
  win.subTotal:SetPoint("LEFT", 4, 0)
  win.subLast = SmallButton(sb, L["Last fight"], 70, function() Set("sub", "last") end)
  win.subLast:SetPoint("LEFT", win.subTotal, "RIGHT", 2, 0)
  win.groupKinds = {}
  for i, k in ipairs({ { "dmg", L["Damage"] }, { "taken", L["Taken"] }, { "heal", L["Heal"] } }) do
    local b = SmallButton(sb, k[2], 50, function() Set("groupKind", k[1]) end)
    b.key = k[1]
    b:SetPoint("RIGHT", -4 - (3 - i) * 52, 0)
    win.groupKinds[i] = b
  end
  win.liveTag = Text(sb, 10, "RIGHT")
  win.liveTag:SetPoint("RIGHT", -6, 0)

  -- column headers
  local hd = CreateFrame("Frame", nil, win)
  hd:SetHeight(HEAD_H)
  win.head = hd
  hd.name = Text(hd, 10); hd.name:SetPoint("LEFT", 6, 0)
  hd.pct = Text(hd, 10, "RIGHT"); hd.pct:SetPoint("RIGHT", -6, 0); hd.pct:SetWidth(36)
  hd.per = Text(hd, 10, "RIGHT"); hd.per:SetPoint("RIGHT", hd.pct, "LEFT", -2, 0); hd.per:SetWidth(46)
  hd.amt = Text(hd, 10, "RIGHT"); hd.amt:SetPoint("RIGHT", hd.per, "LEFT", -2, 0); hd.amt:SetWidth(56)

  win.rows = {}
  -- the bottom bar
  local ft = CreateFrame("Frame", nil, win)
  ft:SetHeight(FOOT_H)
  ft:SetPoint("BOTTOMLEFT"); ft:SetPoint("BOTTOMRIGHT")
  ns.Skin(ft, ns.Theme.bar, 1)
  win.foot = ft
  ft.left = Text(ft, 10); ft.left:SetPoint("LEFT", 6, 0)
  ft.right = CreateFrame("Button", nil, ft)
  ft.right:SetHeight(FOOT_H)
  ft.right:SetPoint("RIGHT", -18, 0)
  ft.right.text = Text(ft.right, 10, "RIGHT")
  ft.right.text:SetPoint("RIGHT")
  ft.right:SetScript("OnEnter", function(self) if M.ShowAttackers then M.ShowAttackers(self) end end)
  ft.right:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- the corner: wider or narrower
  local grip = CreateFrame("Button", nil, win)
  grip:SetSize(12, 12)
  grip:SetPoint("BOTTOMRIGHT", -1, 1)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetFrameLevel(ft:GetFrameLevel() + 5)
  grip:SetScript("OnMouseDown", function()
    local left = win:GetLeft()
    grip:SetScript("OnUpdate", function()
      local cx = GetCursorPosition() / win:GetEffectiveScale()
      local w = math.max(220, math.min(600, cx - left))
      win:SetWidth(w)
      Set("width", math.floor(w))
    end)
  end)
  grip:SetScript("OnMouseUp", function() grip:SetScript("OnUpdate", nil); Refresh() end)
  win.grip = grip

  -- compact mode: a strip that fades in above the bars while the mouse is on the window
  local strip = CreateFrame("Frame", nil, win)
  strip:SetHeight(16)
  strip:SetPoint("BOTTOMLEFT", win, "TOPLEFT", 0, 1); strip:SetPoint("BOTTOMRIGHT", win, "TOPRIGHT", 0, 1)
  ns.Skin(strip, ns.Theme.bar, 0.95)
  strip:EnableMouse(true)
  strip:RegisterForDrag("LeftButton")
  strip:SetScript("OnDragStart", function() win:StartMoving() end)
  strip:SetScript("OnDragStop", function() win:StopMovingOrSizing(); SavePlace(); Place() end)
  strip.label = Text(strip, 10); strip.label:SetPoint("LEFT", 4, 0)
  local sx = -2
  for _, d in ipairs({ { L["Full"], 30, function() Set("compact", false) end }, { "x", 16, function() Set("shown", false) end },
    { "S", 16, function() if ns.UI_Show then ns.UI_Show("meter") end end }, { "R", 16, function(self) ResetMenu(self) end },
    { "H", 16, function() if ns.UI_Show then ns.UI_Show("meterhist") end end }, { ">", 16, function() NextTab(1) end },
    { L["Total / Last"], 64, function() ToggleSub() end } }) do
    local b = SmallButton(strip, d[1], d[2], d[3])
    b:SetPoint("RIGHT", sx, 0)
    sx = sx - d[2] - 1
  end
  strip:Hide()
  win.strip = strip
  Place()
end

---------------------------------------------------------------------------
-- rows
---------------------------------------------------------------------------
local function Row(i)
  local r = win.rows[i]
  if r then return r end
  r = CreateFrame("StatusBar", nil, win)
  r:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  r:SetMinMaxValues(0, 1)
  local bg = r:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(); bg:SetColorTexture(1, 1, 1, 0.04)
  r.icon = r:CreateTexture(nil, "OVERLAY")
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.pct = Text(r, 11, "RIGHT")
  r.per = Text(r, 11, "RIGHT")
  r.amt = Text(r, 11, "RIGHT")
  r.name = Text(r, 11)
  r:EnableMouse(true)
  r:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" then
      if IsShiftKeyDown() then ToggleSub() else NextTab(1) end
    elseif self.onClick then self.onClick() end
  end)
  r:SetScript("OnEnter", function(self)
    if M.Wake then M.Wake() end
    if self.tip then ns.ShowTooltip(self, self.tip) end
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  win.rows[i] = r
  return r
end

local function LayoutRow(r, top, h, fs)
  local w = win:GetWidth()
  r:ClearAllPoints()
  r:SetPoint("TOPLEFT", 4, top); r:SetPoint("TOPRIGHT", -4, top)
  r:SetHeight(h)
  local icons = Opt("icons")
  r.icon:SetSize(h, h); r.icon:ClearAllPoints(); r.icon:SetPoint("LEFT"); r.icon:SetShown(icons)
  for _, t in ipairs({ r.pct, r.per, r.amt, r.name }) do
    local file = t:GetFont()
    t:SetFont(file or STANDARD_TEXT_FONT, fs, "")
  end
  r.pct:ClearAllPoints(); r.pct:SetPoint("RIGHT", -2, 0); r.pct:SetWidth(36)
  r.per:ClearAllPoints(); r.per:SetPoint("RIGHT", r.pct, "LEFT", -2, 0); r.per:SetWidth(w > 260 and 46 or 0); r.per:SetShown(w > 260)
  r.amt:ClearAllPoints(); r.amt:SetPoint("RIGHT", w > 260 and r.per or r.pct, "LEFT", -2, 0); r.amt:SetWidth(56)
  r.name:ClearAllPoints(); r.name:SetPoint("LEFT", icons and r.icon or r, icons and "RIGHT" or "LEFT", 4, 0); r.name:SetPoint("RIGHT", r.amt, "LEFT", -4, 0)
end

local function Pct(p) return p and string.format("%.1f%%", p) or "" end

-- fill a row from a plain list row
local function FillRow(r, row, max, kind)
  local c = COLORS[kind] or COLORS.dmg
  local cr, cg, cb = ClassColor(row.cls)
  if kind == "group" and cr then c = { cr, cg, cb }
  elseif row.owner and row.owner ~= "" then c = COLORS.pet end
  r:SetStatusBarColor(c[1] * 0.8, c[2] * 0.8, c[3] * 0.8, 0.9)
  r:SetMinMaxValues(0, math.max(1, max))
  r:SetValue(row.a)
  r.icon:SetTexture(row.icon or (kind == "group" and row.cls and "Interface\\Icons\\ClassIcon_" .. row.cls:sub(1, 1) .. row.cls:sub(2):lower()) or "Interface\\Icons\\INV_Misc_QuestionMark")
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.name:SetText(row.label)
  r.amt:SetText(M.Num(row.a))
  r.per:SetText(row.perSec and M.Num(row.perSec) or "")
  r.pct:SetText(Pct(row.pct))
  r.tip, r.onClick = row.tip, row.onClick
end

-- in a fight: the game's own rows, numbers passed straight through (they're secret)
local function FillLiveRow(r, sp, maxAmount, kind, isSource)
  local c = COLORS[kind] or COLORS.dmg
  if isSource then
    local cr, cg, cb = ClassColor(sp.classFilename)
    if cr then c = { cr, cg, cb } end
  end
  r:SetStatusBarColor(c[1] * 0.8, c[2] * 0.8, c[3] * 0.8, 0.9)
  pcall(r.SetMinMaxValues, r, 0, maxAmount)
  pcall(r.SetValue, r, sp.totalAmount)
  if isSource then
    local cls = sp.classFilename
    r.icon:SetTexture(cls and cls ~= "" and ("Interface\\Icons\\ClassIcon_" .. cls:sub(1, 1) .. cls:sub(2):lower()) or "Interface\\Icons\\INV_Misc_QuestionMark")
    if not pcall(r.name.SetText, r.name, sp.name) then r.name:SetText("?") end
  else
    r.icon:SetTexture(M.SpellIcon(sp.spellID) or "Interface\\Icons\\INV_Misc_QuestionMark")
    local name = (function() local ok, n = pcall(C_Spell.GetSpellName, sp.spellID) return ok and n or "?" end)()
    if not pcall(r.name.SetFormattedText, r.name, "%s |cffffa040%s|r", name, sp.creatureName or "") then pcall(r.name.SetText, r.name, name) end
  end
  local okA = AbbreviateLargeNumbers and pcall(function() r.amt:SetText(AbbreviateLargeNumbers(sp.totalAmount)) end)
  if not okA then if not pcall(r.amt.SetFormattedText, r.amt, "%d", sp.totalAmount) then r.amt:SetText("") end end
  local okP = AbbreviateLargeNumbers and sp.amountPerSecond ~= nil and pcall(function() r.per:SetText(AbbreviateLargeNumbers(sp.amountPerSecond)) end)
  if not okP then r.per:SetText("") end
  r.pct:SetText("")
  r.tip, r.onClick = nil, nil
end

---------------------------------------------------------------------------
-- PvP tab
---------------------------------------------------------------------------
local function ClassName(name, cls)
  local cr, cg, cb = ClassColor(cls)
  if cr then return string.format("|cff%02x%02x%02x%s|r", cr * 255, cg * 255, cb * 255, name) end
  return name
end
M.ClassName = ClassName

local function Ago(t)
  local d = time() - (t or 0)
  if d < 3600 then return string.format(L["%d min ago"], math.floor(d / 60)) end
  if d < 86400 then return string.format(L["%d h ago"], math.floor(d / 3600)) end
  return date("%b %d", t)
end
M.Ago = Ago

-- a fight's detail lines: your damage (pet in it), each enemy player's damage to you, your healing
function M.PvPDetail(rec)
  local rows = {}
  local secs = math.max(1, rec.secs or 0)
  rows[#rows + 1] = { label = GOLD .. L["Your damage"] .. "|r", a = rec.dmg or 0, perSec = (rec.dmg or 0) / secs, kind = "dmg" }
  local list = {}
  for name, t in pairs(rec.taken or {}) do list[#list + 1] = { name = name, t = t } end
  table.sort(list, function(a, b) return a.t.a > b.t.a end)
  for _, x in ipairs(list) do
    local tip = { x.name }
    local sp = {}
    for n, a in pairs(x.t.spells or {}) do sp[#sp + 1] = { n, a } end
    table.sort(sp, function(a, b) return a[2] > b[2] end)
    for _, s in ipairs(sp) do tip[#tip + 1] = s[1] .. "  " .. M.Num(s[2]) end
    rows[#rows + 1] = { label = ClassName(x.name, x.t.cls) .. MUTED .. " " .. L["hit you"] .. "|r", a = x.t.a, perSec = x.t.a / secs, kind = "taken", cls = x.t.cls, tip = tip }
  end
  rows[#rows + 1] = { label = GOLD .. L["Your healing"] .. "|r", a = rec.heal or 0, perSec = (rec.heal or 0) / secs, kind = "heal" }
  return rows
end

local function PvPRows()
  local m = M.Store()
  local rows = {}
  if pvpPick then
    rows[#rows + 1] = { label = GOLD .. "< " .. L["Back"] .. "|r  " .. MUTED .. (pvpPick.zone or "") .. ", " .. date("%H:%M %b %d", pvpPick.at or 0) .. "|r", a = 0, onClick = function() pvpPick = nil; Refresh() end }
    for _, r in ipairs(M.PvPDetail(pvpPick)) do rows[#rows + 1] = r end
    return rows
  end
  local k = m.kills
  rows[#rows + 1] = { label = GOLD .. string.format(L["This login: %d kills, %d deaths"], M.sessionKills or 0, M.sessionDeaths or 0) .. "|r", a = 0 }
  rows[#rows + 1] = { label = MUTED .. L["World"] .. "|r", a = 0 }
  for _, f in ipairs(m.pvpWorld) do
    local who = {}
    for _, x in ipairs(f.kills or {}) do who[#who + 1] = ClassName(x.name, x.cls) end
    rows[#rows + 1] = { label = (f.died and "|cffff5050" .. L["died"] .. "|r " or "") .. (#who > 0 and (L["killed"] .. " " .. table.concat(who, ", ")) or (f.zone or "")),
      a = f.dmg or 0, perSec = (f.dmg or 0) / math.max(1, f.secs or 1), kind = "dmg", onClick = function() pvpPick = f; Refresh() end,
      tip = { f.zone or "", Ago(f.at) } }
  end
  rows[#rows + 1] = { label = MUTED .. L["Battlegrounds and arenas"] .. "|r", a = 0 }
  for _, mt in ipairs(m.pvpBG) do
    rows[#rows + 1] = { label = (mt.zone or "") .. MUTED .. "  " .. string.format(L["%d kills, %d deaths"], #(mt.kills or {}), mt.deaths or 0) .. "|r",
      a = mt.dmg or 0, perSec = (mt.dmg or 0) / math.max(1, mt.secs or 1), kind = "dmg",
      onClick = function() pvpPick = { zone = mt.zone, at = mt.at, secs = mt.secs, dmg = mt.dmg, heal = mt.heal, taken = M.MatchTaken(mt) }; Refresh() end }
  end
  return rows
end

function M.MatchTaken(mt)
  local out = {}
  for _, f in ipairs(mt.fights or {}) do
    for name, t in pairs(f.taken or {}) do
      local o = out[name] or { a = 0, cls = t.cls, spells = {} }
      o.a = o.a + t.a
      for n, a in pairs(t.spells or {}) do o.spells[n] = (o.spells[n] or 0) + a end
      out[name] = o
    end
  end
  return out
end

---------------------------------------------------------------------------
-- refresh
---------------------------------------------------------------------------
local function ShouldShow()
  if not Opt("shown") then return false end
  local place = M.Place()
  if place == "dungeon" and not Opt("dungeonShow") then return false end
  if place == "world" and not Opt("worldShow") then return false end
  if Opt("hideSolo") and not (IsInGroup and IsInGroup()) then return false end
  if Opt("hideCombat") and InCombatLockdown() then return false end
  if Opt("hidePvP") then local _, k = IsInInstance(); if k == "pvp" or k == "arena" then return false end end
  if Opt("hideResting") and IsResting and IsResting() then return false end
  return true
end

local function LiveSource(kind)
  local guid = UnitGUID("player")
  local ok, src = pcall(C_DamageMeter.GetCombatSessionSourceFromType, M.SessionType("Current"), M.TYPE[kind](), guid)
  if ok and type(src) == "table" then return src end
end
local function LiveGroup(kind)
  local ok, s = pcall(C_DamageMeter.GetCombatSessionFromType, M.SessionType("Current"), M.TYPE[kind]())
  if ok and type(s) == "table" then return s end
end

Refresh = function()
  if not win then return end
  if not ShouldShow() then win:Hide() return end
  win:Show()
  win:SetAlpha(win:GetAlpha())
  ns.Skin(win, ns.Theme.window, Opt("opacity"), ns.Theme.line, 0.9)
  local compact = Opt("compact")
  local tab = Opt("tab")
  local sub = Opt("sub")
  local inFight = InCombatLockdown()
  win.titleBar:SetShown(not compact)
  win.subBar:SetShown(not compact and tab ~= "pvp")
  win.head:SetShown(not compact and tab ~= "pvp")
  win.foot:SetShown(not compact)
  win.grip:SetShown(not compact)
  win:SetWidth(Opt("width"))

  -- title bar
  local here = M.Place()
  local place = CurrentPlace()
  local m = M.Store()
  local pname = place == "dungeon" and (m and m.dungeon and m.dungeon.label or L["Dungeon"]) or L["World"]
  win.place.text:SetText((place ~= here and GOLD or WHITE) .. pname .. "|r")
  win.place:SetWidth(math.min(90, (win.place.text:GetStringWidth() or 60) + 10))
  local prev = win.place
  for _, b in ipairs(win.tabs) do
    local show = false
    for _, t in ipairs(TabsShown()) do if t.key == b.key then show = true end end
    b:SetShown(show)
    if show then
      b:ClearAllPoints(); b:SetPoint("LEFT", prev, "RIGHT", 1, 0); prev = b
      b.text:SetText((b.key == tab and GOLD or MUTED) .. TABS[(function() for i, t in ipairs(TABS) do if t.key == b.key then return i end end end)()].label .. "|r")
      b:SetWidth((b.text:GetStringWidth() or 30) + 8)
    end
  end
  win.subTotal.text:SetText((sub ~= "last" and GOLD or MUTED) .. L["Total"] .. "|r")
  win.subLast.text:SetText((sub == "last" and GOLD or MUTED) .. L["Last fight"] .. "|r")
  for _, b in ipairs(win.groupKinds) do
    b:SetShown(tab == "group")
    b.text:SetText((Opt("groupKind") == b.key and GOLD or MUTED) .. ({ dmg = L["Damage"], taken = L["Taken"], heal = L["Heal"] })[b.key] .. "|r")
  end
  live = inFight and tab ~= "pvp" and (sub == "last" or tab == "group")
  win.liveTag:SetShown(tab ~= "group")
  win.liveTag:SetText(live and ("|cffff6060" .. L["live"] .. "|r") or "")
  win.head.name:SetText(MUTED .. (FIRST[tab] or "") .. "|r")
  win.head.amt:SetText(MUTED .. ((tab == "taken") and L["Taken"] or (tab == "heal" and L["Healing"]) or L["Amount"]) .. "|r")
  win.head.per:SetText(MUTED .. (PER[tab] or "") .. "|r")
  win.head.pct:SetText(MUTED .. "%|r")
  win.head.per:SetShown(Opt("width") > 260)

  -- the rows
  local h, gap, fs = Opt("barHeight"), Opt("spacing"), Opt("fontSize")
  local maxBars = Opt("maxBars")
  local top = compact and -2 or -(TITLE_H + (tab ~= "pvp" and (SUB_H + HEAD_H) or 0)) - 2
  if not compact and tab ~= "pvp" then
    win.head:ClearAllPoints()
    win.head:SetPoint("TOPLEFT", 4, -(TITLE_H + SUB_H)); win.head:SetPoint("TOPRIGHT", -4, -(TITLE_H + SUB_H))
  end
  local n = 0
  local kind = tab == "group" and "group" or tab
  local footLeft, footRight
  local bucket = Bucket()
  if tab == "pvp" then
    local rows = PvPRows()
    local max = 1
    for _, r in ipairs(rows) do max = math.max(max, r.a or 0) end
    scroll = math.min(scroll, math.max(0, #rows - maxBars))
    for i = 1, math.min(maxBars, #rows - scroll) do
      local row = rows[i + scroll]
      n = n + 1
      local r = Row(n)
      LayoutRow(r, top - (n - 1) * (h + gap), h, fs)
      FillRow(r, row, max, row.kind or "dmg")
      if (row.a or 0) == 0 then r.amt:SetText(""); r.per:SetText(""); r.pct:SetText(""); r.icon:SetShown(false); r:SetStatusBarColor(0, 0, 0, 0) end
      r:Show()
    end
  elseif live then
    local spells, maxA
    if tab == "group" then
      local s = LiveGroup(Opt("groupKind"))
      spells, maxA = s and s.combatSources, s and s.maxAmount
    else
      local src = LiveSource(tab)
      spells, maxA = src and src.combatSpells, src and src.maxAmount
    end
    if type(spells) == "table" then
      for i = 1 + scroll, math.min(#spells, scroll + maxBars) do
        n = n + 1
        local r = Row(n)
        LayoutRow(r, top - (n - 1) * (h + gap), h, fs)
        r.icon:SetShown(Opt("icons"))
        FillLiveRow(r, spells[i], maxA, tab == "group" and Opt("groupKind") or tab, tab == "group")
        r:Show()
      end
    end
  else
    local rows, total, secs = M.Rows(bucket, kind, Opt("groupKind"))
    local bySource = sub == "last" and (kind == "dmg" or kind == "heal") and Opt("lastBy") ~= "skill"
    if bySource and bucket then rows = M.SourceRows(bucket[kind], bucket.secs, kind) end
    scroll = math.min(scroll, math.max(0, #rows - maxBars))
    local max = rows[1] and rows[1].a or 1
    local lastOwner
    for i = 1 + scroll, math.min(#rows, scroll + maxBars) do
      local row = rows[i]
      -- pets in a section of their own: a heading line where the owner changes
      if not bySource and Opt("pets") == "section" and kind ~= "taken" and kind ~= "group" and (row.owner or "") ~= (lastOwner or "") and n < maxBars then
        lastOwner = row.owner or ""
        n = n + 1
        local hr = Row(n)
        LayoutRow(hr, top - (n - 1) * (h + gap), h, fs)
        hr:SetStatusBarColor(0, 0, 0, 0); hr:SetValue(0); hr.icon:SetShown(false)
        hr.name:SetText(GOLD .. (lastOwner == "" and L["You"] or lastOwner) .. "|r"); hr.amt:SetText(""); hr.per:SetText(""); hr.pct:SetText("")
        hr.tip, hr.onClick = nil, nil
        hr:Show()
      end
      if n >= maxBars then break end
      n = n + 1
      local r = Row(n)
      LayoutRow(r, top - (n - 1) * (h + gap), h, fs)
      FillRow(r, row, max, kind == "group" and "group" or kind)
      r:Show()
    end
    if n == 0 then
      n = 1
      local r = Row(1)
      LayoutRow(r, top, h, fs)
      r:SetStatusBarColor(0, 0, 0, 0); r:SetValue(0); r.icon:SetShown(false)
      r.name:SetText(MUTED .. (inFight and sub ~= "last" and L["Totals come in when the fight is over."] or L["Nothing yet."]) .. "|r")
      r.amt:SetText(""); r.per:SetText(""); r.pct:SetText(""); r.tip, r.onClick = nil, nil
      r:Show()
    end
  end
  for i = n + 1, #win.rows do win.rows[i]:Hide() end

  -- the bottom bar: your total and its rate, and damage taken
  if not compact then
    local b = bucket
    local secs = b and b.secs or 0
    local dmg = b and M.Total(b.dmg) or 0
    local taken = b and M.Total(b.taken) or 0
    if tab == "heal" then dmg = b and M.Total(b.heal) or 0 end
    footLeft = (tab == "heal" and L["Healing"] or L["Damage"]) .. " " .. WHITE .. M.Num(dmg) .. "|r" .. (secs > 0 and (MUTED .. " (" .. M.Num(dmg / secs) .. "/s)|r") or "")
    if inFight and not live then
      -- this fight on top of the total, straight from the game
      local src = LiveSource(tab == "heal" and "heal" or "dmg")
      if src and AbbreviateLargeNumbers then
        local ok = pcall(function() win.foot.left:SetFormattedText("%s  |cffff6060+%s|r", footLeft, AbbreviateLargeNumbers(src.totalAmount)) end)
        if ok then footLeft = nil end
      end
    end
    footRight = L["Taken"] .. " " .. WHITE .. M.Num(taken) .. "|r"
    if live and sub == "last" then
      -- Last fight during a fight: the bottom line adds up this fight live (the game's own sums, passed through
      -- untouched since they're secret in combat), not the fight before it (2.71.1)
      local word = tab == "heal" and L["Healing"] or L["Damage"]
      local src = LiveSource(tab == "heal" and "heal" or "dmg")
      if src and AbbreviateLargeNumbers then
        local ok = pcall(function()
          win.foot.left:SetFormattedText("%s %s%s|r %s(%s/s)|r", word, WHITE, AbbreviateLargeNumbers(src.totalAmount), MUTED,
            AbbreviateLargeNumbers(src.amountPerSecond))
        end)
        if not ok then ok = pcall(function() win.foot.left:SetFormattedText("%s %s%s|r", word, WHITE, AbbreviateLargeNumbers(src.totalAmount)) end) end
        if ok then footLeft = nil end
      else
        footLeft = word .. " " .. WHITE .. "0|r"
      end
      local tk = LiveSource("taken")
      if tk and AbbreviateLargeNumbers then
        local ok = pcall(function() win.foot.right.text:SetFormattedText("%s %s%s|r", L["Taken"], WHITE, AbbreviateLargeNumbers(tk.totalAmount)) end)
        if ok then footRight = nil end
      end
    end
    if footLeft then win.foot.left:SetText(footLeft) end
    if footRight then win.foot.right.text:SetText(footRight) end
    -- the width of a secret text is secret too (the live damage taken in a fight): a fixed width then (2.72.0)
    local okW, wdt = pcall(function() local v = win.foot.right.text:GetStringWidth(); return (v or 60) + 2 end)
    win.foot.right:SetWidth(okW and type(wdt) == "number" and not ns.IsSecret(wdt) and wdt or 90)
    win.foot.right.bucket = b
  end

  local height = (compact and 4 or (TITLE_H + (tab ~= "pvp" and (SUB_H + HEAD_H) or 0) + FOOT_H + 6)) + n * (h + gap)
  win:SetHeight(height)
  win.strip.label:SetText(GOLD .. (TABS[(function() for i, t in ipairs(TABS) do if t.key == tab then return i end end return 1 end)()].label) .. "|r " .. MUTED .. (sub == "last" and L["Last fight"] or L["Total"]) .. "|r")
end
M.Refresh = Refresh

-- who hit you (the bottom bar's damage taken)
function M.ShowAttackers(owner)
  local list = M.Attackers(owner.bucket)
  local tip = { L["Who hit you"] }
  for i, w in ipairs(list) do
    if i > 10 then break end
    tip[#tip + 1] = ClassName(w.name, w.cls) .. "  " .. M.Num(w.a)
    for j, s in ipairs(w.spells) do
      if j > 3 then break end
      tip[#tip + 1] = "    " .. MUTED .. s.name .. "  " .. M.Num(s.a) .. "|r"
    end
  end
  if #list == 0 then tip[#tip + 1] = L["Nothing hit you yet."] end
  ns.ShowTooltip(owner, tip)
end

---------------------------------------------------------------------------
-- fading, click-through, live updates
---------------------------------------------------------------------------
local hoverTill = 0
function M.Wake() hoverTill = GetTime() + 2 end
local tick = 0
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, e)
  if not win then return end
  tick = tick + e
  if tick < 0.5 then return end
  tick = 0
  local inFight = InCombatLockdown()
  if inFight then lastCombat = GetTime() end
  if live or (inFight and win:IsShown()) then Refresh() end
  -- fading out of combat; the mouse brings it back
  local over = win:IsMouseOver() or (win.strip:IsShown() and win.strip:IsMouseOver())
  if over then M.Wake() end
  local awake = inFight or GetTime() < hoverTill or not Opt("fade") or GetTime() - lastCombat < Opt("fadeAfter")
  win:SetAlpha(awake and 1 or 0.25)
  win.strip:SetShown(Opt("compact") and GetTime() < hoverTill)
  if not inFight then win:EnableMouse(true) else win:EnableMouse(not Opt("clickThrough")) end
end)

function M.OnCombat(on)
  lastCombat = GetTime()
  if on then scroll = 0 end
  Refresh()
end
function M.OnChange() if win then Refresh() end end
-- entering a place: its preset tab
function M.OnPlace()
  viewPlace = nil
  local want = Opt(M.Place() == "dungeon" and "dungeonTab" or "worldTab")
  if want and want ~= "" then
    local tab, sub = want:match("^(%w+):?(%w*)$")
    if tab then ns.db.meter = ns.db.meter or {}; ns.db.meter.tab = tab; if sub ~= "" then ns.db.meter.sub = sub end end
  end
  Refresh()
end

ns.On("LOGIN", function()
  if not M.Available() then return end
  ns.db.meter = ns.db.meter or {}
  Build()
  Refresh()
end)

-- /ut dmg [history | pvp | reset world|dungeon|all | compact | total | last | taken | group | heal]
function ns.MeterCommand(arg)
  arg = (arg or ""):lower()
  if not M.Available() then ns.Print(L["The game's damage meter isn't available here."]) return end
  if arg == "" then Set("shown", not Opt("shown")); if Opt("shown") and not win:IsShown() then ns.Print(L["The damage meter is on, but hidden by a rule in its settings (solo, combat, resting, battlegrounds)."]) end
  elseif arg == "history" then ns.UI_Show("meterhist")
  elseif arg == "pvp" or arg == "taken" or arg == "group" or arg == "heal" or arg == "dmg" then Set("shown", true); Set("tab", arg)
  elseif arg == "total" or arg == "last" then Set("sub", arg)
  elseif arg == "compact" then Set("compact", not Opt("compact"))
  elseif arg:match("^reset") then
    local what = arg:match("^reset%s+(%a+)")
    if what == "world" or what == "dungeon" or what == "all" then M.Reset(what); ns.Print(L["Damage meter reset."])
    else ns.Print(L["/ut dmg reset world, /ut dmg reset dungeon or /ut dmg reset all"]) end
  else
    ns.Print(L["/ut dmg: show or hide. Also: history, pvp, taken, heal, group, total, last, compact, reset world|dungeon|all"])
  end
end
M.Test = { Build = function() if not win then Build() end return win end, Window = function() return win end }
