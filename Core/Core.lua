local ADDON, ns = ...
local L = ns.L

local PREFIX = "|cffabd473Untamed|r: "
function ns.Print(msg) DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg) end


---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------
function ns.SpellName(id)
  if C_Spell and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(id)
    return info and info.name
  elseif GetSpellInfo then
    return (GetSpellInfo(id))
  end
end

function ns.IsSecret(v) return issecretvalue and issecretvalue(v) or false end

function ns.NpcIdFromGUID(guid)
  if not guid or ns.IsSecret(guid) then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind == "Creature" then return tonumber(id) end
end

function ns.PlayerFaction()
  local f = UnitFactionGroup("player")
  return f == "Horde" and "H" or "A"
end

---------------------------------------------------------------------------
-- Index: ability -> rank -> { npcId, ... }  (rebuilt after merging observations)
---------------------------------------------------------------------------
function ns.BuildIndex()
  ns.Teach, ns.MaxRank = {}, {}
  for npcId, b in pairs(ns.Beasts) do
    local spells = b[6]
    for i = 1, #spells, 2 do
      local ability, rank = spells[i], spells[i + 1]
      ns.Teach[ability] = ns.Teach[ability] or {}
      ns.Teach[ability][rank] = ns.Teach[ability][rank] or {}
      table.insert(ns.Teach[ability][rank], npcId)
      if rank > (ns.MaxRank[ability] or 0) then ns.MaxRank[ability] = rank end
    end
  end
  for ability, levels in pairs(ns.RankLevels) do
    if #levels > (ns.MaxRank[ability] or 0) then ns.MaxRank[ability] = #levels end
  end
  for _, ranks in pairs(ns.Teach) do
    for _, list in pairs(ranks) do
      table.sort(list, function(a, b) return ns.Beasts[a][2] < ns.Beasts[b][2] end)
    end
  end
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
local defaultsDB = {
  zoneAlerts = true, autoPins = true, hideTooHigh = false, minimapAngle = 200, showMinimap = true,
  tooltipInfo = true, targetAlert = true, targetSound = true, minimapPins = true, feedReminder = true,
  arrowScale = 1, arrowNextSpot = true, growlWarning = true, aspectReminder = true, markReminder = true,
  gearTooltip = true, talentGlow = true, talentPath = true, gearAlerts = true, recordData = true, openHome = true, wishPins = true,
}
local function InitDB()
  UntamedDB = UntamedDB or {}
  for k, v in pairs(defaultsDB) do if UntamedDB[k] == nil then UntamedDB[k] = v end end
  -- 2.47-2.48 turned these off while OneForAll's Armory, Talents and Books did them; those are gone since 2.49,
  -- so they go back to their defaults once
  if not UntamedDB.kitUntrim249 then
    UntamedDB.kitUntrim249 = true
    for _, k in ipairs({ "gearTooltip", "gearAlerts", "bagUp", "questAdvice", "lootCard", "needAlert", "trainerReminder",
      "talentGlow", "talentPath", "bookPins", "bookAlerts" }) do UntamedDB[k] = defaultsDB[k] end
  end
  -- settings of features that are gone (2.38: cooldown rows, Auto Shot timer bar, Sting and Mark timers, hawk tracker, pet watch, Food and Pet reminders)
  for _, k in ipairs({ "hudAlways", "autoShotBar", "shotBarPos", "hawkPos", "hawkTracker", "hudDur", "hudFood", "petWatch", "petLeash" }) do
    UntamedDB[k] = nil
  end
  UntamedDB.observed = UntamedDB.observed or {}
  UntamedDB.observed[ns.FLAVOR] = UntamedDB.observed[ns.FLAVOR] or {}
  UntamedCharDB = UntamedCharDB or {}
  local c = UntamedCharDB
  c.known = c.known or {}     -- [ability][rank] = true  (hunter knows it)
  c.levels = c.levels or {}   -- [ability][rank] = required pet level (read in game)
  c.tp = c.tp or {}           -- [ability][rank] = training point cost (read in game)
  c.plan = c.plan or {}       -- [ability] = false to exclude from the trip planner
  -- v2.11.3: older scans saved upgrade costs (not full costs) and put unreadable ranks on rank 1.
  if (c.scanVersion or 0) < 2 then c.levels = {}; c.tp = {}; c.scanVersion = 2 end
  -- v2.71.0: the dungeon tracker and quest sharing were removed (Dungeon Journal does both): their saved data goes
  c.runs, c.runBest = nil, nil
  for _, k in ipairs({ "instanceEntries", "questSharePos", "runTracker", "runTrackerPerRow", "runTrackerPos",
    "runTrackerQuests", "runTrackerScale", "runTrackerShare" }) do UntamedDB[k] = nil end
  if UntamedDB.framePos then UntamedDB.framePos.UntamedRunTracker, UntamedDB.framePos.UntamedQuestShare = nil, nil end
  ns.db, ns.cdb = UntamedDB, UntamedCharDB
