local _, ns = ...
local L = ns.L

-- Untamed's modules: each is its own add-on folder next to Untamed, loaded the first time you open one
-- of its pages, so a module that breaks (or that you turn off) doesn't take Untamed down with it.
-- The always-on parts (tooltips, alerts, scoring) stay in Untamed; the modules hold the big pages.
ns.RegisterModulePage("gearplan", "Untamed_Gear", L["Gear Plan"], "gear", 0.5, "INV_Chest_Chain_15",
  L["Every slot: what you wear, the best you can get, and where it comes from"])
ns.RegisterModulePage("dungeonmap", "Untamed_Dungeons", L["Dungeon Map"], "world", 0.5, "INV_Misc_Map02",
  L["Rooms, bosses and the entrance of each dungeon, and where you are inside"])

ns.RegisterModulePage("professions", "Untamed_Professions", L["Professions"], "world", 0.6, "Trade_BlackSmithing",
  L["The cheapest skill-ups right now, what each recipe takes and costs, and where the trainers are"])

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

-- Vista (graphics settings, the Untamed_Vista module): a page under the gear; /vista and /fv open it
ns.RegisterModulePage("vista", "Untamed_Vista", L["Graphics"], "settings", 3, "INV_Misc_Spyglass_03",
  L["Graphics in plain words: five looks to pick from, every setting explained, your original settings one press away"])
function ns.VistaToggle() ns.UI_Show("vista") end
local vista = CreateFrame("Frame")
vista:RegisterEvent("PLAYER_LOGIN")
vista:SetScript("OnEvent", function()
  -- the standalone Forever Vista is still on: its settings are copied, and it is off from the next /reload
  local old = ns.TakeOver and ns.TakeOver("ForeverVista", "ForeverVistaDB", "vista")
  SLASH_UNTAMEDVISTA1, SLASH_UNTAMEDVISTA2 = "/vista", "/fv"
  if old then SLASH_UNTAMEDVISTA1, SLASH_UNTAMEDVISTA2 = "/utvista", nil end
  SlashCmdList.UNTAMEDVISTA = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "" then ns.UI_Show("vista") return end
    -- "/vista balanced" and the other words go to the module
    if ns.LoadModule("Untamed_Vista") and ns.VistaSlash then ns.VistaSlash(msg) end
  end
end)

-- Routes (the Untamed_Routes module): a walking route over the real ground for wherever the arrow points. The module
-- is big (the terrain of every continent), so it loads with your first route, not at login.
function ns.Route_Start(target)
  if ns.db.routes == false then return end
  if not ns.Routes then
    if not ns.LoadModule("Untamed_Routes") or not ns.Routes then
      if not ns.routesMissing then
        ns.routesMissing = true
        ns.Print(L["Routes need the Untamed_Routes add-on (turn it on in the AddOns list and /reload). The arrow points straight there meanwhile."])
      end
      return
    end
  end
  local ok, err = pcall(ns.Routes.Start, target)
  if not ok then ns.Print("Routes: " .. tostring(err)) end
end
function ns.Route_Stop()
  if ns.Routes then pcall(ns.Routes.Stop) end
end
function ns.RouteCommand()
  ns.db.routes = ns.db.routes == false
  ns.Print(ns.db.routes and L["Routes over the ground: on."] or L["Routes over the ground: off. The arrow points straight there."])
  local t = ns.Arrow_Target and ns.Arrow_Target()
  if ns.db.routes and t then ns.Route_Start(t) else ns.Route_Stop() end
end
