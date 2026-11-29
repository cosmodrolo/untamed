local _, ns = ...
local L = ns.L

-- Untamed's modules: each is its own add-on folder next to Untamed, loaded the first time you open one
-- of its pages, so a module that breaks (or that you turn off) doesn't take Untamed down with it.
-- The always-on parts (tooltips, alerts, scoring) stay in Untamed; the modules hold the big pages.
ns.RegisterModulePage("gearplan", "Untamed_Gear", L["Gear Plan"], "gear", 0.5, "INV_Chest_Chain_15",
  L["Every slot: what you wear, the best you can get, and where it comes from"])