end

-- Merge beasts you tamed yourself (recorded by this addon) into the data.
local function MergeObserved()
  for npcId, o in pairs(ns.db.observed[ns.FLAVOR]) do
    local b = ns.Beasts[npcId]
    if not b then
      b = { o.name or ("Beast " .. npcId), o.level or 1, o.level or 1, o.family or "?", false, {}, {}, false, false, false }
      ns.Beasts[npcId] = b
    end
    if o.family and o.family ~= "" then b[4] = o.family end
    local have = {}
    for i = 1, #b[6], 2 do have[b[6][i] .. "#" .. b[6][i + 1]] = true end
    for ability, rank in pairs(o.spells or {}) do
      if ns.AbilityFamilies[ability] and not have[ability .. "#" .. rank] then
        table.insert(b[6], ability); table.insert(b[6], rank)
      end
    end
    if o.map and o.x and not b[7][o.map] then b[7][o.map] = { o.x, o.y } end
  end
end

---------------------------------------------------------------------------
-- Lookups
---------------------------------------------------------------------------
function ns.RankLevel(ability, rank)
  local c = ns.cdb and ns.cdb.levels[ability]
  if c and c[rank] then return c[rank], true end
  local t = ns.RankLevels[ability]
  if t and t[rank] then return t[rank], false end
  local list = ns.Teach[ability] and ns.Teach[ability][rank]
  if list and list[1] then return ns.Beasts[list[1]][2], false end
end

function ns.RankCost(ability, rank)
  local c = ns.cdb and ns.cdb.tp[ability]
  if c and c[rank] then return c[rank], true end
  local t = ns.RankTP[ability]
  if t and t[rank] then return t[rank], false end
end

-- Do you know this spell? The newer function first (the old ones are on their way out), then
-- the old ones. nil when the game has none of them (callers decide what that means).
function ns.SpellKnown(spellID)
  if not spellID then return nil end
  local asked
  for _, f in ipairs({ C_SpellBook and C_SpellBook.IsSpellKnown, C_SpellBook and C_SpellBook.IsSpellInSpellBook, IsPlayerSpell, IsSpellKnown }) do
    if f then
      local ok, v = pcall(f, spellID)
      if ok and v ~= nil and not ns.IsSecret(v) then
        asked = true
        if v then return true end
      end
    end
  end
  if asked then return false end
  return nil
end

function ns.HunterKnows(ability, rank)
  local k = ns.cdb and ns.cdb.known[ability]
  return k and k[rank] or false
end

function ns.LevelText(b)
  local s = (b[2] == b[3]) and tostring(b[2]) or (b[2] .. "-" .. b[3])
  if b[5] then s = s .. " " .. b[5] end
  return s
end

function ns.TeachesText(b)
  local parts = {}
  for i = 1, #b[6], 2 do parts[#parts + 1] = (ns.AbilityLabel and ns.AbilityLabel(b[6][i]) or b[6][i]) .. " " .. b[6][i + 1] end
  return table.concat(parts, ", ")
end

local function ParseRank(sub)
  if not sub or ns.IsSecret(sub) then return nil end
  return tonumber(sub:match("(%d+)"))
end

local function GetPetSpellName(i)
  if C_SpellBook and C_SpellBook.GetSpellBookItemName and Enum and Enum.SpellBookSpellBank then
    return C_SpellBook.GetSpellBookItemName(i, Enum.SpellBookSpellBank.Pet)
  elseif GetSpellBookItemName then
    return GetSpellBookItemName(i, BOOKTYPE_PET or "pet")
  elseif GetSpellName then
    return GetSpellName(i, BOOKTYPE_PET or "pet")
  end
end

function ns.PetTrainingPoints()
  local total, used
  if C_PetInfo and C_PetInfo.GetPetTrainingPoints then total, used = C_PetInfo.GetPetTrainingPoints()
  elseif GetPetTrainingPoints then total, used = GetPetTrainingPoints() end
  if total then return total - (used or 0), total end
end

