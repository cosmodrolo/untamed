local _, ns = ...
local L = ns.L

-- The window (since 2.49): one window in the Kit's look (Kit/: OneForAll's window, widgets, settings, info bar and
-- everyday extras, by Smoergi, GPL-3.0-or-later; ours to change since 2.49, no longer synced). Its tab bar holds
-- Untamed's sections (Today, Bestiary, My Pets, Hunter, Gear, Bags, Professions, World) next to the Kit's Quality of Life and settings,
-- and the modules that load on demand (Gear, Dungeons, Professions) add theirs the same way (ns.Shell.AddTab).
-- Each Untamed tab has the Kit's side list on the left (emblem, title, one entry per page) with the section's pages;
-- the pages themselves are Untamed's one frame, moved into whichever tab is open. The Kit's controller support
-- drives the whole window (Untamed's own stands down while hosted, UI/Pad.lua); Untamed's menus are handed to it
-- through FLT.PadExtraMenu.

local K = ns.Kit
if not (K and K.UI and K.UI.RegisterPanel) then return end
local UI = K.UI


ns.Shell = {}
local NAV_TOP, BODY_X = -74, 178
local EMBLEM = { today = "emblem_qol", bestiary = "emblem_pets", pets = "emblem_pets", hunter = "emblem_talents",
  gear = "emblem_armory", bags = "emblem_qol", crafting = "emblem_professions", world = "emblem_books", settings = "emblem_settings" }
local navButtons = {}   -- page key -> its side list entry (one list per tab)
local panels = {}       -- section -> its tab's panel
local current           -- the section whose tab is open

local function BuildNav(panel, sec, title)
  if not (UI.SideNav and UI.NavEntry) then return false end
  local nav, y = UI.SideNav(panel, NAV_TOP, EMBLEM[sec] or "emblem_pets", title)
  local pages = ns.UI_SectionPages(sec)
  for _, t in ipairs(pages) do
    local b
    b, y = UI.NavEntry(nav, y, t.title, ns.Icon(t.meta.icon))
    b:SetScript("OnClick", function() ns.UI_SelectTab(t.key) end)
    navButtons[t.key] = b
  end
  nav:SetHeight(math.max(560, -y + 12))
  return true
end
function ns.KitNavSelect(key)
  for k, b in pairs(navButtons) do b:SetActive(k == key) end
end

local function TabOf(key) return ns.UI_SectionOf(key) end
-- the window's tab for a section: the gear (the Kit's own "settings" tab) holds every settings page
local function TabKey(sec) return sec == "settings" and "settings" or ("ut_" .. sec) end

-- one tab per Untamed section
local function Host(panel, sec, key)
  current = sec
  ns.KitTall(true)
  ns.UI_Host(panel, BODY_X, NAV_TOP + 24)
  if not panel.navBuilt then panel.navBuilt = BuildNav(panel, sec, panel.title) end
  local want = key
  if not (want and TabOf(want) == sec) then
    local last = ns.db.lastPage and ns.db.lastPage[sec]
    if last and TabOf(last) == sec then want = last else
      local first = ns.UI_SectionPages(sec)[1]
      want = first and first.key
    end
  end
  if want then ns.UI_SelectTab(want) end
end

