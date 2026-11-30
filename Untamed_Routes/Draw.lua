-- The route's line: on the minimap (Untamed's own frame over it) and on the world map (lines on the overlay Untamed's
-- map pins already use; lines are regions, not frames, so nothing is created inside Blizzard's map window).
local ADDON, R = ...
local ns = _G.UntamedNS
if not (ns and ns.Routes) then return end

local COLOR = { 0.3, 0.9, 1 }
local DIAMETER = {
  outdoor = { [0] = 466 + 2 / 3, [1] = 400, [2] = 333 + 1 / 3, [3] = 266 + 2 / 3, [4] = 200, [5] = 133 + 1 / 3 },
  indoor = { [0] = 300, [1] = 240, [2] = 180, [3] = 120, [4] = 80, [5] = 50 },
}

---------------------------------------------------------------------------
-- minimap
---------------------------------------------------------------------------
local mini = CreateFrame("Frame", nil, Minimap)
mini:SetAllPoints(Minimap)
mini:SetFrameLevel(Minimap:GetFrameLevel() + 4)
mini:Hide()
local lines, used = {}, 0
local function Line(parent, pool, n, layer)
  local l = pool[n]
  if not l then
    l = parent:CreateLine(nil, layer or "ARTWORK")
    l:SetColorTexture(COLOR[1], COLOR[2], COLOR[3], 0.9)
    pool[n] = l
  end
  return l
end

-- the part of segment a-b inside a circle of radius r around 0, 0 (or nil)
local function Clip(ax, ay, bx, by, r)
  local dx, dy = bx - ax, by - ay
  local A = dx * dx + dy * dy
  if A < 0.0001 then return nil end
  local B = 2 * (ax * dx + ay * dy)
  local C = ax * ax + ay * ay - r * r
  local disc = B * B - 4 * A * C
  if disc <= 0 then return nil end
  local s = math.sqrt(disc)
  local t0, t1 = (-B - s) / (2 * A), (-B + s) / (2 * A)
  if t1 <= 0 or t0 >= 1 then return nil end
  if t0 < 0 then t0 = 0 end
  if t1 > 1 then t1 = 1 end
  return ax + dx * t0, ay + dy * t0, ax + dx * t1, ay + dy * t1
end

-- dots along the way (setting routeDots, on until switched off): cleaner than lines on the small round minimap
local dots, dotsUsed = {}, 0
local function Dot(n)
  local d = dots[n]
  if not d then
    d = mini:CreateTexture(nil, "ARTWORK")
    d:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    d:SetVertexColor(COLOR[1], COLOR[2], COLOR[3], 0.95)
    dots[n] = d
  end
  return d
end

local function ViewRadius()
  if C_Minimap and C_Minimap.GetViewRadius then
    local ok, v = pcall(C_Minimap.GetViewRadius)
    if ok and type(v) == "number" and not ns.IsSecret(v) and v > 0 then return v end
  end
  local zoom = Minimap:GetZoom() or 0
  return (((IsIndoors and IsIndoors()) and DIAMETER.indoor or DIAMETER.outdoor)[zoom] or 466) / 2
end

local function DrawMini()
  local r = R.Route()
  used, dotsUsed = 0, 0
  if r and r.pts and r.i and r.pmap == r.map and r.px and ns.db.routeMinimap ~= false then
    local radiusYd = ViewRadius()
    local radiusPx = Minimap:GetWidth() / 2
    local k = radiusPx / radiusYd
    local rotate = ((C_CVar and C_CVar.GetCVar) or GetCVar)("rotateMinimap") == "1"
    local facing = rotate and GetPlayerFacing and GetPlayerFacing() or 0
    if ns.IsSecret(facing) or type(facing) ~= "number" then facing = 0 end
    local cosF, sinF = math.cos(facing), math.sin(facing)
    local px, py = r.px, r.py
    -- screen offsets (east, north) of a route point, in yards
    local function At(p)
      local e, n = -(p[2] - py), p[1] - px
      if rotate then e, n = e * cosF + n * sinF, -e * sinF + n * cosF end
      return e, n
    end
    local pts = r.pts
    local limit = radiusYd * 0.94
    local thick = math.max(2, radiusPx / 28)
    local pe, pn = 0, 0          -- the line starts at you
    local out = 0
    if ns.db.routeDots ~= false then
      -- a dot every few pixels' worth of yards, from you along the way, up to the minimap's edge
      local gap = radiusYd / 11
      local size = math.max(4, radiusPx / 16)
      local carry = gap * 0.5
      for i = r.i + 1, math.min(#pts, r.i + 400) do
        local e, n = At(pts[i])
        local dx, dy = e - pe, n - pn
        local len = math.sqrt(dx * dx + dy * dy)
        local at = carry
        while len > 0.01 and at <= len do
          local x, y = pe + dx * at / len, pn + dy * at / len
          if x * x + y * y > limit * limit then break end
          dotsUsed = dotsUsed + 1
          local d = Dot(dotsUsed)
          d:SetSize(size, size)
          d:ClearAllPoints()
          d:SetPoint("CENTER", mini, "CENTER", x * k, y * k)
          d:Show()
          if dotsUsed >= 60 then break end
          at = at + gap
        end
        if len > 0.01 then carry = at - len end
        if dotsUsed >= 60 or (e * e + n * n) > (limit * 1.5) ^ 2 then break end
        pe, pn = e, n
      end
      pe, pn = nil, nil
    end
    for i = r.i + 1, (pe and math.min(#pts, r.i + 400) or 0) do
      local e, n = At(pts[i])
      local ax, ay, bx, by = Clip(pe, pn, e, n, limit)
      if ax then
        used = used + 1
        local l = Line(mini, lines, used)
        l:SetThickness(thick)
        l:SetStartPoint("CENTER", mini, ax * k, ay * k)
        l:SetEndPoint("CENTER", mini, bx * k, by * k)
        l:Show()
        out = 0
      else
        -- well past the edge of the minimap: the rest is out of sight
        out = out + 1
        if out > 12 and (e * e + n * n) > (limit * 3) ^ 2 then break end
      end
      pe, pn = e, n
    end
  end
  for i = used + 1, #lines do lines[i]:Hide() end
  for i = dotsUsed + 1, #dots do dots[i]:Hide() end
end

-- its own driver, so the route keeps following you while the minimap is hidden
local driver = CreateFrame("Frame")
driver:Hide()
local acc, accTick = 0, 0
driver:SetScript("OnUpdate", function(_, e)
  acc, accTick = acc + e, accTick + e
  if accTick >= 0.1 then accTick = 0; local ok, err = pcall(R.Tick); if not ok then R.lastError = tostring(err) end end
  if acc >= 0.04 then acc = 0; local ok, err = pcall(DrawMini); if not ok then R.lastError = tostring(err) end end
end)
function R.Show() mini:Show(); driver:Show() end
local mapLines, mapUsed = {}, 0
function R.Hide()
  mini:Hide(); driver:Hide()
  for i = 1, #lines do lines[i]:Hide() end
  for i = 1, #dots do dots[i]:Hide() end
  for i = 1, #mapLines do mapLines[i]:Hide() end
end

---------------------------------------------------------------------------
-- world map: called by Untamed's map pins whenever they lay out (map shown, changed, zoomed, or a refresh was asked)
---------------------------------------------------------------------------
local cache = {}     -- the route's points on the shown map: { version, mapID, { x, y or false, ... } }

-- OpenMap's stitched map shows past the shown map's edges: there the line is placed through its own API
-- (CanvasFromWorldPos), so it runs on over the neighbouring zones too.
local function Stitched()
  local api = _G.OpenMapAPI
  if not (api and api.IsStitched and api.CanvasFromWorldPos) then return nil end
  local ok, on = pcall(api.IsStitched)
  return ok and on and api or nil
end

local function MapPoints(r, mapID)
  local api = Stitched()
  if cache.route == r and cache.version == r.version and cache.mapID == mapID and cache.stitched == (api ~= nil) then return cache.list end
  local list = {}
  local step = math.max(1, math.floor(#r.pts / 400))
  for i = 1, #r.pts, step do
    local p = r.pts[i]
    local x, y
    if api then
      local ok, cx, cy = pcall(api.CanvasFromWorldPos, r.map, p[1], p[2])
      if ok and cx and cx > -0.5 and cx < 1.5 and cy > -0.5 and cy < 1.5 then x, y = cx, cy end
    else
      local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, r.map, CreateVector2D(p[1], p[2]), mapID)
      if ok and pos then if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end end
      if x and (ns.IsSecret(x) or x < 0 or x > 1 or y < 0 or y > 1) then x = nil end
    end
    if x then list[#list + 1] = { x, y, i } else list[#list + 1] = false end
  end
  cache.route, cache.version, cache.mapID, cache.stitched, cache.list = r, r.version, mapID, api ~= nil, list
  return list
end

-- For OpenMap's controller view, which draws its own map: the way ahead as dots, { map, x, y } in the game's world
-- yards, one about every 30 yards from where you are (MapPins.lua hands them to the view like its other icons).
local DOT_YARDS, DOT_MAX = 30, 240
function ns.Routes.PadDots()
  local r = R.Route()
  if not (r and r.pts and #r.pts > 1) or ns.db.routeMap == false then return nil end
  local out, carry = {}, 0
  for i = math.max(1, r.i or 1), #r.pts - 1 do
    local a, b = r.pts[i], r.pts[i + 1]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local len = math.sqrt(dx * dx + dy * dy)
    local at = DOT_YARDS - carry
    while at <= len do
      out[#out + 1] = { r.map, a[1] + dx * at / len, a[2] + dy * at / len }
      if #out >= DOT_MAX then return out end
      at = at + DOT_YARDS
    end
    carry = len - (at - DOT_YARDS)
  end
  local last = r.pts[#r.pts]
  out[#out + 1] = { r.map, last[1], last[2] }
  return out
end

function ns.Routes.DrawMap(overlay, canvas, mapID)
  mapUsed = 0
  local r = R.Route()
  if r and r.pts and mapID and overlay and ns.db.routeMap ~= false then
    local w, h, scale = canvas:GetWidth(), canvas:GetHeight(), canvas:GetScale()
    if w and w > 0 and scale and scale > 0 then
      local list = MapPoints(r, mapID)
      local thick = 3.5 / scale
      local prev
      for _, p in ipairs(list) do
        if p and prev and p[3] >= (r.i or 1) then
          mapUsed = mapUsed + 1
          local l = Line(overlay, mapLines, mapUsed, "OVERLAY")
          l:SetThickness(thick)
          l:SetStartPoint("TOPLEFT", overlay, prev[1] * w, -prev[2] * h)
          l:SetEndPoint("TOPLEFT", overlay, p[1] * w, -p[2] * h)
          l:Show()
        end
        prev = p or nil
      end
    end
  end
  for i = mapUsed + 1, #mapLines do mapLines[i]:Hide() end
end
