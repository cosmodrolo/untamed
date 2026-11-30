local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- Damage meter, the pages in Untamed's window:
--   * History (Hunter section): your dungeon runs (this one and the last 20), your logins (this one and the last 20,
--     the open world from login to logout) and your PvP fights; pick one and see it skill by skill, by attacker,
--     by healing, and each group member's share.
--   * Settings (the cog): the window's look, what it shows, when it hides, presets and resets.
---------------------------------------------------------------------------

local M = ns.Meter
local C = ns.C
local GOLD, MUTED, WHITE = "|cffffd140", "|cff8f8f99", "|cffffffff"

---------------------------------------------------------------------------
-- History
---------------------------------------------------------------------------
local j, list, buttons, lines
local hopt = { kind = "dungeon", show = "dmg" }
local sel = {}
local KINDS = { { "dungeon", L["Dungeon runs"] }, { "world", L["Logins (open world)"] }, { "pvp", L["PvP"] } }

local function When(b)
  local from = b.at and date("%b %d %H:%M", b.at) or "?"
  return from
end
local function Dur(s)
  s = math.floor(s or 0)
  if s >= 3600 then return string.format("%dh %02dm", math.floor(s / 3600), math.floor(s % 3600 / 60)) end
  return string.format("%dm %02ds", math.floor(s / 60), s % 60)
end

