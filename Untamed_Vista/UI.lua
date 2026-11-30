--------------------------------------------------------------------------------
-- Graphics (was the Forever Vista add-on): the page under Untamed's gear.
--   Looks     five looks, your original settings, undo, and your frame rate
--   World / Light / Picture / Clarity / Camera   one row per setting: what it does, what it costs, its value
-- Drawn with Untamed's own panels, buttons and colors (ns.Theme, ns.Skin, ns.MakeButton), so it follows the look
-- chosen in Settings and fills the page it is on. Every control is a button, so the window's controller support
-- reaches all of it: D-pad to a look or an arrow, Cross to press it. It has no window, title or hints of its own.
--------------------------------------------------------------------------------

local _, ns = ...
local U = _G.UntamedNS
local T = U.Theme
local ACC, LINE = T.accent, T.line

local MUTED = "|cff9a9a9a"
local AMBER = "|cffffb347"
local GREEN = "|cff5fe07a"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"

--------------------------------------------------------------------------------
-- A small kit, on top of Untamed's
--------------------------------------------------------------------------------

local function Text(parent, font, size)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	if size then
		local file, _, flags = fs:GetFont()
		fs:SetFont(file or STANDARD_TEXT_FONT, size, flags or "")
	end
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	return fs
end

local function Icon(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	U.Skin(f, T.deep, 1, LINE, 1)
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetPoint("TOPLEFT", 1, -1)
	f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
	f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	function f:Set(file) self.tex:SetTexture(file or 134400) end
	return f
end

-- a panel with a heading and a thin line under it, as on Untamed's other pages
local function Card(parent, title)
	local f = CreateFrame("Frame", nil, parent)
	U.Skin(f, T.panel, 0.92, LINE, 1, 0.12)
	f.title = Text(f, "GameFontNormal")
	f.title:SetPoint("TOPLEFT", 12, -9)
	f.title:SetText(title)
	local rule = f:CreateTexture(nil, "ARTWORK")
	rule:SetColorTexture(LINE[1], LINE[2], LINE[3], 0.9)
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", 12, -27)
	rule:SetPoint("TOPRIGHT", -12, -27)
	return f
end

-- what a setting costs in frame rate: a small colored tag
local function Pill(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(15)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	f.text = Text(f, "GameFontHighlightSmall")
	f.text:SetPoint("CENTER", 0, 0)
	function f:Set(label, c)
		self.text:SetText(label)
		self.text:SetTextColor(c[1], c[2], c[3])
		self.bg:SetColorTexture(c[1], c[2], c[3], 0.16)
		self:SetWidth((self.text:GetStringWidth() or 30) + 12)
	end
	return f
end
local function CostPill(p, cost)
	local c = ns.COST[cost or 0]
	p:Set(c[1], c[2])
end

--------------------------------------------------------------------------------
-- The page
--------------------------------------------------------------------------------

local root, fps
local pages, tabs = {}, {}
local page = 1
local LOOKS = 1
local TILE_H, CARD_H, GAP = 186, 126, 10
local Refresh

local function Width()
	local w = root and root:GetWidth() or 0
	if type(w) ~= "number" or w < 300 then w = 900 end
	return math.floor(w)
end

local function FPS()
	local f = GetFramerate and GetFramerate() or 0
	local c = f >= 55 and GREEN or f >= 30 and "|cffffd140" or "|cffff6b6b"
	return c, math.floor(f + 0.5)
end

-- Looks ----------------------------------------------------------------------

local function BuildLooks(p)
	p.tiles = {}
	for i, pr in ipairs(ns.PRESETS) do
		local t = CreateFrame("Button", nil, p)
		U.Skin(t, T.panel, 0.92, LINE, 1, 0.12)
		t.top = t:CreateTexture(nil, "ARTWORK")
		t.top:SetColorTexture(ACC[1], ACC[2], ACC[3], 1)
		t.top:SetPoint("TOPLEFT", 1, -1)
		t.top:SetPoint("TOPRIGHT", -1, -1)
		t.top:SetHeight(2)
		local hl = t:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.07)
		t.icon = Icon(t, 44)
		t.icon:SetPoint("TOPLEFT", 14, -14)
		t.icon:Set(pr.icon)
		t.name = Text(t, "GameFontNormalLarge")
		t.name:SetPoint("TOPLEFT", t.icon, "BOTTOMLEFT", 0, -10)
		t.name:SetText(pr.name)
		t.desc = Text(t, "GameFontHighlightSmall")
		t.desc:SetPoint("TOPLEFT", t.name, "BOTTOMLEFT", 0, -6)
		t.desc:SetWordWrap(true)
		t.desc:SetTextColor(0.80, 0.80, 0.80)
		t.desc:SetText(pr.desc)
		t.cost = Pill(t)
		t.cost:SetPoint("BOTTOMLEFT", 14, 12)
		CostPill(t.cost, pr.cost)
		t.inuse = Text(t, "GameFontHighlightSmall")
		t.inuse:SetPoint("BOTTOMRIGHT", -12, 13)
		t.inuse:SetJustifyH("RIGHT")
		t:SetScript("OnClick", function() ns.ApplyPreset(pr.key) end)
		p.tiles[i] = t
	end

	local c = Card(p, "Your settings")
	p.mine = c
	p.orig = Text(c, "GameFontHighlight")
	p.orig:SetPoint("TOPLEFT", 12, -36)
	p.orig:SetWordWrap(true)
	p.restore = U.MakeButton(c, "Your original settings", 170, function() ns.RestoreOriginal() end)
	p.restore:SetPoint("BOTTOMLEFT", 12, 12)
	p.undo = U.MakeButton(c, "Undo", 80, function() ns.Undo() Refresh() end)
	p.undo:SetPoint("LEFT", p.restore, "RIGHT", 8, 0)
	p.defaults = U.MakeButton(c, "Game defaults", 120, function() ns.GameDefaults() end)
	p.defaults:SetPoint("LEFT", p.undo, "RIGHT", 8, 0)

	local f = Card(p, "Frame rate")
	p.rate = f
	p.fps = Text(f, "GameFontHighlightLarge", 34)
	p.fps:SetPoint("TOPLEFT", 12, -36)
	p.fpsUnit = Text(f, "GameFontHighlight")
	p.fpsUnit:SetPoint("BOTTOMLEFT", p.fps, "BOTTOMRIGHT", 6, 5)
	p.fpsUnit:SetText(MUTED .. "frames a second|r")
	p.fpsNote = Text(f, "GameFontHighlightSmall")
	p.fpsNote:SetPoint("BOTTOMLEFT", 12, 12)
	p.fpsNote:SetWordWrap(true)
	p.fpsNote:SetText(MUTED .. "Changes show right away: look around and watch this.|r")

	local g = Card(p, "Good to know")
	p.know = g
	p.tips = Text(g, "GameFontHighlightSmall")
	p.tips:SetPoint("TOPLEFT", 12, -36)
	p.tips:SetWordWrap(true)
	p.tips:SetSpacing(4)
	p.tips:SetTextColor(0.80, 0.80, 0.80)
	p.tips:SetText("Moving the Graphics Quality slider in the game's own Settings replaces these, so pick a look here after using it.\n"
		.. "Breathtaking goes past what the game's Settings allow. If the frame rate drops too far, Beautiful or Balanced are a step down.\n"
		.. "Vivid only changes the picture (contrast, glow, sharpening), so it goes on top of any other look. The other tabs fine-tune one setting at a time.")
end

local function LayoutLooks(p)
	local w, n = Width(), #p.tiles
	local tw = math.floor((w - GAP * (n - 1)) / n)
	for i, t in ipairs(p.tiles) do
		t:ClearAllPoints()
		t:SetSize(tw, TILE_H)
		t:SetPoint("TOPLEFT", (i - 1) * (tw + GAP), 0)
		t.desc:SetWidth(tw - 28)
	end
	local y = -(TILE_H + GAP)
	local rw = math.max(240, math.floor(w * 0.30))
	p.mine:ClearAllPoints()
	p.mine:SetPoint("TOPLEFT", 0, y)
	p.mine:SetSize(w - rw - GAP, CARD_H)
	p.orig:SetWidth(w - rw - GAP - 24)
	p.rate:ClearAllPoints()
	p.rate:SetPoint("TOPLEFT", w - rw, y)
	p.rate:SetSize(rw, CARD_H)
	p.fpsNote:SetWidth(rw - 24)
	y = y - CARD_H - GAP
	p.know:ClearAllPoints()
	p.know:SetPoint("TOPLEFT", 0, y)
	p.tips:SetWidth(w - 24)
	local th = p.tips:GetStringHeight()
	if type(th) ~= "number" or th < 20 then th = 48 end
	p.know:SetSize(w, math.ceil(th) + 48)
end

local function RefreshLooks(p)
	LayoutLooks(p)
	for i, t in ipairs(p.tiles) do
		local on = ns.PresetInUse(ns.PRESETS[i])
		t.top:SetShown(on)
		U.Skin(t, T.panel, 0.92, on and ACC or LINE, on and 0.8 or 1, 0.12)
		t.inuse:SetText(on and (CHECK .. " " .. GREEN .. "In use|r") or "")
	end
	local db = ns.db
	local when = db.originalTime and date("%b %d", db.originalTime) or "?"
	local undo = db.undo and db.undo.name
	p.orig:SetText("Your settings from before Untamed changed anything were saved on " .. when
		.. ". You can always put them back." .. (undo and ("\n" .. MUTED .. "Undo puts back what you had before " .. undo .. ".|r") or ""))
	p.undo:SetAlpha(undo and 1 or 0.4)
	local c, n = FPS()
	p.fps:SetText(c .. n .. "|r")
end

-- Setting pages ----------------------------------------------------------------

local function Change(row, d)
	local opts = ns.Options(row)
	if #opts == 0 then return end
	local i, cur = ns.Index(row)
	i = i or ns.Nearest(row, cur)
	local j = math.max(1, math.min(#opts, i + d))
	if j == i and ns.Index(row) then return end
	local r = ns.Set(row.cvar, opts[j][1])
	if r == "queued" then ns.Print(row.label .. " changes when the fight ends.") end
	Refresh()
end

local VALUE_W, ARROW_W = 132, 32

local function BuildRows(p, def)
	p.rows = {}
	for i, row in ipairs(def.rows) do
		local f = CreateFrame("Frame", nil, p)
		f.def = row
		U.Skin(f, T.panel, 0.92, LINE, 0.7, 0.10)
		f.label = Text(f, "GameFontNormal")
		f.label:SetPoint("TOPLEFT", 14, -6)
		f.label:SetText(row.label)
		f.cost = Pill(f)
		f.cost:SetPoint("LEFT", f.label, "RIGHT", 8, 0)
		CostPill(f.cost, row.cost)
		f.note = Text(f, "GameFontHighlightSmall")
		f.note:SetPoint("LEFT", f.cost, "RIGHT", 8, 0)
		f.desc = Text(f, "GameFontHighlightSmall")
		f.desc:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -4)
		f.desc:SetTextColor(0.72, 0.72, 0.72)
		f.desc:SetText(row.desc)
		-- the value between two arrows, and a bar of steps under it
		f.right = U.MakeButton(f, ">", ARROW_W, function() Change(row, 1) end)
		f.right:SetPoint("RIGHT", -10, 5)
		f.value = Text(f, "GameFontHighlight")
		f.value:SetPoint("RIGHT", f.right, "LEFT", -4, 0)
		f.value:SetWidth(VALUE_W)
		f.value:SetJustifyH("CENTER")
		f.left = U.MakeButton(f, "<", ARROW_W, function() Change(row, -1) end)
		f.left:SetPoint("RIGHT", f.value, "LEFT", -4, 0)
		f.steps = {}
		for k = 1, 10 do
			local s = f:CreateTexture(nil, "ARTWORK")
			s:SetHeight(3)
			f.steps[k] = s
		end
		p.rows[i] = f
	end
	p.none = Text(p, "GameFontHighlight")
	p.none:SetPoint("TOPLEFT", 4, -4)
	p.none:SetText(MUTED .. "None of these settings exist on this client.|r")
end

local function RefreshRows(p)
	local w = Width()
	local shown = {}
	for _, f in ipairs(p.rows) do
		local here = ns.Exists(f.def.cvar) and #ns.Options(f.def) > 0
		f:SetShown(here)
		if here then shown[#shown + 1] = f end
	end
	p.none:SetShown(#shown == 0)
	-- rows share the page's height: roomy when there are few, closer when there are many
	local avail = p:GetHeight() or 0
	if type(avail) ~= "number" or avail < 200 then avail = 480 end
	local rowH = math.max(40, math.min(50, math.floor(avail / math.max(1, #shown))))
	for n, f in ipairs(shown) do
		local row = f.def
		local opts = ns.Options(row)
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", 0, -(n - 1) * rowH)
		f:SetSize(w, rowH - 4)
		f.desc:SetWidth(math.max(200, w - VALUE_W - ARROW_W * 2 - 70))
		local i, cur = ns.Index(row)
		f.value:SetText(i and opts[i][2] or (AMBER .. "Custom (" .. tostring(cur) .. ")|r"))
		local down, up = not i or i > 1, not i or i < #opts
		f.left:SetEnabled(down)
		f.left:SetAlpha(down and 1 or 0.35)
		f.right:SetEnabled(up)
		f.right:SetAlpha(up and 1 or 0.35)
		local count = math.min(#opts, 10)
		local span, gap = (f.left:GetWidth() or ARROW_W) + (f.right:GetWidth() or ARROW_W) + VALUE_W + 8, 3
		local sw = (span - gap * (count - 1)) / count
		local at = i or ns.Nearest(row, cur)
		for k, s in ipairs(f.steps) do
			s:SetShown(k <= count)
			if k <= count then
				s:ClearAllPoints()
				s:SetPoint("BOTTOMLEFT", f.left, "BOTTOMLEFT", (k - 1) * (sw + gap), -6)
				s:SetWidth(sw)
				if k <= math.ceil(at * count / #opts) then s:SetColorTexture(ACC[1], ACC[2], ACC[3], 0.9)
				else s:SetColorTexture(1, 1, 1, 0.12) end
			end
		end
		local kept = ns.kept and ns.kept[row.cvar]
		f.note:SetText(kept and (AMBER .. "the game kept " .. tostring(kept) .. "|r") or "")
	end
end

-- Pages and refresh --------------------------------------------------------------

local function SetPage(i)
	page = i
	for k, p in ipairs(pages) do p:SetShown(k == i) end
	for k, t in ipairs(tabs) do t:SetPrimary(k == i) end
	ns.db.page = i
	Refresh()
end

Refresh = function()
	if not root or not root:IsShown() then return end
	local p = pages[page]
	if not p then return end
	if page == LOOKS then RefreshLooks(p) else RefreshRows(p) end
end
ns.Changed = function() Refresh() end

local function Build(panel)
	root = CreateFrame("Frame", nil, panel)
	root:SetPoint("TOPLEFT", 4, -6)
	root:SetPoint("BOTTOMRIGHT", -10, 4)

	-- the pages across the top, as Untamed's buttons: the open one is lit
	local names = { "Looks" }
	for _, p in ipairs(ns.PAGES) do names[#names + 1] = p.name end
	local prev
	for i, n in ipairs(names) do
		local t = U.MakeButton(root, n, 96, function() SetPage(i) end)
		if prev then t:SetPoint("LEFT", prev, "RIGHT", 6, 0) else t:SetPoint("TOPLEFT", 0, 0) end
		tabs[i], prev = t, t
	end
	fps = Text(root, "GameFontHighlight")
	fps:SetPoint("TOPRIGHT", -2, -5)
	fps:SetJustifyH("RIGHT")
	local rule = root:CreateTexture(nil, "ARTWORK")
	rule:SetColorTexture(LINE[1], LINE[2], LINE[3], 0.9)
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", 0, -31)
	rule:SetPoint("TOPRIGHT", 0, -31)

	for i = 1, #names do
		local p = CreateFrame("Frame", nil, root)
		p:SetPoint("TOPLEFT", 0, -40)
		p:SetPoint("BOTTOMRIGHT", 0, 0)
		p:Hide()
		pages[i] = p
	end
	BuildLooks(pages[LOOKS])
	for i, def in ipairs(ns.PAGES) do BuildRows(pages[i + 1], def) end

	-- the frame rate, twice a second while the page is open
	local tick = 1
	root:SetScript("OnUpdate", function(_, e)
		tick = tick + e
		if tick < 0.5 then return end
		tick = 0
		local c, n = FPS()
		fps:SetText(c .. n .. " fps|r")
		local lp = pages[LOOKS]
		if lp.fps and lp:IsShown() then lp.fps:SetText(c .. n .. "|r") end
	end)
	root:SetScript("OnShow", function() SetPage(page) end)
	root:SetScript("OnSizeChanged", function() Refresh() end)
	page = math.max(1, math.min(ns.db.page or 1, #names))
	SetPage(page)
	-- (for /ut tour: open a page by its number)
	U.VistaPageNames, U.VistaPage = names, function(i) if pages[i] then SetPage(i) end end
end

function ns.ToggleWindow() U.UI_Show("vista") end

local function Slash(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if msg == "" then ns.ToggleWindow() return end
	for _, p in ipairs(ns.PRESETS) do if msg == p.key then ns.ApplyPreset(p.key) return end end
	if msg == "original" or msg == "restore" then ns.RestoreOriginal()
	elseif msg == "undo" then ns.Undo()
	elseif msg == "defaults" then ns.GameDefaults()
	else
		ns.Print("/vista opens the Graphics page. /vista smooth, balanced, beautiful or breathtaking: put on a look. /vista vivid: the richer picture. /vista original: your settings from before. /vista undo. /vista defaults: the game's defaults.")
	end
end

-- Untamed owns /vista and /fv (UI/Modules.lua) and hands the words on to this
function ns.SetupUI()
	U.VistaSlash = Slash
	U.ProvidePage("vista", Build, function() Refresh() end)
end

-- (the page is handed over as the file loads: Untamed asks for it the moment LoadAddOn returns)
ns.SetupUI()
