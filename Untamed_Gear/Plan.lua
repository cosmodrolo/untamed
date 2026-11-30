-- Untamed Gear: the Gear Plan page. Built for level 60, works at any level: for every slot it shows what you
-- wear, how close that is to the best you can get there, and the next few upgrades with where they come from.
-- Scores, item data and sources come from Untamed itself (ns.Gear, ns.GearItems, ns.SearchDB).
local ns = _G.UntamedNS
if not (ns and ns.Gear and ns.ProvidePage) then return end
local L, C = ns.L, ns.C
local G = ns.Gear

local RAID = { ["Molten Core"] = true, ["Onyxia's Lair"] = true, ["Blackwing Lair"] = true, ["Zul'Gurub"] = true,
  ["Ruins of Ahn'Qiraj"] = true, ["Temple of Ahn'Qiraj"] = true, ["Naxxramas"] = true }
local PVP = { ["Alterac Valley"] = true, ["Arathi Basin"] = true, ["Warsong Gulch"] = true, ["Hall of Legends"] = true,
  ["Champions' Hall"] = true }

-- raid bosses the item data knows without their instance (and the outdoor dragons and lords that take a raid)
local RAID_BOSS = { ["Ragnaros"] = true, ["Flamewaker Elite"] = true, ["Flamewaker Healer"] = true, ["Prince Thunderaan"] = true,
  ["Nefarian"] = true, ["Chromatic Dragonspawn"] = true, ["Gahz'ranka"] = true, ["Gri'lek"] = true, ["Hazza'rah"] = true,
  ["Renataki"] = true, ["Wushoolay"] = true, ["High Priestess Arlokk"] = true, ["Hakkari Bloodkeeper"] = true, ["Ouro"] = true,
  ["Hive'Zora Abomination"] = true, ["Sapphiron"] = true, ["Emeriss"] = true, ["Lethon"] = true, ["Taerar"] = true, ["Ysondre"] = true,
  ["Azuregos"] = true, ["Lord Kazzak"] = true, ["Lord Skwol"] = true, ["Prince Skaldrenox"] = true, ["High Marshal Whirlaxis"] = true,
  ["Baron Kazum"] = true }
-- dungeon bosses the item data knows without their instance (many are summoned or event bosses)
local DUNGEON_BOSS = { ["Balnazzar"] = "Stratholme", ["Ramstein the Gorger"] = "Stratholme", ["Postmaster Malown"] = "Stratholme",
  ["Timmy the Cruel"] = "Stratholme", ["Jarien"] = "Stratholme", ["Sothos"] = "Stratholme", ["Undead Postman"] = "Stratholme",
  ["Darkmaster Gandling"] = "Scholomance", ["Kirtonos the Herald"] = "Scholomance", ["Death Knight Darkreaver"] = "Scholomance",
  ["Kormok"] = "Scholomance", ["Lord Valthalak"] = "Blackrock Spire", ["Warchief Rend Blackhand"] = "Blackrock Spire",
  ["Gyth"] = "Blackrock Spire", ["Gizrul the Slavener"] = "Blackrock Spire", ["Urok Doomhowl"] = "Blackrock Spire",
  ["Mor Grayhoof"] = "Blackrock Spire", ["Solakar Flamewreath"] = "Blackrock Spire", ["Rookery Guardian"] = "Blackrock Spire",
  ["Rookery Hatcher"] = "Blackrock Spire", ["Scarshield Quartermaster"] = "Blackrock Spire", ["Theldren"] = "Blackrock Depths",
  ["Hurley Blackbreath"] = "Blackrock Depths", ["Blackbreath Crony"] = "Blackrock Depths", ["Overmaster Pyron"] = "Blackrock Depths",
  ["Isalien"] = "Dire Maul", ["Atal'alarion"] = "The Temple of Atal'Hakkar", ["Avatar of Hakkar"] = "The Temple of Atal'Hakkar",
  ["Shadowpriest Sezz'ziz"] = "The Temple of Atal'Hakkar", ["Gahz'rilla"] = "Zul'Farrak", ["Ironaya"] = "Uldaman",
  ["Tuten'kash"] = "Razorfen Downs", ["Mutanus the Devourer"] = "Wailing Caverns", ["Lady Anacondra"] = "Wailing Caverns",
  ["Baron Aquanis"] = "Blackfathom Deeps", ["Aku'mai Servant"] = "Blackfathom Deeps", ["Grubbis"] = "Gnomeregan",
  ["Magra"] = "Maraudon", ["Maraudos"] = "Maraudon", ["Veng"] = "Maraudon", ["Gelk"] = "Maraudon", ["Kolk"] = "Maraudon" }
