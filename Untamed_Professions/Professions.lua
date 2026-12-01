-- Untamed Professions: the Professions page (Professions tab, since 2.75.0).
-- Everything about your recipes comes from the game itself, read by Untamed when you open a profession or talk to
-- a trainer (World/ProfRecorder.lua): the colour a recipe has for you, what it takes, what a trainer asks.
-- Prices: a vendor's price when vendors sell the material, else Auctionator's last price for it.
-- Trainer places: Untamed's own NPC list, checked against QuestieDB's trainer flag when QuestieDB is loaded.
local ADDON, P = ...
local ns = _G.UntamedNS
if not (ns and ns.ProvidePage and ns.PROFESSIONS) then return end
local L, C = ns.L, ns.C

local DIFF = {
  [0] = { "|cffff8040", L["Orange"], L["always gives a skill point"] },
  [1] = { "|cffffff00", L["Yellow"], L["usually gives a skill point"] },
  [2] = { "|cff40c040", L["Green"], L["sometimes gives a skill point"] },
  [3] = { "|cff808080", L["Grey"], L["no more skill points"] },
}
local RANK_WORDS = { Apprentice = 1, Journeyman = 2, Expert = 3, Artisan = 4, Master = 5, Superior = 3 }

local function Faction() return (UnitFactionGroup("player") == "Horde") and "H" or "A" end

---------------------------------------------------------------------------
-- prices and counts
---------------------------------------------------------------------------
local function ItemName(id) return ns.ItemName(id) end
-- money for a list row: silver is fine print once there's gold, copper once there's silver
local function Coin(c)
  c = c or 0
  if c >= 10000 then c = math.floor(c / 100 + 0.5) * 100 elseif c >= 1000 then c = math.floor(c / 10 + 0.5) * 10 end
  return ns.Money(c)