-- Returns { name, family, level, known = { [ability] = highestRank } } or nil
function ns.ScanPet()
  if not UnitExists("pet") then return nil end
  local family = ns.ToEnglish(UnitCreatureFamily("pet"))
  if not family then return nil end
  if family == "Owl" then family = "Bird of Prey" end
  local info = { name = UnitName("pet"), family = family, level = UnitLevel("pet"), known = {} }
  -- how many spells the pet's spellbook page has (Forever: C_SpellBook; older clients: the global)
  local num
  if C_SpellBook and C_SpellBook.HasPetSpells then
    local ok, n = pcall(C_SpellBook.HasPetSpells)
    if ok and n and not ns.IsSecret(n) then num = n end
  end
  if not num and HasPetSpells then num = HasPetSpells() end
  local waiting
  for i = 1, (tonumber(num) or 0) do
    local ok, name, sub = pcall(GetPetSpellName, i)
    if ok and name and not ns.IsSecret(name) then
      -- "Rank 5" arrives a moment after the name the first time: ask the spell itself, and
      -- if it still isn't there, look again shortly
      if (not sub or sub == "") and C_SpellBook and C_SpellBook.GetSpellBookItemInfo and C_Spell and C_Spell.GetSpellSubtext then
        local okI, item = pcall(C_SpellBook.GetSpellBookItemInfo, i, Enum.SpellBookSpellBank.Pet)
        local id = okI and item and (item.actionID or item.spellID)
        if id and not ns.IsSecret(id) then
          local okS, text = pcall(C_Spell.GetSpellSubtext, id)
          if okS and text and not ns.IsSecret(text) and text ~= "" then sub = text
          elseif C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, id); waiting = true end
        end
      end
      name = ns.ToEnglish(name)
      local r = ParseRank(sub) or 1
      if r > (info.known[name] or 0) then info.known[name] = r end
    end
  end
  if waiting and not ns.petRescan and (ns.petRescans or 0) < 4 then
    ns.petRescan = true
    ns.petRescans = (ns.petRescans or 0) + 1
    C_Timer.After(1.5, function() ns.petRescan = nil; if ns.Refresh then ns.Refresh() end end)
  end
  info.tpFree = ns.PetTrainingPoints()
  return info
end

---------------------------------------------------------------------------
-- Reading Beast Training (the pet trainer window)
---------------------------------------------------------------------------
-- Rank from the subtext; an ability with a single rank has no rank text. Returns nil if unsure.
local function RankOf(name, sub)
  local r = ParseRank(sub)
  if r then return r end
  if (ns.MaxRank and ns.MaxRank[name] or 1) <= 1 then return 1 end
end

-- Beast Training shows the training points to go from your pet's current rank to this one,
-- so the full cost is that plus what the pet's current rank cost.
local function FullCost(name, r, tp, petRanks)
  local cur = petRanks and petRanks[name] or 0
  if cur >= r then return nil end
  if cur == 0 then return tp end
  local base = ns.RankCost(name, cur)
  return base and (tp + base) or nil
end

local function Record(name, sub, reqLevel, tp, petRanks)
  if not name or ns.IsSecret(name) then return false end
  name = ns.ToEnglish(name)
  local r = RankOf(name, sub)
  if not r then return false end
  ns.cdb.known[name] = ns.cdb.known[name] or {}
  ns.cdb.known[name][r] = true
  if reqLevel and reqLevel > 0 then
    ns.cdb.levels[name] = ns.cdb.levels[name] or {}
    ns.cdb.levels[name][r] = reqLevel
  end
  local full = tp and tp > 0 and FullCost(name, r, tp, petRanks)
  if full then
    ns.cdb.tp[name] = ns.cdb.tp[name] or {}
    ns.cdb.tp[name][r] = full
  end
  return true
end

local function PetRanks()
  local ok, info = pcall(ns.ScanPet)
  return ok and info and info.known or nil
end

-- Hunter trainer: save what each spell rank costs, so the Spells page can show real costs for
-- WoW Forever's new spells (and Claude can fold them into the data). Keyed "English name|rank".
function ns.ScanHunterTrainer()
  if not (GetNumTrainerServices and GetTrainerServiceInfo and GetTrainerServiceCost) then return end
  local _, class = UnitClass("player")
  if class ~= "HUNTER" then return end
  local seen = ns.db.trainerCosts or {}
  ns.db.trainerCosts = seen
  -- What the trainer window handed us, so a scan that finds nothing can be explained.
  local diag = { t = time and time() or 0, npc = UnitExists("npc") and true or false, count = GetNumTrainerServices() or 0,
                 type = C_Trainer and C_Trainer.GetTrainerType and C_Trainer.GetTrainerType() or "?", sample = {} }
  if GetTrainerServiceTypeFilter then
    diag.filters = (GetTrainerServiceTypeFilter("available") and "A" or "") .. (GetTrainerServiceTypeFilter("unavailable") and "U" or "")
                   .. (GetTrainerServiceTypeFilter("used") and "K" or "")
  end
  local n = 0
  for i = 1, diag.count do
    local name, serviceType, _, reqLevel, sub = GetTrainerServiceInfo(i)
    if #diag.sample < 8 then diag.sample[#diag.sample + 1] = tostring(name) .. "/" .. tostring(serviceType) .. "/" .. tostring(sub) end
    if name and serviceType ~= "header" and not ns.IsSecret(name) then
      local cost = GetTrainerServiceCost(i)
      if cost and not ns.IsSecret(cost) then
        local r = (sub and not ns.IsSecret(sub)) and tonumber(sub:match("(%d+)")) or 0
        seen[name .. "|" .. r] = { (reqLevel and not ns.IsSecret(reqLevel)) and reqLevel or 0, cost }
        n = n + 1
      end
    end
  end
  diag.saved = n
  ns.db.trainerScan = diag
  if n > 0 and ns.ApplyTrainerCosts then ns.ApplyTrainerCosts() end
