local _, ns = ...
local L = ns.L

-- Unexplored parts of the world map (2.74.0; the idea and the overlay data from OneForAll 6.6.0's Remove Fog and its
-- tint, GPL: Kit/Data/MapOverlays.lua). Setting "mapFog": "off" (the game's map), "show" (unexplored parts drawn
-- like explored ones) or a tint name (drawn with a colour cast so you can see what you haven't been to yet).
--
-- Gamepad safety: OneForAll draws on the game's own exploration pin. Untamed draws on a frame of its own instead,
-- made at login while the map is closed (so it never enters the map's navigation), with textures only; it hooks
-- nothing and redraws from its own OnUpdate (only runs while the map is open) when the map or its floor changes,
-- and on MAP_EXPLORATION_UPDATED.

local TINTS = {
  show = { 1, 1, 1 },
  blue = { 0.6, 0.6, 1 },
  green = { 0.55, 1, 0.55 },
  gold = { 1, 0.85, 0.45 },
  red = { 1, 0.55, 0.55 },
  grey = { 0.6, 0.6, 0.6 },
}
ns.FOG_TINTS = TINTS
ns.FOG_CHOICES = {
  { "off", L["Hidden (the game's map)"] },
  { "show", L["Shown"] },
  { "blue", L["Shown, tinted blue"] },
  { "green", L["Shown, tinted green"] },
  { "gold", L["Shown, tinted gold"] },
  { "red", L["Shown, tinted red"] },
  { "grey", L["Shown, greyed"] },
}

local frame, textures, used = nil, {}, 0
local parsed = {}   -- art ID -> overlays
local explored = {} -- reused
local lastKey

local function overlaysOf(artID)
  local list = parsed[artID]
  if list then return list end
  list = {}
  local data = ns.Kit and ns.Kit.MAP_OVERLAYS
  for part in ((data or {})[artID] or ""):gmatch("[^;]+") do
    local w, h, x, y, files = part:match("^(%d+),(%d+),(%-?%d+),(%-?%d+),([%d:]+)$")
    if w then
      local ids = {}
      for id in files:gmatch("%d+") do ids[#ids + 1] = tonumber(id) end
      list[#list + 1] = { w = tonumber(w), h = tonumber(h), x = tonumber(x), y = tonumber(y), ids = ids }
    end
  end
  parsed[artID] = list
  return list
end

local function texture()
  used = used + 1
  local t = textures[used]
  if not t then t = frame:CreateTexture(nil, "ARTWORK", nil, 7); textures[used] = t end
  return t
end

local function fileSize(px) local s = 16; while s < px do s = s * 2 end; return s end

local function currentLayer(mapID)
  local idx = 1
  pcall(function() idx = WorldMapFrame:GetCanvasContainer():GetCurrentLayerIndex() or 1 end)
  return idx
end

local function draw()
  for i = 1, used do textures[i]:Hide() end
  used = 0
  local tint = TINTS[ns.db and ns.db.mapFog or "off"]
  if not (frame and tint) then return end
  -- OpenMap stitches its own art over this layer and has its own setting (Show / Darken / Hide unexplored areas)
  if _G.OpenMapAPI then return end
  local mapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
  local artID = mapID and C_Map.GetMapArtID and C_Map.GetMapArtID(mapID)
  local list = artID and overlaysOf(artID)
  if not list or #list == 0 then return end
  local layers = C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(mapID)
  local layer = layers and (layers[currentLayer(mapID)] or layers[1])
  local TW, TH = layer and layer.tileWidth or 256, layer and layer.tileHeight or 256
  wipe(explored)
  local got = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures and C_MapExplorationInfo.GetExploredMapTextures(mapID)
  for _, e in ipairs(got or {}) do explored[e.offsetX .. "," .. e.offsetY] = true end
  for _, o in ipairs(list) do
    if not explored[o.x .. "," .. o.y] then
      local wide, tall = math.ceil(o.w / TW), math.ceil(o.h / TH)
      for j = 1, tall do
        local ph, fh = TH, TH
        if j == tall then ph = o.h % TH; if ph == 0 then ph = TH end; fh = fileSize(ph) end
        for k = 1, wide do
          local pw, fw = TW, TW
          if k == wide then pw = o.w % TW; if pw == 0 then pw = TW end; fw = fileSize(pw) end
          local id = o.ids[(j - 1) * wide + k]
          if id then
            local t = texture()
            t:SetSize(pw, ph); t:SetTexCoord(0, pw / fw, 0, ph / fh)
            t:ClearAllPoints(); t:SetPoint("TOPLEFT", frame, "TOPLEFT", o.x + TW * (k - 1), -(o.y + TH * (j - 1)))
            t:SetTexture(id, nil, nil, "TRILINEAR")
            t:SetVertexColor(tint[1], tint[2], tint[3]); t:Show()
          end
        end
      end
    end
  end
end

function ns.MapFog_Refresh()
  lastKey = nil
  if frame and frame:IsVisible() then pcall(draw) end
end
ns.MapFog_Draw = function() pcall(draw); return used end -- (tests)

local function Init()
  if frame then return true end
  local canvas = WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
  if not canvas or WorldMapFrame:IsShown() then return false end
  frame = CreateFrame("Frame", nil, canvas)
  frame:SetAllPoints(canvas)
  frame:EnableMouse(false)
  local level = 2000
  pcall(function()
    local d = WorldMapFrame.pinFrameLevelsManager.definitions.PIN_FRAME_LEVEL_MAP_EXPLORATION
    if d and d.startLevel then level = d.startLevel end
  end)
  frame:SetFrameLevel(level)
  local acc = 0
  frame:SetScript("OnUpdate", function(_, el)
    acc = acc + el
    if acc < 0.2 then return end
    acc = 0
    local id = WorldMapFrame:GetMapID()
    local key = tostring(id) .. ":" .. currentLayer(id) .. ":" .. tostring(ns.db and ns.db.mapFog)
    if key ~= lastKey then lastKey = key; pcall(draw) end
  end)
  frame:SetScript("OnHide", function() lastKey = nil end)
  frame:RegisterEvent("MAP_EXPLORATION_UPDATED")
  frame:SetScript("OnEvent", function() lastKey = nil end)
  return true
end

ns.On("LOGIN", function()
  if Init() then return end
  -- the map was open at login: try again once it closes
  local f = CreateFrame("Frame")
  f:SetScript("OnUpdate", function(self) if Init() then self:SetScript("OnUpdate", nil) end end)
end)