local function ShowBucket(b, label)
  j.box:Picture(hopt.show == "taken" and "Interface\\Icons\\Ability_Warrior_DefensiveStance" or hopt.show == "heal" and "Interface\\Icons\\Spell_Holy_Heal"
    or hopt.show == "group" and "Interface\\Icons\\INV_Misc_GroupNeedMore" or "Interface\\Icons\\Ability_Hunter_RunningShot")
  j.name:SetText(label)
  j.sub:SetText(MUTED .. When(b) .. "   " .. string.format(L["%d fights, %s in combat"], b.fights or 0, Dur(b.secs)) .. "|r")
  local out = {}
  local function Rows(rows, total)
    out[#out + 1] = GOLD .. L["Total"] .. "|r " .. WHITE .. M.Num(total) .. "|r" .. ((b.secs or 0) > 0 and (MUTED .. "   " .. M.Num(total / b.secs) .. "/s|r") or "")
    out[#out + 1] = ""
    for i, r in ipairs(rows) do
      if i > 40 then out[#out + 1] = MUTED .. string.format(L["and %d more"], #rows - 40) .. "|r" break end
      out[#out + 1] = string.format("%s  %s%s|r  %s%.1f%%|r", r.label, WHITE, M.Num(r.a), MUTED, r.pct or 0)
    end
    if #rows == 0 then out[#out + 1] = MUTED .. L["Nothing here."] .. "|r" end
  end
  if hopt.show == "group" then
    for _, k in ipairs({ { "dmg", L["Damage"] }, { "heal", L["Healing"] }, { "taken", L["Damage taken"] } }) do
      local rows, total = M.GroupRows(b.group and b.group[k[1]], b.secs)
      out[#out + 1] = GOLD .. k[2] .. "|r"
      for _, r in ipairs(rows) do out[#out + 1] = string.format("  %s  %s%s|r  %s%.1f%%|r", M.ClassName(r.label, r.cls), WHITE, M.Num(r.a), MUTED, r.pct) end
      if #rows == 0 then out[#out + 1] = "  " .. MUTED .. L["Nothing here."] .. "|r" end
      out[#out + 1] = ""
    end
  else
    local rows, total = M.Sorted(b[hopt.show], b.secs, hopt.show)
    Rows(rows, total)
  end
  lines:SetText(table.concat(out, "\n"))
end

local function ShowPvP(f)
  j.box:Picture("Interface\\Icons\\Ability_Warrior_Challange")
  j.name:SetText((f.bg and L["Match"] or L["Fight"]) .. ": " .. (f.zone or ""))
  j.sub:SetText(MUTED .. date("%b %d %H:%M", f.at or 0) .. "   " .. Dur(f.secs) .. "|r")
  local out = {}
  local kills = {}
  for _, x in ipairs(f.kills or {}) do kills[#kills + 1] = M.ClassName(x.name, x.cls) end
  out[#out + 1] = GOLD .. L["Kills"] .. "|r " .. (#kills > 0 and table.concat(kills, ", ") or (MUTED .. L["none"] .. "|r"))
  if f.bg then out[#out + 1] = GOLD .. L["Deaths"] .. "|r " .. (f.deaths or 0) elseif f.died then out[#out + 1] = "|cffff5050" .. L["You died in this fight."] .. "|r" end
  out[#out + 1] = ""
  local rec = f.bg and { secs = f.secs, dmg = f.dmg, heal = f.heal, taken = M.MatchTaken(f) } or f
  for _, r in ipairs(M.PvPDetail(rec)) do
    out[#out + 1] = string.format("%s  %s%s|r  %s%s/s|r", r.label, WHITE, M.Num(r.a), MUTED, M.Num(r.perSec or 0))
    if r.tip then for k = 2, math.min(#r.tip, 6) do out[#out + 1] = "      " .. MUTED .. r.tip[k] .. "|r" end end
  end
  lines:SetText(table.concat(out, "\n"))
end

local function HistBuild(panel)
  j = ns.MakeJournal(panel, L["Pick a run, a login or a fight on the left."])
  local tb = ns.Toolbar(j.left)
  tb:Dropdown(220, KINDS, function() return hopt.kind end, function(v) hopt.kind = v; j.selected = nil end)
  list = tb:List()
  j.list = list
  local function Show(k) return function() hopt.show = k; if j.selected and j.onSelect then j.onSelect(j.selected) end end end
  buttons = j:Buttons({
    { L["My damage"], 100, Show("dmg") }, { L["Damage taken"], 110, Show("taken") }, { L["My healing"], 100, Show("heal") }, { L["Group"], 70, Show("group") },
  })
  lines = j:Section(L["Skill by skill"], "GameFontHighlightSmall")
  j.onSelect = function(key)
    local s = sel[key]
    if not s then return end
    for _, b in ipairs(buttons) do b:SetShown(not s.pvp) end
    if s.pvp then ShowPvP(s.pvp) else ShowBucket(s.bucket, s.label) end
    j.box:SetSize(64, 64)
  end
end

local function HistRefresh()
  if not list then return end
  local m = M.Store()
  local rows, keys, order = {}, {}, {}
  wipe(sel)
  local function Row(key, icon, left, right, what)
    sel[key] = what
    rows[#rows + 1] = { 0, icon, left, right, j:RowClick(key), j:RowHover(key) }
    keys[#rows] = key; order[#order + 1] = key
  end
  if not m then
    rows[1] = { 0, nil, MUTED .. L["The game's damage meter isn't available here."] .. "|r", "" }
  elseif hopt.kind == "dungeon" then
    if m.dungeon then Row("cur", "Interface\\Icons\\INV_Misc_Key_03", GOLD .. m.dungeon.label .. "|r " .. MUTED .. L["(now)"] .. "|r", MUTED .. When(m.dungeon) .. "|r", { bucket = m.dungeon, label = m.dungeon.label }) end
    for i, b in ipairs(m.runs) do Row("r" .. i, "Interface\\Icons\\INV_Misc_Key_03", WHITE .. (b.label or L["Dungeon"]) .. "|r", MUTED .. When(b) .. "|r", { bucket = b, label = b.label or L["Dungeon"] }) end
    if not m.dungeon and #m.runs == 0 then rows[#rows + 1] = { 0, nil, MUTED .. L["No dungeon runs yet."] .. "|r", "" } end
  elseif hopt.kind == "world" then
    Row("now", "Interface\\Icons\\INV_Misc_Map_01", GOLD .. L["This login"] .. "|r", MUTED .. When(m.world) .. "|r", { bucket = m.world, label = L["This login"] })
    for i, b in ipairs(m.logins) do Row("l" .. i, "Interface\\Icons\\INV_Misc_Map_01", WHITE .. L["Login"] .. "|r", MUTED .. When(b) .. "|r", { bucket = b, label = L["Login"] .. " " .. When(b) }) end
  else
    rows[#rows + 1] = { 0, nil, GOLD .. string.format(L["This login: %d kills, %d deaths"], M.sessionKills or 0, M.sessionDeaths or 0) .. "|r", "", nil, nil, { header = true } }
    rows[#rows + 1] = { 0, nil, MUTED .. L["Open world, last 5"] .. "|r", "" }
    for i, f in ipairs(m.pvpWorld) do Row("w" .. i, "Interface\\Icons\\Ability_Warrior_Challange", WHITE .. (f.zone or "?") .. "|r" .. (f.died and " |cffff5050" .. L["died"] .. "|r" or ""), MUTED .. M.Ago(f.at) .. "|r", { pvp = f }) end
    rows[#rows + 1] = { 0, nil, MUTED .. L["Battlegrounds and arenas, last 10"] .. "|r", "" }
    if m.match then Row("bgnow", "Interface\\Icons\\INV_BannerPVP_02", GOLD .. (m.match.zone or "") .. "|r " .. MUTED .. L["(now)"] .. "|r", "", { pvp = m.match }) end
    for i, f in ipairs(m.pvpBG) do Row("b" .. i, "Interface\\Icons\\INV_BannerPVP_02", WHITE .. (f.zone or "?") .. "|r", MUTED .. string.format(L["%d kills, %d deaths"], #(f.kills or {}), f.deaths or 0) .. "|r", { pvp = f }) end
  end
  list:Set(rows)
  j:Rows(keys, order)
end
ns.RegisterTab("meterhist", L["Damage history"], HistBuild, HistRefresh)

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
local spage
local function SBuild(panel)
  spage = panel
  local body, fit = ns.ScrollBody(panel)
  panel:HookScript("OnShow", function() if fit then fit() end end)
  local y = -8
  local function Head(text)
    local h = ns.MakeHeading(body, text)
    h:SetPoint("TOPLEFT", 10, y)
    y = y - 26
  end
  local function Check(label, key, tip, x)
    local c = ns.MakeCheck(body, label, x or 12, y, function() return M.Opt(key) end, function(v) M.Set(key, v and true or false) end, tip)
    if not x then y = y - 24 end
    return c
  end
  local function Choice(label, key, opts, tip)
    local fs = body:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", 14, y - 5)
    fs:SetText(label)
    local d = ns.MakeDropdown(body, 240, opts, function() return M.Opt(key) end, function(v) M.Set(key, v) end, tip)
    d:SetPoint("TOPLEFT", 230, y)
    y = y - 30
  end
  local function Number(label, key, lo, hi, step, fmt)
    local fs = body:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", 14, y - 5)
    local function Show() fs:SetText(label .. ": " .. GOLD .. string.format(fmt or "%d", M.Opt(key) * (fmt == "%d%%" and 100 or 1)) .. "|r") end
    Show()
    local minus = ns.MakeButton(body, "-", 30, function() M.Set(key, math.max(lo, M.Opt(key) - step)); Show() end)
    minus:SetPoint("TOPLEFT", 230, y)
    local plus = ns.MakeButton(body, "+", 30, function() M.Set(key, math.min(hi, M.Opt(key) + step)); Show() end)
    plus:SetPoint("LEFT", minus, "RIGHT", 4, 0)
    y = y - 30
  end
  local TABOPTS = { { "", L["Leave it as it is"] }, { "dmg:total", L["Damage, total"] }, { "dmg:last", L["Damage, last fight"] },
    { "taken:total", L["Taken, total"] }, { "heal:total", L["Heal, total"] }, { "group:total", L["Group, total"] }, { "group:last", L["Group, last fight"] } }

  Head(L["The window"])
  Check(L["Show the damage meter"], "shown", L["Also /ut dmg."])
  Check(L["Compact: bars only"], "compact", L["Right-click a bar for the next tab, Shift + right-click for Total / Last fight. Hover the window for its buttons."])
  Check(L["Fade out of combat"], "fade", L["A few seconds after a fight the window fades; the mouse brings it back."])
  Check(L["Mouse passes through it in combat"], "clickThrough", L["So it never takes a click meant for the world."])
  Number(L["Scale"], "scale", 0.6, 2, 0.05, "%d%%")
  Number(L["Opacity"], "opacity", 0.2, 1, 0.05, "%d%%")
  Number(L["Bar height"], "barHeight", 10, 30, 1)
  Number(L["Space between bars"], "spacing", 0, 8, 1)
  Number(L["Text size"], "fontSize", 8, 18, 1)
  Number(L["Most bars"], "maxBars", 3, 40, 1)
  Check(L["Skill icons"], "icons")
  Choice(L["Numbers"], "numbers", { { "short", L["Short (12.3K)"] }, { "full", L["Full (12,345)"] } })

  Head(L["What it counts"])
  Choice(L["Your pet's skills"], "pets", { { "tag", L["In the list, with its name"] }, { "section", L["In a section of their own"] },
    { "merge", L["Added to your own skills"] }, { "hide", L["Hidden"] } }, L["Your pet, the hawks and any other creature of yours."])
  Choice(L["Last fight shows"], "lastBy", { { "source", L["One line each: you, your pet, the hawks"] }, { "skill", L["Every skill"] } },
    L["One line each: what you, your pet and the hawks did in the fight, added up; hover a line for its skills. During the fight itself the list is every skill (the game keeps the numbers secret until it ends, so they can't be added up yet)."])
  Check(L["Shields count as healing"], "absorbs")
  Check(L["Group tab"], "showGroupTab")
  Check(L["PvP tab"], "showPvPTab", L["Fights with enemy players: the last 5 in the open world and the last 10 battlegrounds and arenas."])

  Head(L["When it shows"])
  Check(L["In the open world"], "worldShow")
  Check(L["In dungeons and raids"], "dungeonShow")
  Check(L["Hide when you're alone"], "hideSolo")
  Check(L["Hide in combat"], "hideCombat")
  Check(L["Hide in battlegrounds and arenas"], "hidePvP")
  Check(L["Hide while resting (inns, cities)"], "hideResting")
  Choice(L["Entering the open world"], "worldTab", TABOPTS, L["The tab the window switches to."])
  Choice(L["Entering a dungeon"], "dungeonTab", TABOPTS, L["The tab the window switches to."])

  Head(L["Resets"])
  Check(L["The open world starts fresh at each login"], "worldPerLogin", L["Off: it keeps adding up until you reset it. Either way each login is kept in the history."])
  local r1 = ns.MakeButton(body, L["Reset the open world"], 180, function() M.Reset("world"); ns.Print(L["Damage meter reset."]) end)
  r1:SetPoint("TOPLEFT", 12, y)
  local r2 = ns.MakeButton(body, L["Reset the dungeon"], 160, function() M.Reset("dungeon"); ns.Print(L["Damage meter reset."]) end)
  r2:SetPoint("LEFT", r1, "RIGHT", 6, 0)
  local r3 = ns.MakeButton(body, L["Reset everything"], 160, function() M.Reset("all"); ns.Print(L["Damage meter reset."]) end)
  r3:SetPoint("LEFT", r2, "RIGHT", 6, 0)
  y = y - 34
  local pos = ns.MakeButton(body, L["Put the window back in its place"], 260, function() M.Set("pos", nil); M.Set("width", M.DEFAULTS.width); if M.Refresh then M.Refresh() end end)
  pos:SetPoint("TOPLEFT", 12, y)
  y = y - 34
  local hint = body:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", 12, y)
  hint:SetPoint("RIGHT", body, "RIGHT", -12, 0)
  hint:SetJustifyH("LEFT")
  hint:SetText(L["The numbers come from the game's own damage meter. In a fight the game keeps them secret to add-ons, so the window shows the running fight straight from the game and adds it to the totals once the fight is over. Drag the title bar to move the window, its corner to make it wider."])
  y = y - 50
  body:SetHeight(-y + 20)
  if fit then fit() end
end
local function SRefresh() end
ns.RegisterTab("meter", L["Damage meter"], SBuild, SRefresh)
