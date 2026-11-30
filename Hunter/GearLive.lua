local _, ns = ...

---------------------------------------------------------------------------
-- Gear the shipped list doesn't know (new Forever items, like the City of Dalaran's loot) is
-- scored in game from the item itself, with the same weights as the list:
--   agility x2.6, attack power x1.05, crit% x28, hit% x18, stamina x0.6, intellect x0.3,
--   armor x0.02, ranged weapon DPS x14.
-- On WoW Forever your pet shares your stats (all of your crit chance, 30% of your armor, 10% of
-- your attack power, 2 health per stamina), which is why crit weighs this much and armor counts.
-- ns.GearItems[id] answers for those items too (same shape: slot, required level, score, isMail),
-- so the loot card, Need alert, tooltips and "what you wear" all see them. Items a hunter can't
-- equip (plate, shields, maces, wands) stay unknown. Looping over ns.GearItems still gives only
-- the shipped list.
---------------------------------------------------------------------------

local SLOT = {
  INVTYPE_HEAD = "HEAD", INVTYPE_NECK = "NECK", INVTYPE_SHOULDER = "SHOULDER", INVTYPE_CHEST = "CHEST", INVTYPE_ROBE = "CHEST",
  INVTYPE_WAIST = "WAIST", INVTYPE_LEGS = "LEGS", INVTYPE_FEET = "FEET", INVTYPE_WRIST = "WRIST", INVTYPE_HAND = "HANDS",
  INVTYPE_FINGER = "FINGER", INVTYPE_TRINKET = "TRINKET", INVTYPE_CLOAK = "BACK",
  INVTYPE_WEAPON = "WEAPON", INVTYPE_2HWEAPON = "WEAPON", INVTYPE_WEAPONMAINHAND = "WEAPON", INVTYPE_WEAPONOFFHAND = "OFFHAND",
  INVTYPE_HOLDABLE = "OFFHAND", INVTYPE_RANGED = "RANGED", INVTYPE_RANGEDRIGHT = "RANGED", INVTYPE_THROWN = "RANGED",
}
-- weapon subclasses a hunter can use: axes, bows, guns, polearms, swords, staves, fist, daggers, thrown, crossbows
local WEAPON_OK = { [0] = true, [1] = true, [2] = true, [3] = true, [6] = true, [7] = true, [8] = true, [10] = true,
  [13] = true, [15] = true, [16] = true, [18] = true }
-- armor: misc (rings, necks, trinkets, held items), cloth, leather, mail
local ARMOR_OK = { [0] = true, [1] = true, [2] = true, [3] = true }

