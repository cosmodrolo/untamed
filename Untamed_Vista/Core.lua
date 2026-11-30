--------------------------------------------------------------------------------
-- Forever Vista: reading and changing the game's graphics settings (console variables).
--   Your settings the first time Vista loads are saved once ("your original settings") and can be
--   put back any time. Before every preset, the settings it changes are saved for Undo.
--   Changes wait until the end of a fight. Each change is read back: when the game keeps a
--   different value (a limit on this client or this computer), the window says so.
--------------------------------------------------------------------------------

local _, ns = ...

ns.queue = {}

-- (chat lines come from Untamed, as "Graphics: ...")
function ns.Print(msg)
	local U = _G.UntamedNS
	if U and U.Print then U.Print("Graphics: " .. msg) else DEFAULT_CHAT_FRAME:AddMessage("Graphics: " .. msg) end
end

local function Get(cvar)
	local ok, v = pcall(C_CVar and C_CVar.GetCVar or GetCVar, cvar)
	if ok and v ~= nil and not (issecretvalue and issecretvalue(v)) then return v end
end
ns.Get = Get

function ns.Exists(cvar) return Get(cvar) ~= nil end

-- the same value? (numbers compared as numbers; "3,0" as text)
function ns.Same(a, b)
	if a == nil or b == nil then return false end
	local x, y = tonumber(a), tonumber(b)
	if x and y then return math.abs(x - y) < 0.001 end
	return tostring(a) == tostring(b)
end

