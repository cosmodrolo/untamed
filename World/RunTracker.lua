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

-- the bosses of a run: from the dungeon maps, by wing (Lower and Upper Blackrock Spire share one instance)
local function Wings(id)
  if ns.LoadModule then ns.LoadModule("Untamed_Dungeons") end
  local w = ns.DungeonWings and ns.DungeonWings(id) or {}
  return w
end

local function Bosses(run)
  if run.wing then
    for _, w in ipairs(Wings(run.map)) do if w.wing == run.wing then return w.bosses end end
  end
  local w = Wings(run.map)
  if #w == 1 then run.wing = w[1].wing; return w[1].bosses end
  local all = {}
  for _, x in ipairs(w) do for _, b in ipairs(x.bosses) do all[#all + 1] = b end end
  return all
end
RT.Bosses = Bosses

local function Norm(s) return (type(s) == "string" and s:lower():gsub("[^%w]", "")) or "" end
local function MatchBoss(run, name)
  local n = Norm(name)
  if n == "" then return nil end
  local function find(list)
    for _, b in ipairs(list) do
      local m = Norm(b)
      if m == n or (#n >= 5 and m:find(n, 1, true)) or (#m >= 5 and n:find(m, 1, true)) then return b end
    end
  end
  local hit = find(Bosses(run))
  if hit then return hit end
  -- a wing you haven't been placed in yet: the first boss names it
  for _, w in ipairs(Wings(run.map)) do
    local b = find(w.bosses)
    if b then run.wing = w.wing; return b end
  end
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
  for _, b in ipairs(list) do if not run.kills[b] then left = left + 1 end end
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
local INNER = { "ENCOUNTER_END", "BOSS_KILL", "PARTY_KILL", "UNIT_DIED", "PLAYER_DEAD", "PLAYER_MONEY", "CHAT_MSG_LOOT",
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
  if RT.Paint then RT.Paint() end
end
RT.Place = Place

ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
  local run = RT.current
  if not run then return end
  if event == "ENCOUNTER_END" then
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
    local name = npc and ns.SearchDB and ns.SearchDB() and ns.SearchDB().N[npc] and ns.SearchDB().N[npc][1]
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
local function DungeonKey(run) return run.name end
local bossLoot = {}
function RT.BossMarks(run, boss)
  local key = DungeonKey(run) .. "@" .. boss
  local m = bossLoot[key]
  if not m then
    m = { up = false, wish = false }
    local info = ns.DungeonInfo and ns.DungeonInfo(run.name)
    local db = ns.SearchDB and ns.SearchDB()
    if info and db then
      local want = Norm(boss)
      for npc, items in pairs(info.bosses or {}) do
        local n = db.N[npc] and db.N[npc][1]
        if n and Norm(n) == want then
          for _, id in ipairs(items) do
            local g = ns.GearItems and ns.GearItems[id]
            if g and ns.GearWornScore and g[3] > (ns.GearWornScore(g[1]) or 0) then m.up = m.up or id end
            if ns.OnWishlist and ns.OnWishlist(id) then m.wish = m.wish or id end
          end
        end
      end
    end
    bossLoot[key] = m
  end
  -- a quest in your log whose goal names the boss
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
  local want = Norm(boss)
  local quest
  for _, q in ipairs(RT.questText or {}) do if #want >= 4 and q[1]:find(want, 1, true) then quest = q[2] break end end
  return m.up, m.wish, quest
end
ns.On("REFRESH", function() wipe(bossLoot) end)
