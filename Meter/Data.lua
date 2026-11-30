local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- Damage meter, the numbers (Untamed's own; Meter/Window.lua draws them, Meter/Pages.lua has the settings and the
-- history page). Everything comes from the game's own damage meter (C_DamageMeter): it records every fight as a
-- "session". During a fight its numbers are secret to add-ons (they can be shown, not added up), so the window shows
-- the running fight straight from the game, and once the fight is over Untamed reads the session and adds it to:
--   * the place you're in: the open world (from login to logout, or until you reset) or this dungeon run;
--   * the last fight (what the "Last fight" lists show);
--   * PvP: a fight with an enemy player in it, kept in its own short history.
-- A session can still grow a little after combat (a DoT ticking): it is read again then, and only the change is added.
-- Kept per character in UntamedCharDB.meter: the two places' totals, the last 20 dungeon runs and logins, PvP.
---------------------------------------------------------------------------

local M = {}
ns.Meter = M
M.KINDS = { "dmg", "taken", "heal" }

local function Secret(v) return ns.IsSecret and ns.IsSecret(v) end
local function E(group, name, fallback)
  local e = Enum and Enum[group]
  return (e and e[name]) or fallback
end
local TYPE = {
  dmg = function() return E("DamageMeterType", "DamageDone", 0) end,
  heal = function() return E("DamageMeterType", "HealingDone", 2) end,
  absorb = function() return E("DamageMeterType", "Absorbs", 4) end,
  taken = function() return E("DamageMeterType", "DamageTaken", 7) end,
  enemy = function() return E("DamageMeterType", "EnemyDamageTaken", 10) end,
  deaths = function() return E("DamageMeterType", "Deaths", 9) end,
}
M.TYPE = TYPE
function M.SessionType(kind) return E("DamageMeterSessionType", kind, kind == "Overall" and 0 or 1) end

local function Available() return C_DamageMeter and C_DamageMeter.GetCombatSessionFromID ~= nil end
M.Available = Available

---------------------------------------------------------------------------
-- settings and saved data
---------------------------------------------------------------------------
M.DEFAULTS = {
  shown = true, compact = false, tab = "dmg", sub = "total", groupKind = "dmg",
  pets = "tag",            -- your pet's skills: "tag" (in the list, named), "section", "merge" (into yours), "hide"
  lastBy = "source",       -- Last fight: "source" (one line each for you, your pet, the hawks) or "skill" (every skill)
  absorbs = true,          -- shields count as healing
  worldPerLogin = true,    -- the open world starts fresh at each login
  barHeight = 16, spacing = 1, fontSize = 11, icons = true, maxBars = 10, scale = 1, opacity = 0.85,
  clickThrough = false,    -- mouse passes through the window in combat
  numbers = "short",       -- "short" (12.3K) or "full" (12,345)
  fade = true, fadeAfter = 6,
  hideSolo = false, hideCombat = false, hidePvP = false, hideResting = false,
  worldTab = "", dungeonTab = "",  -- the tab to switch to on entering the place ("" = leave it)
  worldShow = true, dungeonShow = true,
  showPvPTab = true, showGroupTab = true,
  width = 300,
}
function M.Opt(k)
  local o = ns.db and ns.db.meter
  local v = o and o[k]
  if v == nil then v = M.DEFAULTS[k] end
  return v
end
function M.Set(k, v)
  ns.db.meter = ns.db.meter or {}
  ns.db.meter[k] = v
  if M.OnChange then M.OnChange(k) end
end

local function NewBucket(label)
  return { label = label, at = time and time() or 0, secs = 0, fights = 0,
    dmg = {}, taken = {}, heal = {}, group = { dmg = {}, taken = {}, heal = {} } }
end
M.NewBucket = NewBucket
local function Store()
  local c = ns.cdb
  if not c then return nil end
  c.meter = c.meter or {}
  local m = c.meter
  m.world = m.world or NewBucket(L["Open world"])
  m.runs = m.runs or {}
  m.logins = m.logins or {}
  m.pvpWorld = m.pvpWorld or {}
  m.pvpBG = m.pvpBG or {}
  m.kills = m.kills or { world = 0, bg = 0, deaths = 0, bgDeaths = 0 }
  return m
end
M.Store = Store

local function Empty(b) return not b or (b.fights or 0) == 0 end
local function Push(list, rec, max)
  table.insert(list, 1, rec)
  while #list > max do table.remove(list) end
end

