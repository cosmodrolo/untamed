local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- Dungeon tracker (setting "runTracker", on until switched off; /ut runs). Every visit to a dungeon or raid is a run:
-- its time, each boss with the moment it died (and against your best run there), mobs, XP, gold, reputation, deaths,
-- loot, and how many dungeons you've entered this hour (the game allows five). A small window of Untamed's own shows
-- it while you're inside; the World > Dungeon runs page keeps your last 50 runs, with the damage meter's numbers for each.
-- What it listens to: the game says when a boss fight ends in a win (ENCOUNTER_END), when your group kills something
-- (PARTY_KILL), when you die, gain XP or money, loot an item or gain reputation. The bosses of each dungeon, in order,
-- come from the dungeon maps (Untamed_Dungeons); the loot they drop from Untamed's item list, scored for you.
-- Untamed's own code. The idea and what it tracks follow OneForAll's run tracker (GPL-3.0-or-later, by Smoergi).
---------------------------------------------------------------------------

local RT = {}
ns.RunTracker = RT
local MAX_RUNS, HOUR_CAP, CONTINUE = 50, 5, 3600

local function On() return ns.db and ns.db.runTracker ~= false end
local function Secret(v) return ns.IsSecret and ns.IsSecret(v) end
local function Plain(v) if v == nil or Secret(v) then return nil end return v end
local function Now() return time() end

local function Store()
  local c = ns.cdb
  if not c then return nil end
  c.runs = c.runs or {}
  c.runBest = c.runBest or {}       -- [dungeon or wing name] = { time, splits = { [boss] = seconds } }
  return c
