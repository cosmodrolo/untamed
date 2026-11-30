-- Untamed Professions: the Professions page (World tab).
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
local function ItemName(id)
  local db = ns.SearchDB()
  local it = db and db.I[id]
  if it then return it[1] end
  local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or (GetItemInfo and GetItemInfo(id))
  if type(name) == "string" and not ns.IsSecret(name) then return name end
  return "item " .. id
end
local function Have(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(f, id, true)
  if ok and type(n) == "number" and not ns.IsSecret(n) then return n end
  return 0
end
-- copper for one, and where the number comes from ("vendor", "ah") or nil when there's none
local function Price(id)
  local db = ns.SearchDB()
  local it = db and db.I[id]
  if it and (it[16] or 0) > 0 then
    local w = ns.ItemWays(id)
    if w.vendor and not w.repVendor then return it[16], "vendor" end
  end
  local A = _G.Auctionator
  local get = A and A.API and A.API.v1 and A.API.v1.GetAuctionPriceByItemID
  if get then
    local ok, v = pcall(get, "Untamed", id)
    if ok and type(v) == "number" and v > 0 then return v, "ah" end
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
local opt = { prof = nil, mode = "skill" }
local sel = {}            -- what the rows stand for: key -> { recipe = r } or { trainer = t }
local MODES = { { "skill", L["Skill-ups right now"] }, { "known", L["Everything I know"] }, { "learn", L["Still to learn"] },
  { "trainers", L["Trainers"] } }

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

local function FillRecipe(r)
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
  local n = {}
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

local function Build(panel)
  j = ns.MakeJournal(panel, L["Pick a recipe or a trainer on the left."])
  local tb = ns.Toolbar(j.left)
  tb:Dropdown(150, ProfOptions, function() return Current().id end, function(v) opt.prof = v; j.selected = nil end)
  tb:Row()
  tb:Dropdown(200, MODES, function() return opt.mode end, function(v) opt.mode = v; j.selected = nil end)
  list = tb:List()
  j.list = list
  buttons = j:Buttons({
    { L["Nearest trainer"], 130, function(self) if buttons[1].act then buttons[1].act() end end, { L["Trainer"], L["An arrow (and a route) to the nearest trainer of this profession on your side." ] } },
    { L["Find a material"], 130, function() if buttons[2].act then buttons[2].act() end end, { L["Find a material"], L["Looks up the first material you're short of in Search: who sells it, where it drops."] } },
  })
  mats = j:Section(L["What it takes"])
  notes = j:Section(L["Good to know"], "GameFontHighlightSmall")
  j.onSelect = function(key)
    local s = sel[key]
    if not s then return end
    if s.recipe then FillRecipe(s.recipe) else FillTrainer(s.trainer) end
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
    rows[#rows + 1] = { 0, nil, C.ORANGE .. L["You're at this rank's cap: see a trainer for the next rank."] .. "|r", "" }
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
      Row("t" .. t.npc, nil, (t.rec and C.GREEN or C.WHITE) .. t.name .. "|r " .. C.GREY .. t.title .. "|r", C.GREY .. (t.dist and ns.FormatDistance(t.dist) or ns.ZoneName(t.map)) .. "|r", { trainer = t })
    end
    if #ts == 0 then rows[#rows + 1] = { 0, nil, C.GREY .. L["No trainers known for this profession."] .. "|r", "" } end
  elseif prof.gather and not data then
    rows[#rows + 1] = { 0, nil, C.GREY .. L["A gathering skill: no recipes. Pick Trainers above for where to train."] .. "|r", "" }
  elseif not data then
    rows[#rows + 1] = { 0, nil, C.GOLD .. string.format(L["Open your %s window once."], L[prof.key]) .. "|r", "" }
    rows[#rows + 1] = { 0, nil, C.GREY .. L["Untamed then reads every recipe from the game:"] .. "|r", "" }
    rows[#rows + 1] = { 0, nil, C.GREY .. L["its colour for you, what it takes, what it makes."] .. "|r", "" }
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
      local right = (it.unknown > 0 and it.total == 0) and (C.GREY .. "?|r") or (ns.Money(it.total) .. (it.unknown > 0 and (C.GREY .. "+|r") or ""))
      Row("r" .. it.rid, r.i or (r.o and ns.ItemIcon(r.o)), ((r.l == 1) and d[1] or C.GREY) .. r.n .. "|r" .. (it.can and (" " .. C.GREEN .. L["(ready)"] .. "|r") or ""), right, { recipe = r })
    end
    if #items == 0 then
      rows[#rows + 1] = { 0, nil, C.GREY .. ((opt.mode == "skill") and L["Nothing you know gives skill points now: learn new recipes or see a trainer."]
        or L["Nothing here."]) .. "|r", "" }
    end
    rows[#rows + 1] = { 0, nil, C.GREY .. string.format(L["%d recipes, read %s. Open the profession again to refresh."], data.count or 0, date("%b %d %H:%M", data.at or 0)) .. "|r", "" }
  end
  list:Set(rows)
  j:Rows(keys, order)
end

ns.ProvidePage("professions", Build, Refresh)
