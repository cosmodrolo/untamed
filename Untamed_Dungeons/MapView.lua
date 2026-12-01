-- A dungeon map drawn on Untamed's own frames: the game's own minimap pictures of the rooms, laid out with the map data
-- in Data\Maps.lua, numbered boss pins, the entrance, and an arrow for you while the locator has your position.
-- Drawing follows OneForAll's dungeon map (UI/DungeonMap.lua, GPL-3.0-or-later, by Smoergi), rewritten for Untamed.
local ADDON, D = ...
local ns = _G.UntamedNS
local L, C = ns.L, ns.C
local ROOT = "Interface\\AddOns\\" .. ADDON .. "\\Assets\\Maps\\"
local TILE = 1600 / 3
local MIN_ZOOM, MAX_ZOOM = 1, 8

-- texture corners for a right-angle turn (SetTexCoord with 8 values)
local TURNS = { [0] = { 0, 0, 0, 1, 1, 0, 1, 1 }, [1] = { 1, 0, 0, 0, 1, 1, 0, 1 }, [2] = { 1, 1, 1, 0, 0, 1, 0, 0 },
  [3] = { 0, 1, 1, 1, 0, 0, 1, 0 } }
local function QuarterTurn(angle)
  local q = angle / (math.pi / 2)
  local n = math.floor(q + 0.5)
  if math.abs(q - n) * 90 > 0.5 then return nil end
  return n % 4
end

-- picture maps (Data\Pictures.lua) join the list: their own space is the picture, 1002 x 668 px
local PIC_W, PIC_H = 1002, 668
for name, p in pairs(D.PICTURES or {}) do
  p.bounds, p.picture = { 0, 0, PIC_W, PIC_H }, true
  if not D.MAPS[name] then D.MAPS[name] = p end