for i, sec in ipairs(ns.UI_SectionList()) do
  local key = "ut_" .. sec.key
  UI.RegisterPanel({ key = key, label = sec.title, order = 0.1 + i * 0.01, tabWidth = 104, create = function(parent)
    local panel = CreateFrame("Frame", nil, parent)
    -- (as the Kit's own pages: up by the title band they no longer show, UI.TitleBand)
    if UI.PlacePanel then UI.PlacePanel(panel, parent, UI.TITLE_BAND_H or 0) else panel:SetAllPoints(parent) end
    panel.title = sec.title
    panel:SetScript("OnShow", function(self) Host(self, sec.key, self.wantKey); self.wantKey = nil end)
    panel:SetScript("OnHide", function() if current == sec.key then current = nil; ns.KitClosed() end end)
    panels[sec.key] = panel
    return panel
  end })
end

-- The gear: one place for every setting. Untamed's own settings, the window's (what the Kit's gear used to show, now
-- a page here), Graphics (the Vista module) and the loot roll window.
do
  local spec
  for _, sp in ipairs(UI.panels) do if sp.key == "settings" then spec = sp break end end
  if spec then
    local kitCreate = spec.create
    local kitPanel
    ns.RegisterTab("window", L["Window and info bar"], function(panel)
      local ok, f = pcall(kitCreate, panel)
      if not ok or not f then ns.Print("Window settings: " .. tostring(f)) return end
      kitPanel = f
      -- The Kit's page keeps room at its top for a title band it no longer draws, and is two columns (about 1010
      -- wide): moved up by that room, and scaled down a little where our page is narrower, so nothing is cut off.
      local up = UI.TITLE_BAND_H or 0
      local function Fit()
        local w = panel:GetWidth() or 0
        local sc = (type(w) == "number" and w > 300) and math.min(1, (w + 6) / 1016) or 1
        f:SetScale(sc)
        f:ClearAllPoints(); f:SetPoint("TOPLEFT", panel, "TOPLEFT", -6, 4 + up); f:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
      end
      panel:HookScript("OnSizeChanged", Fit)
      -- (the Kit builds its page hidden and fills in its switches when it is shown: show it with ours)
      panel:HookScript("OnShow", function() Fit(); f:Hide(); f:Show() end)
      Fit()
      f:Show()
    end, function() if kitPanel and kitPanel.Refresh then pcall(kitPanel.Refresh, kitPanel) end end)
    spec.combatLock = nil
    spec.create = function(parent)
      local panel = CreateFrame("Frame", nil, parent)
      if UI.PlacePanel then UI.PlacePanel(panel, parent, UI.TITLE_BAND_H or 0) else panel:SetAllPoints(parent) end
      panel.title = L["Settings"]
      panel:SetScript("OnShow", function(self) Host(self, "settings", self.wantKey); self.wantKey = nil end)
      panel:SetScript("OnHide", function() if current == "settings" then current = nil; ns.KitClosed() end end)
      panels.settings = panel
      return panel
    end
  end
end

-- The window is bigger than the Kit's own (ns.db.kitTabH, default 830 high, set by dragging its bottom edge; 1200
-- wide) on every tab; KitTall(false) hands the Kit's size back when the window closes.
local BASE_H, UNTAMED_H, UNTAMED_W = 690, 830, 1200
local kitH, kitW
function ns.KitTall(on)
  local win = _G.UntamedKitFrame
  if not win then return end
  local w = type(UntamedKitDB) == "table" and type(UntamedKitDB.window) == "table" and UntamedKitDB.window or nil
  if on then
    if kitH then return end
    kitH = (w and type(w.height) == "number") and w.height or BASE_H
    kitW = win:GetWidth()
    local fitW = math.floor((UIParent:GetWidth() or 0) * UIParent:GetEffectiveScale() / win:GetEffectiveScale()) - 20
    if fitW < 1040 then fitW = UNTAMED_W end
    if kitW and kitW < UNTAMED_W then win:SetWidth(math.min(UNTAMED_W, fitW)) end
    local fit = math.floor((UIParent:GetHeight() or 0) * UIParent:GetEffectiveScale() / win:GetEffectiveScale()) - 20
    if fit < BASE_H then fit = UNTAMED_H end
    win:SetHeight(math.max(BASE_H, math.min(ns.db.kitTabH or UNTAMED_H, fit)))
  elseif kitH then
    local mine = win:GetHeight()
    if mine and math.abs(mine - (ns.db.kitTabH or UNTAMED_H)) >= 1 then ns.db.kitTabH = math.floor(mine + 0.5) end
    if w then w.height = (kitH > BASE_H) and kitH or nil end
    win:SetHeight(kitH)
    if kitW then win:SetWidth(kitW) end
    kitH, kitW = nil, nil
  end
