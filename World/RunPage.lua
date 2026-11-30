local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- World > Dungeon runs: your last 50 runs (World/RunTracker.lua). Pick one: its time against your best, each boss's
-- moment, mobs, XP, gold, reputation, deaths, what you looted, and your damage there (from the damage meter).
---------------------------------------------------------------------------

local RT = ns.RunTracker
local GOLD, MUTED, WHITE, GREEN, RED = "|cffffd140", "|cff8f8f99", "|cffffffff", "|cff40ff60", "|cffff6060"
local j, list, lines
local sel = {}
local filter = "all"

-- the damage meter's record of the same visit
local function MeterRun(run)
  local m = ns.cdb and ns.cdb.meter
  if not m then return nil end
  local function near(b) return b and b.at and math.abs(b.at - run.t0) < 600 and (b.map == run.map or b.label == run.name) end
  if near(m.dungeon) then return m.dungeon end
  for _, b in ipairs(m.runs or {}) do if near(b) then return b end end
end

local function Show(run)
  j.box:Picture("Interface\\Icons\\INV_Misc_Key_03")
  local key = run.wing or run.name
  j.name:SetText(key)
  local best = ns.cdb.runBest and ns.cdb.runBest[key]
  local secs = RT.Elapsed(run)
  j.sub:SetText(MUTED .. date("%b %d %H:%M", run.t0) .. "   " .. (run.t1 and L["cleared in"] or L["time"]) .. " |r" .. WHITE .. RT.Clock(secs) .. "|r"
    .. (best and (MUTED .. "   " .. L["best"] .. " " .. RT.Clock(best.time) .. "|r") or ""))
  local out = {}
  out[#out + 1] = GOLD .. L["Bosses"] .. "|r"
  local shown = {}
  for i, rec in ipairs(RT.Bosses(run)) do
    local b = rec[1]
    local t = run.kills[b]
    local d = t and best and best.splits and best.splits[b] and (t - best.splits[b])
    out[#out + 1] = string.format("  %s%d|r  %s%s|r%s  %s%s", MUTED, i, t and WHITE or MUTED, b, rec[4] and (MUTED .. " (" .. L["rare"] .. ")|r") or "", t and RT.Clock(t) or (MUTED .. L["not killed"] .. "|r"),
      d and ("  " .. (d <= 0 and GREEN .. "-" or RED .. "+") .. RT.Clock(math.abs(d)) .. "|r") or "")
    shown[b] = true
  end
  for _, b in ipairs(run.order) do if not shown[b] then out[#out + 1] = "  " .. WHITE .. b .. "|r  " .. RT.Clock(run.kills[b]) end end
  out[#out + 1] = ""
  out[#out + 1] = GOLD .. L["The run"] .. "|r"
  out[#out + 1] = "  " .. L["mobs"] .. " " .. WHITE .. run.mobs .. "|r    " .. L["XP"] .. " " .. WHITE .. (run.xp or 0) .. "|r    " .. L["gold"] .. " " .. (ns.Money and ns.Money(run.gold or 0) or (run.gold or 0))
    .. "    " .. L["deaths"] .. " " .. ((run.deaths or 0) > 0 and RED or WHITE) .. (run.deaths or 0) .. "|r"
  for who, n in pairs(run.rep or {}) do out[#out + 1] = "  " .. who .. " " .. GREEN .. "+" .. n .. "|r" end
  local mr = MeterRun(run)
  if mr and ns.Meter then
    local dmg, taken = ns.Meter.Total(mr.dmg), ns.Meter.Total(mr.taken)
    out[#out + 1] = "  " .. L["your damage"] .. " " .. WHITE .. ns.Meter.Num(dmg) .. "|r" .. ((mr.secs or 0) > 0 and (MUTED .. " (" .. ns.Meter.Num(dmg / mr.secs) .. "/s in combat)|r") or "")
      .. "    " .. L["taken"] .. " " .. WHITE .. ns.Meter.Num(taken) .. "|r"
  end
  if #run.loot > 0 then
    out[#out + 1] = ""
    out[#out + 1] = GOLD .. L["Loot"] .. "|r"
    for _, id in ipairs(run.loot) do out[#out + 1] = "  " .. (ns.QualityColor and ns.QualityColor(id) or WHITE) .. (ns.ItemName and ns.ItemName(id) or id) .. "|r" end
  end
  lines:SetText(table.concat(out, "\n"))
  j.box:SetSize(64, 64)
end

local function Names()
  local o, seen = { { "all", L["Every dungeon"] } }, {}
  for _, r in ipairs(ns.cdb and ns.cdb.runs or {}) do
    local k = r.wing or r.name
    if k and not seen[k] then seen[k] = true; o[#o + 1] = { k, k } end
  end
  return o
end

local function Build(panel)
  j = ns.MakeJournal(panel, L["Pick a run on the left."])
  local tb = ns.Toolbar(j.left)
  tb:Dropdown(240, Names, function() return filter end, function(v) filter = v; j.selected = nil end)
  list = tb:List()
  j.list = list
  lines = j:Section(L["The run"], "GameFontHighlightSmall")
  j.onSelect = function(key) local r = sel[key]; if r then Show(r) end end
end

local function Refresh()
  if not list then return end
  local rows, keys, order = {}, {}, {}
  wipe(sel)
  local runs = ns.cdb and ns.cdb.runs or {}
  for i, r in ipairs(runs) do
    local k = r.wing or r.name
    if filter == "all" or filter == k then
      local key = "r" .. i
      sel[key] = r
      local total = 0
      for _, rec in ipairs(RT.Bosses(r)) do if not rec[4] then total = total + 1 end end
      local killed = 0
      for _ in pairs(r.kills) do killed = killed + 1 end
      rows[#rows + 1] = { 0, "Interface\\Icons\\INV_Misc_Key_03", (r.open and GOLD or WHITE) .. k .. "|r " .. MUTED .. date("%b %d", r.t0) .. "|r",
        MUTED .. (total > 0 and (killed .. "/" .. total .. "  ") or "") .. "|r" .. (r.t1 and GREEN or WHITE) .. RT.Clock(RT.Elapsed(r)) .. "|r", j:RowClick(key), j:RowHover(key) }
      keys[#rows] = key; order[#order + 1] = key
    end
  end
  if #rows == 0 then rows[1] = { 0, nil, MUTED .. L["No runs yet. Enter a dungeon and the tracker starts."] .. "|r", "" } end
  list:Set(rows)
  j:Rows(keys, order)
end
ns.RegisterTab("runs", L["Dungeon runs"], Build, Refresh)
