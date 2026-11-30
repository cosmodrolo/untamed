local _, ns = ...

---------------------------------------------------------------------------
-- Where your Hearthstone takes you. The game only names the inn (GetBindLocation), so Untamed keeps the spot:
-- where you stood when you set it (beside the innkeeper), or where the Hearthstone last set you down, kept with
-- the inn's name. When the names stop agreeing (you bound somewhere else before Untamed watched), the spot is
-- unknown until you bind or hearth again. Routes plan with it (the Untamed_Routes module).
--  * ns.cdb.hearth = { name, map, x, y }   map, x, y in the game's world yards (UnitPosition)
-- The same way Shortest Path Forever does it (GPL-3.0-or-later, by cjber).
---------------------------------------------------------------------------
local JUMP_YARDS, JUMP_SPEED, WAIT, AFTER_LOADING = 100, 20, 60, 10
local HEARTH_SPELLS = { [8690] = true, [556] = true }   -- Hearthstone, Astral Recall
local landing

local function Here()
  if not UnitPosition then return nil end
  local x, y, _, map = UnitPosition("player")
  if x and y and map and not ns.IsSecret(x) and not ns.IsSecret(map) and (x ~= 0 or y ~= 0) then return x, y, map end
end

local function BindName()
  local name = GetBindLocation and GetBindLocation()
  if type(name) == "string" and name ~= "" and not ns.IsSecret(name) then return name end
end

-- the spot, when the game's inn name still matches the one Untamed kept
function ns.HearthSpot()
  local h = ns.cdb and ns.cdb.hearth
  local name = BindName()
  if h and name and h.name == name then return h end
end

local function Record(name, map, x, y)
  local h = ns.cdb.hearth
  if h and h.name == name and h.map == map and (h.x - x) ^ 2 + (h.y - y) ^ 2 <= JUMP_YARDS ^ 2 then return end
  ns.cdb.hearth = { name = name, map = map, x = x, y = y }
end

-- after a hearth: the first jump faster than any mount (or onto another map) is where it set you down
local function Sample()
  local w = landing
  if not w then return end
  local now = GetTime()
  if now > w.deadline then landing = nil return end
  local name = BindName()
  if not name or name ~= w.name then landing = nil return end
  local x, y, map = Here()
  if not x then w.map = nil return end
  local limit = JUMP_YARDS + JUMP_SPEED * (now - w.at)
  if not w.map or map ~= w.map or (x - w.x) ^ 2 + (y - w.y) ^ 2 > limit ^ 2 then
    landing = nil
    Record(name, map, x, y)
    return
  end
  w.map, w.x, w.y, w.at = map, x, y, now
end

local f = CreateFrame("Frame")
f:RegisterEvent("HEARTHSTONE_BOUND")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
if f.RegisterUnitEvent then f:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player") else f:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED") end
f:SetScript("OnEvent", function(_, event, a1, _, spell)
  if not ns.cdb then return end
  if event == "PLAYER_ENTERING_WORLD" then
    if landing then landing.deadline = GetTime() + AFTER_LOADING; Sample() end
    return
  end
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    if a1 ~= "player" or ns.IsSecret(spell) or not HEARTH_SPELLS[spell] then return end
    local name = BindName()
    if not name then return end
    local x, y, map = Here()
    local now = GetTime()
    landing = { name = name, map = map, x = x, y = y, at = now, deadline = now + WAIT }
    return
  end
  -- HEARTHSTONE_BOUND: you're standing at the inn
  landing = nil
  local x, y, map = Here()
  local name = BindName()
  if x and name then ns.cdb.hearth = { name = name, map = map, x = x, y = y } else ns.cdb.hearth = nil end
end)

local t = CreateFrame("Frame")
local acc = 0
t:SetScript("OnUpdate", function(_, e)
  if not landing then return end
  acc = acc + e
  if acc < 0.5 then return end
  acc = 0
  Sample()
end)