end

-- A tab's page was hidden. Going to another tab keeps the window's size (every tab is the same size, Quality of Life
-- too); only when the window itself closes is the size remembered and handed back.
function ns.KitClosed()
  local win = _G.UntamedKitFrame
  if win and win:IsShown() then return end
  ns.KitTall(false)
end
-- the Kit's own tab (Quality of Life) opens at the same size as Untamed's tabs
for _, sp in ipairs(UI.panels) do
  if sp.key == "qol" and not sp.untamedSized then
    sp.untamedSized = true
    local create = sp.create
    sp.create = function(parent)
      local panel = create(parent)
      if panel and panel.HookScript then
        panel:HookScript("OnShow", function() ns.KitTall(true) end)
        panel:HookScript("OnHide", function() ns.KitClosed() end)
      end
      return panel
    end
  end
end

-- the controller: Untamed's open dropdown or "Viewing" menu, and closing it
K.PadExtraMenu = function()
  if not (ns.UI_Hosted and ns.UI_Hosted()) then return nil end
  return ns.UI_Popup()
end
K.PadExtraClose = function() ns.UI_ClosePopups() end

-- /ut, the minimap button and every "open this page" in Untamed: the window on that page's tab
function ns.KitShow(key)
  if not K.OpenPanel then return false end
  local sec = TabOf(key or ns.UI_ActiveTab() or "home") or "today"
  local tab = TabKey(sec)
  local panel = UI.EnsurePanel and UI.EnsurePanel(tab)
  if panel then panel.wantKey = key end
  K:OpenPanel(tab)
  -- (the tab's OnShow does this; again here so it never depends on which frame showed first, and the first open
  -- after logging in only has its panel now, once the window is built)
  panel = panel or panels[sec]
  if panel and panel:IsVisible() then Host(panel, sec, key); panel.wantKey = nil end
  return true
end
function ns.KitToggle()
  if not (K.OpenPanel and UI.IsWindowShown) then return false end
  if UI.IsWindowShown() and current and K.ToggleUI then K:ToggleUI() else ns.KitShow() end
  return true
end

-- A module's own tab (Gear, Dungeons, Professions: their own addons, loaded when their tab first opens).
-- spec: { key, label, order, emblem, create = function(panel) ... end }
function ns.Shell.AddTab(spec)
  UI.RegisterPanel({ key = spec.key, label = spec.label, order = spec.order or 1, tabWidth = spec.tabWidth or 104,
    create = function(parent)
      local panel = CreateFrame("Frame", nil, parent)
      if UI.PlacePanel then UI.PlacePanel(panel, parent, UI.TITLE_BAND_H or 0) else panel:SetAllPoints(parent) end
      if spec.create then spec.create(panel, UI) end
      return panel
    end })
  if UI.LayoutTabs then pcall(UI.LayoutTabs) end
end
ns.Shell.UI, ns.Shell.Kit = UI, K
ns.Shell.NAV_TOP, ns.Shell.BODY_X = NAV_TOP, BODY_X

-- once per character: the old single "Untamed" tab and OneForAll's tabs that are gone leave no hidden-tab marks
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self)
  self:UnregisterAllEvents()
  if not ns.db.kitHeightReset and type(UntamedKitDB) == "table" and type(UntamedKitDB.window) == "table" then
    ns.db.kitHeightReset = true
    UntamedKitDB.window.height = nil
  end
  -- the window opens on Untamed's Today tab the first time after 2.49
  if type(UntamedKitCharDB) == "table" and not UntamedKitCharDB.shell249 then
    UntamedKitCharDB.shell249 = true
    UntamedKitCharDB.lastTab = "ut_today"
  end
end)