end
local function Have(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(f, id, true)
  if ok and type(n) == "number" and not ns.IsSecret(n) then return n end
  return 0
end
-- copper for one, and where the number comes from ("vendor", "ah") or nil when there's none
-- First the materials vendors always have (thread, dye, vials, flux: Data/Vendor.lua), then Auctionator's last
-- price, and only then a vendor Untamed knows sells it: that last kind is often a vendor with a few in stock
-- (leather, cloth, ore), no place to buy hundreds.
local function Price(id)
  local always = P.VendorPrices and P.VendorPrices[id]
  if always and always > 0 then return always, "vendor" end
  local A = _G.Auctionator
  local get = A and A.API and A.API.v1 and A.API.v1.GetAuctionPriceByItemID
  if get then
    local ok, v = pcall(get, "Untamed", id)
    if ok and type(v) == "number" and v > 0 then return v, "ah" end
  end
  local db = ns.SearchDB()
  local it = db and db.I[id]
  if it and (it[16] or 0) > 0 then
    local w = ns.ItemWays(id)
    if w.vendor and not w.repVendor then return it[16], "vendor" end
  end
  return nil
end
P.Price = Price

-- what one craft costs: copper for everything, copper for what you still lack, materials without a price
local function Cost(r)
  local total, missing, unknown = 0, 0, 0
  local mats = r.r or {}
  for i = 1, #mats, 2 do
    local id, need = mats[i], mats[i + 1]
    local p = Price(id)
    if p then
      total = total + p * need
      missing = missing + p * math.max(0, need - Have(id))
    else unknown = unknown + 1 end
  end
  return total, missing, unknown
end
local function CanMake(r)
  local mats = r.r or {}
  if #mats == 0 then return false end
  for i = 1, #mats, 2 do if Have(mats[i]) < mats[i + 1] then return false end end
  return true
end

---------------------------------------------------------------------------
-- trainers
---------------------------------------------------------------------------
local trainerCache = {}
local function TitleFits(title, prof)
  if not title or title == "" then return false end
  for _, w in ipairs(prof.words) do
    if title == w or title == w .. " Trainer" then return true, title end
    local rank, rest = title:match("^(%a+) (.+)$")
    if rank and RANK_WORDS[rank] then
      if rest == w or rest == w .. " Trainer" then return true, rank end
      -- "Master Goblin Engineer", "Master Dragonscale Leatherworker"
      local _, last = rest:match("^(%a+) (.+)$")
      if last == w then return true, rank end
    end
  end
  return false
end
local function IsTrainerByQuestie(npc)
  local N = _G.NpcDB
  if not (N and N.npcFlags) then return nil end
  local ok, flags = pcall(N.npcFlags, npc)
  if not ok or type(flags) ~= "number" then return nil end
  local Q = _G.LibQuestieDB
  local bit16 = (Q and Q.Enum and Q.Enum.npcFlags and Q.Enum.npcFlags.TRAINER) or 16
  return math.floor(flags / bit16) % 2 == 1
end
-- { { npc, name, title, map, x, y, checked (QuestieDB agrees), rec (what they offered you) } }
-- A specialty trainer (Dragonscale, Elemental and Tribal Leatherworking, the Armorsmith and Weaponsmith masters,
-- Gnomish and Goblin Engineering) only teaches those who have learned that specialty, which takes a quest.
local function Open(npc)
  local needs = P.TrainerAbilities and P.TrainerAbilities[npc]
  if not needs then return true end
  return (IsPlayerSpell and IsPlayerSpell(needs)) or (IsSpellKnown and IsSpellKnown(needs)) or false
end
P.TrainerOpen = Open

local function Trainers(prof)
  local list = trainerCache[prof.id]
  if not list then
    list = {}
    local db, fac, seen = ns.SearchDB(), Faction(), {}
    for npc, n in pairs(db and db.N or {}) do
      if TitleFits(n[4], prof) and (n[8] == "" or n[8]:find(fac, 1, true)) and (n[10] == nil or n[10] == "") and (n[6] or 0) > 0 then
        local q = IsTrainerByQuestie(npc)
        if q ~= false then
          list[#list + 1] = { npc = npc, name = n[1], title = n[4], map = n[5], x = n[6], y = n[7], checked = q == true }
          seen[npc] = true
        end
      end
    end
    -- trainers you've talked to that the list doesn't know
    for npc, t in pairs(ns.cdb.profTrainers or {}) do
      if t.prof == prof.id and not seen[npc] and t.map and t.x then
        list[#list + 1] = { npc = npc, name = t.name or "?", title = L["Trainer (you've visited)"], map = t.map, x = t.x, y = t.y, checked = true }
      end
    end
    trainerCache[prof.id] = list
  end
  local pc, pe, pn = ns.PlayerWorld()
  for _, t in ipairs(list) do
    local c, e, n = ns.ToWorld(t.map, t.x, t.y)
    t.dist = c and ns.Distance(pc, pe, pn, c, e, n) or nil
    t.rec = ns.cdb.profTrainers and ns.cdb.profTrainers[t.npc]
    t.locked = not Open(t.npc)
  end
  table.sort(list, function(a, b)
    if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
    if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
    return a.name < b.name
  end)
  return list
end
P.Trainers = Trainers
ns.On("PROFESSIONS_SCANNED", function() wipe(trainerCache) end)

---------------------------------------------------------------------------
-- the page
---------------------------------------------------------------------------
local j, list, mats, notes, buttons
local opt = { prof = nil, mode = "plan" }
local sel = {}            -- what the rows stand for: key -> { recipe = r } or { trainer = t } or a plan's step
local MODES = { { "plan", L["Leveling plan"] }, { "shop", L["Shopping list for the plan"] }, { "skill", L["Skill-ups right now"] }, { "known", L["Everything I know"] },
  { "learn", L["Still to learn"] }, { "trainers", L["Trainers"] } }

local function MyProfessions()
  local out = {}
  for _, p in ipairs(ns.PROFESSIONS) do
    if ns.ProfessionSkill(p.id) or (ns.cdb.prof and ns.cdb.prof[p.id]) then out[#out + 1] = p end
  end
  return out
end
local function ProfOptions()
  local o = {}
  local mine = MyProfessions()
  for _, p in ipairs(#mine > 0 and mine or ns.PROFESSIONS) do o[#o + 1] = { p.id, L[p.key] } end
  return o
end
local function Current()
  local p = opt.prof and ns.ProfessionByID[opt.prof]
  if not p then
    local mine = MyProfessions()
    p = mine[1] or ns.PROFESSIONS[1]
    opt.prof = p.id
  end
  return p
end

local function GoTrainer(t)
  if not t then return end
  ns.Arrow_Set(t.map, t.x, t.y, t.name .. " (" .. t.title .. ")")
end
local function Nearest()
  local t = Trainers(Current())[1]
  if t and t.dist then GoTrainer(t) else ns.Print(L["No trainer known on this continent."]) end
end

-- "orange to 214, yellow to 224, green to 234, grey from 235", from the levels in use for this recipe
local function LevelsLine(th)
  if not th then return nil end
  local parts = {}
  if th[2] > 1 then parts[#parts + 1] = DIFF[0][1] .. string.format(L["orange to %d"], th[2] - 1) .. "|r" end
  if th[3] > th[2] then parts[#parts + 1] = DIFF[1][1] .. string.format(L["yellow to %d"], th[3] - 1) .. "|r" end
  if th[4] > th[3] then parts[#parts + 1] = DIFF[2][1] .. string.format(L["green to %d"], th[4] - 1) .. "|r" end
  parts[#parts + 1] = DIFF[3][1] .. string.format(L["grey from %d"], th[4]) .. "|r"
  return table.concat(parts, C.GREY .. ", |r")
end

local function FillRecipe(r, rid, step)
  j.box:Picture(r.i or (r.o and ns.ItemIcon(r.o)) or "Interface\\Icons\\INV_Misc_QuestionMark")
  j.name:SetText(r.n)
  local d = DIFF[r.d or 3]
  j.sub:SetText(r.l and (d[1] .. d[2] .. "|r" .. C.GREY .. ": " .. d[3] .. ((r.u or 1) > 1 and (", " .. string.format(L["%d points at once"], r.u)) or "") .. "|r")
    or (C.RED .. L["You don't know this recipe yet."] .. "|r"))
  local lines = {}
  local m = r.r or {}
  for i = 1, #m, 2 do
    local id, need = m[i], m[i + 1]
    local have = Have(id)
    local p, from = Price(id)
    local icon = ns.ItemIcon(id)
    lines[#lines + 1] = string.format("%s%s%s  %sx%d|r", icon and ("|T" .. icon .. ":16:16|t ") or "", ns.QualityColor(id), ItemName(id) .. "|r", C.WHITE, need)
    lines[#lines + 1] = "      " .. ((have >= need) and (C.GREEN .. string.format(L["you have %d"], have)) or (C.ORANGE .. string.format(L["you have %d, %d short"], have, need - have))) .. "|r"
      .. C.GREY .. "   " .. (p and (ns.Money(p) .. C.GREY .. " " .. L["each"] .. " (" .. (from == "vendor" and L["vendor"] or L["Auction House"]) .. ")   " .. L["all"] .. " " .. ns.Money(p * need))
        or L["no price known"]) .. "|r"
  end
  if #m == 0 then lines[1] = C.GREY .. L["No materials read for this recipe."] .. "|r" end
  local total, missing, unknown = Cost(r)
  lines[#lines + 1] = ""
  lines[#lines + 1] = C.GOLD .. L["One craft:"] .. "|r " .. ns.Money(total) .. (unknown > 0 and (C.GREY .. "  " .. string.format(L["(+ %d without a price)"], unknown) .. "|r") or "")
  if missing > 0 then lines[#lines + 1] = C.GOLD .. L["Still to buy:"] .. "|r " .. ns.Money(missing) end
  mats:SetText(table.concat(lines, "\n"))
  if step then
    -- on the plan: how many, and what that comes to
    local head = { C.GOLD .. string.format(L["Skill %d to %d: craft about %d."], step.from, step.to, step.crafts) .. "|r  "
      .. C.GREY .. L["Materials for all of them:"] .. "|r " .. ns.Money(step.cost) }
    if not step.learned then
      local what
      local pat = step.item and ItemName(step.item) or L["its pattern"]
      if step.how == "bag" then what = string.format(L["Learn it first: use %s from your bags (skill %d)"], pat, step.need)
      elseif step.how == "vendor" then what = string.format(L["Learn it first: buy %s from a vendor (skill %d)"], pat, step.need)
      elseif step.how == "ah" then what = string.format(L["Learn it first: buy %s on the Auction House (skill %d)"], pat, step.need)
      else what = string.format(L["Learn it first: a trainer teaches it at skill %d"], step.need) end
      head[#head + 1] = C.ORANGE .. what .. ((step.fee or 0) > 0 and (", " .. ns.Money(step.fee)) or "") .. ".|r"
    end
    head[#head + 1] = ""
    mats:SetText(table.concat(head, "\n") .. "\n" .. (mats:GetText() or ""))
  end
  local n = {}
  local th = rid and P.Levels and P.Levels(rid, r)
  local lv = LevelsLine(th)
  if lv then n[#n + 1] = L["Skill points: "] .. lv end
  if r.o then n[#n + 1] = L["Makes: "] .. ns.QualityColor(r.o) .. ItemName(r.o) .. "|r" .. ((r.q or 1) > 1 and (" x" .. r.q) or "") end
  if not r.l and r.s then n[#n + 1] = L["Where to learn it: "] .. r.s end
  if r.l and r.d == 3 then n[#n + 1] = L["Grey for you: it won't raise your skill any more."] end
  notes:SetText(C.GREY .. table.concat(n, "\n") .. "|r")
  buttons[1]:SetText(L["Nearest trainer"]); buttons[1].act = Nearest
  local first
  for i = 1, #m, 2 do if Have(m[i]) < m[i + 1] then first = m[i] break end end
  buttons[2]:SetShown(first and true or false)
  buttons[2]:SetText(L["Find a material"])
  buttons[2].act = function() if first and ns.SearchFor then ns.SearchFor(ItemName(first)) end end
end

local function FillTrainer(t)
  j.box:Picture("Interface\\Icons\\INV_Misc_Book_09")
  j.name:SetText(t.name)
  j.sub:SetText(C.WHITE .. t.title .. "|r" .. C.GREY .. "   " .. ns.ZoneName(t.map) .. (t.dist and (", " .. ns.FormatDistance(t.dist)) or ", " .. L["another continent"]) .. "|r")
  local lines = {}
  local rec = t.rec
  if rec and rec.services then
    local shown = 0
    for _, s in ipairs(rec.services) do
      if s.st ~= "used" and shown < 14 then
        shown = shown + 1
        local need = {}
        if s.rank and s.rank > 0 then need[#need + 1] = string.format(L["skill %d"], s.rank) end
        if s.lvl and s.lvl > 1 then need[#need + 1] = string.format(L["level %d"], s.lvl) end
        lines[#lines + 1] = ((s.st == "available") and C.GREEN or C.RED) .. s.n .. ((s.sub and s.sub ~= "") and (" (" .. s.sub .. ")") or "") .. "|r"
          .. C.GREY .. (#need > 0 and ("   " .. L["needs "] .. table.concat(need, ", ")) or "") .. ((s.cost and s.cost > 0) and ("   " .. ns.Money(s.cost)) or "") .. "|r"
      end
    end
    if shown == 0 then lines[1] = C.GREY .. L["Nothing left to learn here when you last looked."] .. "|r" end
    mats:SetText(table.concat(lines, "\n"))
    notes:SetText(C.GREY .. string.format(L["What this trainer offered you on %s (green: you could learn it then)."], date("%b %d", rec.at or 0)) .. "|r")
  else
    mats:SetText(C.GREY .. L["Talk to this trainer once and Untamed writes down what they teach: every rank and recipe, the skill and level each needs, and the price."] .. "|r")
    notes:SetText(C.GREY .. (t.checked and L["Listed as a trainer in QuestieDB."] or L["Listed by name; not checked against QuestieDB (it isn't loaded)."]) .. "|r")
  end
  buttons[1]:SetText(L["Go there"]); buttons[1].act = function() GoTrainer(t) end
  buttons[2]:Hide()
end

---------------------------------------------------------------------------
-- the leveling plan
---------------------------------------------------------------------------
local RANK_OF_CAP = { [150] = 2, [225] = 3, [300] = 4 }
local RANK_NAME = { [150] = L["Journeyman"], [225] = L["Expert"], [300] = L["Artisan"] }
-- How far a trainer teaches. A title says less than it seems ("Telonis, Artisan Leatherworker" teaches up to Expert
-- in WoW Forever), so: what the trainer's own window showed you (the highest rank it lists), else the hardest
-- recipe the trainer tables have it teach (one teaching recipes past 200 teaches Artisan), else the title.
local topSkill
local function TableRank(npc)
  if not topSkill then
    topSkill = {}
    for rid, set in pairs(P.RecipeTrainerSets or {}) do
      local fee = P.TrainerFees and P.TrainerFees[rid]
      for _, n in ipairs(fee and P.TrainerSets and P.TrainerSets[set] or {}) do
        if fee[2] > (topSkill[n] or 0) then topSkill[n] = fee[2] end
      end
    end
  end
  local top = topSkill[npc]
  if not top then return nil end
  return (top >= 205 and 4) or (top >= 130 and 3) or (top >= 55 and 2) or 1
end
local function TrainerRank(t)
  local word = t.title and t.title:match("^(%a+) ")
  local titled = word and RANK_WORDS[word] or 0
  local rec = t.rec or (ns.cdb.profTrainers and ns.cdb.profTrainers[t.npc])
  if rec and rec.services then
    local best = 1
    for _, sv in ipairs(rec.services) do
      local w = type(sv.n) == "string" and sv.n:match("^(%a+) ")
      if w and RANK_WORDS[w] and RANK_WORDS[w] > best and RANK_WORDS[w] <= 4 then best = RANK_WORDS[w] end
    end
    return best
  end
  local tabled = TableRank(t.npc)
  if tabled then return math.min(titled > 0 and titled or tabled, tabled) end
  return titled
end
-- the nearest trainer whose title reaches a rank (a Journeyman trainer doesn't teach Artisan)
local function TrainerFor(prof, rank)
  for _, t in ipairs(Trainers(prof)) do
    if t.dist and not t.locked and TrainerRank(t) >= rank then return t end
  end
  for _, t in ipairs(Trainers(prof)) do if not t.locked and TrainerRank(t) >= rank then return t end end
end
-- the nearest trainer the tables name for a recipe; else the nearest one at all
local function TrainerOf(prof, rid)
  local set = P.RecipeTrainerSets and P.RecipeTrainerSets[rid]
  local npcs = set and P.TrainerSets and P.TrainerSets[set]
  if npcs then
    local ok = {}
    for _, npc in ipairs(npcs) do ok[npc] = true end
    for _, t in ipairs(Trainers(prof)) do if ok[t.npc] and t.dist and not t.locked then return t end end
    for _, t in ipairs(Trainers(prof)) do if ok[t.npc] and not t.locked then return t end end
  end
  for _, t in ipairs(Trainers(prof)) do if not t.locked then return t end end
  return Trainers(prof)[1]
end

-- What a trainer asks for a recipe you don't know: the skill and the price. First what a trainer you talked to
-- showed you (the game's own numbers), else the trainer table. nil: no trainer teaches it (a drop, a vendor's
-- pattern, a quest, a reputation), or only a trainer of a specialty you don't have.
local function LearnFrom(prof, rid, r)
  for npc, t in pairs(ns.cdb.profTrainers or {}) do
    -- (a specialty trainer's window lists recipes only that specialty can learn)
    if t.prof == prof.id and Open(npc) then
      for _, sv in ipairs(t.services or {}) do
        if sv.n == r.n and sv.st ~= "used" then return sv.rank or 0, sv.cost or 0, "trainer" end
      end
    end
  end
  local fee = P.TrainerFees and P.TrainerFees[rid]
  if not fee then return nil end
  local set = P.RecipeTrainerSets and P.RecipeTrainerSets[rid]
  local npcs = set and P.TrainerSets and P.TrainerSets[set]
  if npcs and P.TrainerAbilities then
    local open = false
    for _, npc in ipairs(npcs) do
      local needs = P.TrainerAbilities[npc]
      if not needs or (IsPlayerSpell and IsPlayerSpell(needs)) or (IsSpellKnown and IsSpellKnown(needs)) then open = true break end
    end
    if not open then return nil end
  end
  local lvl = P.TrainerLevels and P.TrainerLevels[rid]
  if lvl and lvl > (UnitLevel("player") or 60) then return nil end
  return fee[2], fee[1], "trainer"
end

-- A recipe taught by a pattern (most of the recipes past 250 are): one in your bags already, one a vendor of your
-- side sells (not a reputation quartermaster), or one Auctionator has a price for. nil for the rest: drops with no
-- price seen, quests, reputation.
local function AuctionPrice(id)
  local A = _G.Auctionator
  local get = A and A.API and A.API.v1 and A.API.v1.GetAuctionPriceByItemID
  if not get then return nil end
  local ok, v = pcall(get, "Untamed", id)
  if ok and type(v) == "number" and v > 0 then return v end
end
local function LearnFromPattern(rid)
  local scroll = P.RecipeScrolls and P.RecipeScrolls[rid]
  if not scroll then return nil end
  local item, need = scroll[1], scroll[2] or 1
  if Have(item) > 0 then return need, 0, "bag", item end
  local w = ns.ItemWays(item)
  if w.vendor and not w.repVendor and not w.rep then
    local db = ns.SearchDB()
    local it = db and db.I[item]
    return need, (it and it[16]) or 0, "vendor", item
  end
  local p = AuctionPrice(item)
  if p then return need, p, "ah", item end
  return nil
end
local function Learn(prof, rid, r)
  local need, fee, how = LearnFrom(prof, rid, r)
  if need then return need, fee, how or "trainer" end
  return LearnFromPattern(rid)
end

-- What one crafted item brings back: the vendor's price for it, or Auctionator's last price (the vendor's when
-- Auctionator has none). Setting profSellBack: "vendor" (default), "ah" or "off".
local function VendorValue(id)
  local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if get then
    local ok, name, _, _, _, _, _, _, _, _, _, sell = pcall(get, id)
    if ok and name and type(sell) == "number" and not ns.IsSecret(sell) then return sell end
  end
  local db = ns.SearchDB()
  local it = db and db.I[id]
  if it and (it[16] or 0) > 0 then return math.floor(it[16] / 4) end
end
local function SellBackMode() return ns.db.profSellBack or "vendor" end
local function Value(id)
  local mode = SellBackMode()
  if mode == "off" then return nil end
  if mode == "ah" then
    local p = AuctionPrice(id)
    if p then return math.floor(p * 0.95) end -- (the Auction House keeps 5%)
  end
  return VendorValue(id)
end
local function Making() return ns.db.profMake ~= false end

local planCache = {}
local function PlanFor(prof, data, rank, max)
  local key = prof.id .. ":" .. rank .. ":" .. (max or 0) .. ":" .. (data.at or 0) .. ":" .. SellBackMode() .. ":" .. tostring(Making())
  local c = planCache[prof.id]
  if c and c.key == key then return c.plan end
  local plan = P.MakePlan({ skill = rank, cap = max or rank, recipes = data.recipes, ranks = P.TrainerRanks and P.TrainerRanks[prof.id],
    price = function(id) return (Price(id)) end, learn = function(rid, r) return Learn(prof, rid, r) end,
    make = Making(), value = SellBackMode() ~= "off" and Value or nil })
  plan.same, plan.checked, plan.off = P.CheckColors(data.recipes, data.skill or rank)
  planCache[prof.id] = { key = key, plan = plan }
  return plan
end
ns.On("PROFESSIONS_SCANNED", function() wipe(planCache) end)

-- a rank's price, skill and level as a trainer you talked to showed them (the game's numbers), over the table's
local function RankSeen(prof, st)
  local word = RANK_NAME[st.cap]
  for npc, t in pairs(ns.cdb.profTrainers or {}) do
    if t.prof == prof.id and Open(npc) then
      for _, sv in ipairs(t.services or {}) do
        if word and (sv.sub == word or sv.n == word or (type(sv.n) == "string" and sv.n:find(word, 1, true))) and sv.st ~= "used" then
          return sv.cost, sv.rank, sv.lvl
        end
      end
    end
  end
end

local function FillRank(prof, st)
  local cost, need, lvl = RankSeen(prof, st)
  if cost then st = { cap = st.cap, fee = cost, need = (need and need > 0) and need or st.need, level = lvl or st.level, seen = true } end
  j.box:Picture("Interface\\Icons\\INV_Misc_Book_09")
  j.name:SetText(string.format(L["Train %s %s"], RANK_NAME[st.cap] or "", L[prof.key]))
  j.sub:SetText(C.GREY .. string.format(L["Raises the most your skill can reach to %d."], st.cap) .. "|r")
  local lines = {}
  lines[#lines + 1] = C.WHITE .. string.format(L["Needs skill %d"], st.need) .. ((st.level or 0) > 1 and (", " .. string.format(L["level %d"], st.level)) or "") .. "|r"
    .. C.GREY .. "   " .. L["costs"] .. " |r" .. ns.Money(st.fee)
  local t = TrainerFor(prof, RANK_OF_CAP[st.cap] or 2)
  if t then
    lines[#lines + 1] = ""
    lines[#lines + 1] = C.GOLD .. L["Nearest trainer who can:"] .. "|r " .. C.WHITE .. t.name .. "|r " .. C.GREY .. t.title .. ", " .. ns.ZoneName(t.map)
      .. (t.dist and (", " .. ns.FormatDistance(t.dist)) or "") .. "|r"
  end
  mats:SetText(table.concat(lines, "\n"))
  notes:SetText(C.GREY .. L["You can train a rank as soon as you have the skill for it; you don't have to reach the cap first."] .. " "
    .. (st.seen and L["Price, skill and level are what a trainer you talked to showed you."] or L["Price and level are the usual ones; talk to a profession trainer once and Untamed shows the exact ones."]) .. "|r")
  buttons[1]:SetText(L["Go there"]); buttons[1].act = function() if t then GoTrainer(t) else Nearest() end end
  buttons[2]:Hide()
end

-- the whole plan: what to gather or buy for all of it
local function FillPlan(prof, plan)
  j.box:Picture("Interface\\Icons\\INV_Scroll_03")
  j.name:SetText(string.format(L["%s: %d to %d"], L[prof.key], plan.from, plan.to))
  j.sub:SetText(C.GREY .. string.format(L["about %d crafts"], plan.crafts) .. "   " .. L["materials"] .. " |r" .. ns.Money(plan.cost)
    .. ((plan.fees or 0) > 0 and (C.GREY .. "   " .. L["trainers"] .. " |r" .. ns.Money(plan.fees)) or ""))
  local kinds, buy, short = 0, 0, 0
  for id, need in pairs(plan.mats) do
    kinds = kinds + 1
    local lack = math.max(0, need - Have(id))
    if lack > 0 then short = short + 1 end
    local p = Price(id)
    if p then buy = buy + p * lack end
  end
  local lines = {}
  if kinds == 0 then
    lines[1] = C.GREY .. L["Nothing to craft: no recipe you know or can learn gives skill points from here."] .. "|r"
  else
    lines[#lines + 1] = C.WHITE .. string.format(L["%d different materials, %d of them still short."], kinds, short) .. "|r"
    lines[#lines + 1] = C.GOLD .. L["Still to buy:"] .. "|r " .. ns.Money(buy)
    if (plan.back or 0) > 0 then
      lines[#lines + 1] = C.GOLD .. L["Selling what you craft brings back about:"] .. "|r " .. ns.Money(plan.back)
        .. C.GREY .. "   " .. L["so it costs you about"] .. " |r" .. ns.Money(math.max(0, plan.cost + (plan.fees or 0) - plan.back))
    end
    local made = {}
    for id, e in pairs(plan.made or {}) do made[#made + 1] = C.WHITE .. ItemName(id) .. "|r" .. C.GREY .. " x" .. e[1] .. "|r" end
    if #made > 0 then
      table.sort(made)
      lines[#lines + 1] = C.GOLD .. L["Made on the way (cheaper than buying):"] .. "|r " .. table.concat(made, ", ")
    end
    lines[#lines + 1] = C.GREY .. L["Every material, with what you have and what's short: pick Shopping list in the box above the list."] .. "|r"
  end
  if plan.to < (plan.target or 300) then
    lines[#lines + 1] = ""
    lines[#lines + 1] = C.ORANGE .. string.format(L["The plan stops at %d: past that, every recipe is taught by a pattern that drops or needs reputation, and none has a price in Auctionator yet. Scan the Auction House, or learn one, and it goes on."], plan.to) .. "|r"
  end
  mats:SetText(table.concat(lines, "\n"))
  local n = {}
  if (plan.checked or 0) > 0 then
    n[#n + 1] = string.format(L["Checked against your game: %d of the %d recipes you know show the colour these numbers give them."], plan.same, plan.checked)
    for _, o in ipairs(plan.off or {}) do
      n[#n + 1] = "  " .. string.format(L["%s: %s in your game, %s by the numbers"], o[1], DIFF[o[2]][2], DIFF[o[3]][2])
    end
  end
  n[#n + 1] = L["Counts are averages: a yellow or green recipe doesn't give a point every time, so have a few materials spare."]
  if plan.unpriced > 0 then n[#n + 1] = L["Some materials have no price (no vendor always stocks them and Auctionator hasn't seen them): a recipe needing one is only used when nothing else will do, and its cost here is a guess."] end
  if (plan.skipped or 0) > 0 then n[#n + 1] = string.format(L["%d recipes aren't used: their pattern only drops, or needs a quest or reputation, and has no Auction House price. Learn one and the plan takes it in."], plan.skipped) end
  notes:SetText(C.GREY .. table.concat(n, "\n") .. "|r")
  buttons[1]:SetText(L["Nearest trainer"]); buttons[1].act = Nearest
  buttons[2]:Hide()
end

-- one material of the plan (Shopping list): how many, what you have, where it goes
local function FillMaterial(prof, plan, id)
  j.box:Picture(ns.ItemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark")
  j.name:SetText(ns.QualityColor(id) .. ItemName(id) .. "|r")
  local need, have = plan.mats[id] or 0, Have(id)
  local lack = math.max(0, need - have)
  local p, from = Price(id)
  j.sub:SetText(C.GREY .. string.format(L["the plan needs %d"], need) .. "|r")
  local lines = {}
  lines[#lines + 1] = (lack == 0 and (C.GREEN .. string.format(L["You have %d: enough."], have)) or (C.ORANGE .. string.format(L["You have %d, %d short."], have, lack))) .. "|r"
  lines[#lines + 1] = C.GREY .. (p and (ns.Money(p) .. C.GREY .. " " .. L["each"] .. " (" .. (from == "vendor" and L["vendor"] or L["Auction House"]) .. ")"
    .. (lack > 0 and ("   " .. L["the ones you lack:"] .. " |r" .. ns.Money(p * lack)) or "|r")) or (L["no price known"] .. "|r"))
  lines[#lines + 1] = ""
  for _, st in ipairs(plan.steps) do
    if st.kind == "craft" then
      local m = st.r.r
      for i = 1, #m, 2 do
        if m[i] == id then lines[#lines + 1] = C.GREY .. st.from .. "-" .. st.to .. "|r  " .. C.WHITE .. st.r.n .. "|r" .. C.GREY .. "  " .. m[i + 1] * st.crafts .. "|r" end
      end
    end
  end
  mats:SetText(table.concat(lines, "\n"))
  notes:SetText("")
  buttons[1]:SetText(L["Find it"]); buttons[1].act = function() if ns.SearchFor then ns.SearchFor(ItemName(id)) end end
  buttons[2]:Hide()
end

-- The shopping list into Auctionator (its public API for other addons): one list "Untamed: <profession>" with
-- every material you're still short of, by exact name and how many. The list is replaced each time.
local lastPlan, lastProf
local function SendToAuctionator()
  local A = _G.Auctionator
  local api = A and A.API and A.API.v1
  if not (api and api.CreateShoppingList and api.ConvertToSearchString) then ns.Print(L["Auctionator isn't loaded, so there's nowhere to send the list."]) return end
  if not (lastPlan and lastProf) then ns.Print(L["Pick Shopping list first."]) return end
  local terms, n = {}, 0
  for id, need in pairs(lastPlan.mats) do
    local lack = need - Have(id)
    local name = ItemName(id)
    if lack > 0 and name and not name:match("^item %d") then
      local ok, t = pcall(api.ConvertToSearchString, "Untamed", { searchString = name, isExact = true, quantity = lack })
      if not (ok and t) then ok, t = pcall(api.ConvertToSearchString, "Untamed", { searchString = name, isExact = true }) end
      if ok and t then terms[#terms + 1] = t; n = n + 1 end
    end
  end
  if n == 0 then ns.Print(L["You have every material already: nothing to send."]) return end
  table.sort(terms)
  local listName = "Untamed: " .. L[lastProf.key]
  if api.DeleteShoppingList then pcall(api.DeleteShoppingList, "Untamed", listName) end
  local ok, err = pcall(api.CreateShoppingList, "Untamed", listName, terms)
  if ok then ns.Print(string.format(L["Sent %d materials to Auctionator's shopping list \"%s\"."], n, listName))
  else ns.Print(L["Auctionator didn't take the list:"] .. " " .. tostring(err)) end
end

local SELLBACK = { { "vendor", L["Sell-back: vendor price"] }, { "ah", L["Sell-back: Auction House"] }, { "off", L["Sell-back: not counted"] } }

local function Build(panel)
  j = ns.MakeJournal(panel, L["Pick a recipe or a trainer on the left."])
  -- (a wider list than other pages: a plan row is a skill range, a recipe name, a count and a price)
  j.left:SetWidth(430)
  local tb = ns.Toolbar(j.left)
  tb:Dropdown(150, ProfOptions, function() return Current().id end, function(v) opt.prof = v; j.selected = nil end)
  tb:Row()
  tb:Dropdown(240, MODES, function() return opt.mode end, function(v) opt.mode = v; j.selected = nil end)
  tb:Row()
  tb:Check(L["Make materials"], function() return Making() end, function(v) ns.db.profMake = v and true or false; wipe(planCache) end,
    L["Cured hides, bolts of cloth and the like: made from their own materials when that's cheaper than buying them (with a recipe you know, or one a trainer teaches you now)."])
  tb:Dropdown(200, SELLBACK, SellBackMode, function(v) ns.db.profSellBack = v; wipe(planCache) end,
    L["What the things you craft sell for, counted off what the plan costs: so a recipe whose results sell well is picked over one that costs the same."])
  list = tb:List()
  j.list = list
  buttons = j:Buttons({
    { L["Nearest trainer"], 130, function(self) if buttons[1].act then buttons[1].act() end end, { L["Trainer"], L["An arrow (and a route) to the nearest trainer of this profession on your side." ] } },
    { L["Find a material"], 130, function() if buttons[2].act then buttons[2].act() end end, { L["Find a material"], L["Looks up the first material you're short of in Search: who sells it, where it drops."] } },
    { L["To Auctionator"], 120, function() SendToAuctionator() end, { L["To Auctionator"], L["Puts everything you're still short of into an Auctionator shopping list (\"Untamed: <profession>\"), with how many of each."] } },
  })
  mats = j:Section(L["What it takes"])
  notes = j:Section(L["Good to know"], "GameFontHighlightSmall")
  j.onSelect = function(key)
    local s = sel[key]
    if not s then return end
    if s.mat then FillMaterial(s.prof, s.inPlan, s.mat)
    elseif s.plan then FillPlan(s.prof, s.plan)
    elseif s.rank then FillRank(s.prof, s.rank)
    elseif s.recipe then
      FillRecipe(s.recipe, s.rid, s.step)
      if s.step and not s.step.learned then
        local st = s.step
        if st.how == "trainer" or not st.item then
          local t = TrainerOf(s.prof, s.rid)
          buttons[1]:SetText(L["Trainer for this"]); buttons[1].act = function() if t then GoTrainer(t) else Nearest() end end
        else
          buttons[1]:SetText(L["Find the pattern"]); buttons[1].act = function() if ns.SearchFor then ns.SearchFor(ItemName(st.item)) end end
        end
      end
    else FillTrainer(s.trainer) end
    -- (a small picture here: these pages are mostly text)
    j.box:SetSize(84, 84)
  end
end

local function Refresh()
  if not list then return end
  local prof = Current()
  local rows, keys, order = {}, {}, {}
  wipe(sel)
  local rank, max = ns.ProfessionSkill(prof.id)
  local data = ns.cdb.prof and ns.cdb.prof[prof.id]
  rows[#rows + 1] = { 0, nil, L[prof.key], rank and (C.WHITE .. rank .. "|r" .. C.GREY .. " / " .. max .. "|r") or (C.GREY .. L["not learned"] .. "|r"), nil,
    { L[prof.key], L["Your skill and the most this rank allows, straight from the game."] }, { header = true } }
  if rank and max and rank >= max and max < 300 then
    rows[#rows + 1] = { 0, nil, C.ORANGE .. L["At this rank's cap: see a trainer"] .. "|r", "" }
  end
  local function Row(key, icon, left, right, what)
    sel[key] = what
    rows[#rows + 1] = { 0, icon, left, right, j:RowClick(key, function() if what.trainer then GoTrainer(what.trainer) end end), j:RowHover(key) }
    keys[#rows] = key; order[#order + 1] = key
  end
  if opt.mode == "trainers" then
    local ts = Trainers(prof)
    for i, t in ipairs(ts) do
      if i > 60 then break end
      Row("t" .. t.npc, nil, (t.locked and C.GREY or t.rec and C.GREEN or C.WHITE) .. t.name .. "|r " .. C.GREY .. t.title .. (t.locked and (" " .. L["(specialty only)"]) or "") .. "|r", C.GREY .. (t.dist and ns.FormatDistance(t.dist) or ns.ZoneName(t.map)) .. "|r", { trainer = t })
    end
    if #ts == 0 then rows[#rows + 1] = { 0, nil, C.GREY .. L["No trainers known for this profession."] .. "|r", "" } end
  elseif prof.gather and not data then
    rows[#rows + 1] = { 0, nil, C.GREY .. L["A gathering skill: no recipes. Pick Trainers above for where to train."] .. "|r", "" }
  elseif not data then
    rows[#rows + 1] = { 0, nil, C.GOLD .. string.format(L["Open your %s window once."], L[prof.key]) .. "|r", "" }
    rows[#rows + 1] = { 0, nil, C.GREY .. L["Untamed then reads every recipe from the game:"] .. "|r", "" }
    rows[#rows + 1] = { 0, nil, C.GREY .. L["its colour for you, what it takes, what it makes."] .. "|r", "" }
  elseif opt.mode == "plan" then
    if not rank then
      rows[#rows + 1] = { 0, nil, C.GREY .. L["You haven't learned this profession."] .. "|r", "" }
    else
      local plan = PlanFor(prof, data, rank, max)
      if plan.from >= plan.to and #plan.steps == 0 then
        rows[#rows + 1] = { 0, nil, C.GREEN .. L["You're at the top: nothing left to level."] .. "|r", "" }
      else
        Row("plan", "Interface\\Icons\\INV_Scroll_03", C.GOLD .. string.format(L["The whole plan, %d to %d"], plan.from, plan.to) .. "|r",
          Coin(plan.cost + (plan.fees or 0)), { plan = plan, prof = prof })
        for i, st in ipairs(plan.steps) do
          if st.kind == "rank" then
            Row("k" .. st.cap, "Interface\\Icons\\INV_Misc_Book_09", C.ORANGE .. string.format(L["See a trainer: %s (to %d)"], RANK_NAME[st.cap] or L["next rank"], st.cap) .. "|r",
              Coin((RankSeen(prof, st)) or st.fee), { rank = st, prof = prof })
          elseif st.kind == "craft" then
            local r = st.r
            Row("p" .. i, r.i or (r.o and ns.ItemIcon(r.o)), C.GREY .. st.from .. "-" .. st.to .. "|r  " .. (st.learned and C.WHITE or C.ORANGE) .. r.n .. "|r" .. C.GREY .. " x" .. st.crafts .. "|r",
              Coin(st.cost) .. (st.unpriced > 0 and (C.GREY .. "+|r") or ""), { recipe = r, rid = st.rid, step = st, prof = prof })
          else
            rows[#rows + 1] = { 0, nil, C.ORANGE .. (st.cap and string.format(L["%d: next rank needed"], st.from)
              or (st.untilSkill and string.format(L["%d to %d: nothing to craft"], st.from, st.untilSkill)
                or string.format(L["Stops at %d (see the whole plan)"], st.from))) .. "|r", "" }
          end
        end
        rows[#rows + 1] = { 0, nil, C.GREY .. L["Orange name: learn it first"] .. "|r", "" }
      end
    end
    rows[#rows + 1] = { 0, nil, C.GREY .. string.format(L["%d recipes, read %s"], data.count or 0, date("%b %d %H:%M", data.at or 0)) .. "|r", "" }
  elseif opt.mode == "shop" then
    if not rank then
      rows[#rows + 1] = { 0, nil, C.GREY .. L["You haven't learned this profession."] .. "|r", "" }
    else
      local plan = PlanFor(prof, data, rank, max)
      local items = {}
      for id, need in pairs(plan.mats) do
        local have = Have(id)
        items[#items + 1] = { id = id, need = need, have = have, lack = math.max(0, need - have), name = ItemName(id), price = (Price(id)) }
      end
      -- what's still short first, the dearest of those on top
      table.sort(items, function(a, b)
        if (a.lack > 0) ~= (b.lack > 0) then return a.lack > 0 end
        local ca, cb = (a.price or 0) * a.lack, (b.price or 0) * b.lack
        if ca ~= cb then return ca > cb end
        return a.name < b.name
      end)
      local buy = 0
      for _, it in ipairs(items) do buy = buy + (it.price or 0) * it.lack end
      lastPlan, lastProf = plan, prof
      rows[#rows + 1] = { 0, nil, C.GOLD .. string.format(L["For %d to %d"], plan.from, plan.to) .. "|r", C.GREY .. L["to buy"] .. " |r" .. Coin(buy), nil, nil, { header = true } }
      for _, it in ipairs(items) do
        local right = it.lack == 0 and (C.GREEN .. L["have"] .. "|r") or (it.price and Coin(it.price * it.lack) or (C.GREY .. "?|r"))
        Row("m" .. it.id, ns.ItemIcon(it.id), ns.QualityColor(it.id) .. it.name .. "|r" .. C.GREY .. "  " .. (it.lack > 0 and (it.have .. "/" .. it.need) or ("x" .. it.need)) .. "|r", right,
          { mat = it.id, inPlan = plan, prof = prof })
      end
      if #items == 0 then rows[#rows + 1] = { 0, nil, C.GREY .. L["Nothing to craft from here."] .. "|r", "" } end
      -- what to make on the way (its materials are in the list above)
      local made = {}
      for id, e in pairs(plan.made or {}) do made[#made + 1] = { id = id, e = e, name = ItemName(id) } end
      table.sort(made, function(a, b) return a.name < b.name end)
      if #made > 0 then
        rows[#rows + 1] = { 0, nil, C.GOLD .. L["Make on the way"] .. "|r", C.GREY .. L["cheaper than buying"] .. "|r", nil, nil, { header = true } }
        for _, m in ipairs(made) do
          Row("mk" .. m.id, ns.ItemIcon(m.id), ns.QualityColor(m.id) .. m.name .. "|r" .. C.GREY .. "  x" .. m.e[1] .. "|r",
            C.GREY .. string.format(L["%d crafts"], m.e[3]) .. "|r", { recipe = m.e[4], rid = m.e[2] })
        end
      end
    end
  else
    local items = {}
    for rid, r in pairs(data.recipes or {}) do
      local learned = r.l == 1
      if (opt.mode == "skill" and learned and (r.d or 3) < 3) or (opt.mode == "known" and learned) or (opt.mode == "learn" and not learned) then
        local total, missing, unknown = Cost(r)
        items[#items + 1] = { rid = rid, r = r, total = total, missing = missing, unknown = unknown, can = learned and CanMake(r) }
      end
    end
    if opt.mode == "skill" then
      -- surest colour first; within a colour, the cheapest craft (crafts with a material of unknown price last)
      table.sort(items, function(a, b)
        if a.r.d ~= b.r.d then return (a.r.d or 3) < (b.r.d or 3) end
        if (a.unknown > 0) ~= (b.unknown > 0) then return a.unknown == 0 end
        if a.total ~= b.total then return a.total < b.total end
        return a.r.n < b.r.n
      end)
    else
      table.sort(items, function(a, b) return a.r.n < b.r.n end)
    end
    local lastD
    for i, it in ipairs(items) do
      if i > 250 then break end
      local r = it.r
      if opt.mode == "skill" and r.d ~= lastD then
        lastD = r.d
        local d = DIFF[r.d or 3]
        rows[#rows + 1] = { 0, nil, d[1] .. d[2] .. "|r", C.GREY .. d[3] .. "|r", nil, nil, { header = true } }
      end
      local d = DIFF[(r.l == 1) and (r.d or 3) or 3]
      local right = (it.unknown > 0 and it.total == 0) and (C.GREY .. "?|r") or (Coin(it.total) .. (it.unknown > 0 and (C.GREY .. "+|r") or ""))
      Row("r" .. it.rid, r.i or (r.o and ns.ItemIcon(r.o)), ((r.l == 1) and d[1] or C.GREY) .. r.n .. "|r" .. (it.can and (" " .. C.GREEN .. L["(ready)"] .. "|r") or ""), right, { recipe = r, rid = it.rid })
    end
    if #items == 0 then
      rows[#rows + 1] = { 0, nil, C.GREY .. ((opt.mode == "skill") and L["Nothing you know gives points now"] or L["Nothing here."]) .. "|r", "" }
    end
    rows[#rows + 1] = { 0, nil, C.GREY .. string.format(L["%d recipes, read %s"], data.count or 0, date("%b %d %H:%M", data.at or 0)) .. "|r", "" }
  end
  list:Set(rows)
  j:Rows(keys, order)
  if buttons and buttons[3] then buttons[3]:SetShown(opt.mode == "shop") end
end

-- (for the offline tests: open a view by its key)
function P.SetMode(mode) opt.mode = mode; if j then j.selected = nil end; if ns.UI_Refresh then ns.UI_Refresh() else Refresh() end end
ns.ProfessionsModes, ns.ProfessionsMode = MODES, P.SetMode

ns.ProvidePage("professions", Build, Refresh)
