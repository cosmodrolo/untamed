-- The Dungeon Map page (World tab) and the small dungeon map window that can stay open while you play.
local _, D = ...
local ns = _G.UntamedNS
if not (ns and ns.ProvidePage) then return end
local L, C = ns.L, ns.C

local function Current()
  local id = D.Locator.InstanceMap()
  if not id then return nil, nil end
  local names = D.NamesForInstance(id)
  if #names == 0 then
    -- inside a dungeon without a room map (Blackfathom Deeps and the new Forever dungeons)
    return nil, (GetInstanceInfo())
  end
  return names[1], nil, #names > 1
end

---------------------------------------------------------------------------
-- the page
---------------------------------------------------------------------------
local view, picked, status
local function Options()
  local o = {}
  for _, n in ipairs(D.MapNames()) do o[#o + 1] = { n, n } end
  return o
end

local function Build(panel)
  local tb = ns.Toolbar(panel)
  tb:Dropdown(220, Options, function() return picked end, function(v) picked = v; if view then view.autoWing = false; view:SetDungeon(v); view:Locate() end end)
  tb:Button("-", 30, function() view:Zoom(-1) end)
  tb:Button("+", 30, function() view:Zoom(1) end)
  tb:Button(L["Fit"], 50, function() view:Fit() end)
  tb:Check(L["Follow me"], function() return view and view:Following() end, function(v) view:SetFollow(v) end,
    L["Keep your arrow in the middle of the map."])
  tb:Button(L["Small window"], 110, function() if D.MiniToggle then D.MiniToggle(true) end end)
  tb:Row()
  tb:Button("<", 30, function() view:Pan(-1, 0) end)
  tb:Button(">", 30, function() view:Pan(1, 0) end)
  tb:Button("^", 30, function() view:Pan(0, -1) end)
  tb:Button("v", 30, function() view:Pan(0, 1) end)
  status = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  status:SetPoint("TOPLEFT", 180, -42)
  status:SetPoint("RIGHT", panel, "RIGHT", -8, 0)
  status:SetJustifyH("LEFT")
  view = D.NewMapView(panel)
  view:SetPoint("TOPLEFT", 4, -70)
  view:SetPoint("BOTTOMRIGHT", -4, 22)
  local credit = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  credit:SetPoint("BOTTOMLEFT", 6, 4)
  credit:SetText(L["Map layouts: Forever Simple World Map by Tarolg (MIT). Mouse wheel zooms, drag moves."])
  view.OnMapChanged = function(name) picked = name end
  local cur, none, shared = Current()
  picked = cur or picked or D.MapNames()[1]
  view.autoWing = shared or false
  view:SetDungeon(picked)
end

local function Refresh()
  if not view then return end
  local cur, none = Current()
  if cur and D.MAPS[picked] and D.MAPS[picked].map ~= D.MAPS[cur].map then picked = cur; view:SetDungeon(cur) end
  local running = view:Locate()
  if none then status:SetText(string.format(L["%s has no room map yet."], none))
  elseif not D.Locator.On() then status:SetText(L["Your position is turned off (/ut dmap pos)."])
  elseif cur and not running then status:SetText(L["Your position can't be found in this dungeon."])
  elseif not cur then status:SetText(L["Your arrow shows inside the dungeon."])
  else status:SetText("") end
end

ns.ProvidePage("dungeonmap", Build, Refresh)

---------------------------------------------------------------------------
-- the small window: follows you, zoomed in; opens by itself when you enter a dungeon (setting dungeonMiniAuto)
---------------------------------------------------------------------------
local mini
local function SavePos()
  local p, _, rp, x, y = mini:GetPoint()
  ns.db.dungeonMini = { p, rp, x, y, mini:GetWidth(), mini:GetHeight() }
end
local function MakeMini()
  mini = CreateFrame("Frame", "UntamedDungeonMini", UIParent, "BackdropTemplate")
  local s = ns.db.dungeonMini
  mini:SetSize(s and s[5] or 330, s and s[6] or 300)
  if s then mini:SetPoint(s[1], UIParent, s[2], s[3], s[4]) else mini:SetPoint("TOPRIGHT", -220, -220) end
  mini:SetFrameStrata("MEDIUM")
  mini:SetClampedToScreen(true)
  mini:SetMovable(true); mini:SetResizable(true)
  if mini.SetResizeBounds then mini:SetResizeBounds(200, 180, 900, 800) end
  if mini.SetBackdrop then
    mini:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
      insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    mini:SetBackdropColor(0.03, 0.03, 0.04, 0.92); mini:SetBackdropBorderColor(0.67, 0.83, 0.45, 0.8)
  end
  local title = CreateFrame("Frame", nil, mini)
  title:SetPoint("TOPLEFT", 4, -4); title:SetPoint("TOPRIGHT", -4, -4); title:SetHeight(20)
  title:EnableMouse(true); title:RegisterForDrag("LeftButton")
  title:SetScript("OnDragStart", function() mini:StartMoving() end)
  title:SetScript("OnDragStop", function() mini:StopMovingOrSizing(); SavePos() end)
  mini.title = title:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  mini.title:SetPoint("LEFT", 6, 0); mini.title:SetPoint("RIGHT", -110, 0); mini.title:SetJustifyH("LEFT")
  local function Btn(text, w, x, fn)
    local b = ns.MakeButton(title, text, w, fn)
    b:SetHeight(18); b:SetPoint("RIGHT", x, 0)
    return b
  end
  Btn("x", 20, 0, function() D.MiniToggle(false) end)
  Btn("+", 20, -22, function() mini.view:Zoom(1) end)
  Btn("-", 20, -44, function() mini.view:Zoom(-1) end)
  Btn(L["Me"], 34, -66, function() mini.view:SetFollow(true) end)
  local grip = CreateFrame("Button", nil, mini)
  grip:SetSize(14, 14); grip:SetPoint("BOTTOMRIGHT", -3, 3)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetScript("OnMouseDown", function() mini:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function() mini:StopMovingOrSizing(); SavePos(); mini.view.Layout() end)
  mini.view = D.NewMapView(mini)
  mini.view:SetPoint("TOPLEFT", 5, -26); mini.view:SetPoint("BOTTOMRIGHT", -5, 5)
  mini.view.autoWing = true
  mini.view.OnMapChanged = function(name) mini.title:SetText(name or "") end
  mini:Hide()
end

-- show (true), hide (false) or toggle (nil); explicit: the player asked, so say why when there's no map
function D.MiniToggle(show, quiet)
  if not mini then MakeMini() end
  if show == nil then show = not mini:IsShown() end
  if not show then mini:Hide(); return end
  local cur, none = Current()
  local name = cur or (mini.view.name) or (not none and picked)
  if none and not quiet then ns.Print(string.format(L["%s has no room map yet."], none)) end
  if not name then if not quiet then ns.Print(L["Pick a dungeon on the Dungeon Map page first."]) end return end
  mini:Show()
  if mini.view.name ~= name then mini.view:SetDungeon(name) end
  mini.view:Zoom(1); mini.view:Zoom(1); mini.view:Zoom(1)
  mini.view:SetFollow(true)
  mini.view:Locate()
end
ns.DungeonMiniToggle = function(show) D.MiniToggle(show) end

-- entering a dungeon with a map opens the small window (unless turned off); leaving closes it (called by Untamed
-- on every loading screen, UI/Modules.lua)
function ns.DungeonEnter()
  local cur = Current()
  if cur and ns.db.dungeonMiniAuto ~= false then D.MiniToggle(true, true)
  elseif not cur and mini and mini:IsShown() then mini:Hide() end
end

-- /ut dmap pos: your position on or off
function ns.DungeonPosCommand()
  ns.db.dungeonPosition = ns.db.dungeonPosition == false
  ns.Print(ns.db.dungeonPosition and L["Your position on the dungeon maps: on."] or L["Your position on the dungeon maps: off."])
  if mini and mini:IsShown() then mini.view:Locate() end
  if ns.UI_Refresh then ns.UI_Refresh() end
end
