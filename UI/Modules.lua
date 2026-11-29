local _, ns = ...
local L = ns.L

-- Untamed's modules: each is its own add-on folder next to Untamed, loaded the first time you open one
-- of its pages, so a module that breaks (or that you turn off) doesn't take Untamed down with it.
-- The always-on parts (tooltips, alerts, scoring) stay in Untamed; the modules hold the big pages.
ns.RegisterModulePage("gearplan", "Untamed_Gear", L["Gear Plan"], "gear", 0.5, "INV_Chest_Chain_15",
  L["Every slot: what you wear, the best you can get, and where it comes from"])
ns.RegisterModulePage("dungeonmap", "Untamed_Dungeons", L["Dungeon Map"], "world", 0.5, "INV_Misc_Map02",
  L["Rooms, bosses and the entrance of each dungeon, and where you are inside"])

-- load a module now (for its slash commands and windows); true when it's loaded
function ns.LoadModule(addon)
  local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  if loaded and loaded(addon) then return true end
  local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
  local ok, did = pcall(load, addon)
  return ok and did and true or false
end

-- the Dungeons module opens its small map when you enter a dungeon (setting dungeonMiniAuto)
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function()
  C_Timer.After(2, function()
    local inside = IsInInstance and IsInInstance()
    if inside and ns.db and ns.db.dungeonMiniAuto ~= false then ns.LoadModule("Untamed_Dungeons") end
    if ns.DungeonEnter then pcall(ns.DungeonEnter) end
  end)
end)

-- /ut dmap: the small dungeon map; /ut dmap pos: your position on it on or off; /ut dmap auto: open it by itself or not
function ns.DungeonMapCommand(arg)
  if arg == "auto" then
    ns.db.dungeonMiniAuto = ns.db.dungeonMiniAuto == false
    ns.Print(ns.db.dungeonMiniAuto and L["The small dungeon map opens by itself in dungeons."] or L["The small dungeon map no longer opens by itself."])
    return
  end
  if not ns.LoadModule("Untamed_Dungeons") then
    ns.Print(L["The Untamed_Dungeons add-on isn't loaded. Turn it on in the AddOns list and /reload."]) return
  end
  if arg == "pos" then ns.DungeonPosCommand() else ns.DungeonMiniToggle() end
end
BINDING_NAME_UNTAMED_DUNGEONMAP = L["Small dungeon map"]
function Untamed_DungeonMap() ns.DungeonMapCommand("") end

-- Vista (graphics settings, the Untamed_Vista module): /vista and /fv load it the first time
function ns.VistaToggle() end
local function VistaReady()
  if ns.LoadModule("Untamed_Vista") then return true end
  ns.Print(L["The Untamed_Vista add-on isn't loaded. Turn it on in the AddOns list and /reload."])
  return false
end
local vista = CreateFrame("Frame")
vista:RegisterEvent("PLAYER_LOGIN")
vista:SetScript("OnEvent", function()
  -- the standalone Forever Vista is still on: take its settings over, and leave this session to it
  if ns.TakeOver and ns.TakeOver("ForeverVista", "ForeverVistaDB", "vista") then
    ns.VistaToggle = function() if SlashCmdList.FOREVERVISTA then SlashCmdList.FOREVERVISTA("") end end
    return
  end
  local function Slash(msg)
    if VistaReady() and ns.VistaSlash then ns.VistaSlash(msg) end
  end
  SLASH_FOREVERVISTA1, SLASH_FOREVERVISTA2 = "/vista", "/fv"
  SlashCmdList.FOREVERVISTA = Slash
  ns.VistaToggle = function() Slash("") end
end)