end

-- Fill unknown (-1) costs in the spell list from what the trainer showed. A trainer whose city you're
-- Honored with takes 10% off, so a price seen there never lowers the list's full price; only a higher
-- one (a change in the game) or an unknown one is taken.
function ns.ApplyTrainerCosts()
  local seen = ns.db and ns.db.trainerCosts
  if not seen or not ns.TrainerSpells then return end
  for _, e in ipairs(ns.TrainerSpells) do
    local v = seen[e[4] .. "|" .. e[5]]
    if v and v[2] and (e[3] < 0 or v[2] > e[3]) then e[3] = v[2]; if v[1] and v[1] > 0 then e[1] = v[1] end end
  end
end

function ns.ScanPetTrainer()
  if not (C_Trainer and C_Trainer.GetTrainerType and Enum and Enum.TrainerType and Enum.TrainerType.Pet) then return end
  if C_Trainer.GetTrainerType() ~= Enum.TrainerType.Pet then return end
  -- Beast Training opened from the spellbook has no NPC; a pet trainer NPC sells passives instead.
  local fromNpc = UnitExists("npc")
  local count, petRanks = 0, PetRanks()
  for i = 1, (GetNumTrainerServices and GetNumTrainerServices() or 0) do
    local name, serviceType, _, reqLevel, sub = GetTrainerServiceInfo(i)
    if name and serviceType ~= "header" then
      local tp = GetTrainerServiceCost and GetTrainerServiceCost(i)
      if fromNpc then
        local r = name and not ns.IsSecret(name) and RankOf(ns.ToEnglish(name), sub)
        if r and reqLevel and reqLevel > 0 then
          name = ns.ToEnglish(name)
          ns.cdb.levels[name] = ns.cdb.levels[name] or {}; ns.cdb.levels[name][r] = reqLevel
        end
      elseif Record(name, sub, reqLevel, tp, petRanks) then
        count = count + 1
      end
    end
  end
  if count > 0 then ns.cdb.scanned = true end
  ns.Refresh()
end

---------------------------------------------------------------------------
-- Planning
---------------------------------------------------------------------------
-- Returns list of { ability, current, ranks = { {rank, level, levelExact, tooHigh, known, beasts} } }
function ns.Plan(family, petLevel, knownRanks)
  local out = {}
  knownRanks = knownRanks or {}
  for _, ability in ipairs(ns.AbilityOrder) do
    local fams = ns.AbilityFamilies[ability]
    if fams and fams[family] then
      local cur = knownRanks[ability] or 0
      local entry = { ability = ability, current = cur, ranks = {} }
      -- the best rank you already know that this pet can use now: lower ranks you don't know
      -- aren't worth taming for (you'd teach the higher one), so they're left out
      local bestUsable = 0
      for r = (ns.MaxRank[ability] or 0), cur + 1, -1 do
        if ns.HunterKnows(ability, r) then
          local lvl = ns.RankLevel(ability, r)
          if not (petLevel and lvl and lvl > petLevel) then bestUsable = r break end
        end
      end
      for r = cur + 1, (ns.MaxRank[ability] or 0) do
        local lvl, exact = ns.RankLevel(ability, r)
        local tooHigh = petLevel and lvl and lvl > petLevel
        local covered = r < bestUsable and not ns.HunterKnows(ability, r)
        if not covered and not (tooHigh and ns.db.hideTooHigh) then
          table.insert(entry.ranks, {
            rank = r, level = lvl, levelExact = exact, tooHigh = tooHigh,
            known = ns.HunterKnows(ability, r),
            beasts = (ns.Teach[ability] and ns.Teach[ability][r]) or {},
          })
        end
      end
      table.insert(out, entry)
    end
  end
  return out
end

ns.state = { mode = "pet" }  -- mode = "pet" | "manual" | "stable"

function ns.Target()
  local s = ns.state
  if s.mode == "manual" and s.family then
    return { family = s.family, level = UnitLevel("player"), known = {}, manual = true }
  end
  if s.mode == "stable" and s.key and ns.cdb.pets and ns.cdb.pets[s.key] then
    local p = ns.cdb.pets[s.key]
    local cur = UnitExists("pet") and ns.PetKey(UnitName("pet"), ns.ToEnglish(UnitCreatureFamily("pet")))
    if cur ~= s.key then
      return { name = p.name, family = p.family, level = p.level, known = p.known or {}, stabled = true }
    end
  end
  return ns.ScanPet()
end

function ns.PetKey(name, family) return (name or "?") .. "|" .. (family or "?") end

