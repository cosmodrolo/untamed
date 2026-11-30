--------------------------------------------------------------------------------
-- Forever Vista: the window (its own frames, never Blizzard's).
--   Presets   four looks, your original settings, undo, and your frame rate
--   World / Light / Clarity / Camera   one row per setting: what it does, what it costs, its value
--   On the controller: L1 / R1 pages, D-pad up / down choose, left / right change (on the Presets
--   page: choose a look, Cross puts it on), Square your original settings, Triangle undo,
--   Circle closes. Every other button stays the game's. The mouse works everywhere too.
--------------------------------------------------------------------------------

local _, ns = ...

-- palette (Paladin Path's, with a sky blue accent)
local BG = { 0.055, 0.058, 0.075, 0.97 }
local CARD = { 1, 1, 1, 0.035 }
local LINE = { 1, 1, 1, 0.08 }
local SKY = { 0.45, 0.75, 1 }
local MUTED = "|cff8f8f99"
local SOFT = "|cffc9c9d1"
local HEX_SKY = "|cff73bfff"
local AMBER = "|cffffb347"
local GREEN = "|cff5fe07a"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"

--------------------------------------------------------------------------------
-- A small kit
--------------------------------------------------------------------------------

local function Fill(parent, c, layer, sub)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
	t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
	return t
end

local function Border(f, c)
	local list = {}
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = f:CreateTexture(nil, "BORDER")
		t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
		if side == "TOP" or side == "BOTTOM" then
			t:SetHeight(1) t:SetPoint(side .. "LEFT") t:SetPoint(side .. "RIGHT")
		else
			t:SetWidth(1) t:SetPoint("TOP" .. side) t:SetPoint("BOTTOM" .. side)
		end
		list[#list + 1] = t
	end
	return list
end
local function BorderColor(list, c) for _, t in ipairs(list) do t:SetColorTexture(c[1], c[2], c[3], c[4] or 1) end end

local function Text(parent, size, template, flags)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
	if size then
		local file = fs:GetFont()
		fs:SetFont(file or STANDARD_TEXT_FONT, size, flags or "")
	end
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	return fs
end

local function Icon(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	Fill(f, { 0, 0, 0, 0.9 }):SetAllPoints()
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetPoint("TOPLEFT", 1, -1)
	f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
	f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	function f:Set(file) self.tex:SetTexture(file or 134400) end
	return f
end

local function Card(parent, title, x, y, w, h)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPLEFT", x, y)
	f:SetSize(w, h)
	Fill(f, CARD):SetAllPoints()
	f.edge = Border(f, LINE)
	if title then
		local tick = Fill(f, { SKY[1], SKY[2], SKY[3], 0.85 }, "ARTWORK")
		tick:SetSize(3, 11)
		tick:SetPoint("TOPLEFT", 10, -10)
		f.title = Text(f, 11, "GameFontNormalSmall")
		f.title:SetPoint("TOPLEFT", 19, -10)
		f.title:SetText("|cffb8b8c2" .. title:upper() .. "|r")
	end
	return f
end

local function Pill(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(16)
	f.bg = Fill(f, { 1, 1, 1, 0.1 })
	f.bg:SetAllPoints()
	f.text = Text(f, 10, "GameFontHighlightSmall")
	f.text:SetPoint("CENTER", 0, 0)
	function f:Set(label, c)
		self.text:SetText(label)
		self.text:SetTextColor(c[1], c[2], c[3])
		self.bg:SetColorTexture(c[1], c[2], c[3], 0.16)
		self:SetWidth(self.text:GetStringWidth() + 12)
	end
	return f
end

local function Button(parent, label, w, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, 26)
	b.bg = Fill(b, { SKY[1], SKY[2], SKY[3], 0.12 })
	b.bg:SetAllPoints()
	Border(b, { SKY[1], SKY[2], SKY[3], 0.4 })
	b.text = Text(b, 12, "GameFontNormal")
	b.text:SetPoint("CENTER")
	b.text:SetTextColor(0.85, 0.92, 1)
	b.text:SetText(label)
	b:SetScript("OnEnter", function(self) self.bg:SetColorTexture(SKY[1], SKY[2], SKY[3], 0.24) end)
	b:SetScript("OnLeave", function(self) self.bg:SetColorTexture(SKY[1], SKY[2], SKY[3], 0.12) end)
	b:SetScript("OnClick", onClick)
	return b
end

-- a small arrow button (left or right)
local function Arrow(parent, dir, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(22, 22)
	b.tex = b:CreateTexture(nil, "ARTWORK")
	b.tex:SetAllPoints()
	b.tex:SetTexture(dir < 0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
	b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	b:SetScript("OnClick", onClick)
	return b
end

local function CostPill(p, cost)
	local c = ns.COST[cost or 0]
	p:Set(c[1], c[2])
end

--------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------

local W, H = 860, 600
local win, pages, tabs = nil, {}, {}
local page = 1
local sel = {}        -- selected row (or preset) per page
local PRESETS_PAGE = 1

local function Window()
	local f = CreateFrame("Frame", "ForeverVistaFrame", UIParent)
	f:SetSize(W, H)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:Hide()
	local shadow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
	shadow:SetColorTexture(0, 0, 0, 0.45)
	shadow:SetPoint("TOPLEFT", -6, 6)
	shadow:SetPoint("BOTTOMRIGHT", 6, -6)
	Fill(f, BG):SetAllPoints()
	local glow = f:CreateTexture(nil, "BACKGROUND", nil, 1)
	glow:SetColorTexture(1, 1, 1, 1)
	glow:SetPoint("TOPLEFT", 1, -1)
	glow:SetPoint("TOPRIGHT", -1, -1)
	glow:SetHeight(80)
	glow:SetGradient("VERTICAL", CreateColor(SKY[1], SKY[2], SKY[3], 0), CreateColor(SKY[1], SKY[2], SKY[3], 0.10))
	Border(f, { SKY[1], SKY[2], SKY[3], 0.35 })
	local accent = f:CreateTexture(nil, "BORDER")
	accent:SetColorTexture(SKY[1], SKY[2], SKY[3], 0.9)
	accent:SetPoint("TOPLEFT", 1, -1)
	accent:SetPoint("TOPRIGHT", -1, -1)
	accent:SetHeight(2)
	return f
end

local KEYC = { L1 = { 0.75, 0.75, 0.8 }, D = { 0.75, 0.75, 0.8 }, X = { 0.44, 0.66, 1 }, SQ = { 1, 0.56, 0.82 },
	TR = { 0.4, 0.85, 0.7 }, O = { 1, 0.44, 0.44 } }
local function Footer(items)
	local x = 0
	for i, it in ipairs(items) do
		local chip = win.chips[i]
		if not chip then
			chip = Pill(win)
			chip.label = Text(win, 11)
			win.chips[i] = chip
		end
		chip:ClearAllPoints()
		chip:SetPoint("BOTTOMLEFT", 28 + x, 15)
		chip:Set(it[1], KEYC[it[2]] or KEYC.L1)
		chip:Show()
		chip.label:ClearAllPoints()
		chip.label:SetPoint("LEFT", chip, "RIGHT", 6, 0)
		chip.label:SetText(MUTED .. it[3] .. "|r")
		chip.label:Show()
		x = x + chip:GetWidth() + 10 + chip.label:GetStringWidth() + 18
	end
	for i = #items + 1, #win.chips do win.chips[i]:Hide() win.chips[i].label:Hide() end
end

local Refresh

-- Presets page --------------------------------------------------------------

local function BuildPresets(p)
	p.tiles = {}
	local tw = 145
	for i, pr in ipairs(ns.PRESETS) do
		local t = CreateFrame("Button", nil, p)
		t:SetSize(tw, 206)
		t:SetPoint("TOPLEFT", (i - 1) * (tw + 10), 0)
		t.bg = Fill(t, CARD)
		t.bg:SetAllPoints()
		t.hl = Fill(t, { SKY[1], SKY[2], SKY[3], 0.10 }, "BACKGROUND", 1)
		t.hl:SetAllPoints()
		t.edge = Border(t, LINE)
		t.top = Fill(t, { SKY[1], SKY[2], SKY[3], 0.9 }, "ARTWORK")
		t.top:SetPoint("TOPLEFT", 1, -1)
		t.top:SetPoint("TOPRIGHT", -1, -1)
		t.top:SetHeight(2)
		t.icon = Icon(t, 44)
		t.icon:SetPoint("TOPLEFT", 14, -16)
		t.icon:Set(pr.icon)
		t.name = Text(t, 16, "GameFontNormalLarge")
		t.name:SetPoint("TOPLEFT", t.icon, "BOTTOMLEFT", 0, -12)
		t.name:SetText(pr.name)
		t.desc = Text(t, 11)
		t.desc:SetPoint("TOPLEFT", t.name, "BOTTOMLEFT", 0, -6)
		t.desc:SetWidth(tw - 28)
		t.desc:SetWordWrap(true)
		t.desc:SetText(SOFT .. pr.desc .. "|r")
		t.cost = Pill(t)
		t.cost:SetPoint("BOTTOMLEFT", 14, 14)
		CostPill(t.cost, pr.cost)
		t.inuse = Text(t, 11)
		t.inuse:SetPoint("BOTTOMRIGHT", -12, 15)
		t.inuse:SetJustifyH("RIGHT")
		t:SetScript("OnEnter", function() sel[PRESETS_PAGE] = i Refresh() end)
		t:SetScript("OnClick", function() ns.ApplyPreset(pr.key) end)
		p.tiles[i] = t
	end

	-- your settings
	local c = Card(p, "Your settings", 0, -218, 494, 132)
	p.orig = Text(c, 12)
	p.orig:SetPoint("TOPLEFT", 14, -32)
	p.orig:SetWidth(466)
	p.orig:SetWordWrap(true)
	p.restore = Button(c, "Your original settings", 170, function() ns.RestoreOriginal() end)
	p.restore:SetPoint("BOTTOMLEFT", 14, 14)
	p.undo = Button(c, "Undo", 80, function() ns.Undo() end)
	p.undo:SetPoint("LEFT", p.restore, "RIGHT", 8, 0)
	p.defaults = Button(c, "Game defaults", 120, function() ns.GameDefaults() end)
	p.defaults:SetPoint("LEFT", p.undo, "RIGHT", 8, 0)

	-- frame rate
	local f = Card(p, "Frame rate", 506, -218, 258, 132)
	p.fps = Text(f, 40, "GameFontHighlightLarge")
	p.fps:SetPoint("TOPLEFT", 14, -34)
	p.fpsUnit = Text(f, 13)
	p.fpsUnit:SetPoint("BOTTOMLEFT", p.fps, "BOTTOMRIGHT", 6, 6)
	p.fpsUnit:SetText(MUTED .. "frames a second|r")
	p.fpsNote = Text(f, 11)
	p.fpsNote:SetPoint("BOTTOMLEFT", 14, 14)
	p.fpsNote:SetWidth(230)
	p.fpsNote:SetWordWrap(true)
	p.fpsNote:SetText(MUTED .. "Changes show right away: look around and watch this.|r")

	-- good to know
	local g = Card(p, "Good to know", 0, -362, 764, 104)
	p.tips = Text(g, 11)
	p.tips:SetPoint("TOPLEFT", 14, -32)
	p.tips:SetWidth(736)
	p.tips:SetWordWrap(true)
	p.tips:SetSpacing(4)
	p.tips:SetText(SOFT .. "Moving the Graphics Quality slider in the game's own Settings replaces these, so pick a look here after using it.\n"
		.. "Breathtaking goes past what the game's Settings allow. If the frame rate drops too far, Beautiful or Balanced are a step down.\n"
		.. "Vivid only changes the picture (contrast, glow, sharpening), so it goes on top of any other look. The other tabs fine-tune one setting at a time.|r")
end

local function RefreshPresets(p)
	local s = sel[PRESETS_PAGE] or 1
	for i, t in ipairs(p.tiles) do
		local on = ns.PresetInUse(ns.PRESETS[i])
		t.hl:SetShown(i == s)
		t.top:SetShown(i == s)
		BorderColor(t.edge, i == s and { SKY[1], SKY[2], SKY[3], 0.55 } or LINE)
		t.inuse:SetText(on and (CHECK .. " " .. GREEN .. "In use|r") or "")
	end
	local db = ns.db
	local when = db.originalTime and date("%b %d", db.originalTime) or "?"
	local undo = db.undo and db.undo.name
	p.orig:SetText(SOFT .. "Your settings from before Vista changed anything were saved on " .. when
		.. ". You can always put them back.|r" .. (undo and ("\n" .. MUTED .. "Undo puts back what you had before " .. undo .. ".|r") or ""))
	p.undo:SetAlpha(undo and 1 or 0.4)
end

-- Setting pages ----------------------------------------------------------------

local ROW_H = 47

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

local function BuildRows(p, def)
	p.rows = {}
	for i, row in ipairs(def.rows) do
		local f = CreateFrame("Frame", nil, p)
		f:SetSize(764, ROW_H - 3)
		f.def = row
		f.bg = Fill(f, CARD)
		f.bg:SetAllPoints()
		f.hl = Fill(f, { SKY[1], SKY[2], SKY[3], 0.09 }, "BACKGROUND", 1)
		f.hl:SetAllPoints()
		f.bar = Fill(f, { SKY[1], SKY[2], SKY[3], 0.9 }, "ARTWORK")
		f.bar:SetPoint("TOPLEFT")
		f.bar:SetPoint("BOTTOMLEFT")
		f.bar:SetWidth(3)
		f.label = Text(f, 13)
		f.label:SetPoint("TOPLEFT", 16, -7)
		f.label:SetText(row.label)
		f.cost = Pill(f)
		f.cost:SetPoint("LEFT", f.label, "RIGHT", 8, 0)
		CostPill(f.cost, row.cost)
		f.desc = Text(f, 11)
		f.desc:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -4)
		f.desc:SetWidth(470)
		f.desc:SetText(MUTED .. row.desc .. "|r")
		-- the value: < value >, and a bar of steps under it
		f.right = Arrow(f, 1, function() sel[page] = i Change(row, 1) end)
		f.right:SetPoint("RIGHT", -10, 3)
		f.value = Text(f, 13, "GameFontNormal")
		f.value:SetPoint("RIGHT", f.right, "LEFT", -4, 0)
		f.value:SetWidth(120)
		f.value:SetJustifyH("CENTER")
		f.left = Arrow(f, -1, function() sel[page] = i Change(row, -1) end)
		f.left:SetPoint("RIGHT", f.value, "LEFT", -4, 0)
		f.steps = {}
		for k = 1, 10 do
			local s = Fill(f, { 1, 1, 1, 0.12 }, "ARTWORK")
			s:SetHeight(3)
			f.steps[k] = s
		end
		f.note = Text(f, 11)
		f.note:SetPoint("LEFT", f.cost, "RIGHT", 8, 0)
		f:EnableMouse(true)
		f:SetScript("OnEnter", function() if sel[page] ~= i then sel[page] = i Refresh() end end)
		p.rows[i] = f
	end
	p.none = Text(p, 12)
	p.none:SetPoint("TOPLEFT", 4, -4)
	p.none:SetText(MUTED .. "None of these settings exist on this client.|r")
end

local function Shown(p)
	local list = {}
	for _, f in ipairs(p.rows) do if f:IsShown() then list[#list + 1] = f end end
	return list
end

local function RefreshRows(p)
	local y, n = 0, 0
	for _, f in ipairs(p.rows) do
		local row = f.def
		local opts = ns.Options(row)
		local here = ns.Exists(row.cvar) and #opts > 0
		f:SetShown(here)
		if here then
			n = n + 1
			f.index = n
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", 0, y)
			y = y - ROW_H
			local i, cur = ns.Index(row)
			f.value:SetText(i and ("|cffffffff" .. opts[i][2] .. "|r") or (AMBER .. "Custom (" .. tostring(cur) .. ")|r"))
			f.left:SetEnabled(not i or i > 1)
			f.left:SetAlpha((not i or i > 1) and 1 or 0.3)
			f.right:SetEnabled(not i or i < #opts)
			f.right:SetAlpha((not i or i < #opts) and 1 or 0.3)
			-- the step bar under the value
			local count = math.min(#opts, 10)
			local span = 120 + 52
			local gap = 3
			local w = (span - gap * (count - 1)) / count
			local at = i or ns.Nearest(row, cur)
			for k, s in ipairs(f.steps) do
				s:SetShown(k <= count)
				if k <= count then
					s:ClearAllPoints()
					s:SetPoint("BOTTOMLEFT", f.left, "BOTTOMLEFT", (k - 1) * (w + gap), -9)
					s:SetWidth(w)
					local lit = k <= math.ceil(at * count / #opts)
					if lit then s:SetColorTexture(SKY[1], SKY[2], SKY[3], 0.85) else s:SetColorTexture(1, 1, 1, 0.12) end
				end
			end
			local kept = ns.kept and ns.kept[row.cvar]
			f.note:SetText(kept and (AMBER .. "the game kept " .. tostring(kept) .. "|r") or "")
		end
	end
	p.none:SetShown(n == 0)
	local list = Shown(p)
	local s = math.max(1, math.min(sel[page] or 1, #list))
	sel[page] = s
	for k, f in ipairs(list) do
		f.hl:SetShown(k == s)
		f.bar:SetShown(k == s)
		f.label:SetTextColor(k == s and 1 or 0.86, k == s and 1 or 0.86, k == s and 1 or 0.9)
	end
end

-- Pages and refresh --------------------------------------------------------------

local function SetPage(i)
	local changed = page ~= i
	page = i
	for k, p in ipairs(pages) do p:SetShown(k == i) end
	if changed and pages[i] and pages[i].fade then pages[i].fade:Play() end
	local items = { { "L1  R1", "L1", "pages" } }
	if i == PRESETS_PAGE then
		items[#items + 1] = { "D-pad", "D", "choose" }
		items[#items + 1] = { "Cross", "X", "use this look" }
		items[#items + 1] = { "Square", "SQ", "your original" }
		items[#items + 1] = { "Triangle", "TR", "undo" }
	else
		items[#items + 1] = { "Up  Down", "D", "choose" }
		items[#items + 1] = { "Left  Right", "D", "change" }
	end
	items[#items + 1] = { "Circle", "O", "close" }
	Footer(items)
	for k, t in ipairs(tabs) do
		t.text:SetTextColor(k == i and 0.75 or 0.6, k == i and 0.9 or 0.6, k == i and 1 or 0.66)
		t.bar:SetShown(k == i)
		t.bg:SetShown(k == i)
	end
	ns.db.page = i
	Refresh()
end

Refresh = function()
	if not win or not win:IsShown() then return end
	local p = pages[page]
	if page == PRESETS_PAGE then RefreshPresets(p) else RefreshRows(p) end
end
ns.Changed = function() Refresh() end

local function FPS()
	local f = GetFramerate and GetFramerate() or 0
	local c = f >= 55 and GREEN or f >= 30 and "|cffffd140" or "|cffff6b6b"
	return c, math.floor(f + 0.5)
end

-- size: the whole window scales, and keeps its top left corner where it is
local function SavePlace()
	local s = win:GetScale() or 1
	local left, top = win:GetLeft(), win:GetTop()
	ns.db.window = { x = left and left * s, y = top and top * s, scale = s }
end
local function SetSize(s)
	s = math.max(0.6, math.min(1.4, s))
	local old = win:GetScale()
	local left, top = win:GetLeft(), win:GetTop()
	win:SetScale(s)
	if left and top then
		win:ClearAllPoints()
		win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / s, top * old / s)
	end
	SavePlace()
end

local function OnPadButton(self, button)
	if button == "PAD2" then self:Hide() return false end
	if button == "PADLSHOULDER" then SetPage(page == 1 and #pages or page - 1) return false end
	if button == "PADRSHOULDER" then SetPage(page == #pages and 1 or page + 1) return false end
	if page == PRESETS_PAGE then
		local s = sel[PRESETS_PAGE] or 1
		if button == "PADDLEFT" or button == "PADDRIGHT" then
			s = s + (button == "PADDRIGHT" and 1 or -1)
			if s < 1 then s = #ns.PRESETS elseif s > #ns.PRESETS then s = 1 end
			sel[PRESETS_PAGE] = s
			Refresh()
			return false
		end
		if button == "PAD1" then ns.ApplyPreset(ns.PRESETS[s].key) return false end
		if button == "PAD3" then ns.RestoreOriginal() return false end
		if button == "PAD4" then ns.Undo() Refresh() return false end
		if button == "PADDUP" or button == "PADDDOWN" then return false end
	else
		local list = Shown(pages[page])
		if button == "PADDUP" or button == "PADDDOWN" then
			local s = (sel[page] or 1) + (button == "PADDDOWN" and 1 or -1)
			if s < 1 then s = #list elseif s > #list then s = 1 end
			sel[page] = s
			Refresh()
			return false
		end
		if button == "PADDLEFT" or button == "PADDRIGHT" then
			local f = list[sel[page] or 1]
			if f then Change(f.def, button == "PADDRIGHT" and 1 or -1) end
			return false
		end
	end
	return true
end

local function CreateWindow()
	win = Window()
	local place = ns.db.window
	if place and place.x and place.y then
		win:SetScale(place.scale or 1)
		win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", place.x / (place.scale or 1), place.y / (place.scale or 1))
	else
		win:SetPoint("CENTER")
	end
	win:EnableMouse(true)
	win:SetMovable(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() SavePlace() end)
	win.chips = {}

	-- the size grip (mouse)
	local grip = CreateFrame("Button", nil, win)
	grip:SetSize(18, 18)
	grip:SetPoint("BOTTOMRIGHT", -4, 4)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function(self)
		self.from, self.scale = GetCursorPosition(), win:GetScale()
		self:SetScript("OnUpdate", function(g)
			local x = GetCursorPosition()
			SetSize(g.scale + (x - g.from) / UIParent:GetEffectiveScale() / W)
		end)
	end)
	grip:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
	win.grip = grip

	-- header
	local crest = Icon(win, 40)
	crest:SetPoint("TOPLEFT", 20, -18)
	crest:Set("Interface\\Icons\\INV_Misc_Spyglass_03")
	local title = Text(win, 20, "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", crest, "TOPRIGHT", 12, -1)
	title:SetText("|cffffffffForever|r " .. HEX_SKY .. "Vista|r")
	win.sub = Text(win, 12)
	win.sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	local close = CreateFrame("Button", nil, win)
	close:SetSize(28, 28)
	close:SetPoint("TOPRIGHT", -10, -10)
	close.x = close:CreateTexture(nil, "ARTWORK")
	close.x:SetTexture("Interface\\Buttons\\UI-StopButton")
	close.x:SetSize(16, 16)
	close.x:SetPoint("CENTER")
	close.x:SetVertexColor(0.6, 0.6, 0.66)
	close:SetScript("OnEnter", function() close.x:SetVertexColor(1, 1, 1) end)
	close:SetScript("OnLeave", function() close.x:SetVertexColor(0.6, 0.6, 0.66) end)
	close:SetScript("OnClick", function() win:Hide() end)
	win.closeButton = close

	-- tabs
	local names = { "Presets" }
	for _, p in ipairs(ns.PAGES) do names[#names + 1] = p.name end
	local x = W - 40 - #names * 86
	for i, n in ipairs(names) do
		local t = CreateFrame("Button", nil, win)
		t:SetSize(84, 30)
		t:SetPoint("TOPLEFT", x + (i - 1) * 86, -22)
		t.text = Text(t, 13, "GameFontNormal")
		t.text:SetPoint("CENTER")
		t.text:SetText(n)
		t.bar = Fill(t, { SKY[1], SKY[2], SKY[3], 0.9 }, "ARTWORK")
		t.bar:SetPoint("BOTTOMLEFT", 8, 0)
		t.bar:SetPoint("BOTTOMRIGHT", -8, 0)
		t.bar:SetHeight(2)
		t.bg = Fill(t, { SKY[1], SKY[2], SKY[3], 0.07 })
		t.bg:SetAllPoints()
		t.hover = Fill(t, { 1, 1, 1, 0.05 })
		t.hover:SetAllPoints()
		t.hover:Hide()
		t:SetScript("OnEnter", function() t.hover:Show() end)
		t:SetScript("OnLeave", function() t.hover:Hide() end)
		t:SetScript("OnClick", function() SetPage(i) end)
		tabs[i] = t
	end

	local sep = Fill(win, LINE, "ARTWORK")
	sep:SetPoint("TOPLEFT", 20, -72)
	sep:SetPoint("TOPRIGHT", -20, -72)
	sep:SetHeight(1)

	for i = 1, #names do
		local p = CreateFrame("Frame", nil, win)
		p:SetPoint("TOPLEFT", 28, -86)
		p:SetPoint("BOTTOMRIGHT", -28, 44)
		p.fade = p:CreateAnimationGroup()
		local a = p.fade:CreateAnimation("Alpha")
		a:SetFromAlpha(0.2) a:SetToAlpha(1) a:SetDuration(0.15)
		pages[i] = p
	end
	BuildPresets(pages[PRESETS_PAGE])
	for i, def in ipairs(ns.PAGES) do BuildRows(pages[i + 1], def) end

	local by = Text(win, 11)
	by:SetPoint("BOTTOMRIGHT", -30, 16)
	by:SetJustifyH("RIGHT")
	by:SetText(MUTED .. "/vista  -  /vista help|r")

	-- frame rate in the header and on the Presets page, twice a second
	local tick = 0
	win:SetScript("OnUpdate", function(_, e)
		tick = tick + e
		if tick < 0.5 then return end
		tick = 0
		local c, n = FPS()
		win.sub:SetText(MUTED .. "Graphics for WoW Forever  -  |r" .. c .. n .. " fps|r")
		local pp = pages[PRESETS_PAGE]
		if pp.fps then pp.fps:SetText(c .. n .. "|r") end
	end)

	win.open = win:CreateAnimationGroup()
	local fa = win.open:CreateAnimation("Alpha")
	fa:SetFromAlpha(0) fa:SetToAlpha(1) fa:SetDuration(0.12)
	win:SetScript("OnShow", function(self)
		self.open:Play()
		-- inside Untamed's window the window's own controller support moves between Vista's buttons
		if not self.embedded and not InCombatLockdown() then self:EnableGamePadButton(true) end
		local c, n = FPS()
		self.sub:SetText(MUTED .. "Graphics for WoW Forever  -  |r" .. c .. n .. " fps|r")
		pages[PRESETS_PAGE].fps:SetText(c .. n .. "|r")
		SetPage(page)
	end)
	win:SetScript("OnHide", function(self) self:EnableGamePadButton(false) end)
	win:SetScript("OnGamePadButtonDown", OnPadButton)
	page = math.max(1, math.min(ns.db.page or 1, #names))
end

-- Vista lives on a page of Untamed's window (the gear, Graphics): no window of its own, no title bar to drag,
-- no close button, sized to fit the page.
function ns.Embed(parent)
	if not win then CreateWindow() end
	win.embedded = true
	win:SetParent(parent)
	win:SetFrameStrata(parent:GetFrameStrata())
	win:SetFrameLevel(parent:GetFrameLevel() + 2)
	win:SetMovable(false)
	win:RegisterForDrag()
	win:EnableGamePadButton(false)
	if win.closeButton then win.closeButton:Hide() end
	if win.grip then win.grip:Hide() end
	local function Fit()
		local pw, ph = parent:GetWidth() or 0, parent:GetHeight() or 0
		local s = 1
		if pw > 50 and ph > 50 then s = math.min(1, pw / W, ph / H) end
		win:SetScale(s)
		win:ClearAllPoints()
		win:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	end
	parent:HookScript("OnSizeChanged", Fit)
	parent:HookScript("OnShow", Fit)
	Fit()
	win:Show()
end

function ns.ToggleWindow()
	local U = _G.UntamedNS
	if U and U.UI_Show then U.UI_Show("vista") return end
	if not win then CreateWindow() end
	if win:IsShown() then win:Hide() else win:Show() end
end

local function Slash(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if msg == "" then ns.ToggleWindow() return end
	for _, p in ipairs(ns.PRESETS) do if msg == p.key then ns.ApplyPreset(p.key) return end end
	if msg == "original" or msg == "restore" then ns.RestoreOriginal()
	elseif msg == "undo" then ns.Undo()
	elseif msg == "defaults" then ns.GameDefaults()
	elseif msg:match("^size") then
		if not win then CreateWindow() end
		local n = tonumber(msg:match("(%d+)"))
		SetSize(msg:find("reset") and 1 or (n and n / 100) or win:GetScale())
		ns.Print("Window size " .. math.floor(win:GetScale() * 100 + 0.5) .. " percent.")
	else
		ns.Print("/vista the window. /vista smooth, balanced, beautiful or breathtaking: put on a look. /vista vivid: the richer picture. /vista original: your settings from before Vista. /vista undo. /vista defaults: the game's defaults. /vista size 90 (or reset).")
	end
end

-- Untamed owns /vista and /fv (UI/Modules.lua) and hands the words on to this
function ns.SetupUI()
	local U = _G.UntamedNS
	U.VistaSlash = Slash
	U.ProvidePage("vista", function(panel) ns.Embed(panel) end, function() end)
end

-- (the page is handed over as the file loads: Untamed asks for it the moment LoadAddOn returns)
ns.SetupUI()
