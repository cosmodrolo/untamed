local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- /ut tour: a screenshot of every page of the window, one after the other.
-- For checking the layout of the whole add-on at once (the pictures land in the game's Screenshots folder, each
-- with a line at the top of the screen saying which page it is). It opens each page, waits a moment for it to
-- draw, takes the game's own screenshot, and goes on. /ut tour stop ends it. It doesn't run in a fight.
---------------------------------------------------------------------------
local running, label

local function Label(text)
  if not label then
    label = CreateFrame("Frame", nil, UIParent)
    label:SetFrameStrata("TOOLTIP")
    label:SetSize(560, 22)
    label:SetPoint("TOP", 0, -2)
    local bg = label:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.85)
    label.text = label:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label.text:SetPoint("CENTER")
  end
  label.text:SetText(text)
  label:SetWidth(math.max(300, (label.text:GetStringWidth() or 300) + 30))
  label:Show()
end

-- the stops: every page of every tab, then the views inside the pages that have their own (a page's `open` may
-- hand back more stops, known only once its module has loaded)
local function Stops()
  local stops = {}
  local function add(name, open) stops[#stops + 1] = { name = name, open = open } end
  local sections = {}
  for _, sec in ipairs(ns.UI_SectionList()) do sections[#sections + 1] = { sec.key, sec.title } end
  sections[#sections + 1] = { "settings", L["Settings"] }
  for _, sec in ipairs(sections) do
    for _, page in ipairs(ns.UI_SectionPages(sec[1])) do
      local name = sec[2] .. " > " .. page.title
      add(name, function()
        ns.UI_Show(page.key)
        local more = {}
        if page.key == "professions" and ns.ProfessionsMode and ns.ProfessionsModes then
          ns.ProfessionsMode(ns.ProfessionsModes[1][1])
          for i = 2, #ns.ProfessionsModes do
            local m = ns.ProfessionsModes[i]
            more[#more + 1] = { name = name .. " > " .. m[2], open = function() ns.UI_Show(page.key); ns.ProfessionsMode(m[1]) end }
          end
        elseif page.key == "vista" and ns.VistaPage and ns.VistaPageNames then
          ns.VistaPage(1)
          for i = 2, #ns.VistaPageNames do
            more[#more + 1] = { name = name .. " > " .. ns.VistaPageNames[i], open = function() ns.UI_Show(page.key); ns.VistaPage(i) end }
          end
        end
        return more
      end)
    end
  end
  -- the Quality of Life tab, group by group
  local K = ns.Kit
  if K and K.OpenPanel then
    local NAMES = { iface = L["Interface"], loot = L["Loot & Vendors"], quests = L["Quests"], tips = L["Tooltips"], social = L["Social"],
      frames = L["Unit Frames"], alerts = L["Popups & Alerts"], misc = L["Miscellaneous"] }
    for _, cat in ipairs({ "iface", "loot", "quests", "tips", "social", "frames", "alerts", "misc" }) do
      add(L["Quality of Life"] .. " > " .. NAMES[cat], function()
        K:OpenPanel("qol")
        if K.UI and K.UI.QoLSelect then K.UI.QoLSelect(cat) end
      end)
    end
  end
  return stops
end

local version = ""
do
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = pcall(get, "Untamed", "Version")
  if ok and type(v) == "string" then version = v end
end

local function Finish(count, why)
  running = nil
  if label then label:Hide() end
  if why then ns.Print(why) end
  if count then
    ns.Print(string.format(L["Tour done: %d screenshots are in the game's Screenshots folder."], count))
  end
end

local function Step(stops, i)
  if not running then return end
  local stop = stops[i]
  if not stop then return Finish(i - 1) end
  if InCombatLockdown and InCombatLockdown() then return Finish(i - 1, L["The tour stopped: you're in a fight. /ut tour starts it again."]) end
  local ok, more = pcall(stop.open)
  if ok and type(more) == "table" then
    for k, extra in ipairs(more) do table.insert(stops, i + k, extra) end
  end
  Label(string.format("Untamed %s, tour %d: %s%s", version, i, stop.name, ok and "" or "  (did not open)"))
  C_Timer.After(1.0, function()
    if not running then return end
    if not pcall(Screenshot) then return Finish(i - 1, L["The game didn't let Untamed take a screenshot."]) end
    C_Timer.After(0.8, function() Step(stops, i + 1) end)
  end)
end

function ns.TourCommand(arg)
  arg = (arg or ""):lower():match("^%s*(.-)%s*$")
  if arg == "stop" then
    if running then Finish(nil, L["Tour stopped."]) end
    return
  end
  if running then ns.Print(L["The tour is already running. /ut tour stop ends it."]) return end
  if not Screenshot then ns.Print(L["This game version has no screenshot function for add-ons."]) return end
  running = true
  ns.Print(L["Tour: a screenshot of every page, about a minute and a half. Leave the mouse and controller alone until it says it's done. /ut tour stop ends it."])
  local stops = Stops()
  C_Timer.After(0.5, function() Step(stops, 1) end)
end
