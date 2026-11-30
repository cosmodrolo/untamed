local _, ns = ...
local L = ns.L

-- Alejandro's small standalone add-ons that are part of Untamed now (Roll Mover, Forever Vista). While the old
-- add-on is still turned on, Untamed copies its saved settings once, turns the old one off from the next reload,
-- and leaves this session to it (so nothing runs twice). Returns true while the old add-on is running.
local function Copy(t)
  if type(t) ~= "table" then return t end
  local c = {}
  for k, v in pairs(t) do c[k] = Copy(v) end
  return c
end
function ns.TakeOver(addon, global, key)
  local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  if not (loaded and loaded(addon)) then return false end
  ns.db.tookOver = ns.db.tookOver or {}
  if type(_G[global]) == "table" and not ns.db.tookOver[key] then
    ns.db[key] = Copy(_G[global])
    ns.db.tookOver[key] = true
  end
  local disable = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn
  if disable then pcall(disable, addon) end
  ns.Print(string.format(L["%s is part of Untamed now. Your settings were copied, and the old add-on is off from your next /reload."], addon))
  return true
end

-- OneForAll still on: Untamed's window stays in its old look (the Kit steps aside for OneForAll). Say so at login,
-- because the tabs, the info bar and the Today tab's tools only come with OneForAll off.
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
  if not ns.KitIdleFor then return end
  C_Timer.After(6, function()
    ns.Print(string.format(L["%s is still turned on, so Untamed shows its old window. Turn %s off in the AddOns list and /reload for Untamed's tabs, info bar and everyday extras (your settings carry over)."],
      ns.KitIdleFor, ns.KitIdleFor))
  end)
end)
