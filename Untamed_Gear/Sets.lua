-- Untamed Gear: the Sets and Best in slot pages.
--   Sets: every hunter set in WoW Forever (dungeon, raid, PvP, crafted), its pieces, which ones you have, where to
--   get the rest, and what each number of pieces gives. From the Forever client's own set tables (Lists.lua).
--   Best in slot: the pre-raid list per slot, best first, with what you wear and where each comes from.
local ns = _G.UntamedNS
if not (ns and ns.ProvidePage and ns.GearSets) then return end
local L, C = ns.L, ns.C
local G = ns.Gear

local GROUPS = { { "all", L["All sets"] }, { "dungeon", L["Dungeon sets"] }, { "raid", L["Raid sets"] }, { "pvp", L["PvP sets"] },
  { "crafted", L["Crafted sets"] }, { "other", L["Other"] } }
local GROUP_NAME = { dungeon = L["Dungeon sets"], raid = L["Raid sets"], pvp = L["PvP sets"], crafted = L["Crafted sets"], other = L["Other"] }

local function Faction() return (UnitFactionGroup("player") == "Horde") and "H" or "A" end

local function Worn(id)
  for inv = 1, 19 do if GetInventoryItemID("player", inv) == id then return true end end
  return false
end
local function Have(id) return Worn(id) or (ns.HaveItem and ns.HaveItem(id)) or false end

local function Name(id) return ns.ItemName(id) end
local function Word(id)
  if ns.GearKindWord then local ok, w = pcall(ns.GearKindWord, id); if ok and w and not w:find("?", 1, true) then return w end end
  return C.GREY .. L["source not known yet"] .. "|r"
end

-- a set bonus in words: the spell's own description when the game has it, else its name
local function BonusText(spell)
  local d = C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(spell)
  if type(d) == "string" and d ~= "" and not ns.IsSecret(d) then return d end
  if C_Spell and C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, spell) end
  local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell)
  if type(n) == "string" and not ns.IsSecret(n) and n ~= "" then return n end
  return L["a set bonus (the game hasn't sent its words yet)"]
end