---------------------------------------------------------------------------
-- where you are: "world" or "dungeon" (a party or raid instance); battlegrounds and arenas count as the world for
-- the totals and go to PvP as matches
---------------------------------------------------------------------------
local function Place()
  local inside, kind = false, nil
  if IsInInstance then inside, kind = IsInInstance() end
  if inside and (kind == "party" or kind == "raid") then return "dungeon", kind end
  return "world", kind
end
M.Place = Place

-- A dungeon run: entering the same dungeon again within 15 minutes goes on with it; another dungeon (or a reset)
-- puts the last run in the history and starts a new one.
local function CheckRun()
  local m = Store()
  if not m then return end
  local place = Place()
  if place ~= "dungeon" then
    if m.dungeon then m.dungeon.left = time() end
    return
  end
  local name, _, _, _, _, _, _, id = GetInstanceInfo()
  id = tonumber(id)
  local run = m.dungeon
  if run and run.map == id and (not run.left or time() - run.left < 900) then run.left = nil return end
  if run and not Empty(run) then Push(m.runs, run, 20) end
  run = NewBucket(name or L["Dungeon"])
  run.map, run.dungeon = id, true
  m.dungeon = run
  if M.OnChange then M.OnChange("run") end
end
M.CheckRun = CheckRun

---------------------------------------------------------------------------
-- reading a session
---------------------------------------------------------------------------
local function SpellName(id)
  local ok, n = pcall(function() return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) end)
  if ok and n and not Secret(n) then return n end
end
M.SpellName = SpellName
local function SpellIcon(id)
  local ok, t = pcall(function() return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id) end)
  return ok and t or nil
end
M.SpellIcon = SpellIcon

local function MyGUID() return UnitGUID and UnitGUID("player") end

-- the per-target details of a spell row: one table, or a list of them
local function Details(sp)
  local d = sp.combatSpellDetails
  if type(d) ~= "table" then return {} end
  if d.unitName ~= nil or d.amount ~= nil then return { d } end
  return d
end

