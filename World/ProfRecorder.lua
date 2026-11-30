local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- Professions: what the game itself says, written down as you play.
--  * When you open a profession, every recipe is read from the game: whether you know it, the colour it has
--    for you right now (orange, yellow, green, grey), what it makes and what it takes.
--  * When you talk to a profession trainer, what that trainer offers is read: each rank and recipe, the skill
--    and level it needs, and its price.
-- So the Professions page (the Untamed_Professions module) shows this game's own numbers, not another game
-- version's. Nothing is changed in Blizzard's windows: these are reads after the game's own events.
---------------------------------------------------------------------------

-- the professions, by their skill line (the same numbers in every version of the game)
ns.PROFESSIONS = {
  { id = 171, key = "Alchemy", words = { "Alchemist", "Alchemy" } },
  { id = 164, key = "Blacksmithing", words = { "Blacksmith", "Blacksmithing" } },
  { id = 333, key = "Enchanting", words = { "Enchanter", "Enchanting" } },
  { id = 202, key = "Engineering", words = { "Engineer", "Engineering" } },
  { id = 182, key = "Herbalism", words = { "Herbalist", "Herbalism" }, gather = true },
  { id = 165, key = "Leatherworking", words = { "Leatherworker", "Leatherworking" } },
  { id = 186, key = "Mining", words = { "Miner", "Mining" } },
  { id = 393, key = "Skinning", words = { "Skinner", "Skinning" }, gather = true },
  { id = 197, key = "Tailoring", words = { "Tailor", "Tailoring" } },
  { id = 185, key = "Cooking", words = { "Cook", "Cooking" } },
  { id = 129, key = "First Aid", words = { "Physician", "First Aid", "Trauma Surgeon" } },
  { id = 356, key = "Fishing", words = { "Fisherman", "Fishing" }, gather = true },
}
local BY_ID = {}
for _, p in ipairs(ns.PROFESSIONS) do BY_ID[p.id] = p end
ns.ProfessionByID = BY_ID

local function Plain(v) if v == nil or ns.IsSecret(v) then return nil end return v end