end
-- whether an add-on whose files a picture map shows is installed (it needn't be turned on)
local function HasAddOn(name)
  if C_AddOns and C_AddOns.DoesAddOnExist then
    local ok, yes = pcall(C_AddOns.DoesAddOnExist, name)
    if ok then return yes and true or false end
  end
  local get = (C_AddOns and C_AddOns.GetAddOnInfo) or _G.GetAddOnInfo
  if not get then return false end
  local ok, n, _, _, _, reason = pcall(get, name)
  return ok and n ~= nil and reason ~= "MISSING"
end
D.HasAddOn = HasAddOn

-- the dungeons that have a map, by name; and the ones for an instance map ID
function D.MapNames()
  local list = {}
  for name in pairs(D.MAPS) do list[#list + 1] = name end
  table.sort(list)
  return list
end
function D.NamesForInstance(id)
  local list = {}
  for name, m in pairs(D.MAPS) do if m.map == id then list[#list + 1] = name end end
  table.sort(list)
  return list
end
-- the wings of an instance with their bosses in order (the dungeon tracker that used it was removed in 2.71.0)
-- { { wing = name, bosses = { names } } }
function ns.DungeonWings(id)
  local out = {}
  for _, name in ipairs(D.NamesForInstance(id)) do
    local m = D.MAPS[name]
    local list = {}
    for _, b in ipairs(m.bosses or {}) do list[#list + 1] = b[1] end
    if #list > 0 then out[#out + 1] = { wing = name, bosses = list } end
  end
  return out
end

-- the wing you're in (Dire Maul, Scarlet Monastery, Blackrock Spire share one map): the one whose area holds u, v
function D.WingAt(id, u, v)
  for _, name in ipairs(D.NamesForInstance(id)) do
    local b = D.MAPS[name].bounds
    if not D.MAPS[name].picture and u >= b[1] and u <= b[3] and v >= b[2] and v <= b[4] then return name end
  end
end

function D.NewMapView(parent)
  local f = CreateFrame("Frame", nil, parent)
  local vp = CreateFrame("Frame", nil, f)
  vp:SetAllPoints()
  if vp.SetClipsChildren then vp:SetClipsChildren(true) end
  local bg = vp:CreateTexture(nil, "BACKGROUND", nil, -8)
  bg:SetAllPoints(); bg:SetColorTexture(0.015, 0.015, 0.02, 1)
  local canvas = CreateFrame("Frame", nil, vp)
  canvas:SetAllPoints()
  local pinLayer = CreateFrame("Frame", nil, vp)
  pinLayer:SetAllPoints()
  pinLayer:SetFrameLevel((canvas:GetFrameLevel() or 1) + 5)
  f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.note:SetPoint("TOPLEFT", 10, -8)
  f.note:SetPoint("RIGHT", f, "RIGHT", -10, 0)
  f.note:SetJustifyH("LEFT")
  f.note:SetTextColor(0.8, 0.76, 0.66)

  local me = CreateFrame("Frame", nil, pinLayer)
  me:SetSize(26, 26); me:SetFrameLevel(pinLayer:GetFrameLevel() + 20); me:Hide()
  me.glow = me:CreateTexture(nil, "BACKGROUND")
  me.glow:SetPoint("CENTER"); me.glow:SetSize(36, 36)
  me.glow:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"); me.glow:SetVertexColor(0.2, 0.9, 1, 0.35)
  me.arrow = me:CreateTexture(nil, "ARTWORK")
  me.arrow:SetAllPoints(); me.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")

  local tex, nTex, items, pins = {}, 0, {}, {}
  local lines, nLine, segs = {}, 0, {} -- the dungeon path (Data\Routes.lua): segs[i] = { line, u1, v1, u2, v2, kind }
  local mask, map, data
  local zoom, ox, oy, follow = 1, 0, 0, false
  local pinScale = 1

  local function BaseK()
    local b = map.bounds
    local w, h = vp:GetWidth() or 1, vp:GetHeight() or 1
    if w < 10 or h < 10 then return 1 end
    return math.min(w / (b[3] - b[1]), h / (b[4] - b[2])) * 0.94
  end
  local function ToScreen(u, v, k)
    local b = map.bounds
    return (u - (b[1] + b[3]) / 2) * k + ox, -(v - (b[2] + b[4]) / 2) * k + oy
  end
  local function PlaceMe()
    if not (me.u and map) then return end
    local k, w, h = BaseK() * zoom, vp:GetWidth() or 0, vp:GetHeight() or 0
    local sx, sy = ToScreen(me.u, me.v, k)
    me:SetScale(pinScale)
    me:ClearAllPoints(); me:SetPoint("CENTER", vp, "TOPLEFT", (w / 2 + sx) / pinScale, (-h / 2 + sy) / pinScale)
  end
  local function Layout()
    if not map then return end
    local k, w, h = BaseK() * zoom, vp:GetWidth() or 0, vp:GetHeight() or 0
    for _, it in ipairs(items) do
      local x = it[1]
      if it[6] and it[6] % 2 == 1 then x:SetSize(it[5] * k + 0.5, it[4] * k + 0.5) else x:SetSize(it[4] * k + 0.5, it[5] * k + 0.5) end
      local sx, sy = ToScreen(it[2], it[3], k)
      x:ClearAllPoints(); x:SetPoint("CENTER", vp, "TOPLEFT", w / 2 + sx, -h / 2 + sy)
    end
    -- pins grow and shrink with the window and the zoom; names only while they're big enough
    pinScale = math.max(0.45, math.min(1, math.min(w, h) / 600 * math.sqrt(zoom)))
    for _, p in ipairs(pins) do
      if p:IsShown() then
        local sx, sy = ToScreen(p.u, p.v, k)
        local x, y = (w / 2 + sx) / pinScale, (-h / 2 + sy) / pinScale
        -- moved only when it really moves: a pin set again under the mouse loses its tooltip
        if p.atScale ~= pinScale or not p.atX or math.abs(p.atX - x) > 0.5 or math.abs(p.atY - y) > 0.5 then
          p:SetScale(pinScale); p.label:SetShown(pinScale >= 0.7)
          p:ClearAllPoints(); p:SetPoint("CENTER", vp, "TOPLEFT", x, y)
          p.atX, p.atY, p.atScale = x, y, pinScale
        end
      end
    end
    local thick = math.max(1.5, 3.5 * pinScale)
    for _, sg in ipairs(segs) do
      local ln = sg[1]
      local x1, y1 = ToScreen(sg[2], sg[3], k)
      local x2, y2 = ToScreen(sg[4], sg[5], k)
      ln:SetStartPoint("TOPLEFT", vp, w / 2 + x1, -h / 2 + y1)
      ln:SetEndPoint("TOPLEFT", vp, w / 2 + x2, -h / 2 + y2)
      ln:SetThickness(sg[6] == 1 and thick or thick * 0.7)
    end
    PlaceMe()
  end
  f.Layout = Layout

  -- the way through the dungeon (Forever Dungeon Routes by Checkov23, MIT): gold the main way, blue a side way
  local function DrawPath(name)
    for i = 1, nLine do lines[i]:Hide() end
    nLine, segs = 0, {}
    local r = D.ROUTES and D.ROUTES[name]
    if not r or ns.db.dungeonPath == false or not canvas.CreateLine then return 0 end
    for _, path in ipairs(r) do
      local kind = path[1]
      for i = 2, #path - 3, 2 do
        local u1, v1, u2, v2 = path[i], path[i + 1], path[i + 2], path[i + 3]
        if u1 ~= u2 or v1 ~= v2 then
          nLine = nLine + 1
          local ln = lines[nLine]
          if not ln then ln = canvas:CreateLine(nil, "OVERLAY", nil, 6); lines[nLine] = ln end
          if kind == 1 then ln:SetColorTexture(1, 0.78, 0.2, 0.85) else ln:SetColorTexture(0.55, 0.75, 1, 0.75) end
          ln:Show()
          segs[#segs + 1] = { ln, u1, v1, u2, v2, kind }
        end
      end
    end
    return nLine
  end
  function f:PathShown() return nLine > 0 end
  function f:RedrawPath() if f.name and map and not map.picture then DrawPath(f.name); Layout() end end

  local function NextTexture(image, layer, sub)
    nTex = nTex + 1
    local x = tex[nTex]
    if not x then x = canvas:CreateTexture(nil, layer); tex[nTex] = x end
    if mask and x.RemoveMaskTexture and x.untamedMasked then x:RemoveMaskTexture(mask); x.untamedMasked = nil end
    if type(image) == "string" then x:SetTexture(image:find("\\", 1, true) and image or ROOT .. image) else x:SetTexture(image) end
    x:SetDrawLayer(layer, sub or 0); x:SetVertexColor(1, 1, 1, 1)
    if x.SetRotation then x:SetRotation(0) end
    x:SetTexCoord(0, 1, 0, 1)
    x:Show()
    return x
  end
  local function UseMask(x) if mask and x.AddMaskTexture then x:AddMaskTexture(mask); x.untamedMasked = true end end

  local function Pin(i)
    local p = pins[i]
    if p then return p end
    p = CreateFrame("Button", nil, pinLayer)
    p:SetSize(24, 24)
    p.disc = p:CreateTexture(nil, "BACKGROUND")
    p.disc:SetAllPoints(); p.disc:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"); p.disc:SetVertexColor(0.08, 0.06, 0.03, 0.95)
    p.ring = p:CreateTexture(nil, "BORDER")
    p.ring:SetPoint("TOPLEFT", -5, 5); p.ring:SetPoint("BOTTOMRIGHT", 5, -5)
    p.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); p.ring:SetTexCoord(0, 0.6, 0, 0.6)
    p.icon = p:CreateTexture(nil, "ARTWORK")
    p.icon:SetAllPoints()
    p.num = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    p.num:SetPoint("CENTER")
    p.label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.label:SetPoint("TOP", p, "BOTTOM", 0, -3)
    p.label:SetShadowColor(0, 0, 0, 1); p.label:SetShadowOffset(1, -1)
    local hl = p:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); hl:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"); hl:SetVertexColor(1, 0.85, 0.4, 0.35)
    -- the name in a small box of our own (the game's tooltip can be taken over by other things while you hover)
    p:SetScript("OnEnter", function(self)
      local t = f.pinTip
      if not t then
        t = CreateFrame("Frame", nil, f)
        t:SetFrameStrata("TOOLTIP")
        ns.Skin(t, ns.Theme.deep, 0.95, ns.Theme.line, 1)
        t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t.text:SetPoint("TOPLEFT", 8, -6)
        t.text:SetJustifyH("LEFT")
        f.pinTip = t
      end
      t.text:SetText(self.title .. (self.tip and ("\n|cffffffff" .. self.tip .. "|r") or ""))
      t:SetSize((t.text:GetStringWidth() or 100) + 16, (t.text:GetStringHeight() or 14) + 12)
      t:ClearAllPoints(); t:SetPoint("BOTTOMLEFT", self, "TOPRIGHT", 4, 2)
      t:Show()
    end)
    p:SetScript("OnLeave", function() if f.pinTip then f.pinTip:Hide() end end)
    pins[i] = p
    return p
  end

  -- a picture map's floor: where it lies in the world, if the game still knows its UiMap (Blackfathom Deeps)
  local WORLD_C = 32 * 1600 / 3
  local function Plain(n) if n == nil or (issecretvalue and issecretvalue(n)) then return nil end return n end
  local function FloorRect(m, i)
    local fl = m.floors and m.floors[i]
    if not (fl and fl.ui) then return nil end
    if fl.rect ~= nil then return fl.rect or nil end
    fl.rect = false
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok1, c1, a = pcall(C_Map.GetWorldPosFromMapPos, fl.ui, CreateVector2D(0, 0))
    local ok2, c2, b = pcall(C_Map.GetWorldPosFromMapPos, fl.ui, CreateVector2D(1, 1))
    if not (ok1 and ok2 and a and b and Plain(c1) == m.map and Plain(c2) == m.map) then return nil end
    local ax, ay, bx, by = Plain(a.x), Plain(a.y), Plain(b.x), Plain(b.y)
    if ax and ay and bx and by and ax ~= bx and ay ~= by then fl.rect = { ax, ay, bx, by } end
    return fl.rect or nil
  end
  -- the floor you're on: the sub-zone's name, or the game's own map for you
  local function PickFloor(m)
    if not m.floors or #m.floors < 2 then return 1 end
    local sub = GetSubZoneText and GetSubZoneText()
    if Plain(sub) == nil then sub = nil end
    local best = C_Map and C_Map.GetBestMapForUnit and select(2, pcall(C_Map.GetBestMapForUnit, "player"))
    if Plain(best) == nil then best = nil end
    for i, fl in ipairs(m.floors) do
      if best and fl.ui == best then return i end
      if sub and sub ~= "" then
        if fl.name == sub then return i end
        for _, z in ipairs(fl.subzones or {}) do if z == sub then return i end end
      end
    end
  end
  f.autoFloor = true

  local function DrawPicture(m)
    local fl = m.floors[f.floor] or m.floors[1]
    if m.needs and not HasAddOn(m.needs) then
      f.note:SetText(string.format(L["Install %s to see this map (%s)."], m.needs, m.credit or m.needs))
      return
    end
    for i, t in ipairs(fl.tiles) do
      local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
      local x = NextTexture(t, "ARTWORK", 0)
      items[#items + 1] = { x, col * 256 + 128, row * 256 + 128, 256, 256 }
    end
    local n, here = 0, 0
    for i, b in ipairs(m.bosses or {}) do
      if b[2] == f.floor then
        n = n + 1; here = here + 1
        local p = Pin(n)
        p.u, p.v, p.title, p.tip, p.atX = b[3] * PIC_W, b[4] * PIC_H, b[1], nil, nil
        p.icon:Hide(); p.disc:Show(); p.ring:Show(); p.num:Show(); p.num:SetText(i); p.label:SetText(b[1]); p:SetSize(24, 24)
        p:Show()
      end
    end
    if #(m.bosses or {}) == 0 then f.note:SetText(L["Boss positions aren't known yet for this dungeon."])
    elseif here == 0 then f.note:SetText(L["No bosses on this floor."])
    else f.note:SetText("") end
  end
  function f:Floors()
    local list = {}
    for i, fl in ipairs(map and map.floors or {}) do list[i] = fl.name or string.format(L["Floor %d"], i) end
    return list
  end
  function f:Floor() return f.floor or 1 end
  function f:SetFloor(i, auto)
    if not (map and map.floors and map.floors[i]) then return end
    if not auto then f.autoFloor = false end
    if i == f.floor then return end
    f.floor = i
    f:SetDungeon(f.name)
    f:Locate()
  end

  function f:SetDungeon(name)
    local m = name and D.MAPS[name]
    f.name = m and name or nil
    map = m
    for _, x in ipairs(tex) do x:Hide() end
    for _, p in ipairs(pins) do p:Hide() end
    if f.pinTip then f.pinTip:Hide() end
    nTex, items = 0, {}
    DrawPath(nil)
    zoom, ox, oy = 1, 0, 0
    if not m then f.note:SetText(L["No room map for this dungeon yet."]) return end
    if m.picture then
      if f.floorFor ~= name then
        f.floorFor, f.autoFloor = name, true
        f.floor = PickFloor(m) or 1
      end
      DrawPicture(m)
      me:Hide(); me.u, me.v = nil, nil
      Layout()
      if f.OnMapChanged then f.OnMapChanged(name) end
      return
    end
    f.floorFor, f.floor = nil, nil
    data = D.MAP_DATA[m.map] or {}
    local part = m.part
    local function InPart(u, v) return not part or (u >= part[1] and u <= part[3] and v >= part[2] and v <= part[4]) end
    if data.mask then
      mask = mask or (canvas.CreateMaskTexture and canvas:CreateMaskTexture())
      if mask then
        mask:SetTexture(ROOT .. m.map .. "_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        local r = data.mask
        items[#items + 1] = { mask, (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, r[3] - r[1], r[4] - r[2] }
      end
    end
    local shade = (#(data.tiles or {}) > 0 and not data.ground) and 0.6 or 1
    if data.mask and mask then
      for cell, fid in pairs(data.terrain or {}) do
        local row, col = math.floor(cell / 64), cell % 64
        local x = NextTexture(fid, "BACKGROUND", 0)
        x:SetVertexColor(shade, shade, shade, 1); UseMask(x)
        items[#items + 1] = { x, (col + 0.5) * TILE, (row + 0.5) * TILE, TILE, TILE }
      end
      for _, a in ipairs(data.art or {}) do
        local x = NextTexture(a[1], "BACKGROUND", 1); UseMask(x)
        items[#items + 1] = { x, (a[2] + a[4]) / 2, (a[3] + a[5]) / 2, a[4] - a[2], a[5] - a[3] }
      end
    end
    for _, t in ipairs(data.tiles or {}) do
      if InPart(t[2], t[3]) then
        local x = NextTexture(t[1], "ARTWORK", t[7] or 0)
        local turn = QuarterTurn(t[6])
        if turn then local c = TURNS[turn]; x:SetTexCoord(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8])
        elseif x.SetRotation then x:SetRotation(t[6]) end
        items[#items + 1] = { x, t[2], t[3], t[4], t[5], turn or 0 }
      end
    end
    local n = 0
    for i, b in ipairs(m.bosses or {}) do
      n = n + 1
      local p = Pin(n)
      p.u, p.v, p.title, p.tip, p.atX = b[2], b[3], b[1], nil, nil
      p.icon:Hide(); p.disc:Show(); p.ring:Show(); p.num:Show(); p.num:SetText(i); p.label:SetText(b[1]); p:SetSize(24, 24)
      p:Show()
    end
    if m.entrance then
      n = n + 1
      local p = Pin(n)
      p.u, p.v, p.title, p.tip, p.atX = m.entrance[1], m.entrance[2], L["Entrance"], nil, nil
      p.num:Hide(); p.label:SetText(""); p.disc:Hide(); p.ring:Hide(); p.icon:Show(); p:SetSize(34, 34)
      if not (p.icon.SetAtlas and pcall(p.icon.SetAtlas, p.icon, "dungeon")) then p.icon:SetTexture("Interface\\Minimap\\POIIcons") end
      p:Show()
    end
    f.note:SetText(#(m.bosses or {}) == 0 and L["Boss positions aren't known yet for this dungeon."] or "")
    if DrawPath(name) > 0 and D.ROUTES[name].approx then
      f.note:SetText(L["The path is approximate in this dungeon."])
    end
    me:Hide(); me.u, me.v = nil, nil
    Layout()
    if f.OnMapChanged then f.OnMapChanged(name) end
  end
  function f:MapID() return map and map.map end

  function f:Zoom(step)
    if not map then return end
    zoom = math.max(MIN_ZOOM, math.min(MAX_ZOOM, zoom * (step > 0 and 1.4 or 1 / 1.4)))
    if zoom == MIN_ZOOM then ox, oy = 0, 0 end
    if follow and me.u then f:CenterOnMe() else Layout() end
  end
  function f:Pan(dx, dy)
    if not map then return end
    local w, h = vp:GetWidth() or 0, vp:GetHeight() or 0
    ox, oy = ox - dx * w * 0.25, oy + dy * h * 0.25
    follow = false
    Layout()
  end
  function f:Fit() zoom, ox, oy, follow = 1, 0, 0, false; Layout() end
  function f:CenterOnMe()
    if not (map and me.u) then return end
    local b, k = map.bounds, BaseK() * zoom
    ox, oy = -(me.u - (b[1] + b[3]) / 2) * k, (me.v - (b[2] + b[4]) / 2) * k
    Layout()
  end
  function f:SetFollow(on) follow = on and true or false; if follow then f:CenterOnMe() end end
  function f:Following() return follow end

  -- drag with the mouse, wheel to zoom
  vp:EnableMouse(true)
  if vp.EnableMouseWheel then vp:EnableMouseWheel(true) end
  vp:SetScript("OnMouseWheel", function(_, delta) f:Zoom(delta) end)
  vp:SetScript("OnMouseDown", function(self)
    local x, y = GetCursorPosition()
    self.drag = { x, y, ox, oy, self:GetEffectiveScale() }
  end)
  vp:SetScript("OnMouseUp", function(self) self.drag = nil end)
  vp:SetScript("OnUpdate", function(self)
    local d = self.drag
    if not d then return end
    local x, y = GetCursorPosition()
    ox, oy = d[3] + (x - d[1]) / d[5], d[4] + (y - d[2]) / d[5]
    follow = false
    Layout()
  end)
  vp:SetScript("OnSizeChanged", Layout)

  -- your position: the locator runs while this view shows the dungeon you're in
  local function OnFix(u, v, z)
    if not map then return end
    if map.picture then
      local r = FloorRect(map, f.floor)
      if not r then return end
      local wx, wy = WORLD_C - v, WORLD_C - u
      u, v = (wy - r[2]) / (r[4] - r[2]) * PIC_W, (wx - r[1]) / (r[3] - r[1]) * PIC_H
    end
    -- in a shared map (Dire Maul and the rest), switch to the wing you're in
    if f.autoWing and not map.picture then
      local wing = D.WingAt(map.map, u, v)
      if wing and wing ~= f.name then f:SetDungeon(wing) end
    end
    local facing = D.Locator.Facing()
    if not facing then
      if not me.tu then me.tu, me.tv = u, v
      elseif (u - me.tu) ^ 2 + (v - me.tv) ^ 2 >= 25 then
        facing = math.atan2(-(u - me.tu), -(v - me.tv))
        me.tu, me.tv = u, v
      end
    end
    if facing then me.arrow:SetRotation(facing) end
    me.u, me.v, me.at = u, v, GetTime()
    me:Show(); me:SetAlpha(1)
    if f.note:GetText() == L["Finding where you are ..."] then f.note:SetText("") end
    -- (while the mouse is on the map it holds still, so a boss's name under it doesn't slide away)
    if follow and not vp:IsMouseOver() then f:CenterOnMe() else PlaceMe() end
  end
  function f:Locate()
    local id = map and map.map
    local placeable = not (map and map.picture) or FloorRect(map, f.floor) ~= nil
    if f:IsVisible() and id and placeable and D.Locator.CanRun(id) and D.Locator.Start(f, id, OnFix) then
      if not me:IsShown() then f.note:SetText(L["Finding where you are ..."]) end
      return true
    end
    D.Locator.Stop(false, f)
    me:Hide(); me.u, me.v, me.tu, me.tv = nil, nil, nil, nil
    return false
  end
  f:HookScript("OnShow", function() f:Locate() end)
  f:HookScript("OnHide", function() D.Locator.Stop(false, f); me:Hide(); me.u = nil end)
  -- an old position dims after 3 seconds without a new one
  local tick = 0
  f:HookScript("OnUpdate", function(_, e)
    tick = tick + e
    if tick < 1 then return end
    tick = 0
    -- a picture map follows the floor you're on while you haven't picked one yourself
    if map and map.picture and f.autoFloor and D.Locator.InstanceMap() == map.map then
      local want = PickFloor(map)
      if want and want ~= f.floor then f:SetFloor(want, true) end
    end
    if me:IsShown() then me:SetAlpha(me.at and GetTime() - me.at > 3 and 0.45 or 1) end
  end)
  return f
end