-- can this computer use this value (the game's own check, for its quality settings)
function ns.Supported(row, v)
	if row.scale and tonumber(v) then
		v = tonumber(v)
		local lo = GetMinRenderScale and GetMinRenderScale()
		local hi = GetMaxRenderScale and GetMaxRenderScale()
		if (lo and v < lo - 0.001) or (hi and v > hi + 0.001) then return false end
	end
	if row.blizz and IsGraphicsSettingValueSupported then
		local ok, err = pcall(IsGraphicsSettingValueSupported, row.cvar, tonumber(v) or v, false)
		if ok and err then return false end
	end
	return true
end

function ns.Options(row)
	if row._opts then return row._opts end
	local out = {}
	for _, o in ipairs(row.options) do if ns.Supported(row, o[1]) then out[#out + 1] = o end end
	row._opts = out
	return out
end

-- which option is on now: index, and the raw value (index nil = something else, a "custom" value)
function ns.Index(row)
	local cur = Get(row.cvar)
	for i, o in ipairs(ns.Options(row)) do if ns.Same(cur, o[1]) then return i, cur end end
	return nil, cur
end

-- the nearest option for a custom value, so left / right step from there
function ns.Nearest(row, cur)
	local n, best, bestD = tonumber(cur), 1, math.huge
	if not n then return 1 end
	for i, o in ipairs(ns.Options(row)) do
		local d = math.abs((tonumber(o[1]) or 0) - n)
		if d < bestD then best, bestD = i, d end
	end
	return best
end

local ROWS = {}
for _, p in ipairs(ns.PAGES) do for _, r in ipairs(p.rows) do ROWS[r.cvar] = r end end
ns.ROWS = ROWS

-- every setting Vista can change
function ns.AllCVars()
	local list, seen = {}, {}
	local function add(c) if not seen[c] then seen[c] = true list[#list + 1] = c end end
	for _, p in ipairs(ns.PAGES) do for _, r in ipairs(p.rows) do add(r.cvar) end end
	for _, pr in ipairs(ns.PRESETS) do for _, s in ipairs(pr.set) do add(s[1]) end end
	return list
end

function ns.Snapshot(cvars)
	local t = {}
	for _, c in ipairs(cvars or ns.AllCVars()) do t[c] = Get(c) end
	return t
end

-- change one setting now; returns what the game kept
local function SetNow(cvar, v)
	if not ns.Exists(cvar) then return nil end
	pcall(C_CVar and C_CVar.SetCVar or SetCVar, cvar, tostring(v))
	local kept = Get(cvar)
	ns.kept = ns.kept or {}
	ns.kept[cvar] = (not ns.Same(kept, v)) and kept or nil
	return kept
end

-- change one setting (after the fight, if you're in one)
function ns.Set(cvar, v)
	if InCombatLockdown and InCombatLockdown() then
		ns.queue[#ns.queue + 1] = { cvar, v }
		return "queued"
	end
	SetNow(cvar, v)
	if ns.Changed then ns.Changed() end
	return ns.kept and ns.kept[cvar] and "kept" or "ok"
end

-- for a quality setting this computer can't take, the next one down it can
local function Fit(cvar, v)
	local row = ROWS[cvar]
	if not row then return v end
	if ns.Supported(row, v) then return v end
	local best
	for _, o in ipairs(ns.Options(row)) do
		local x = tonumber(o[1])
		if x and tonumber(v) and x <= tonumber(v) then best = o[1] end
	end
	return best
end

-- a list of { cvar, value }: saved for Undo first, then changed in order
function ns.ApplyList(list, name)
	if InCombatLockdown and InCombatLockdown() then
		ns.Print("In a fight: " .. name .. " goes on when it ends.")
		ns.pending = { list, name }
		return
	end
	local undo = {}
	for _, s in ipairs(list) do if ns.Exists(s[1]) and undo[s[1]] == nil then undo[s[1]] = Get(s[1]) end end
	ns.db.undo = { name = name, values = undo }
	local changed, kept = 0, 0
	for _, s in ipairs(list) do
		local v = Fit(s[1], s[2])
		if v ~= nil and ns.Exists(s[1]) then
			SetNow(s[1], v)
			changed = changed + 1
			if ns.kept[s[1]] then kept = kept + 1 end
		end
	end
	ns.db.lastPreset = name
	if ns.Changed then ns.Changed() end
	return changed, kept
end

function ns.ApplyPreset(key)
	for _, p in ipairs(ns.PRESETS) do
		if p.key == key then
			local n, kept = ns.ApplyList(p.set, p.name)
			if n then ns.Print(p.name .. " is on (" .. n .. " settings" .. (kept > 0 and (", " .. kept .. " limited by the game") or "") .. ").") end
			return true
		end
	end
end

-- how well the current settings match a preset (all of them = it's the one in use)
function ns.PresetInUse(p)
	local seen, same = 0, 0
	for _, s in ipairs(p.set) do
		if ns.Exists(s[1]) then
			seen = seen + 1
			if ns.Same(Get(s[1]), Fit(s[1], s[2])) then same = same + 1 end
		end
	end
	return seen > 0 and same == seen
end

local function FromTable(t)
	local list = {}
	for _, c in ipairs(ns.AllCVars()) do if t[c] ~= nil then list[#list + 1] = { c, t[c] } end end
	return list
end

function ns.RestoreOriginal()
	if not ns.db.original then return end
	local n = ns.ApplyList(FromTable(ns.db.original), "Your original settings")
	if n then ns.Print("Your original settings are back.") end
end

function ns.Undo()
	local u = ns.db.undo
	if not u or not u.values then ns.Print("Nothing to undo.") return end
	local list = FromTable(u.values)
	local name = u.name
	ns.ApplyList(list, "Undo")
	ns.db.undo = nil
	ns.Print("Undid " .. name .. ".")
end

function ns.GameDefaults()
	local list = {}
	for _, c in ipairs(ns.AllCVars()) do
		local ok, d = pcall(C_CVar and C_CVar.GetCVarDefault or GetCVarDefault, c)
		if ok and d ~= nil and ns.Exists(c) then list[#list + 1] = { c, d } end
	end
	ns.ApplyList(list, "Game defaults")
	ns.Print("The game's default values are back for every setting on this page.")
end

-- Part of Untamed since 2.52 (the Untamed_Vista module, loaded the first time you open it): the settings live in
-- Untamed's saved data (UntamedDB.vista), taken over from the standalone Forever Vista.
local U = _G.UntamedNS
U.db.vista = U.db.vista or {}
ns.db = U.db.vista
-- your settings before Vista changed anything, saved once
if not ns.db.original then
	ns.db.original = ns.Snapshot()
	ns.db.originalTime = time()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(self, event, arg)
	if event == "ADDON_LOADED" then
		if arg ~= "Untamed_Vista" then return end
		self:UnregisterEvent("ADDON_LOADED")
		if ns.SetupUI then ns.SetupUI() end
	elseif event == "PLAYER_REGEN_ENABLED" then
		local q = ns.queue
		ns.queue = {}
		for _, s in ipairs(q) do SetNow(s[1], s[2]) end
		if ns.pending then
			local p = ns.pending
			ns.pending = nil
			ns.ApplyList(p[1], p[2])
			ns.Print(p[2] .. " is on.")
		end
		if (#q > 0 or ns.Changed) and ns.Changed then ns.Changed() end
	end
end)