-- your skill in a profession right now: rank, cap, name (nil when you don't have it)
function ns.ProfessionSkill(id)
  if not (C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID) then return nil end
  local ok, a = pcall(C_SkillInfo.GetSkillLineInfoByID, id)
  if not ok or type(a) ~= "table" then return nil end
  local rank, max = Plain(a.rank), Plain(a.maxRank)
  if not rank or not max or max <= 0 then return nil end
  return rank, max, Plain(a.name)
end

local function Store()
  ns.cdb.prof = ns.cdb.prof or {}
  return ns.cdb.prof
end

---------------------------------------------------------------------------
-- recipes, when a profession is open
---------------------------------------------------------------------------
local scanning
local function ScanRecipes()
  local T = C_TradeSkillUI
  if scanning or not T or not T.GetRecipeInfo then return end
  if T.IsTradeSkillReady and not T.IsTradeSkillReady() then return end
  -- someone else's profession (a link, a guild member's, an NPC's): not yours to write down
  if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
    or (T.IsNPCCrafting and T.IsNPCCrafting()) or (T.IsRuneforging and T.IsRuneforging()) then return end
  local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
  local id = type(base) == "table" and Plain(base.professionID)
  if not id or not BY_ID[id] then return end
  local ids = (T.GetAllRecipeIDs and T.GetAllRecipeIDs()) or (T.GetFilteredRecipeIDs and T.GetFilteredRecipeIDs())
  if type(ids) ~= "table" or #ids == 0 then return end
  scanning = true
  local recipes, n = {}, 0
  local co = coroutine.create(function()
    for i, rid in ipairs(ids) do
      if i > 2000 then break end
      local info = T.GetRecipeInfo(rid)
      local name = type(info) == "table" and Plain(info.name)
      if name and not info.isDummyRecipe and not info.isGatheringRecipe and not info.isRecraft then
        local r = { n = name, l = info.learned and 1 or nil, d = Plain(info.relativeDifficulty), u = Plain(info.numSkillUps), i = Plain(info.icon) }
        -- the skill at which it turns grey, as the game has it (the leveling plan trusts this over its own table)
        local grey = Plain(info.maxTrivialLevel)
        if type(grey) == "number" and grey > 0 then r.g = grey end
        local okS, sch = pcall(T.GetRecipeSchematic, rid, false)
        if okS and type(sch) == "table" then
          r.o, r.q = Plain(sch.outputItemID), Plain(sch.quantityMin)
          local mats = {}
          for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
            local first = slot.reagents and slot.reagents[1]
            local item, need = first and Plain(first.itemID), Plain(slot.quantityRequired)
            -- the plain materials (not optional or finishing extras)
            if item and need and need > 0 and (slot.reagentType == nil or slot.reagentType == 1) and slot.required ~= false then
              mats[#mats + 1] = item; mats[#mats + 1] = need
              -- its name while the game has it at hand (some materials never load later, "item 8154")
              if ns.RememberItemName then ns.RememberItemName(item) end
            end
          end
          r.r = mats
        end
        if not r.l and T.GetRecipeSourceText then
          local okT, text = pcall(T.GetRecipeSourceText, rid)
          text = okT and Plain(text)
          if type(text) == "string" and text ~= "" then r.s = text:gsub("|n", " "):sub(1, 160) end
        end
        recipes[rid] = r
        n = n + 1
      end
      if i % 25 == 0 then coroutine.yield() end
    end
  end)
  local function Step()
    local ok, err = coroutine.resume(co)
    if not ok then scanning = nil; ns.profScanError = tostring(err) return end
    if coroutine.status(co) ~= "dead" then C_Timer.After(0, Step) return end
    scanning = nil
    if n == 0 then return end
    local rank, max = ns.ProfessionSkill(id)
    Store()[id] = { name = Plain(base.professionName), skill = rank or Plain(base.skillLevel), max = max or Plain(base.maxSkillLevel),
      at = time(), count = n, recipes = recipes }
    ns.Fire("PROFESSIONS_SCANNED", id)
    if ns.UI_Refresh then ns.UI_Refresh() end
  end
  Step()
end

---------------------------------------------------------------------------
-- what a profession trainer offers, when you talk to one
---------------------------------------------------------------------------
local function ScanTrainer()
  if not (IsTradeskillTrainer and IsTradeskillTrainer()) or not GetNumTrainerServices then return end
  local guid = UnitGUID("npc")
  if not guid or ns.IsSecret(guid) then return end
  local kind, npc = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  npc = tonumber(npc)
  if kind ~= "Creature" or not npc then return end
  local n = GetNumTrainerServices() or 0
  local services, skillName = {}, nil
  for i = 1, math.min(n, 200) do
    local name, state, _, reqLevel, sub = GetTrainerServiceInfo(i)
    name, state = Plain(name), Plain(state)
    if name and state ~= "header" then
      local skill, rank = GetTrainerServiceSkillReq(i)
      skill, rank = Plain(skill), Plain(rank)
      skillName = skillName or skill
      local cost = GetTrainerServiceCost and Plain((GetTrainerServiceCost(i)))
      services[#services + 1] = { n = name, sub = Plain(sub), lvl = Plain(reqLevel), rank = rank, cost = cost, st = state }
    end
  end
  if #services == 0 then return end
  -- which profession: the skill the services ask for, by its name
  local prof
  for _, p in ipairs(ns.PROFESSIONS) do
    local _, _, nm = ns.ProfessionSkill(p.id)
    if nm and nm == skillName then prof = p.id break end
  end
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local x, y
  if map and not ns.IsSecret(map) then
    local pos = C_Map.GetPlayerMapPosition(map, "player")
    if pos then x, y = pos:GetXY() end
    if x and not ns.IsSecret(x) then x, y = math.floor(x * 1000 + 0.5) / 10, math.floor(y * 1000 + 0.5) / 10 else x, y = nil, nil end
  else map = nil end
  ns.cdb.profTrainers = ns.cdb.profTrainers or {}
  ns.cdb.profTrainers[npc] = { name = Plain(UnitName("npc")), prof = prof, skill = skillName, at = time(), map = map, x = x, y = y, services = services }
  ns.Fire("PROFESSIONS_SCANNED", prof)
  if ns.UI_Refresh then ns.UI_Refresh() end
end

local pending
local f = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "NEW_RECIPE_LEARNED", "TRAINER_SHOW", "TRAINER_UPDATE", "SKILL_LINES_CHANGED" }) do
  pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event)
  if not ns.cdb then return end
  if event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then
    C_Timer.After(0.4, function() local ok, err = pcall(ScanTrainer); if not ok then ns.profScanError = tostring(err) end end)
  elseif event == "SKILL_LINES_CHANGED" then
    -- your skill moved: keep the saved number current, and the page with it
    for id, p in pairs(ns.cdb.prof or {}) do
      local rank, max = ns.ProfessionSkill(id)
      if rank then p.skill, p.max = rank, max end
    end
    if ns.UI_Refresh then ns.UI_Refresh() end
  elseif not pending then
    pending = true
    C_Timer.After(0.6, function() pending = nil; local ok, err = pcall(ScanRecipes); if not ok then scanning = nil; ns.profScanError = tostring(err) end end)
  end
end)