end
local function Account()
  ns.db.instanceEntries = ns.db.instanceEntries or {}   -- the times you entered a new copy (the game's five an hour)
  return ns.db.instanceEntries
end

---------------------------------------------------------------------------
-- the run
---------------------------------------------------------------------------
local function GUIDParts(guid)
  guid = Plain(guid)
  if type(guid) ~= "string" then return nil end
  local kind, _, _, _, copy, npc = strsplit("-", guid)
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(npc), copy
end

local function Inside()
  local inside, kind = false, nil
  if IsInInstance then inside, kind = IsInInstance() end
  if inside and (kind == "party" or kind == "raid") then
    local name, _, diff, _, _, _, _, id = GetInstanceInfo()
    return true, name, tonumber(id), kind, diff
  end
  return false
end
RT.Inside = Inside

-- The dungeon (or wing) a run is in: Data/RunDungeons.lua by the instance's ID or name. Lower and Upper Blackrock
-- Spire (and Dire Maul, Scarlet Monastery) share one instance: the wing is known from the first boss that dies, the
-- creatures you target or see (ns.RunWings), or the small dungeon map's wing.
local function Norm(s) return (type(s) == "string" and s:lower():gsub("[^%w]", "")) or "" end
local function Candidates(run)
  local out = {}
  for name, d in pairs(ns.RunDungeons or {}) do
    if (run.map and d.map == run.map) or Norm(name) == Norm(run.name) then out[#out + 1] = { name = name, d = d } end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end
local function Dungeon(run)
  local c = Candidates(run)
  if run.wing then for _, x in ipairs(c) do if x.name == run.wing then return x.d, x.name end end end
  if #c == 1 then return c[1].d, c[1].name end
  -- the small dungeon map knows the wing you're standing in
  local now = ns.DungeonWingNow and ns.DungeonWingNow()
  if now then for _, x in ipairs(c) do if Norm(x.name) == Norm(now) then return x.d, x.name, true end end end
end
RT.Dungeon = Dungeon

-- the bosses in order: { name, npc, display, rare, loot } (rare and optional ones after the others)
local function Bosses(run)
  local d = Dungeon(run)
  if d then
    local list = {}
    for _, b in ipairs(d.bosses) do if not b[4] then list[#list + 1] = b end end
    for _, b in ipairs(d.bosses) do if b[4] then list[#list + 1] = b end end
    return list
  end
  -- not in the list: the dungeon map's bosses by name
  if ns.LoadModule then ns.LoadModule("Untamed_Dungeons") end
  local out = {}
  for _, w in ipairs(ns.DungeonWings and ns.DungeonWings(run.map) or {}) do
    if not run.wing or run.wing == w.wing then for _, n in ipairs(w.bosses) do out[#out + 1] = { n, 0, 0, false, loot = {} } end end
  end
  return out
end
RT.Bosses = Bosses

local function MatchBoss(run, name)
  local n = Norm(name)
  if n == "" then return nil end
  local function find(list)
    for _, b in ipairs(list) do
      local m = Norm(b[1])
      if m == n or (#n >= 5 and m:find(n, 1, true)) or (#m >= 5 and n:find(m, 1, true)) then return b[1] end
    end
  end
  if run.wing or #Candidates(run) <= 1 then
    local hit = find(Bosses(run))
    if hit then return hit end
  end
  -- a wing you haven't been placed in yet: the first boss names it
  for _, x in ipairs(Candidates(run)) do
    local b = find(x.d.bosses)
    if b then run.wing = x.name; return b end
  end
end
-- a creature you see tells the wing (shared instances only)
function RT.SeeNPC(run, npc)
  local w = ns.RunWings and run.map and ns.RunWings[run.map]
  local key = w and npc and w[npc]
  if not key or run.wing then return end
  for name, d in pairs(ns.RunDungeons or {}) do if d.key == key then run.wing = name; if RT.Paint then RT.Paint() end return end end
end

RT.current = nil
local function Open(name, id, kind, diff)
  local s = Store()
  if not s then return end
  local last = s.runs[1]
  -- back in the same copy within an hour (a corpse run, a hearth): the same run
  if last and last.open and last.map == id and Now() - (last.last or last.t0) < CONTINUE then
    RT.current = last
    last.left = nil
    return last
  end
  if last and last.open then last.open = nil end
  local run = { name = name, map = id, kind = kind, diff = diff, t0 = Now(), last = Now(), open = true,
    kills = {}, order = {}, mobs = 0, xp = 0, gold = 0, rep = {}, deaths = 0, loot = {}, level = UnitLevel and UnitLevel("player") }
  -- Untamed loaded mid-run (a /reload, or a newer version): the damage meter's dungeon run knows when you came in
  if not RT.placedOnce then
    local m = ns.cdb.meter and ns.cdb.meter.dungeon
    if m and m.map == id and m.at and Now() - m.at < 4 * 3600 then run.t0 = m.at else run.late = true end
  end
  table.insert(s.runs, 1, run)
  while #s.runs > MAX_RUNS do table.remove(s.runs) end
  table.insert(Account(), Now())
  RT.current = run
  return run
end

local function BestKey(run) return run.wing or run.name end

local function Finish(run)
  if run.t1 then return end
  run.t1 = Now()
  local s = Store()
  local key = BestKey(run)
  local secs = run.t1 - run.t0
  local best = s.runBest[key]
  local isBest = not best or secs < best.time
  if isBest then
    s.runBest[key] = { time = secs, splits = {}, at = run.t0 }
    for boss, t in pairs(run.kills) do s.runBest[key].splits[boss] = t end
  end
  ns.Print(string.format(L["%s cleared in %s%s."], key, RT.Clock(secs), isBest and (" " .. L["(your best)"]) or
    (best and (" " .. string.format(L["(best %s)"], RT.Clock(best.time))) or "")))
end

local function Kill(run, boss)
  if not boss or run.kills[boss] then return false end
  run.kills[boss] = Now() - run.t0
  run.order[#run.order + 1] = boss
  run.last = Now()
  local list = Bosses(run)
  local left = 0
  for _, b in ipairs(list) do if not b[4] and not run.kills[b[1]] then left = left + 1 end end
  if #list > 0 and left == 0 then Finish(run) end
  if RT.Paint then RT.Paint() end
  return true
end
RT.Kill = Kill

---------------------------------------------------------------------------
-- events
---------------------------------------------------------------------------
local function Pattern(fmt)
  if type(fmt) ~= "string" then return nil end
  local p = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
  p = p:gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)")
  return "^" .. p .. "$"
end
local lootPat, lootPat2, xpPat, repPat, resetPat
local lastMoney

local ev = CreateFrame("Frame")
local INNER = { "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED",
  "ENCOUNTER_END", "BOSS_KILL", "PARTY_KILL", "UNIT_DIED", "PLAYER_DEAD", "PLAYER_MONEY", "CHAT_MSG_LOOT",
  "CHAT_MSG_COMBAT_XP_GAIN", "CHAT_MSG_COMBAT_FACTION_CHANGE", "QUEST_LOG_UPDATE", "PLAYER_EQUIPMENT_CHANGED" }
local function Listen(on)
  for _, e in ipairs(INNER) do
    if on then pcall(ev.RegisterEvent, ev, e) else pcall(ev.UnregisterEvent, ev, e) end
  end
end

local function Place()
  if not On() then Listen(false); if RT.Paint then RT.Paint() end return end
  local inside, name, id, kind, diff = Inside()
  local s = Store()
  if inside and id then
    Open(name, id, kind, diff)
    lastMoney = GetMoney and GetMoney()
    Listen(true)
  else
    if RT.current then RT.current.left = Now(); RT.current.last = Now() end
    RT.current = nil
    Listen(false)
  end
  RT.placedOnce = true
  if RT.Paint then RT.Paint() end
end
RT.Place = Place

ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
  local run = RT.current
  if not run then return end
  if event == "PLAYER_TARGET_CHANGED" or event == "UPDATE_MOUSEOVER_UNIT" or event == "NAME_PLATE_UNIT_ADDED" then
    if run.wing then return end
    local unit = event == "PLAYER_TARGET_CHANGED" and "target" or event == "UPDATE_MOUSEOVER_UNIT" and "mouseover" or a1
    local ok, guid = pcall(UnitGUID, unit)
    local npc = ok and GUIDParts(guid)
    if npc then RT.SeeNPC(run, npc) end
    return
  elseif event == "ENCOUNTER_END" then
    if Plain(a5) ~= 1 then return end
    local boss = MatchBoss(run, Plain(a2))
    if not Kill(run, boss or Plain(a2)) then return end
  elseif event == "BOSS_KILL" then
    Kill(run, MatchBoss(run, Plain(a2)) or Plain(a2))
  elseif event == "PARTY_KILL" or event == "UNIT_DIED" then
    local guid = event == "PARTY_KILL" and a2 or a1
    local npc, copy = GUIDParts(guid)
    if copy and run.copy and copy ~= run.copy and run.kind == "party" then
      -- another copy of the dungeon (it was reset while you were out): a new run
      run.open = nil
      local _, name, id, kind, diff = Inside()
      run = Open(name, id, kind, diff)
      if not run then return end
    end
    if copy and not run.copy then run.copy = copy end
    if npc then RT.SeeNPC(run, npc) end
    local name
    for _, b in ipairs(npc and Bosses(run) or {}) do if b[2] == npc then name = b[1] end end
    name = name or (npc and ns.SearchDB and ns.SearchDB() and ns.SearchDB().N[npc] and ns.SearchDB().N[npc][1])
    local boss = name and MatchBoss(run, name)
    if boss then Kill(run, boss)
    elseif event == "PARTY_KILL" then run.mobs = run.mobs + 1; run.last = Now(); if RT.Paint then RT.Paint() end end
  elseif event == "PLAYER_DEAD" then
    run.deaths = run.deaths + 1
  elseif event == "PLAYER_MONEY" then
    local m = GetMoney and GetMoney()
    if m and lastMoney and m > lastMoney then run.gold = run.gold + (m - lastMoney) end
    lastMoney = m
  elseif event == "CHAT_MSG_LOOT" then
    local text = Plain(a1)
    if type(text) ~= "string" then return end
    lootPat = lootPat or Pattern(LOOT_ITEM_SELF or "You receive loot: %s.")
    lootPat2 = lootPat2 or Pattern(LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.")
    local link = (lootPat2 and text:match(lootPat2)) or (lootPat and text:match(lootPat))
    local id = link and tonumber(link:match("item:(%d+)"))
    if id then
      local q = C_Item and C_Item.GetItemQualityByID and Plain(C_Item.GetItemQualityByID(id))
      if q == nil or q >= 2 then run.loot[#run.loot + 1] = id end
    end
  elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then
    local text = Plain(a1)
    local n = type(text) == "string" and tonumber(text:match("(%d+)"))
    if n then run.xp = run.xp + n end
  elseif event == "CHAT_MSG_COMBAT_FACTION_CHANGE" then
    local text = Plain(a1)
    repPat = repPat or Pattern(FACTION_STANDING_INCREASED or "Your reputation with %s has increased by %d.")
    local who, n
    if type(text) == "string" and repPat then who, n = text:match(repPat) end
    n = tonumber(n)
    if who and n then run.rep[who] = (run.rep[who] or 0) + n end
  elseif event == "QUEST_LOG_UPDATE" or event == "PLAYER_EQUIPMENT_CHANGED" then
    RT.questsAt = nil
  end
  if RT.Paint then RT.Paint() end
end)

local outer = CreateFrame("Frame")
outer:RegisterEvent("PLAYER_ENTERING_WORLD")
outer:RegisterEvent("ZONE_CHANGED_NEW_AREA")
outer:RegisterEvent("CHAT_MSG_SYSTEM")
outer:SetScript("OnEvent", function(_, event, msg)
  if not ns.cdb then return end
  if event == "CHAT_MSG_SYSTEM" then
    -- "<dungeon> has been reset.": its run is over; the next visit is a new one
    msg = Plain(msg)
    resetPat = resetPat or Pattern(INSTANCE_RESET_SUCCESS or "%s has been reset.")
    local name = type(msg) == "string" and resetPat and msg:match(resetPat)
    local last = name and Store().runs[1]
    if last and last.open and last.name == name and not RT.current then last.open = nil end
    return
  end
  -- (a moment for the game to know the instance)
  C_Timer.After(1, function() pcall(RT.Place) end)
end)

-- the dungeons you've entered this hour, and when the oldest one stops counting
function RT.HourCount()
  local list, now, keep = Account(), Now(), {}
  for _, t in ipairs(list) do if now - t < 3600 then keep[#keep + 1] = t end end
  ns.db.instanceEntries = keep
  local free = #keep >= HOUR_CAP and (keep[#keep - HOUR_CAP + 1] + 3600 - now) or nil
  return #keep, free
end

function RT.Clock(s)
  s = math.max(0, math.floor(s or 0))
  if s >= 3600 then return string.format("%d:%02d:%02d", math.floor(s / 3600), math.floor(s % 3600 / 60), s % 60) end
  return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
function RT.Elapsed(run) return ((run.t1 or (run.open and RT.current == run and Now()) or run.last or run.t0) - run.t0) end

---------------------------------------------------------------------------
-- per boss: an upgrade for you, a wishlist item, a quest in your log that needs it
---------------------------------------------------------------------------
-- the items a boss drops that are upgrades for you ({ id, gain }, best first) or on your wishlist
local function Gain(id)
  local g = ns.GearItems and ns.GearItems[id]
  if not (g and ns.GearWornScore) then return nil end
  local worn = ns.GearWornScore(g[1]) or 0
  if g[3] > worn then return g[3] - worn, g[1] end
end
function RT.BossLoot(boss)
  local up, wish = {}, {}
  for _, id in ipairs(boss.loot or {}) do
    local gain, slot = Gain(id)
    if gain then up[#up + 1] = { id = id, gain = gain, slot = slot } end
    if ns.OnWishlist and ns.OnWishlist(id) then wish[#wish + 1] = id end
  end
  table.sort(up, function(a, b) return a.gain > b.gain end)
  return up, wish
end
-- a quest in your log whose goal names the boss
function RT.BossQuest(name)
  if not RT.questsAt then
    RT.questsAt, RT.questText = GetTime(), {}
    local n = C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0
    for i = 1, n do
      local info = C_QuestLog.GetInfo(i)
      if info and not info.isHeader and info.questID then
        local obj = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(info.questID) or {}
        for _, o in ipairs(obj) do
          if not o.finished and type(o.text) == "string" then RT.questText[#RT.questText + 1] = { Norm(o.text), info.title } end
        end
      end
    end
  end
  local want = Norm(name)
  for _, q in ipairs(RT.questText or {}) do if #want >= 4 and q[1]:find(want, 1, true) then return q[2] end end
end


---------------------------------------------------------------------------
-- the dungeon's quests (Data/RunDungeons.lua): the ones in your log with their goals, and the ones you could still get
---------------------------------------------------------------------------
local function Faction() return UnitFactionGroup and UnitFactionGroup("player") end
local function ClassOk(cls) if not cls then return true end local _, mine = UnitClass("player"); return mine == cls end
function RT.Quests(run)
  local d = run and RT.Dungeon(run)
  local have, open, done = {}, {}, 0
  if not d then return have, open, done end
  local side = Faction()
  for _, q in ipairs(d.quests or {}) do
    local id = q[1]
    if (q[4] == "Both" or q[4] == side) and ClassOk(q[5]) then
      local finished = C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id)
      local on = C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id)
      if on then
        local goals = {}
        local ok, obj = pcall(C_QuestLog.GetQuestObjectives, id)
        for _, o in ipairs(ok and obj or {}) do
          if type(o.text) == "string" and o.text ~= "" then goals[#goals + 1] = { text = o.text, done = o.finished } end
        end
        local complete = C_QuestLog.IsComplete and C_QuestLog.IsComplete(id)
        local title = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id) or q[2]
        have[#have + 1] = { id = id, name = title or q[2], level = q[3], goals = goals, complete = complete }
      elseif finished then
        done = done + 1
      else
        open[#open + 1] = { id = id, name = q[2], level = q[3] }
      end
    end
  end
  return have, open, done
end