local WEIGHT = {
  ITEM_MOD_AGILITY_SHORT = 2.6, ITEM_MOD_ATTACK_POWER_SHORT = 1.05, ITEM_MOD_RANGED_ATTACK_POWER_SHORT = 1.05,
  ITEM_MOD_STAMINA_SHORT = 0.6, ITEM_MOD_INTELLECT_SHORT = 0.3,
  -- The game's stats call gives crit and hit as ratings, not percent: on WoW Forever 14 crit rating is 1% crit and
  -- 10 hit rating is 1% hit (checked on Ka Zar's gear, Nov 30: Blademaster Leggings 14 / 10 for "1.0%", Defias
  -- Enforcer's Shoulderpads 7 for "0.5%"). Before 2.69.2 the rating was weighed as if it were percent, so every
  -- live-scored item with crit or hit counted 10 to 14 times too much (a 1% hit neck scored 180).
  ITEM_MOD_CRIT_RATING_SHORT = 28 / 14, ITEM_MOD_CRIT_RANGED_RATING_SHORT = 28 / 14,
  RESISTANCE0_NAME = 0.02,
  ITEM_MOD_HIT_RATING_SHORT = 18 / 10, ITEM_MOD_HIT_RANGED_RATING_SHORT = 18 / 10,
}
local SCORE_VERSION = 3   -- bump when the weights change: items learned with older weights are scored again

local live, never, asked = {}, {}, {}

local function Stats(id)
  local f = (C_Item and C_Item.GetItemStats) or GetItemStats
  if not f then return nil end
  local ok, t = pcall(f, "item:" .. id)
  if ok and type(t) == "table" and not ns.IsSecret(t) then return t end
end

-- "Classes: Priest, Mage, Warlock" on the tooltip: an item only those classes can wear (Ironweave, the tier sets of
-- other classes). nil when the tooltip names no classes (anyone can), false when it names classes without Hunter.
local classesPrefix, hunterName
local function HunterAllowed(tip)
  if type(tip) ~= "table" or ns.IsSecret(tip) or type(tip.lines) ~= "table" or ns.IsSecret(tip.lines) then return nil end
  if not classesPrefix then
    local fmt = type(ITEM_CLASSES_ALLOWED) == "string" and ITEM_CLASSES_ALLOWED:find("%s", 1, true) and ITEM_CLASSES_ALLOWED or "Classes: %s"
    classesPrefix = fmt:gsub("%%s.*$", "")
    local male = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE.HUNTER
    local female = LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE.HUNTER
    hunterName = { (type(male) == "string" and male or "Hunter"):lower(), (type(female) == "string" and female or "Hunter"):lower() }
  end
  for _, line in ipairs(tip.lines) do
    local text = type(line) == "table" and line.leftText
    if type(text) == "string" and not ns.IsSecret(text) then
      text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      if text:sub(1, #classesPrefix) == classesPrefix then
        local list = text:sub(#classesPrefix + 1):lower()
        return list:find(hunterName[1], 1, true) ~= nil or list:find(hunterName[2], 1, true) ~= nil
      end
    end
  end
  return nil
end
ns.GearHunterAllowed = HunterAllowed

local function Compute(id)
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not instant then return nil, true end
  local ok, _, _, _, equipLoc, _, classID, subclassID = pcall(instant, id)
  if not ok or not equipLoc or ns.IsSecret(equipLoc) then return nil, false end
  local slot = SLOT[equipLoc]
  if not slot then return nil, true end
  if classID == 2 then
    if not WEAPON_OK[subclassID] then return nil, true end
  elseif classID == 4 then
    if not ARMOR_OK[subclassID] or equipLoc == "INVTYPE_SHIELD" then return nil, true end
  else
    return nil, true
  end
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local okI, name, _, _, _, minLevel = pcall(info, id)
  local stats = Stats(id)
  if not okI or not name or not stats then
    -- the game hasn't loaded this item yet: ask once, answer when it has
    if not asked[id] and C_Item and C_Item.RequestLoadItemDataByID then
      asked[id] = true
      pcall(C_Item.RequestLoadItemDataByID, id)
    end
    return nil, false
  end
  if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
    local okC, tipC = pcall(C_TooltipInfo.GetHyperlink, "item:" .. id)
    if okC and HunterAllowed(tipC) == false then return nil, true end
  end
  local score = 0
  for k, v in pairs(stats) do
    local w = WEIGHT[k]
    if w and type(v) == "number" then score = score + v * w end
  end
  if slot == "RANGED" then
    local dps = stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT
    if type(dps) == "number" then score = score + dps * 14 end
  end
  -- armor: if the stats call left it out, the tooltip's "61 Armor" line has it
  if classID == 4 and type(stats.RESISTANCE0_NAME) ~= "number" and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
    local okT, tip = pcall(C_TooltipInfo.GetHyperlink, "item:" .. id)
    local lines = okT and type(tip) == "table" and not ns.IsSecret(tip) and tip.lines
    local word = (type(ARMOR) == "string" and ARMOR or "Armor"):lower()
    if type(lines) == "table" and not ns.IsSecret(lines) then
      for _, line in ipairs(lines) do
        local text = type(line) == "table" and line.leftText
        if type(text) == "string" and not ns.IsSecret(text) then
          local n, what = text:match("^(%d+)%s+(.-)%s*$")
          if n and what:lower() == word then score = score + tonumber(n) * WEIGHT.RESISTANCE0_NAME break end
        end
      end
    end
  end
  return { slot, tonumber(minLevel) or 1, math.floor(score + 0.5), (classID == 4 and subclassID == 3) and 1 or 0, live = true }, true
end

-- A worn or carried item can have a random suffix ("of the Monkey") that the item's number alone
-- doesn't show. Its link does: score = the plain item's score + the weighted stats the suffix adds.
local function Weighted(stats, ranged)
  local score = 0
  for k, v in pairs(stats) do
    local w = WEIGHT[k]
    if w and type(v) == "number" then score = score + v * w end
  end
  if ranged and type(stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT) == "number" then score = score + stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT * 14 end
  return score
end

local function LinkStats(link)
  local f = (C_Item and C_Item.GetItemStats) or GetItemStats
  if not f then return nil end
  local ok, t = pcall(f, link)
  if ok and type(t) == "table" and not ns.IsSecret(t) then return t end
end

-- The stats on an item as its tooltip shows them ("+5 Agility"). The tooltip is what the player
-- sees, so it includes a random suffix whatever the item's link or the stats call say.
local nameToKey
local function StatNames()
  if nameToKey then return nameToKey end
  nameToKey = {}
  local english = { ITEM_MOD_AGILITY_SHORT = "Agility", ITEM_MOD_STAMINA_SHORT = "Stamina", ITEM_MOD_INTELLECT_SHORT = "Intellect",
    ITEM_MOD_ATTACK_POWER_SHORT = "Attack Power", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "Ranged Attack Power" }
  for key, name in pairs(english) do
    local g = _G[key]
    nameToKey[(type(g) == "string" and g or name):lower()] = key
  end
  return nameToKey
end

local function LineStats(tdata)
  if type(tdata) ~= "table" or ns.IsSecret(tdata) then return nil end
  local lines = tdata.lines
  if type(lines) ~= "table" or ns.IsSecret(lines) then return nil end
  local names, out, any = StatNames(), {}, false
  local apNames = { (type(ITEM_MOD_RANGED_ATTACK_POWER_SHORT) == "string" and ITEM_MOD_RANGED_ATTACK_POWER_SHORT or "Ranged Attack Power"):lower(),
    (type(ITEM_MOD_ATTACK_POWER_SHORT) == "string" and ITEM_MOD_ATTACK_POWER_SHORT or "Attack Power"):lower() }
  for _, line in ipairs(lines) do
    local text = type(line) == "table" and line.leftText
    if type(text) == "string" and not ns.IsSecret(text) then
      text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      local n, name = text:match("^%+(%d+)%s+(.-)%s*$")
      local key = name and names[name:lower()]
      if not key then
        -- "Equip: +14 Attack Power." (suffixes like "of Power" and "of Marksmanship"). Not the
        -- kinds that only count in a druid form or against one kind of creature.
        local low = text:lower()
        local amount = low:match("%+(%d+)")
        if amount and not low:find(" forms", 1, true) and not low:find("when fighting", 1, true) then
          local rap, ap = apNames[1], apNames[2]
          if low:find(rap, 1, true) then key, n = "ITEM_MOD_RANGED_ATTACK_POWER_SHORT", amount
          elseif low:find(ap, 1, true) then key, n = "ITEM_MOD_ATTACK_POWER_SHORT", amount end
        end
      end
      if key then out[key] = (out[key] or 0) + tonumber(n); any = true end
    end
  end
  return out, any
end
ns.GearLineStats = LineStats

local function Tip(fn, ...)
  if not (C_TooltipInfo and C_TooltipInfo[fn]) then return nil end
  local ok, t = pcall(C_TooltipInfo[fn], ...)
  return ok and t or nil
end

local plainLines = {}     -- [id] = weighted tooltip stats of the plain item (no suffix)
local linkScore = {}      -- [item string] = score
-- score, entry for an item given its number and, when there are any, its link and its tooltip
-- (tdata: what C_TooltipInfo gave for the very item in your bag or on you).
--   score = the plain item's score + what its suffix adds.
-- The suffix is measured two ways and the bigger one counts: the game's stats call on the link,
-- and the "+N Stat" lines of the tooltip compared with the plain item's tooltip.
function ns.GearScoreOf(id, link, tdata)
  id = tonumber(id)
  local g = id and ns.GearItems and ns.GearItems[id]
  if not g then return 0, nil end
  if type(link) ~= "string" or (ns.IsSecret and ns.IsSecret(link)) then link = nil end
  if not link and not tdata then return g[3], g end
  local key = link and link:match("item:[%-%d:]+")
  -- a tooltip of the very item is the best evidence there is: with one, work it out afresh
  if key and linkScore[key] and not tdata then return linkScore[key], g end
  -- an item a hunter can't wear is worth nothing to you, whatever the shipped list says
  if HunterAllowed(tdata or (link and Tip("GetHyperlink", link)) or Tip("GetHyperlink", "item:" .. id)) == false then
    if key then linkScore[key] = 0 end
    return 0, nil
  end
  local ranged = g[1] == "RANGED"
  local add, settled = 0, false
  if link then
    -- the very item's own stats (suffix included, enchant not) are scored whole: the same weights as everything
    -- else, but from what the game says about this item now, not the shipped number
    local full = LinkStats(link)
    if full and next(full) then
      local score = math.floor(Weighted(full, ranged) + 0.5)
      if key then linkScore[key] = score end
      return score, g
    end
    local plain = Stats(id)
    if full and plain then add = Weighted(full, ranged) - Weighted(plain, ranged); settled = true end
  end
  local shown = LineStats(tdata or (link and Tip("GetHyperlink", link)))
  if shown then
    local base = plainLines[id]
    if base == nil then
      local p = LineStats(Tip("GetHyperlink", "item:" .. id))
      if p then base = Weighted(p, false); plainLines[id] = base end
    end
    if base == nil then
      -- no tooltip for the plain item right now: the stats call on its number says the same thing
      local plain = Stats(id)
      if plain then base = Weighted(plain, false) end
    end
    if base then
      add = math.max(add, Weighted(shown, false) - base)
      settled = true
    end
  end
  local score = g[3] + math.max(0, math.floor(add + 0.5))
  if key and settled then linkScore[key] = math.max(score, linkScore[key] or 0) end
  if key and linkScore[key] then score = linkScore[key] end
  return score, g
end

if ns.GearItems then
  setmetatable(ns.GearItems, { __index = function(_, id)
    if type(id) ~= "number" or id <= 0 then return nil end
    if never[id] then return nil end
    local g = live[id]
    if g then return g end
    local final
    g, final = Compute(id)
    if g then live[id] = g elseif final then never[id] = true end
    return g
  end })
end

-- when the game finishes loading an item we asked for, screens that list gear refresh
do
  local ev = CreateFrame("Frame")
  pcall(ev.RegisterEvent, ev, "GET_ITEM_INFO_RECEIVED")
  local pending
  ev:SetScript("OnEvent", function(_, _, id)
    if not id or not asked[id] or pending then return end
    pending = true
    C_Timer.After(0.5, function()
      pending = false
      if ns.LootCardRefresh then ns.LootCardRefresh() end
    end)
  end)
end

---------------------------------------------------------------------------
-- Learning the rest. The shipped list scores the items the Forever client's item table describes; the older items
-- it doesn't (Shadowfang and some 3,800 more) were scored only when you happened to see one, and the Gear Plan never
-- listed them. Now, a while after you log in, every weapon and armor piece in Untamed's item list that the shipped
-- list lacks is scored in the background (a few a second, from the game's own numbers for the item), kept in
-- UntamedDB.gearLearned, and from then on is part of the list like any other: the Gear Plan, Best in Slot, rankings
-- and tooltips all see it. Items a hunter can't wear are noted once (UntamedDB.gearNever) and skipped after.
-- Done once; a new item list (an update) runs it again for what's new.
---------------------------------------------------------------------------
local function Learned()
  if type(UntamedDB) ~= "table" then return nil end
  if UntamedDB.gearScoreVersion ~= SCORE_VERSION then
    UntamedDB.gearLearned, UntamedDB.gearLearnedFor, UntamedDB.gearScoreVersion = {}, nil, SCORE_VERSION
  end
  UntamedDB.gearLearned = UntamedDB.gearLearned or {}
  UntamedDB.gearNever = UntamedDB.gearNever or {}
  return UntamedDB.gearLearned, UntamedDB.gearNever
end

local function PutLearned()
  local learned = Learned()
  if not (learned and ns.GearItems) then return end
  for id, g in pairs(learned) do
    if rawget(ns.GearItems, id) == nil then rawset(ns.GearItems, id, { g[1], g[2], g[3], g[4] }) end
  end
  -- shipped items found to be for other classes only ("Classes: Mage") are dropped from the list
  local _, nev = Learned()
  for id in pairs(nev) do if rawget(ns.GearItems, id) ~= nil then rawset(ns.GearItems, id, nil) end end
end

local queue, tries, running = {}, {}, false
local checkQ, checkTries = {}, {}   -- shipped items whose tooltip's "Classes:" line is still to be read
local function CheckOne(nev)
  local id = table.remove(checkQ)
  local cached = not (C_Item and C_Item.IsItemDataCachedByID) or C_Item.IsItemDataCachedByID(id)
  if not cached then
    if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    checkTries[id] = (checkTries[id] or 0) + 1
    if checkTries[id] <= 4 then table.insert(checkQ, 1, id) end
    return
  end
  local ok, tip = pcall(C_TooltipInfo.GetHyperlink, "item:" .. id)
  if ok and HunterAllowed(tip) == false then
    nev[id] = true
    rawset(ns.GearItems, id, nil)
  end
end
local function Step()
  local learned, nev = Learned()
  local done = 0
  while done < 12 and #queue == 0 and #checkQ > 0 do
    done = done + 1
    CheckOne(nev)
  end
  while done < 12 and #queue > 0 do
    local id = table.remove(queue)
    done = done + 1
    local g, final = Compute(id)
    if g then
      learned[id] = { g[1], g[2], g[3], g[4] }
      rawset(ns.GearItems, id, { g[1], g[2], g[3], g[4] })
    elseif final then
      nev[id] = true
    else
      -- not loaded yet: asked for it; try again later, a few times
      tries[id] = (tries[id] or 0) + 1
      if tries[id] <= 4 then table.insert(queue, 1, id) end
    end
  end
  if #queue > 0 or #checkQ > 0 then
    C_Timer.After(0.25, Step)
  else
    running = false
    UntamedDB.gearClassCheckedFor = SCORE_VERSION
    UntamedDB.gearLearnedFor = ns.GearLearnKey
    if ns.Fire then ns.Fire("GEAR_LEARNED") end
  end
end

function ns.GearLearnStart(force)
  if running or not (ns.GearItems and ns.SearchDB) then return end
  local learned, nev = Learned()
  if not learned then return end
  local db = ns.SearchDB()
  if not db then return end
  local n = 0
  for _ in pairs(db.I) do n = n + 1 end
  ns.GearLearnKey = n
  local checkClasses = UntamedDB.gearClassCheckedFor ~= SCORE_VERSION and C_TooltipInfo and C_TooltipInfo.GetHyperlink
  if not force and UntamedDB.gearLearnedFor == n and not checkClasses then return end
  wipe(queue); wipe(checkQ)
  for id, it in pairs(db.I) do
    if (it[4] == 2 or it[4] == 4) and rawget(ns.GearItems, id) == nil and not learned[id] and not nev[id] then queue[#queue + 1] = id end
  end
  if checkClasses then
    for id in pairs(ns.GearItems) do if not learned[id] then checkQ[#checkQ + 1] = id end end
  end
  if #queue == 0 and #checkQ == 0 then UntamedDB.gearLearnedFor = n; UntamedDB.gearClassCheckedFor = SCORE_VERSION return end
  running = true
  C_Timer.After(0.25, Step)
end
-- how far it is: scored, still to do
function ns.GearLearnStatus()
  local learned = Learned() or {}
  local c = 0
  for _ in pairs(learned) do c = c + 1 end
  return c, #queue, running
end

if ns.On then
  ns.On("LOGIN", function()
    PutLearned()
    -- (after the login rush; it loads the item list, which otherwise waits for the first search)
    if C_Timer and C_Timer.After then C_Timer.After(25, function() pcall(ns.GearLearnStart) end) end
  end)
end