---------------------------------------------------------------------------
-- Sets
---------------------------------------------------------------------------
do
  local opt = { group = "all" }
  local list, j, fill
  local info = {}
  local function Build(panel)
    j = ns.MakeJournal(panel, L["Pick a piece to see where to get it."])
    local tb = ns.Toolbar(j.left)
    tb:Dropdown(150, GROUPS, function() return opt.group end, function(v) opt.group = v end)
    list = tb:List()
    j.list = list
    fill = ns.ItemPageSetup(j)
    j.onSelect = function(id)
      local x = info[id]
      fill(id, x and (C.WHITE .. x.set .. "|r" .. C.GREY .. "  " .. x.note .. "|r") or "")
    end
  end
  local function Refresh()
    local rows, keys, order = {}, {}, {}
    wipe(info)
    local fac = Faction()
    local click = function(id) return j:RowClick(id, function(k) ns.ItemClick(k)() end, function(k) if ns.Wishlist_Toggle then ns.Wishlist_Toggle(k) end end) end
    local lastGroup
    for _, set in ipairs(ns.GearSets) do
      local other = (set.note:find("(Alliance)", 1, true) and fac == "H") or (set.note:find("(Horde)", 1, true) and fac == "A")
      if not other and (opt.group == "all" or opt.group == set.group) then
        if opt.group == "all" and set.group ~= lastGroup then
          rows[#rows + 1] = { 0, nil, C.GOLD .. GROUP_NAME[set.group] .. "|r", "" }
          lastGroup = set.group
        end
        local have = 0
        for _, id in ipairs(set.items) do if Have(id) then have = have + 1 end end
        local tip = { set.name, set.note }
        for _, b in ipairs(set.bonus) do tip[#tip + 1] = string.format(L["(%d) %s"], b[1], BonusText(b[2])) end
        rows[#rows + 1] = { 0, nil, set.name .. "  " .. C.GREY .. set.note .. "|r", (have == #set.items and C.GREEN or C.WHITE) .. have .. "/" .. #set.items .. "|r",
          nil, tip, { header = true } }
        for _, b in ipairs(set.bonus) do
          rows[#rows + 1] = { 14, nil, (have >= b[1] and C.GREEN or C.GREY) .. string.format(L["(%d) %s"], b[1], BonusText(b[2])) .. "|r", "" }
        end
        for _, id in ipairs(set.items) do
          local got = Have(id)
          info[id] = { set = set.name, note = set.note }
          rows[#rows + 1] = { 0, ns.ItemIcon(id), ns.QualityColor(id) .. Name(id) .. "|r",
            got and (C.GREEN .. (Worn(id) and L["worn"] or L["have"]) .. "|r") or Word(id), click(id), j:RowHover(id) }
          keys[#rows] = id; order[#order + 1] = id
        end
      end
    end
    list:Set(rows)
    j:Rows(keys, order)
    ns.GearSetsRows = rows
  end
  ns.ProvidePage("gearsets", Build, Refresh)
end

---------------------------------------------------------------------------
-- Best in slot
---------------------------------------------------------------------------
do
  local list, j, fill
  local info = {}
  local SLOT_INV = { HEAD = { 1 }, NECK = { 2 }, SHOULDER = { 3 }, BACK = { 15 }, CHEST = { 5 }, WRIST = { 9 }, HANDS = { 10 }, WAIST = { 6 },
    LEGS = { 7 }, FEET = { 8 }, FINGER = { 11, 12 }, TRINKET = { 13, 14 }, WEAPON = { 16 }, OFFHAND = { 17 }, RANGED = { 18 } }
  local function Build(panel)
    j = ns.MakeJournal(panel, L["Pick an item to see where to get it."])
    list = ns.NewList(j.left, 4)   -- (no menus on this page: the list starts at the top)
    j.list = list
    fill = ns.ItemPageSetup(j)
    j.onSelect = function(id)
      local x = info[id]
      fill(id, x and x.text or "")
    end
  end
  local function Refresh()
    local rows, keys, order = {}, {}, {}
    wipe(info)
    local fac = Faction()
    local click = function(id) return j:RowClick(id, function(k) ns.ItemClick(k)() end, function(k) if ns.Wishlist_Toggle then ns.Wishlist_Toggle(k) end end) end
    rows[#rows + 1] = { 0, nil, C.GREY .. L["Pre-raid list: "] .. (ns.GearBiSSource or "?") .. "|r", "", nil,
      { L["Best in slot"], ns.GearBiSSource or "", L["Best first, then the next options in order. The raid list comes once the raids are out and the guides have tested them."] } }
    for _, entry in ipairs(ns.GearBiS) do
      local slot = entry[1]
      local label = (G and G.SLOT_LABEL[slot]) or (slot == "OFFHAND" and L["Off hand"]) or slot
      -- what you wear there
      local wornNames = {}
      for _, inv in ipairs(SLOT_INV[slot] or {}) do
        local id = GetInventoryItemID("player", inv)
        if id then wornNames[#wornNames + 1] = ns.QualityColor(id) .. Name(id) .. "|r" end
      end
      rows[#rows + 1] = { 0, nil, label, C.GREY .. (#wornNames > 0 and table.concat(wornNames, ", ") or L["Nothing worn"]) .. "|r", nil, nil, { header = true } }
      local n = 0
      for i = 2, #entry do
        local v = entry[i]
        local side, id = nil, v
        if type(v) == "string" then side, id = v:sub(1, 1), tonumber(v:sub(2)) end
        if not side or side == fac then
          n = n + 1
          local got = Have(id)
          local right = got and (C.GREEN .. (Worn(id) and L["worn"] or L["have"]) .. "|r") or Word(id)
          info[id] = { text = (n == 1 and (C.GOLD .. L["Best in slot"] .. "|r") or (C.WHITE .. string.format(L["Option %d"], n) .. "|r"))
            .. C.GREY .. "  " .. label .. "|r" }
          rows[#rows + 1] = { 0, ns.ItemIcon(id), (n == 1 and (C.GOLD .. "1. |r") or (C.GREY .. n .. ". |r")) .. ns.QualityColor(id) .. Name(id) .. "|r",
            right, click(id), j:RowHover(id) }
          keys[#rows] = id; order[#order + 1] = id
        end
      end
    end
    list:Set(rows)
    j:Rows(keys, order)
    ns.GearBiSRows = rows
  end
  ns.ProvidePage("gearbis", Build, Refresh)
end
