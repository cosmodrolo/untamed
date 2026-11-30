local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- /ut gearcheck: writes down everything the game says about the gear you wear and carry, next to Untamed's score
-- for each piece, so the scoring can be checked by hand outside the game (UntamedCharDB.gearCheck, saved at /reload
-- or logout). Per item: where it is, its link, Untamed's score and slot, the game's stats for that exact item
-- (GetItemStats on its link), and the tooltip's lines as the game shows them (enchants, suffixes, "Equip:" and
-- "Use:" effects, set bonuses). Read only: nothing is moved or changed.
---------------------------------------------------------------------------

local function Plain(v)
  if v == nil or ns.IsSecret(v) then return nil end
  return v
end

local function Lines(tip)
  local out = {}
  if type(tip) ~= "table" or ns.IsSecret(tip) or type(tip.lines) ~= "table" or ns.IsSecret(tip.lines) then return out end
  for _, line in ipairs(tip.lines) do
    if type(line) == "table" then
      local l, r = Plain(line.leftText), Plain(line.rightText)
      if type(l) == "string" and l ~= "" then
        l = l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if type(r) == "string" and r ~= "" then l = l .. "  ||  " .. r:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
        out[#out + 1] = l
      end
    end
  end
  return out
end

local function Stats(link)
  local f = (C_Item and C_Item.GetItemStats) or GetItemStats
  if not f then return nil end
  local ok, t = pcall(f, link)
  if not ok or type(t) ~= "table" or ns.IsSecret(t) then return nil end
  local out = {}
  for k, v in pairs(t) do if not ns.IsSecret(v) then out[k] = v end end
  return out
end

local function Tip(fn, ...)
  if not (C_TooltipInfo and C_TooltipInfo[fn]) then return nil end
  local ok, t = pcall(C_TooltipInfo[fn], ...)
  return ok and t or nil
end

local function Entry(where, link, tip)
  link = Plain(link)
  if type(link) ~= "string" then return nil end
  local id = tonumber(link:match("item:(%d+)"))
  if not id then return nil end
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local equipLoc, classID, subclassID
  if instant then
    local ok, _, _, _, loc, _, c, s = pcall(instant, id)
    if ok then equipLoc, classID, subclassID = Plain(loc), Plain(c), Plain(s) end
  end
  if not equipLoc or equipLoc == "" or equipLoc == "INVTYPE_NON_EQUIP_IGNORE" or equipLoc == "INVTYPE_BAG" or equipLoc == "INVTYPE_AMMO" or equipLoc == "INVTYPE_QUIVER" then return nil end
  local e = { where = where, id = id, link = link, loc = equipLoc, class = classID, sub = subclassID }
  local g = ns.GearItems and ns.GearItems[id]
  if g then
    e.slot, e.minLevel, e.baseScore = g[1], g[2], g[3]
    if ns.GearScoreOf then
      local ok, s = pcall(ns.GearScoreOf, id, link, tip)
      if ok then e.score = s end
    end
  else
    e.unscored = true
  end
  local il = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
  if il then local ok, v = pcall(il, link); if ok then e.ilvl = Plain(v) end end
  e.stats = Stats(link)
  e.tip = Lines(tip or Tip("GetHyperlink", link))
  return e
end

function ns.GearCheckCommand()
  local out = { at = time(), level = UnitLevel("player"), items = {} }
  local n = 0
  for slot = 1, 19 do
    local link = GetInventoryItemLink("player", slot)
    if link then
      local e = Entry("worn " .. slot, link, Tip("GetInventoryItem", "player", slot))
      if e then out.items[#out.items + 1] = e; n = n + 1 end
    end
  end
  local worn = n
  for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
    local slots = C_Container.GetContainerNumSlots(bag) or 0
    for s = 1, slots do
      local info = C_Container.GetContainerItemInfo(bag, s)
      local link = type(info) == "table" and info.hyperlink
      if link then
        local e = Entry("bag " .. bag .. "/" .. s, link, Tip("GetBagItem", bag, s))
        if e then out.items[#out.items + 1] = e; n = n + 1 end
      end
    end
  end
  ns.cdb.gearCheck = out
  ns.Print(string.format(L["Gear check: %d worn and %d carried pieces written down. Type /reload so they're saved for Claude to read."], worn, n - worn))
end