-- Every beast that teaches something the current pet still needs and you don't know: [npcId] = { "Bite 3", ... }
function ns.NeededSet()
  local t = ns.Target()
  if not t then return nil end
  local need = {}
  for _, e in ipairs(ns.Plan(t.family, t.level, t.known)) do
    for _, r in ipairs(e.ranks) do
      if not r.known then
        for _, npcId in ipairs(r.beasts) do
          need[npcId] = need[npcId] or {}
          table.insert(need[npcId], e.ability .. " " .. r.rank)
        end
      end
    end
  end
  return need
end

---------------------------------------------------------------------------
-- Zone alerts
---------------------------------------------------------------------------
local lastAlert = {}
function ns.ZoneAlert(force)
  if not ns.db.zoneAlerts and not force then return end
  local t = ns.Target()
  if not t then
    if force then ns.Print(L["No pet out. Summon your pet or pick a family with /untamed."]) end
    return
  end
  local mapID = C_Map.GetBestMapForUnit("player")
  if not mapID then return end
  local playerLevel = UnitLevel("player")
  local found, seen = {}, {}
  for _, e in ipairs(ns.Plan(t.family, t.level, t.known)) do
    for _, r in ipairs(e.ranks) do
      if not r.known then
        for _, npcId in ipairs(r.beasts) do
          local b = ns.Beasts[npcId]
          if b[7][mapID] and b[2] <= playerLevel then
            local key = e.ability .. r.rank
            if not seen[key] then
              seen[key] = true
              table.insert(found, string.format("%s %d (%s %s)", e.ability, r.rank, b[1], ns.LevelText(b)))
            end
            break
          end
        end
      end
    end
  end
  local sig = mapID .. ":" .. t.family .. ":" .. #found
  if not force and lastAlert[mapID] == sig then return end
  lastAlert[mapID] = sig
  if #found == 0 then
    if force then ns.Print(L["Nothing new for your "] .. t.family .. " to learn from beasts in this zone.") end
    return
  end
  local shown = {}
  for i = 1, math.min(4, #found) do shown[i] = found[i] end
  local more = #found > 4 and string.format(" and %d more", #found - 4) or ""
  ns.Print(L["New pet skills in this zone: "] .. table.concat(shown, ", ") .. more .. ". Type /untamed to see them.")
end

---------------------------------------------------------------------------
-- Tame recorder: after you tame a beast, record what it actually knows.
---------------------------------------------------------------------------
local pendingTame
local TAME_BEAST = 1515

local function RecordTamedPet()
  local p = pendingTame
  pendingTame = nil
  if not p or not UnitExists("pet") then return end
  local info = ns.ScanPet()
  if not info then return end
  local spells = {}
  for ability, rank in pairs(info.known) do
    if ns.AbilityFamilies[ability] then spells[ability] = rank end
  end
  local obs = ns.db.observed[ns.FLAVOR]
  obs[p.npcId] = { name = p.name, level = p.level, family = info.family, spells = spells, map = p.map, x = p.x, y = p.y }
  MergeObserved()
  ns.BuildIndex()
  local list = {}
  for a, r in pairs(spells) do list[#list + 1] = a .. " " .. r end
  if #list > 0 then ns.Print(L["Recorded "] .. p.name .. ": " .. table.concat(list, ", ") .. ".") end
  ns.Refresh()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.callbacks = {}
function ns.On(event, fn) ns.callbacks[event] = ns.callbacks[event] or {}; table.insert(ns.callbacks[event], fn) end
function ns.Fire(event, ...) for _, fn in ipairs(ns.callbacks[event] or {}) do fn(...) end end

function ns.Refresh()
  ns.Fire("REFRESH")
end

local learnPatterns = {}
local function AddLearnPattern(fmt)
  if fmt then learnPatterns[#learnPatterns + 1] = "^" .. fmt:gsub("%.", "%%."):gsub("%%s", "(.+)") .. "$" end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self, event, arg1, arg2, arg3, arg4)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    InitDB()
    if ns.ApplyTheme then ns.ApplyTheme() end      -- the look, before any window is built
    MergeObserved()
    ns.BuildIndex()
  elseif event == "PLAYER_LOGIN" then
    AddLearnPattern(ERR_LEARN_SPELL_S)
    AddLearnPattern(ERR_LEARN_ABILITY_S)
    for _, e in ipairs({ "UNIT_PET", "PET_BAR_UPDATE", "SPELLS_CHANGED", "UNIT_LEVEL", "ZONE_CHANGED_NEW_AREA",
      "PLAYER_ENTERING_WORLD", "CHAT_MSG_SYSTEM", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START",
      "UNIT_HAPPINESS", "UNIT_PET_TRAINING_POINTS", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED" }) do
      pcall(self.RegisterEvent, self, e)
    end
    pcall(self.RegisterEvent, self, "TRAINER_SHOW")
    pcall(self.RegisterEvent, self, "TRAINER_UPDATE")
    if ns.ApplyTrainerCosts then pcall(ns.ApplyTrainerCosts) end
    ns.Fire("LOGIN")
  elseif event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then
    ns.ScanPetTrainer()
    if not (C_Trainer and C_Trainer.GetTrainerType and Enum and Enum.TrainerType
            and C_Trainer.GetTrainerType() == Enum.TrainerType.Pet) then
      pcall(ns.ScanHunterTrainer)
    end
  elseif event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
    C_Timer.After(3, function() ns.ZoneAlert(false) end)
  elseif event == "UNIT_SPELLCAST_START" then
    -- arg1 unit, arg2 castGUID, arg3 spellID
    if arg1 == "player" and arg3 == TAME_BEAST then
      local guid = UnitGUID("target")
      local npcId = ns.NpcIdFromGUID(guid)
      if npcId then
        local mapID = C_Map.GetBestMapForUnit("player")
        local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
        pendingTame = { npcId = npcId, name = UnitName("target"), level = UnitLevel("target"), map = mapID,
          x = pos and math.floor(pos.x * 1000) / 10, y = pos and math.floor(pos.y * 1000) / 10 }
      end
    end
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    if arg1 == "player" and arg3 == TAME_BEAST and pendingTame then
      C_Timer.After(2, RecordTamedPet)
    end
  elseif event == "CHAT_MSG_SYSTEM" then
    if ns.IsSecret(arg1) then return end
    for _, pat in ipairs(learnPatterns) do
      local what = arg1 and arg1:match(pat)
      if what then
        local name, r = what:match("^(.-) %(.-(%d+)%)$")
        if not name then name, r = what, 1 end
        name = ns.ToEnglish(name)
        if name and ns.AbilityFamilies[name] then
          ns.cdb.known[name] = ns.cdb.known[name] or {}
          ns.cdb.known[name][tonumber(r)] = true
          ns.Fire("LEARNED", name, tonumber(r))
          ns.Refresh()
        end
      end
    end
  elseif event == "UNIT_LEVEL" then
    if arg1 == "pet" then ns.Refresh() end
  elseif event == "UNIT_HAPPINESS" or event == "BAG_UPDATE_DELAYED" or event == "PLAYER_REGEN_ENABLED" then
    ns.Fire(event, arg1)
  else
    if event == "UNIT_PET" and arg1 ~= "player" then return end
    if ns.refreshPending then return end
    ns.refreshPending = true
    C_Timer.After(0.5, function() ns.refreshPending = false; ns.Refresh() end)
  end
end)

-- /rl reloads the interface (if another addon has /rl too, either one does the same)
SLASH_UNTAMEDRELOAD1 = "/rl"
SlashCmdList.UNTAMEDRELOAD = function() ReloadUI() end

SLASH_UNTAMED1 = "/untamed"
SLASH_UNTAMED2 = "/ut"
SlashCmdList.UNTAMED = function(msg)
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  local searchText = msg:match("^search%s+(.+)$") or msg:match("^s%s+(.+)$")
  if searchText then
    ns.SearchFor(searchText)
  elseif msg == "recorded" then
    local v, d, n, x = ns.RecordedCounts()
    ns.Print(string.format(L["Recorded so far: %d vendors (%d items) and %d loot sources. It stays on your computer and fills gaps in your own lists and map."], v, n, d))
    if x then
      ns.Print(string.format(L["Also: %d beasts and %d rares you've seen, %d things marked on your minimap, %d library books."], x.beasts, x.rares, x.marks, x.books))
    end
  elseif msg == "books scan" then
    if ns.BooksScanCompleted then ns.BooksScanCompleted(true) end
  elseif msg == "books" then
    if ns.UI_Show then ns.UI_Show("books") end
  elseif msg == "book" then
    if ns.BookArrow then ns.BookArrow() end
  elseif msg == "librarian" then
    if ns.LibrarianArrow then ns.LibrarianArrow() end
  elseif msg == "tamedfrom" or msg:match("^tamedfrom ") then
    if ns.PetSetOrigin then ns.PetSetOrigin(msg:match("^tamedfrom%s+(.+)$")) end
  elseif msg == "pad" or msg:match("^pad ") then
    if ns.PadCommand then ns.PadCommand(msg:match("^pad%s+(.+)$")) end
  elseif msg == "window reset" or msg == "window" or msg == "resetwindow" then
    if ns.UI_ResetWindow then ns.UI_ResetWindow() end
  elseif msg == "worn" then
    if ns.GearWornReport then ns.GearWornReport() end
  elseif msg == "advice" then
    if ns.QuestAdviceCommand then ns.QuestAdviceCommand() end
  elseif msg == "bags" or msg:match("^bags ") then
    if ns.BagMarksCommand then ns.BagMarksCommand(msg:match("^bags%s+(.+)$")) end
  elseif msg == "mem" or msg == "memory" then
    if ns.MemoryReport then ns.MemoryReport() end
  elseif msg == "doctor" then
    if ns.Doctor then ns.Doctor() end
  elseif msg == "scan" then
    if ns.ScanReport then ns.ScanReport() end
  elseif msg == "chests" or msg:match("^chests ") then
    if ns.ChestCommand then ns.ChestCommand(msg:match("^chests%s*(.*)$")) end
  elseif msg == "zone" then
    ns.ZoneAlert(true)
  elseif msg == "alerts" then
    ns.db.zoneAlerts = not ns.db.zoneAlerts
    ns.Print(L["Zone alerts "] .. (ns.db.zoneAlerts and "on." or "off."))
    ns.Refresh()
  elseif msg == "clear" then
    if ns.Pins_Clear then ns.Pins_Clear() end
    if ns.Arrow_Clear then ns.Arrow_Clear() end
  elseif msg == "minimap" then
    ns.db.showMinimap = not ns.db.showMinimap
    ns.Fire("MINIMAP_TOGGLE")
  elseif msg == "ammo" then
    ns.NavigateService("A", L["Ammo vendor"])
  elseif msg == "trainer" then
    ns.NavigateService("T", L["Hunter trainer"])
  elseif msg == "pettrainer" then
    ns.NavigateService("P", L["Pet trainer"])
  elseif msg == "stable" then
    ns.NavigateService("S", L["Stable master"])
  elseif msg == "want" or msg:match("^want ") then
    if ns.WishBeast_ByName then ns.WishBeast_ByName(msg:match("^want%s*(.*)$")) end
  elseif msg == "wishlist" then
    if ns.UI_Show then ns.UI_Show("wishlist") end
  elseif msg == "rare" then
    ns.NavigateLastRare()
  elseif msg == "next" then
    ns.Route_Next()
  elseif msg == "spot" then
    ns.Arrow_NextSpot()
  elseif msg == "talents debug" then
    if ns.TalentDebug then ns.TalentDebug() end
  elseif msg == "hud" or msg:match("^hud ") then
    if ns.HUDCommand then ns.HUDCommand(msg:match("^hud%s*(.*)$")) end
  elseif msg == "range" or msg:match("^range ") then
    if ns.RangeCommand then ns.RangeCommand(msg:match("^range%s*(.*)$")) end
  elseif msg == "move" or msg:match("^move ") then
    if ns.MoveCommand then ns.MoveCommand(msg:match("^move%s*(.*)$")) end
  elseif msg == "marker" then
    if ns.MarkerCommand then ns.MarkerCommand() end
  elseif msg == "record" or msg:match("^record ") then
    if ns.RecordCommand then ns.RecordCommand(msg:match("^record%s*(.*)$")) end
  elseif msg == "gearcheck" then
    if ns.GearCheckCommand then ns.GearCheckCommand() end
  elseif msg == "rxp" then
    if ns.FollowRXPCommand then ns.FollowRXPCommand() end
  elseif msg == "dmg" or msg:match("^dmg ") then
    if ns.MeterCommand then ns.MeterCommand(msg:match("^dmg%s*(.*)$")) end
  elseif msg == "meter" or msg:match("^meter ") then
    if ns.PetMeterCommand then ns.PetMeterCommand(msg:match("^meter%s*(.*)$")) end
  elseif msg == "dmap" or msg:match("^dmap ") then
    if ns.DungeonMapCommand then ns.DungeonMapCommand(msg:match("^dmap%s*(.*)$")) end
  elseif msg == "gearscan" then
    -- (scores every weapon and armor piece the shipped list lacks: Hunter/GearLive.lua)
    if ns.GearLearnStart then ns.GearLearnStart(true) end
    local done, left = ns.GearLearnStatus and ns.GearLearnStatus()
    ns.Print(string.format(L["Gear scored so far: %d more items; %d still to look at (a few a second)."], done or 0, left or 0))
  elseif msg:match("^tour%f[%s%z]") then
    if ns.TourCommand then ns.TourCommand(msg:match("^tour%s*(.*)$")) end
  elseif msg:match("^routes?%f[%s%z]") then
    if ns.RouteCommand then ns.RouteCommand(msg:match("^routes?%s*(.*)$")) end
  elseif msg == "vista" or msg == "graphics" then
    if ns.VistaToggle then ns.VistaToggle() end
  elseif msg == "rolls" then
    if ns.RollWindowToggle then ns.RollWindowToggle() end
  elseif msg == "kit" then
    -- the Kit (Kit/, OneForAll inside Untamed): its window, or why it is idle
    local K = ns.Kit
    if K and K.ToggleUI then K:ToggleUI()
    elseif ns.KitIdleFor then ns.Print(string.format(L["The Kit is off while %s is enabled: turn %s off in the AddOns list and reload, and the Kit takes over with its settings."], ns.KitIdleFor, ns.KitIdleFor))
    else ns.Print(L["The Kit did not load."]) end
  elseif msg == "loot" or msg:match("^loot ") then
    if ns.LootCommand then ns.LootCommand(msg:match("^loot%s*(.*)$")) end
  elseif msg == "plan" or msg == "browse" or msg == "care" or msg == "settings" or msg == "builds" or msg == "search"
    or msg == "supplies" or msg == "spells" or msg == "talents" or msg == "gear" or msg == "quests" then
    if ns.UI_Show then ns.UI_Show(msg) end
  elseif msg == "help" then
    ns.Print(L["/ut  open Untamed   |  /ut settings  every switch, with what it does"])
    ns.Print(L["/ut s <name>  find any item, NPC or beast and where to get it"])
    ns.Print(L["/ut zone  what your pet can learn in this zone"])
    ns.Print(L["/ut want <beast>  put a beast on your wishlist (again to take it off)"])
    ns.Print(L["/ut book  arrow to the nearest library book you need"])
    ns.Print(L["/ut clear  clear the arrow and the map focus"])
    ns.Print(L["/ut hud move  drag the display under your character"])
    ns.Print(L["/ut meter  your pet's share of your damage (new = new session, move, lock, size 120, reset, off, on)"])
    ns.Print(L["/ut rxp  the arrow follows RestedXP's destination, or stops"])
    ns.Print(L["/ut dmg  the damage meter (history, pvp, taken, heal, group, total, last, compact, reset world|dungeon|all)"])
    ns.Print(L["/ut kit  the Kit window (OneForAll's armory, professions, books and extras; also /ofa)"])
    ns.Print(L["/ut window reset  the window back to its starting size and place"])
    ns.Print(L["/ut help all  every command"])
    ns.Print(L["Something wrong or missing? Tell us in the CurseForge comments or at github.com/cosmodrolo/untamed/issues"])
  elseif msg == "help all" then
    ns.Print(L["/untamed worn  every item you wear with its score and rank"])
    ns.Print(L["/untamed advice  what the quest reward box saw lately, and which addon took a reward for you"])
    ns.Print(L["/untamed bags  marks on bag items (arrows, locks, coins)   |  /untamed bags arrows, locks, coins  switch one"])
    ns.Print(L["/untamed  open the window   |  /untamed plan, browse, care, settings  open a tab"])
    ns.Print(L["/untamed search <text>  (or /ut s <text>)  find any item, NPC or beast and where to get it"])
    ns.Print(L["/untamed zone  what your pet can learn in this zone   |  /untamed next  skip to the next route stop"])
    ns.Print(L["/untamed ammo, trainer, pettrainer, stable  arrow to the nearest one   |  /untamed rare  arrow to the last rare seen"])
    ns.Print(L["/untamed clear  clear map focus and the navigation arrow   |  /untamed spot  arrow to the next spawn spot"])
    ns.Print(L["/untamed alerts  toggle zone alerts   |  /untamed minimap  toggle the minimap button"])
    ns.Print(L["/untamed loot  the dungeon loot card (move, lock, size 80, reset, stay, need, off, on)"])
    ns.Print(L["/untamed hud  the hunter display under your character (move, lock, reset, scale 1.2, off, on)"])
    ns.Print(L["/untamed books  library books   |  /untamed book  arrow to the nearest one you need   |  /untamed librarian  arrow to yours"])
    ns.Print(L["/untamed chests  chest spots on the map (on, off, minimap)   |  /untamed scan  what the game marks on your minimap"])
    ns.Print(L["/untamed recorded  what Untamed has noted as you play"])
    ns.Print(L["/untamed doctor  self-check: what the game answers for each part of Untamed"])
    ns.Print(L["/untamed talents debug  what the talent window reports, for bug reports"])
    ns.Print(L["/untamed mem  how much memory Untamed is using"])
    ns.Print(L["/untamed pad on | off  the controller in Untamed's window"])
    ns.Print(L["/untamed tamedfrom <beast>  which beast the pet that's out was tamed from"])
    ns.Print(L["/untamed range  the range meter (off, on, alerts, always)"])
    ns.Print(L["/untamed want <beast name>  put a beast on your wishlist (again to take it off)   |  /untamed wishlist  open it"])
    ns.Print(L["/untamed move  move Untamed's windows (blue boxes; again to lock them)"])
    ns.Print(L["/untamed record  the walk recorder (on = everywhere, off, clear)"])
    ns.Print(L["/untamed marker  what Untamed sees of the map marker"])
    ns.Print(L["/untamed gearcheck  note your worn and bag gear for a scoring check"])
    ns.Print(L["/untamed tour  a screenshot of every page (stop to end it)"])
  elseif msg == "" then
    if ns.UI_Toggle then ns.UI_Toggle() end
  else
    ns.Print(string.format(L["Untamed doesn't know \"%s\". Type /ut help for the commands."], msg))
  end
end