ns.GearDungeonBoss = DUNGEON_BOSS
-- reputations that come from raiding (Zandalar Tribe, Brood of Nozdormu)
local RAID_REP = { [270] = true, [910] = true }
-- item names that give away a raid reward (Zandalar Tribe and Bronze Dragonflight sets and rings)
local function RaidName(name)
  return name:find("^Zandalar ") or name:find("Bronze Dragonflight", 1, true) or name:find("^Primal Hakkari") or false
end

local function Faction() return (UnitFactionGroup("player") == "Horde") and "H" or "A" end

-- Every way an item can be had, sorted into the groups the plan filters by.
local kindCache = {}
local function Kinds(id)
  local k = kindCache[id]
  if k then return k end
  k = {}
  local db = ns.SearchDB()
  local it = db and db.I[id]
  if it then
    local fac = Faction()
    for _, v in ipairs(it[6] or {}) do
      local n = db.N[v]
      if n and (n[8] == "" or n[8]:find(fac, 1, true)) then
        local title = n[4] or ""
        if PVP[n[10]] then k.pvp = true
        elseif title:find("Quartermaster", 1, true) or title:find("Supply Officer", 1, true) then k.rep = true
        else k.vendor = true end
      end
    end
    local function Inst(name)
      if name == nil or name == "" then return false end
      if RAID[name] then k.raid = true elseif PVP[name] then k.pvp = true else k.dungeon = true end
      return true
    end
    for _, d in ipairs(it[7] or {}) do
      local n = db.N[d]
      if n and RAID_BOSS[n[1]] then k.raid = true
      elseif n and DUNGEON_BOSS[n[1]] then k.dungeon = true
      elseif n and not Inst(n[10]) then k.drop = true end
    end
    if (it[8] or 0) > #(it[7] or {}) then
      local trash = ns.TrashDrop and ns.TrashDrop[id]
      if not (trash and Inst(trash)) then k.world = true end
    end
    for _, o in ipairs(it[9] or {}) do
      local ob = db.O[o]
      if ob and not Inst(ob[5]) then k.chest = true end
    end
    local w = ns.ItemWays(id)
    -- an epic this strong from a quest is a raid quest (tier tokens, a boss's head): count it as raid
    if w.quest then
      if (it[2] or 0) >= 70 then k.raid = true else k.quest = true end
      for _, q in ipairs(it[10] or {}) do
        local qq = db.Q[q]
        local giver = qq and db.N[qq[3]]
        if giver and RAID[giver[10]] then k.raid = true; k.quest = nil end
      end
    end
    if RAID_REP[it[20] or 0] then k.raid = true end
    if w.crafted then k.crafted = true end
    if w.ah then k.ah = true end
    if ((it[20] or 0) > 0 and not RAID_REP[it[20]]) or it[22] then k.rep = true end
    if w.inside then k.inside = true end
    -- nothing at level 60 this strong comes from outside a raid, PvP ranks aside: a quest, a chest or a
    -- "crafted" (made by a spell, like Rhok'delar) item this strong needs a raid
    if ((it[2] or 0) >= 70 or RaidName(it[1])) and not k.pvp and not k.vendor then
      k.raid, k.quest, k.chest, k.world, k.drop = true, nil, nil, nil, nil
      if it[18] == "Crafted" then k.crafted = nil end
    end
  end
  kindCache[id] = k
  return k
end

-- Items only some classes can use ("Classes: Rogue"): the item data doesn't say, the item's tooltip does.
local classOK = {}
local CLASSES_PATTERN = ITEM_CLASSES_ALLOWED and ("^" .. ITEM_CLASSES_ALLOWED:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$")
local function ForMe(id)
  local v = classOK[id]
  if v ~= nil then return v end
  if not (CLASSES_PATTERN and C_TooltipInfo and C_TooltipInfo.GetItemByID) then return true end
  local ok, t = pcall(C_TooltipInfo.GetItemByID, id)
  local lines = ok and type(t) == "table" and t.lines
  -- not in the game's item cache yet: ask for it, and judge it next time
  if not lines or #lines < 3 then
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return true
  end
  local me = UnitClass("player")
  v = true
  for _, line in ipairs(lines) do
    local text = line.leftText
    if type(text) == "string" and not ns.IsSecret(text) then
      local who = text:match(CLASSES_PATTERN)
      if who then v = (me ~= nil and who:find(me, 1, true) ~= nil) break end
    end
  end
  classOK[id] = v
  return v
end

-- The one word shown on a row, most telling first.
local KIND_ORDER = { "raid", "dungeon", "pvp", "rep", "quest", "vendor", "crafted", "drop", "chest", "inside", "world", "ah" }
local KIND_WORD = { raid = C.ORANGE .. L["Raid"] .. "|r", dungeon = C.ORANGE .. L["Dungeon"] .. "|r", pvp = C.RED .. L["PvP"] .. "|r",
  rep = C.HUNTER .. L["Rep"] .. "|r", quest = C.BLUE .. L["Quest"] .. "|r", vendor = C.GREEN .. L["Vendor"] .. "|r",
  crafted = C.HUNTER .. L["Crafted"] .. "|r", drop = C.WHITE .. L["Drop"] .. "|r", chest = C.GOLD .. L["Chest"] .. "|r",
  inside = C.GOLD .. L["Inside"] .. "|r", world = C.GREY .. L["World"] .. "|r", ah = C.GREY .. L["AH"] .. "|r" }
local function KindWord(id)
  local k = Kinds(id)
  for _, w in ipairs(KIND_ORDER) do if k[w] then return KIND_WORD[w] end end
  return C.GREY .. "?|r"
end

-- On the Auction House: Auctionator's last scan (its public API for other addons). The lowest buyout it saw and
-- how many days ago; items it hasn't seen in two weeks don't count (they're likely gone).
local AH_DAYS = 14
local ahCache, ahAt = {}, 0
local function AHPrice(id)
  local now = GetTime()
  if now - ahAt > 30 then wipe(ahCache); ahAt = now end
  local c = ahCache[id]
  if c ~= nil then return c or nil, c and c.age end
  local A = _G.Auctionator
  local api = A and A.API and A.API.v1
  local price
  if api and api.GetAuctionPriceByItemID then
    local ok, v = pcall(api.GetAuctionPriceByItemID, "Untamed", id)
    if ok and type(v) == "number" and v > 0 then price = v end
  end
  local age
  if price and api.GetAuctionAgeByItemID then
    local ok, v = pcall(api.GetAuctionAgeByItemID, "Untamed", id)
    if ok and type(v) == "number" then age = v end
  end
  if price and age and age > AH_DAYS then price = nil end
  ahCache[id] = price and { price = price, age = age } or false
  return ahCache[id] or nil
end
ns.GearAHPrice = AHPrice
local function HasAuctionator()
  local A = _G.Auctionator
  return A and A.API and A.API.v1 and A.API.v1.GetAuctionPriceByItemID and true or false
end
local AH_CAP = { ahnow = nil, ah20 = 20 * 10000, ah100 = 100 * 10000 }

local WAYS = {
  { "noraid", L["Everything but raids"] }, { "all", L["Everything"] }, { "dungeon", L["Dungeons (5 players)"] },
  { "raid", L["Raids"] }, { "solo", L["On your own"] }, { "rep", L["Reputation"] },
  { "pvp", L["PvP rewards"] },
  { "ahnow", L["On the Auction House now"] }, { "ah20", L["Auction House, under 20g"] }, { "ah100", L["Auction House, under 100g"] },
}
local function IsAH(way) return way == "ahnow" or way == "ah20" or way == "ah100" end
local function WayOK(id, way)
  if IsAH(way) then
    local p = AHPrice(id)
    if not p then return false end
    local cap = AH_CAP[way]
    return not cap or p.price <= cap
  end
  local k = Kinds(id)
  if way == "all" then return true end
  if way == "noraid" then
    -- a raid item that also drops "somewhere" (raid trash) or sells on the Auction House is still a raid item
    for w in pairs(k) do if w ~= "raid" and not (k.raid and (w == "world" or w == "ah")) then return true end end
    return false
  end
  if way == "solo" then return k.quest or k.vendor or k.crafted or k.ah or k.drop or k.chest or false end
  return k[way] or false
end

-- Everything you can wear in each slot at a level, best first (shipped list, known to the item data).
local bySlot = { level = -1 }
-- (gear Untamed has just scored in the background: the lists are made again)
if ns.On then ns.On("GEAR_LEARNED", function() bySlot = { level = -1 } end) end
local function Candidates(slot, level)
  if bySlot.level ~= level then bySlot = { level = level } end
  local list = bySlot[slot]
  if not list then
    list = {}
    local db = ns.SearchDB()
    for id, g in pairs(ns.GearItems or {}) do
      local it = db and db.I[id]
      -- items the game keeps but nobody can get ("... DEP", "Deprecated ...", placeholders)
      if g[1] == slot and G.CanWear(g, level) and it and not it.added and not (it[1]:find(" DEP$") or it[1]:find("^Deprecated")
        or it[1]:find("^%[PH%]") or it[1]:find("^Monster %-") or it[1]:find("^OLD")) then list[#list + 1] = id end
    end
    table.sort(list, function(a, b)
      local sa, sb = ns.GearItems[a][3], ns.GearItems[b][3]
      if sa ~= sb then return sa > sb end
      return a < b
    end)
    bySlot[slot] = list
  end
  return list
end

-- The best `n` items for a slot under a filter, plus the best score there (for "% of best").
local function Top(slot, level, way, n, beat)
  local out, best, seen = {}, nil, {}
  local db = ns.SearchDB()
  for _, id in ipairs(Candidates(slot, level)) do
    local name = db.I[id][1]
    -- the same item in several versions (reputation ranks): once
    if not seen[name] and WayOK(id, way) and ForMe(id) then
      seen[name] = true
      local s = ns.GearItems[id][3]
      best = best or s
      if s <= beat then break end
      out[#out + 1] = id
      if #out >= n then break end
    end
  end
  return out, best or 0
end

local function WornName(inv)
  local id = GetInventoryItemID("player", inv)
  if not id then return nil end
  local link = GetInventoryItemLink and GetInventoryItemLink("player", inv)
  if type(link) == "string" and not ns.IsSecret(link) then return link:match("%[(.-)%]"), id end
  return ns.ItemName(id), id
end

local opt = { slot = "all", way = "noraid", count = 3 }
local list, j, fill, slotDrop
local info = {}   -- [item id] = { slot, gain }

-- The character view: your gear laid out like the character window, a picture of you in the middle.
-- Pick a slot: its upgrades are listed beside it, and the item page on the right follows the list.
local VIEWS = { { "doll", L["Character"] }, { "list", L["Every slot"] } }
local function View() return (ns.cdb and ns.cdb.gearPlanView) or "doll" end
local DOLL_W, LIST_W = 236, 290
-- { inventory slot, plan slot, empty-slot picture, column (1 left, 2 right, 3 bottom), row }
local DOLL = {
  { 1, "HEAD", "Head", 1, 1 }, { 2, "NECK", "Neck", 1, 2 }, { 3, "SHOULDER", "Shoulder", 1, 3 }, { 15, "BACK", "Chest", 1, 4 },
  { 5, "CHEST", "Chest", 1, 5 }, { 9, "WRIST", "Wrists", 1, 6 },
  { 10, "HANDS", "Hands", 2, 1 }, { 6, "WAIST", "Waist", 2, 2 }, { 7, "LEGS", "Legs", 2, 3 }, { 8, "FEET", "Feet", 2, 4 },
  { 11, "FINGER", "Finger", 2, 5 }, { 12, "FINGER", "Finger", 2, 6 }, { 13, "TRINKET", "Trinket", 2, 7 }, { 14, "TRINKET", "Trinket", 2, 8 },
  { 16, "WEAPON", "MainHand", 3, 1 }, { 17, "OFFHAND", "SecondaryHand", 3, 2 }, { 18, "RANGED", "Ranged", 3, 3 },
}
local doll, dollSlot = nil, nil
local top = 72   -- where the list starts under the menus (set from the toolbar's rows)   -- dollSlot: the inventory slot picked
local SLOT_SIZE, SLOT_STEP = 38, 47

local function Hex(code)
  local r, g, b = (code or ""):match("|c%x%x(%x%x)(%x%x)(%x%x)")
  if not r then return 0.5, 0.5, 0.5 end
  return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
end

local function BuildDoll()
  doll = CreateFrame("Frame", nil, j.left)
  doll:SetPoint("TOPLEFT", 0, -top)
  doll:SetPoint("BOTTOMLEFT", 0, 4)
  doll:SetWidth(DOLL_W)
  ns.Skin(doll, ns.Theme.deep, 0.55, ns.Theme.line, 0.6)
  doll.model = CreateFrame("PlayerModel", nil, doll)
  doll.model:SetPoint("TOPLEFT", SLOT_SIZE + 14, -8)
  doll.model:SetPoint("BOTTOMRIGHT", -(SLOT_SIZE + 14), SLOT_STEP + 14)
  doll.slots = {}
  for _, d in ipairs(DOLL) do
    local inv, slot, art, col, row = d[1], d[2], d[3], d[4], d[5]
    local b = CreateFrame("Button", nil, doll)
    b:SetSize(SLOT_SIZE, SLOT_SIZE)
    if col == 1 then b:SetPoint("TOPLEFT", 6, -8 - (row - 1) * SLOT_STEP)
    elseif col == 2 then b:SetPoint("TOPRIGHT", -6, -8 - (row - 1) * SLOT_STEP)
    else b:SetPoint("BOTTOM", doll, "BOTTOM", (row - 2) * (SLOT_SIZE + 12), 8) end
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -2, 2); b.edge:SetPoint("BOTTOMRIGHT", 2, -2)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.mark = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.mark:SetPoint("BOTTOMRIGHT", 1, 1)
    b.pick = b:CreateTexture(nil, "OVERLAY")
    b.pick:SetPoint("TOPLEFT", -4, 4); b.pick:SetPoint("BOTTOMRIGHT", 4, -4)
    b.pick:SetColorTexture(ns.Theme.accent[1], ns.Theme.accent[2], ns.Theme.accent[3], 0.35)
    b.pick:SetDrawLayer("BACKGROUND", -1)
    b.pick:Hide()
    b.inv, b.slot, b.art = inv, slot, "Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. art
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self)
      dollSlot = self.inv
      ns.UI_Refresh()
    end)
    b:SetScript("OnEnter", function(self)
      local id = GetInventoryItemID("player", self.inv)
      if id then ns.ShowTooltip(self, { "?", itemID = id })
      else ns.ShowTooltip(self, { G.SLOT_LABEL[self.slot] or self.slot, L["Nothing worn"] }) end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    doll.slots[#doll.slots + 1] = b
  end
end

-- the list beside the doll, or the whole left column
local function Layout()
  local isDoll = View() == "doll"
  if isDoll and not doll then BuildDoll() end
  if doll then doll:SetShown(isDoll) end
  if slotDrop then slotDrop:SetShown(not isDoll) end
  j.left:SetWidth(isDoll and (DOLL_W + LIST_W + 8) or 340)
  local sc = list.scroll
  sc:ClearAllPoints()
  sc:SetPoint("TOPLEFT", isDoll and (DOLL_W + 8) or 2, -top)
  sc:SetPoint("BOTTOMRIGHT", -14, 4)
end

local function SlotOptions()
  local o = { { "all", L["All slots"] } }
  for _, s in ipairs(G.SLOTS) do o[#o + 1] = { s[1], G.SLOT_LABEL[s[1]] } end
  return o
end
local COUNTS = { { 1, L["Best only"] }, { 3, L["Top 3"] }, { 5, L["Top 5"] } }

local function Build(panel)
  j = ns.MakeJournal(panel, L["Pick an item to see where to get it."])
  local tb = ns.Toolbar(j.left)
  tb:Dropdown(110, VIEWS, View, function(v) ns.cdb.gearPlanView = v end,
    { L["Character or every slot"], L["Character: your gear as in the character window; pick a slot to see its upgrades beside it. Every slot: one long list."] })
  tb:Dropdown(150, WAYS, function() return opt.way end, function(v) opt.way = v end,
    { L["Where it comes from"], L["Everything but raids is the default: what you can get with a group of five or on your own."],
      L["On your own: quests, vendors, crafting, drops and the Auction House."],
      L["On the Auction House: upgrades Auctionator saw for sale in its scans of the last two weeks, with the lowest price."] })
  tb:Row()
  tb:Dropdown(100, COUNTS, function() return opt.count end, function(v) opt.count = v end)
  slotDrop = tb:Dropdown(140, SlotOptions, function() return opt.slot end, function(v) opt.slot = v end)
  list = tb:List()
  top = (tb.row + 1) * 32 + 8
  j.list = list
  fill = ns.ItemPageSetup(j)
  j.onSelect = function(id)
    local x = info[id]
    local p = AHPrice(id)
    local ah = p and ("   " .. C.GOLD .. L["Auction House:"] .. "|r " .. (ns.Money and ns.Money(p.price) or "") ..
      (p.age and (" " .. C.GREY .. (p.age == 0 and L["(seen today)"] or string.format(L["(seen %d days ago)"], p.age)) .. "|r") or "")) or ""
    if x then fill(id, string.format("%s%s|r   %s+%d|r %s%s|r", C.WHITE, G.SLOT_LABEL[x.slot], C.GREEN, x.gain, C.GREY, L["over what you wear"]) .. ah)
    else fill(id, C.GREY .. L["What you wear"] .. "|r") end
  end
  Layout()
end

-- what the row says after the gain: where it comes from, or on the Auction House filters its price
local function Tail(id)
  if IsAH(opt.way) then
    local p = AHPrice(id)
    if p then return (ns.Money and ns.Money(p.price) or (math.floor(p.price / 10000) .. "g")) end
  end
  return KindWord(id)
end

local function Pct(a, b) if b <= 0 then return 100 end return math.floor(math.min(1, a / b) * 100 + 0.5) end
local function PctColor(p) return (p >= 95 and C.GREEN) or (p >= 75 and C.GOLD) or C.ORANGE end

local function Refresh()
  local rows, keys, order = {}, {}, {}
  wipe(info)
  if not ns.GearItems or not ns.SearchDB() then
    rows[1] = { 0, nil, C.GREY .. L["Untamed's gear data isn't loaded."] .. "|r" }
    list:Set(rows); j:Rows(keys, order) return
  end
  if IsAH(opt.way) and not HasAuctionator() then
    rows[1] = { 0, nil, C.GREY .. L["The Auction House filters read Auctionator's prices, and Auctionator isn't loaded."] .. "|r" }
    list:Set(rows); j:Rows(keys, order) return
  end
  local level = UnitLevel("player") or 1
  local click = function(id) return j:RowClick(id, function(k) ns.ItemClick(k)() end, function(k) if ns.Wishlist_Toggle then ns.Wishlist_Toggle(k) end end) end

  -- first pass: per slot, the upgrades and how close you are to the best
  local plan, sumWorn, sumBest = {}, 0, 0
  for _, s in ipairs(G.SLOTS) do
    local slot = s[1]
    local beat = G.WornScore(slot)
    local ups, best = Top(slot, level, opt.way, opt.count, beat)
    -- rings and trinkets: both worn ones count toward "% of best"
    local worn = s[3] and (G.WornAt(s[2]) + G.WornAt(s[3])) or beat
    local bestAll = best
    if s[3] then
      local two = Top(slot, level, opt.way, 2, -1)
      bestAll = 0
      for _, id in ipairs(two) do bestAll = bestAll + ns.GearItems[id][3] end
    end
    -- trinkets rarely carry stats a score can see: left out of the total
    if slot ~= "TRINKET" and bestAll > 0 then sumWorn, sumBest = sumWorn + math.min(worn, bestAll), sumBest + bestAll end
    plan[#plan + 1] = { s = s, slot = slot, beat = beat, ups = ups, pct = Pct(worn, bestAll), best = bestAll }
  end

  Layout()
  local isDoll = View() == "doll"
  local byInv = {}
  for _, e in ipairs(plan) do byInv[e.s[2]] = e; if e.s[3] then byInv[e.s[3]] = e end end
  if isDoll then
    -- the slots: what you wear, its quality as the edge, a green +N when there's an upgrade
    for _, b in ipairs(doll.slots) do
      local id = GetInventoryItemID("player", b.inv)
      local e = byInv[b.inv]
      b.icon:SetTexture(id and ns.ItemIcon(id) or b.art)
      b.icon:SetDesaturated(not id)
      local r, g, bl = 0.25, 0.25, 0.25
      if id then r, g, bl = Hex(ns.QualityColor(id)) end
      b.edge:SetColorTexture(r, g, bl, 0.9)
      if e and #e.ups > 0 then b.mark:SetText(C.GREEN .. "+" .. (ns.GearItems[e.ups[1]][3] - e.beat) .. "|r")
      else b.mark:SetText("") end
      b.pick:SetShown(b.inv == dollSlot)
    end
    if doll.model.SetUnit then pcall(doll.model.SetUnit, doll.model, "player") end
    if doll.model.SetFacing then pcall(doll.model.SetFacing, doll.model, 0.35) end
    -- the first time: the first slot with an upgrade
    if not dollSlot then
      for _, d in ipairs(DOLL) do local e = byInv[d[1]]; if e and #e.ups > 0 then dollSlot = d[1] break end end
      dollSlot = dollSlot or 1
      for _, b in ipairs(doll.slots) do b.pick:SetShown(b.inv == dollSlot) end
    end
  end

  if isDoll then
    local e = byInv[dollSlot]
    local name, id = WornName(dollSlot)
    if not e then
      -- the off hand: not planned
      rows[#rows + 1] = { 0, nil, G.SLOT_LABEL.OFFHAND or L["Off hand"], "", nil, nil, { header = true } }
      if name then
        rows[#rows + 1] = { 0, ns.ItemIcon(id), ns.QualityColor(id) .. name .. "|r", "", click(id), j:RowHover(id) }
        keys[#rows] = id; order[#order + 1] = id
      else
        rows[#rows + 1] = { 0, nil, C.GREY .. L["Nothing worn"] .. "|r", "" }
      end
      rows[#rows + 1] = { 0, nil, C.GREY .. L["The plan doesn't rank off hands: pick your melee weapon."] .. "|r", "" }
    else
      local label = G.SLOT_LABEL[e.slot] or e.slot
      rows[#rows + 1] = { 0, nil, label, PctColor(e.pct) .. e.pct .. "%|r", nil,
        { label, string.format(L["What you wear here is %d%% of the best you can get with this filter."], e.pct) }, { header = true } }
      if name then
        rows[#rows + 1] = { 0, ns.ItemIcon(id), C.GREY .. L["Worn: "] .. "|r" .. ns.QualityColor(id) .. name .. "|r",
          C.GREY .. G.WornAt(dollSlot) .. "|r", click(id), j:RowHover(id) }
        keys[#rows] = id
      else
        rows[#rows + 1] = { 0, nil, C.GREY .. L["Nothing worn"] .. "|r", "" }
      end
      if #e.ups == 0 then
        rows[#rows + 1] = { 0, nil, C.GREEN .. L["Nothing better to get here."] .. "|r", "" }
      else
        rows[#rows + 1] = { 0, nil, L["Upgrades"], "", nil, nil, { header = true } }
      end
      local db = ns.SearchDB()
      for _, uid in ipairs(e.ups) do
        local it = db.I[uid]
        local gain = ns.GearItems[uid][3] - e.beat
        info[uid] = { slot = e.slot, gain = gain }
        rows[#rows + 1] = { 0, ns.ItemIcon(uid), ns.QualityColor(uid) .. ns.ItemName(uid) .. "|r",
          C.GREEN .. "+" .. gain .. "|r " .. Tail(uid), click(uid), j:RowHover(uid) }
        keys[#rows] = uid; order[#order + 1] = uid
      end
      -- the page opens on the first upgrade; with none, on what you wear
      if #order == 0 and id then order[1] = id end
    end
    list:Set(rows)
    j:Rows(keys, order)
    -- a new slot picked: show its first upgrade
    if j.dollFor ~= dollSlot then j.dollFor = dollSlot; if order[1] then j.selected = nil; j:Select(order[1]) end end
    ns.GearPlanRows = rows
    return
  end

  if opt.slot == "all" then
    local p = Pct(sumWorn, sumBest)
    rows[#rows + 1] = { 0, nil, L["Your gear"], PctColor(p) .. p .. "%|r", nil,
      { L["Your gear"], string.format(L["What you wear scores %d%% of the best you could wear at level %d with this filter (trinkets left out)."], p, level) },
      { header = true } }
    local open = 0
    for _, e in ipairs(plan) do if #e.ups > 0 then open = open + 1 end end
    rows[#rows + 1] = { 0, nil, C.GREY .. (open == 0 and L["Every slot is the best you can get here."]
      or string.format(L["%d slots have upgrades to get."], open)) .. "|r", "" }
    if IsAH(opt.way) then
      rows[#rows + 1] = { 0, nil, C.GREY .. L["Prices are the lowest buyout in Auctionator's last scans (seen in the past two weeks). A full scan at the Auction House brings them up to date."] .. "|r", "" }
    end
  end

  for _, e in ipairs(plan) do
    if opt.slot == "all" or opt.slot == e.slot then
      local label = G.SLOT_LABEL[e.slot] or e.slot
      rows[#rows + 1] = { 0, nil, label, PctColor(e.pct) .. e.pct .. "%|r", nil,
        { label, string.format(L["What you wear here is %d%% of the best you can get with this filter."], e.pct) }, { header = true } }
      -- what you wear
      for _, inv in ipairs({ e.s[2], e.s[3] }) do
        local name, id = WornName(inv)
        if name then
          rows[#rows + 1] = { 0, ns.ItemIcon(id), C.GREY .. L["Worn: "] .. "|r" .. ns.QualityColor(id) .. name .. "|r",
            C.GREY .. G.WornAt(inv) .. "|r", click(id), j:RowHover(id) }
          keys[#rows] = id
        elseif inv == e.s[2] then
          rows[#rows + 1] = { 0, nil, C.GREY .. L["Nothing worn"] .. "|r", "" }
        end
      end
      if #e.ups == 0 then
        rows[#rows + 1] = { 0, nil, C.GREEN .. L["Nothing better to get here."] .. "|r", "" }
      end
      local db = ns.SearchDB()
      for _, id in ipairs(e.ups) do
        local it = db.I[id]
        local gain = ns.GearItems[id][3] - e.beat
        if not info[id] then info[id] = { slot = e.slot, gain = gain } end
        rows[#rows + 1] = { 0, ns.ItemIcon(id), ns.QualityColor(id) .. ns.ItemName(id) .. "|r",
          C.GREEN .. "+" .. gain .. "|r " .. Tail(id), click(id), j:RowHover(id) }
        keys[#rows] = id; order[#order + 1] = id
      end
    end
  end
  list:Set(rows)
  j:Rows(keys, order)
  ns.GearPlanRows = rows
end

ns.ProvidePage("gearplan", Build, Refresh)

-- for tests and /ut: the plan's numbers without the page
ns.GearPlanKinds, ns.GearPlanTop, ns.GearKindWord = Kinds, Top, KindWord
ns.GearPlanDoll = function() return doll, dollSlot end
ns.GearPlanOpt = opt   -- (tests)

-- The game hands over item details (and so "Classes: ...") a moment after it's asked: look again then.
local wait
local ev = CreateFrame("Frame")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")   -- (a new item on: the doll and the list follow)
ev:SetScript("OnEvent", function()
  if wait or not (j and j.list and ns.UI_ActiveTab and ns.UI_ActiveTab() == "gearplan") then return end
  wait = true
  C_Timer.After(1, function() wait = nil; if ns.UI_ActiveTab() == "gearplan" then ns.UI_Refresh() end end)
end)