-- one session's numbers, all plain (nil while any is secret): { secs, dmg = rows, taken = rows, heal = rows,
-- group = { dmg = {...}, taken = {...}, heal = {...} }, pvp = { players = {...}, kills = {...}, died } }
-- a row: { key, name, owner ("" = you), spell, a }
local function ReadSpells(id, kind)
  local ok, src = pcall(C_DamageMeter.GetCombatSessionSourceFromID, id, TYPE[kind](), MyGUID())
  if not ok or type(src) ~= "table" or type(src.combatSpells) ~= "table" then return {} end
  local rows = {}
  for _, sp in ipairs(src.combatSpells) do
    local a = sp.totalAmount
    if Secret(a) or Secret(sp.spellID) or Secret(sp.creatureName) then return nil end
    if type(a) == "number" and a > 0 then
      local name = SpellName(sp.spellID) or (L["Spell"] .. " " .. tostring(sp.spellID))
      local who = type(sp.creatureName) == "string" and sp.creatureName or ""
      local row = { name = name, spell = sp.spellID, a = a, owner = who }
      if kind == "taken" then
        -- what hit you, and who: the creature's name on the row, else the unit in its details
        row.owner = ""
        local from = who
        local cls
        for _, d in ipairs(Details(sp)) do
          if not Secret(d.unitName) and type(d.unitName) == "string" and d.unitName ~= "" then
            if from == "" then from = d.unitName end
            if not d.isMob and type(d.unitClassFilename) == "string" and d.unitClassFilename ~= "" then cls = d.unitClassFilename end
          end
        end
        row.from, row.cls = from ~= "" and from or L["Unknown"], cls
        row.key = row.name .. "@" .. row.from
      else
        -- a Summon Hawk row names no creature, but it's the hawks'
        if who == "" and name:find(L["Hawk"], 1, true) then row.owner = L["Hawks"] end
        row.key = row.name .. "@" .. row.owner
      end
      rows[#rows + 1] = row
    end
  end
  return rows
end

local function ReadGroup(id, kind)
  local ok, s = pcall(C_DamageMeter.GetCombatSessionFromID, id, TYPE[kind]())
  if not ok or type(s) ~= "table" or type(s.combatSources) ~= "table" then return {}, nil end
  local out = {}
  for _, c in ipairs(s.combatSources) do
    if Secret(c.totalAmount) or Secret(c.name) then return nil end
    if type(c.totalAmount) == "number" and c.totalAmount > 0 and type(c.name) == "string" then
      out[#out + 1] = { name = c.name, a = c.totalAmount, cls = c.classFilename, me = c.isLocalPlayer }
    end
  end
  local secs = s.durationSeconds
  if Secret(secs) then secs = nil end
  return out, secs
end

-- enemy players in a session (who you hurt, who hurt you, who died)
local function ReadPvP(id, taken)
  local players, kills, died = {}, {}, false
  for _, r in ipairs(taken or {}) do if r.cls then players[r.from] = r.cls end end
  local ok, s = pcall(C_DamageMeter.GetCombatSessionFromID, id, TYPE.enemy())
  if ok and type(s) == "table" and type(s.combatSources) == "table" then
    for _, c in ipairs(s.combatSources) do
      local cls, name = c.classFilename, c.name
      if not Secret(name) and type(name) == "string" and type(cls) == "string" and cls ~= "" and c.classification ~= "normal"
        and c.sourceDisplayType ~= E("DamageMeterSourceDisplayType", "Ally", 1) and not c.isLocalPlayer then
        players[name] = cls
      end
    end
  end
  local okD, d = pcall(C_DamageMeter.GetCombatSessionFromID, id, TYPE.deaths())
  if okD and type(d) == "table" and type(d.combatSources) == "table" then
    for _, c in ipairs(d.combatSources) do
      local name = c.name
      if c.isLocalPlayer then died = true
      elseif not Secret(name) and type(name) == "string" and players[name] then kills[#kills + 1] = { name = name, cls = players[name] } end
    end
  end
  if next(players) == nil then return nil end
  return { players = players, kills = kills, died = died }
end

local function ReadSession(id)
  local out = { group = {} }
  for _, kind in ipairs(M.KINDS) do
    local rows = ReadSpells(id, kind)
    if rows == nil then return nil end
    out[kind] = rows
  end
  if M.Opt("absorbs") then
    local ab = ReadSpells(id, "absorb")
    if ab == nil then return nil end
    for _, r in ipairs(ab) do out.heal[#out.heal + 1] = r end
  end
  local secs
  for _, kind in ipairs(M.KINDS) do
    local g, s = ReadGroup(id, kind)
    if g == nil then return nil end
    out.group[kind] = g
    secs = secs or s
  end
  if not secs and C_DamageMeter.GetSessionDurationSeconds then
    local ok, s = pcall(C_DamageMeter.GetSessionDurationSeconds, M.SessionType("Current"))
    if ok and not Secret(s) then secs = s end
  end
  out.secs = tonumber(secs) or 0
  out.pvp = ReadPvP(id, out.taken)
  return out
end
M.ReadSession = ReadSession

---------------------------------------------------------------------------
-- adding a session to a bucket (and taking an old reading of it back out when it is read again)
---------------------------------------------------------------------------
local function AddRows(into, rows, sign)
  for _, r in ipairs(rows or {}) do
    local e = into[r.key]
    if not e then
      e = { name = r.name, owner = r.owner, from = r.from, cls = r.cls, spell = r.spell, a = 0 }
      into[r.key] = e
    end
    e.a = e.a + sign * r.a
    if e.a <= 0.5 then into[r.key] = nil end
  end
end
local function AddGroup(into, rows, sign)
  for _, r in ipairs(rows or {}) do
    local e = into[r.name]
    if not e then e = { a = 0, cls = r.cls, me = r.me }; into[r.name] = e end
    e.a = e.a + sign * r.a
    if e.a <= 0.5 then into[r.name] = nil end
  end
end
local function Apply(b, s, sign)
  for _, kind in ipairs(M.KINDS) do
    AddRows(b[kind], s[kind], sign)
    b.group[kind] = b.group[kind] or {}
    AddGroup(b.group[kind], s.group[kind], sign)
  end
  b.secs = math.max(0, (b.secs or 0) + sign * (s.secs or 0))
  b.fights = math.max(0, (b.fights or 0) + sign)
end
M.ApplySession = Apply

-- the sessions read this login: [sessionID] = { data, bucket key, sig }. Saved, so a /reload (the game keeps its
-- sessions) doesn't count them twice; a new login starts it over.
local read = {}
local function Read()
  local m = Store()
  if m then m.read = m.read or {}; read = m.read end
  return read
end
M.last = nil
M.lastPvP = nil

local function BucketFor(key)
  local m = Store()
  if key == "dungeon" then return m.dungeon end
  if key == "world" then return m.world end
  return nil   -- "gone": counted in a total that was reset since
end

-- a PvP fight: kept with your damage, what each player did to you, your healing, kills and deaths
local function NotePvP(id, s, kind)
  local m = Store()
  local p = s.pvp
  local dmg, heal = 0, 0
  for _, r in ipairs(s.dmg) do dmg = dmg + r.a end
  for _, r in ipairs(s.heal) do heal = heal + r.a end
  local taken = {}
  for _, r in ipairs(s.taken) do
    if p.players[r.from] then
      local t = taken[r.from] or { a = 0, cls = r.cls, spells = {} }
      t.a = t.a + r.a
      t.spells[r.name] = (t.spells[r.name] or 0) + r.a
      taken[r.from] = t
    end
  end
  local zone = GetRealZoneText and GetRealZoneText() or ""
  local bg = kind == "pvp" or kind == "arena"
  local rec = { at = time(), zone = zone, secs = s.secs, dmg = dmg, heal = heal, taken = taken, kills = p.kills, died = p.died,
    mine = s.dmg, sid = id }
  local k = m.kills
  if bg then
    k.bg = k.bg + #p.kills; if p.died then k.bgDeaths = k.bgDeaths + 1 end
    local match = m.match
    if not match then
      match = { at = time(), zone = zone, fights = {}, kills = {}, deaths = 0, dmg = 0, heal = 0, takenA = 0, secs = 0, bg = true }
      m.match = match
    end
    table.insert(match.fights, rec)
    for _, x in ipairs(p.kills) do match.kills[#match.kills + 1] = x end
    if p.died then match.deaths = match.deaths + 1 end
    match.dmg, match.heal, match.secs = match.dmg + dmg, match.heal + heal, match.secs + (s.secs or 0)
    for _, t in pairs(taken) do match.takenA = match.takenA + t.a end
  else
    k.world = k.world + #p.kills; if p.died then k.deaths = k.deaths + 1 end
    Push(m.pvpWorld, rec, 5)
  end
  M.sessionKills = (M.sessionKills or 0) + #p.kills
  M.sessionDeaths = (M.sessionDeaths or 0) + (p.died and 1 or 0)
  M.lastPvP = rec
end

-- leaving a battleground or arena files the match
local function EndMatch()
  local m = Store()
  if m and m.match and Place() == "world" and select(2, IsInInstance()) ~= "pvp" and select(2, IsInInstance()) ~= "arena" then
    Push(m.pvpBG, m.match, 10)
    m.match = nil
  end
end
M.EndMatch = EndMatch

-- read every session the game has that isn't read yet, or that has changed
function M.Update()
  if not Available() or (InCombatLockdown and InCombatLockdown()) then return false end
  local m = Store()
  if not m then return false end
  local ok, list = pcall(C_DamageMeter.GetAvailableCombatSessions)
  if not ok or type(list) ~= "table" then return false end
  local changed = false
  Read()
  for _, info in ipairs(list) do
    local id = info.sessionID
    if type(id) == "number" and not Secret(id) then
      local s = ReadSession(id)
      if s then
        local old = read[id]
        local same = old and old.sig == M.Sig(s)
        if not same then
          local place, kind = Place()
          local key = old and old.key or place
          local b = BucketFor(key)
          if b then
            if old then Apply(b, old.data, -1) end
            Apply(b, s, 1)
          end
          read[id] = { data = s, key = key, sig = M.Sig(s) }
          if not old or id >= (M.lastID or 0) then M.last, M.lastID = s, id end
          if s.pvp and not (old and old.data.pvp) then NotePvP(id, s, kind) end
          changed = true
        end
      end
    end
  end
  return changed
end

-- a short fingerprint of a reading (to see whether the session grew)
function M.Sig(s)
  local t = 0
  for _, kind in ipairs(M.KINDS) do for _, r in ipairs(s[kind]) do t = t + r.a end end
  return t .. ":" .. (s.secs or 0)
end

---------------------------------------------------------------------------
-- resets
---------------------------------------------------------------------------
function M.Reset(what)
  local m = Store()
  if not m then return end
  if what == "world" or what == "all" then
    if not Empty(m.world) then Push(m.logins, m.world, 20) end
    m.world = NewBucket(L["Open world"])
  end
  if what == "dungeon" or what == "all" then
    if m.dungeon and not Empty(m.dungeon) then Push(m.runs, m.dungeon, 20) end
    m.dungeon = nil
    if Place() == "dungeon" then CheckRun() end
  end
  if what == "all" then M.last, M.lastPvP = nil, nil end
  -- what the game's meter holds was already counted: don't count it again
  for _, r in pairs(Read()) do
    if what == "all" or r.key == what then r.key = "gone" end
  end
  if M.OnChange then M.OnChange("reset") end
end

-- a new login (not a /reload): last login's open world goes to the history
function M.NewLogin()
  local m = Store()
  if not m then return end
  if M.Opt("worldPerLogin") then
    if not Empty(m.world) then m.world.until_ = m.world.until_ or m.world.last or time(); Push(m.logins, m.world, 20) end
    m.world = NewBucket(L["Open world"])
  end
  m.world.login = true
  m.read = {}
  read = m.read
end

---------------------------------------------------------------------------
-- lists for the window: sorted rows { label, a, perSec, pct, icon, cls, owner, section } and the total
---------------------------------------------------------------------------
local PET_COLOR = "|cffffa040"
local function Sorted(map, secs, kind)
  local pets = M.Opt("pets")
  local rows, total = {}, 0
  local merged = {}
  for _, e in pairs(map or {}) do
    local mine = (e.owner or "") == ""
    if kind == "taken" or mine or pets ~= "hide" then
      local label, key = e.name, e.name .. "@" .. (e.owner or "")
      if kind == "taken" then label = e.name .. " |cff9a9aa8(" .. (e.from or "?") .. ")|r"; key = e.name .. "@" .. (e.from or "")
      elseif not mine and pets == "merge" then key = e.name .. "@"
      elseif not mine and pets == "tag" then label = e.name .. " " .. PET_COLOR .. "(" .. e.owner .. ")|r" end
      local r = merged[key]
      if not r then
        r = { label = label, a = 0, spell = e.spell, owner = (kind ~= "taken" and not mine and pets ~= "merge") and e.owner or nil, from = e.from, cls = e.cls }
        merged[key] = r
        rows[#rows + 1] = r
      end
      r.a = r.a + e.a
      total = total + e.a
    end
  end
  for _, r in ipairs(rows) do
    r.pct = total > 0 and r.a / total * 100 or 0
    r.perSec = (secs or 0) > 0 and r.a / secs or nil
    r.icon = r.spell and SpellIcon(r.spell)
  end
  if pets == "section" and kind ~= "taken" then
    table.sort(rows, function(a, b)
      if (a.owner or "") ~= (b.owner or "") then return (a.owner or "") < (b.owner or "") end
      return a.a > b.a
    end)
  else
    table.sort(rows, function(a, b) return a.a > b.a end)
  end
  return rows, total
end
M.Sorted = Sorted

-- One line per source: you, your pet (by name), the hawks, each the sum of its skills; hover a line for its skills.
local function SourceRows(map, secs, kind)
  local by, rows, total = {}, {}, 0
  local _, myClass = UnitClass("player")
  local hawkWord = (L["Hawk"] or "Hawk"):lower()
  for _, e in pairs(map or {}) do
    local who = e.owner or ""
    -- one line for the hawks, whether the game named one "Hawk" or they were added up as "Hawks" (2.72.0)
    if who ~= "" and who:lower():sub(1, #hawkWord) == hawkWord then who = L["Hawks"] end
    local r = by[who]
    if not r then
      r = { owner = who ~= "" and who or nil, a = 0, spells = {}, cls = who == "" and myClass or nil,
        label = who == "" and L["You"] or (PET_COLOR .. who .. "|r") }
      by[who] = r
      rows[#rows + 1] = r
    end
    r.a = r.a + e.a
    r.spells[#r.spells + 1] = { name = e.name, a = e.a, spell = e.spell }
    total = total + e.a
  end
  for _, r in ipairs(rows) do
    table.sort(r.spells, function(a, b) return a.a > b.a end)
    r.pct = total > 0 and r.a / total * 100 or 0
    r.perSec = (secs or 0) > 0 and r.a / secs or nil
    if r.owner then r.icon = r.spells[1] and r.spells[1].spell and SpellIcon(r.spells[1].spell)
    elseif myClass then r.icon = "Interface\\Icons\\ClassIcon_" .. myClass:sub(1, 1) .. myClass:sub(2):lower() end
    local tip = { r.owner or L["You"] }
    for i, sp in ipairs(r.spells) do
      if i > 12 then tip[#tip + 1] = string.format(L["and %d more"], #r.spells - 12) break end
      tip[#tip + 1] = sp.name .. "  |cffffffff" .. M.Num(sp.a) .. "|r  |cff9a9aa8" .. (r.a > 0 and math.floor(sp.a / r.a * 100 + 0.5) or 0) .. "%|r"
    end
    r.tip = tip
  end
  table.sort(rows, function(a, b) return a.a > b.a end)
  return rows, total
end
M.SourceRows = SourceRows

local function GroupRows(map, secs)
  local rows, total = {}, 0
  for name, e in pairs(map or {}) do rows[#rows + 1] = { label = name, a = e.a, cls = e.cls, me = e.me }; total = total + e.a end
  for _, r in ipairs(rows) do r.pct = total > 0 and r.a / total * 100 or 0; r.perSec = (secs or 0) > 0 and r.a / secs or nil end
  table.sort(rows, function(a, b) return a.a > b.a end)
  return rows, total
end
M.GroupRows = GroupRows

-- a bucket as a "session" for the lists (same shape the last fight has, in maps)
function M.Rows(bucket, kind, groupKind)
  if not bucket then return {}, 0, 0 end
  local secs = bucket.secs or 0
  if kind == "group" then return GroupRows(bucket.group and bucket.group[groupKind or "dmg"], secs), secs end
  local rows, total = Sorted(bucket[kind], secs, kind)
  return rows, total, secs
end

-- the last fight, as a bucket
function M.LastBucket()
  local s = M.last
  if not s then return nil end
  local b = NewBucket(L["Last fight"])
  Apply(b, s, 1)
  return b
end

-- who hit you, biggest first: { { name, a, cls, spells = { { name, a } } } }
function M.Attackers(bucket)
  local by, list = {}, {}
  for _, e in pairs(bucket and bucket.taken or {}) do
    local w = by[e.from or "?"]
    if not w then w = { name = e.from or "?", a = 0, cls = e.cls, spells = {} }; by[w.name] = w; list[#list + 1] = w end
    w.a = w.a + e.a
    w.spells[#w.spells + 1] = { name = e.name, a = e.a }
  end
  table.sort(list, function(a, b) return a.a > b.a end)
  for _, w in ipairs(list) do table.sort(w.spells, function(a, b) return a.a > b.a end) end
  return list
end

function M.Total(map)
  local t = 0
  for _, e in pairs(map or {}) do t = t + (e.a or 0) end
  return t
end

-- numbers, the way the settings say
function M.Num(n)
  if not n then return "" end
  if M.Opt("numbers") == "full" then
    n = math.floor(n + 0.5)
    local s = tostring(n)
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
  end
  if n >= 1e6 then return string.format("%.2fM", n / 1e6) end
  if n >= 1e4 then return string.format("%.1fK", n / 1e3) end
  return tostring(math.floor(n + 0.5))
end

---------------------------------------------------------------------------
-- events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
local pending, at = false, 0
ns.On("LOGIN", function()
  if not Available() then return end
  Store()
  for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "DAMAGE_METER_COMBAT_SESSION_UPDATED",
    "DAMAGE_METER_CURRENT_SESSION_UPDATED", "DAMAGE_METER_RESET", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_LOGOUT" }) do
    pcall(ev.RegisterEvent, ev, e)
  end
end)
ev:SetScript("OnEvent", function(_, event, a1, a2)
  if event == "PLAYER_ENTERING_WORLD" then
    if a1 and not a2 then M.NewLogin() end   -- (isInitialLogin, isReloadingUi)
    CheckRun(); EndMatch()
    if M.OnPlace then M.OnPlace() end
  elseif event == "ZONE_CHANGED_NEW_AREA" then
    CheckRun(); EndMatch()
    if M.OnPlace then M.OnPlace() end
  elseif event == "DAMAGE_METER_RESET" then
    wipe(Read())
    M.lastID = 0
  elseif event == "PLAYER_LOGOUT" then
    local m = Store()
    if m and m.world then m.world.last = time() end
  elseif event == "PLAYER_REGEN_DISABLED" then
    if M.OnCombat then M.OnCombat(true) end
    return
  end
  if event == "PLAYER_REGEN_ENABLED" and M.OnCombat then M.OnCombat(false) end
  pending, at = true, GetTime() + 0.4
end)
ev:SetScript("OnUpdate", function()
  if not pending or GetTime() < at then return end
  if InCombatLockdown and InCombatLockdown() then return end
  pending = false
  local ok, changed = pcall(M.Update)
  if not ok then M.error = tostring(changed) end
  if ok and changed and M.OnChange then M.OnChange("data") end
end)
M.Live = function() return InCombatLockdown and InCombatLockdown() end
