local _, ns = ...
local L = ns.L
local C = ns.C

-- Restock: a button beside the vendor window that tops up ammo and pet food.
-- Buys the best ammo for your weapon and the best food your pet eats that this vendor sells.
-- Since 2.72.0 also your own list (any character, any class): UntamedCharDB.restock = { [itemID] = amount to keep },
-- edited on Bags > Restock list; any merchant that sells one for gold tops it up (the idea from OneForAll 6.5.0).
-- The button is Untamed's own frame on UIParent, placed beside the vendor window by reading where that is (before
-- 2.72.0 it was made inside MerchantFrame, which the gamepad UI doesn't forgive).

local AMMO_SUB = { arrows = 2, bullets = 3 }
local FOOD = { "Meat", "Fish", "Cheese", "Bread", "Fungus", "Fruit", "Meat", "Fish" }

local function RangedKind()
  local id = GetInventoryItemID and GetInventoryItemID("player", INVSLOT_RANGED or 18)
  if not id then return nil end
  local _, _, _, _, _, classID, subID
  if C_Item and C_Item.GetItemInfoInstant then _, _, _, _, _, classID, subID = C_Item.GetItemInfoInstant(id)
  elseif GetItemInfoInstant then _, _, _, _, _, classID, subID = GetItemInfoInstant(id) end
  if classID ~= 2 then return nil end
  if subID == 3 then return "bullets" end
  if subID == 2 or subID == 18 then return "arrows" end
end

local function MerchantItemID(i)
  if GetMerchantItemID then return GetMerchantItemID(i) end
  local link = GetMerchantItemLink and GetMerchantItemLink(i)
  return link and tonumber(link:match("item:(%d+)"))
end

local function MerchantPrice(i)
  if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
    local info = C_MerchantFrame.GetItemInfo(i)
    return info and info.price, info and info.stackCount or 1
  end
  local _, _, price, quantity = GetMerchantItemInfo(i)
  return price, quantity or 1
end

local function Count(id) return (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id)) or (GetItemCount and GetItemCount(id)) or 0 end

-- Your quiver or ammo pouch: how much more of one kind of ammo fits in it. Returns the room left
-- (nil when you wear none), and its number of slots.
local function QuiverRoom(ammoID)
  local CC = C_Container
  if not (CC and CC.GetContainerNumSlots and CC.ContainerIDToInventoryID) then return nil end
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local stack = 200
  if info and ammoID then
    local ok, _, _, _, _, _, _, _, maxStack = pcall(info, ammoID)
    if ok and type(maxStack) == "number" and maxStack > 0 then stack = maxStack end
  end
  local room, slots
  for bag = 1, (NUM_BAG_SLOTS or 4) do
    local okI, inv = pcall(CC.ContainerIDToInventoryID, bag)
    local bagItem = okI and inv and GetInventoryItemID("player", inv)
    local classID
    if bagItem and instant then
      local ok, _, _, _, _, _, cls = pcall(instant, bagItem)
      classID = ok and cls or nil
    end
    if classID == 11 then                      -- a quiver or an ammo pouch
      local n = CC.GetContainerNumSlots(bag) or 0
      room, slots = room or 0, (slots or 0) + n
      for slot = 1, n do
        local it = CC.GetContainerItemInfo(bag, slot)
        if not it or not it.itemID then room = room + stack
        elseif it.itemID == ammoID then room = room + math.max(0, stack - (it.stackCount or 0)) end
      end
    end
  end
  return room, slots
end
ns.QuiverRoom = QuiverRoom

-- Best ammo and food this vendor sells for you: returns { {index, id, want}, ... }
local function Plan()
  local out = {}
  -- your own list: whatever this merchant sells for gold (no item or currency costs) and you have less of
  local list = ns.cdb and ns.cdb.restock
  if list and next(list) then
    for i = 1, (GetMerchantNumItems and GetMerchantNumItems() or 0) do
      local id = MerchantItemID(i)
      local keep = id and list[id]
      if keep and keep > 0 then
        local costItems = GetMerchantItemCostInfo and GetMerchantItemCostInfo(i) or 0
        local price = MerchantPrice(i)
        local have = Count(id)
        if (costItems or 0) == 0 and price and price > 0 and have < keep then
          out[#out + 1] = { index = i, id = id, want = keep - have, kind = "list" }
        end
      end
    end
  end
  local db = ns.SearchDB and ns.SearchDB()
  if not db then return out end
  local level = UnitLevel("player")
  local kind = RangedKind()
  local petLevel = UnitExists("pet") and UnitLevel("pet") or nil
  local eats = {}
  for _, d in ipairs(ns.PetDiet and ns.PetDiet() or {}) do eats[d] = true end
  local bestAmmo, bestFood
  for i = 1, (GetMerchantNumItems and GetMerchantNumItems() or 0) do
    local id = MerchantItemID(i)
    local it = id and db.I[id]
    if it then
      if kind and it[4] == 6 and it[5] == AMMO_SUB[kind] and it[3] <= level then
        if not bestAmmo or it[2] > bestAmmo.ilvl then bestAmmo = { index = i, id = id, ilvl = it[2] } end
      elseif petLevel and (it[11] or 0) > 0 and eats[FOOD[it[11]] or ""] and it[3] <= level then
        -- Food far below the pet's level gives little happiness; prefer the highest level food.
        if not bestFood or it[2] > bestFood.ilvl then bestFood = { index = i, id = id, ilvl = it[2] } end
      end
    end
  end
  local _, myClass = UnitClass("player")
  if myClass ~= "HUNTER" then return out end
  if bestAmmo then
    local have = Count(bestAmmo.id)
    local target = ns.db.ammoTarget or 0
    local room = target == 0 and QuiverRoom(bestAmmo.id) or nil
    if room then
      -- "Fill my quiver": whatever still fits in it
      -- whole vendor stacks only, so nothing spills over into your bags
      local _, perBuy = MerchantPrice(bestAmmo.index)
      perBuy = math.max(1, perBuy or 1)
      local want = math.floor(room / perBuy) * perBuy
      if want > 0 then out[#out + 1] = { index = bestAmmo.index, id = bestAmmo.id, want = want, kind = "ammo" } end
    else
      if target == 0 then target = 1000 end      -- no quiver worn: a sensible amount
      if have < target then out[#out + 1] = { index = bestAmmo.index, id = bestAmmo.id, want = target - have, kind = "ammo" } end
    end
  end
  if bestFood and bestFood.ilvl >= (petLevel or 0) - 30 then
    local have = Count(bestFood.id)
    local target = ns.db.foodTarget or 20
    if have < target then out[#out + 1] = { index = bestFood.index, id = bestFood.id, want = target - have, kind = "food" } end
  end
  return out, bestAmmo, bestFood
end

function ns.Restock(quiet, onlyList)
  if InCombatLockdown() then return end
  local plan = Plan()
  if onlyList then
    local keep = {}
    for _, p in ipairs(plan) do if p.kind == "list" then keep[#keep + 1] = p end end
    plan = keep
    if #plan == 0 then return end
  end
  if #plan == 0 then
    if not quiet then ns.Print(L["You're stocked up."]) end
    return
  end
  local spent = 0
  for _, p in ipairs(plan) do
    local price, perBuy = MerchantPrice(p.index)
    perBuy = math.max(1, perBuy or 1)
    -- One purchase = one vendor click (a stack of perBuy items), like clicking the item yourself.
    local bought = 0
    if perBuy == 1 and p.kind == "list" then
      -- sold one at a time: buy the amount in one go (a stack at most per purchase)
      local maxStack = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(p.index)) or 20
      local left = p.want
      while left > 0 do
        local n = math.min(left, math.max(1, maxStack))
        -- (the money the game reports doesn't drop until the purchases arrive: count what this run spent)
        local purse = GetMoney() - spent
        if price and price * n > purse then
          n = price > 0 and math.floor(purse / price) or 0
          if n <= 0 then ns.Print(L["Not enough money to finish restocking."]) break end
        end
        BuyMerchantItem(p.index, n)
        spent = spent + (price or 0) * n
        bought = bought + n
        left = left - n
        if bought >= 1000 then break end
      end
    else
      local clicks = math.min(30, math.ceil(p.want / perBuy))
      for _ = 1, clicks do
        if price and price > GetMoney() - spent then
          ns.Print(L["Not enough money to finish restocking."])
          break
        end
        BuyMerchantItem(p.index)
        spent = spent + (price or 0)
        bought = bought + perBuy
      end
    end
    local name = (GetMerchantItemInfo and GetMerchantItemInfo(p.index)) or ("item " .. p.id)
    if bought > 0 then ns.Print(string.format(L["Bought %d %s."], bought, name)) end
  end
  if spent > 0 and ns.Money then ns.Print(L["Restock cost: "] .. ns.Money(spent)) end
end

local button
-- beside the vendor window, read from where it is (it can be moved), never attached to it
local function Place()
  if not (button and MerchantFrame and MerchantFrame:IsShown()) then return end
  local r, t = MerchantFrame:GetRight(), MerchantFrame:GetTop()
  if not (r and t) or ns.IsSecret(r) or ns.IsSecret(t) then return end
  local k = (MerchantFrame:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  button:ClearAllPoints()
  button:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r * k - 4, t * k - 60)
end
local function UpdateButton()
  if not MerchantFrame then return end
  if not button then
    button = ns.MakeButton(UIParent, L["Restock"], 90, function() ns.Restock(false) end)
    button:SetFrameStrata("DIALOG")
    local acc = 0
    button:SetScript("OnUpdate", function(self, e)
      acc = acc + e
      if acc < 0.5 then return end
      acc = 0
      if not (MerchantFrame and MerchantFrame:IsShown()) then self:Hide() return end
      Place()
    end)
    button:SetScript("OnEnter", function(self)
      local plan, ammo, food = Plan()
      local at = ns.db.ammoTarget or 0
      local _, cls = UnitClass("player")
      local lines = { L["Restock"] }
      if cls == "HUNTER" then
        lines[2] = at == 0 and string.format(L["Fills your quiver or ammo pouch and tops up pet food to %d. Change these in Untamed Settings."], ns.db.foodTarget or 20)
          or string.format(L["Tops up ammo to %d and pet food to %d. Change these in Untamed Settings."], at, ns.db.foodTarget or 20)
      end
      lines[#lines + 1] = L["Your own list: Bags > Restock list."]
      for _, p in ipairs(plan) do
        local name = GetMerchantItemInfo and GetMerchantItemInfo(p.index) or p.id
        lines[#lines + 1] = C.GREEN .. string.format(L["Will buy %d %s"], p.want, name) .. "|r"
      end
      if #plan == 0 then lines[#lines + 1] = C.GREY .. L["Nothing needed from this vendor."] .. "|r" end
      ns.ShowTooltip(self, lines)
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  local plan, ammo, food = Plan()
  local any = false
  for _, p in ipairs(plan) do if p.kind == "list" then any = true end end
  button:SetShown((ammo or food or any) and true or false)
  Place()
end
ns.RestockUpdateButton = UpdateButton

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "MERCHANT_SHOW")
pcall(ev.RegisterEvent, ev, "MERCHANT_UPDATE")
pcall(ev.RegisterEvent, ev, "MERCHANT_CLOSED")
ev:SetScript("OnEvent", function(_, event)
  if not ns.db then return end
  if event == "MERCHANT_CLOSED" then if button then button:Hide() end return end
  local _, class = UnitClass("player")
  local list = ns.cdb and ns.cdb.restock
  if class ~= "HUNTER" and not (list and next(list)) then return end
  if event == "MERCHANT_SHOW" then
    local function go()
      UpdateButton()
      if ns.db.autoRestock then ns.Restock(true)
      elseif ns.db.restockListAuto ~= false and not (IsShiftKeyDown and IsShiftKeyDown()) then ns.Restock(true, true) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.2, go) else go() end
  elseif button and button:IsShown() then
    -- refresh the tooltip state after purchases
  end
end)

ns.On("LOGIN", function()
  for k, v in pairs({ ammoTarget = 0, foodTarget = 20, autoRestock = false }) do
    if ns.db[k] == nil then ns.db[k] = v end
  end
  -- 2.36.1: "Fill my quiver" (0) is the new default. An amount still at the old default of 1000
  -- moves over once; an amount you chose yourself stays.
  if not ns.db.ammoQuiverDefault then
    ns.db.ammoQuiverDefault = true
    if ns.db.ammoTarget == 1000 then ns.db.ammoTarget = 0 end
  end
end)

ns.RestockTest = { Plan = Plan }

---------------------------------------------------------------------------
-- Bags > Restock list (2.72.0, its own tab since 2.75.0): your list, one row per item (keep -/+, remove), and "Add from your bags"
-- (food, drink, potions, reagents and other things a merchant might sell).
---------------------------------------------------------------------------
local page, rows, pick, picking = nil, {}, {}, false
local function List()
  ns.cdb.restock = ns.cdb.restock or {}
  return ns.cdb.restock
end
local function ItemName(id)
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local name, _, quality = nil, nil, nil
  if info then local ok, n, _, q = pcall(info, id); if ok then name, quality = n, q end end
  if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  local col = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  return (col and col.hex or "|cffffffff") .. (name or ("item " .. id)) .. "|r"
end
local function Icon(id)
  local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  return f and f(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function Step(n) if n < 10 then return 1 elseif n < 40 then return 5 elseif n < 100 then return 10 end return 20 end

local function Row(i)
  if rows[i] then return rows[i] end
  local r = CreateFrame("Frame", nil, page)
  r:SetSize(560, 26)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(22, 22); r.icon:SetPoint("LEFT", 2, 0)
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.name:SetWidth(250); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
  r.have = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); r.have:SetPoint("LEFT", r.name, "RIGHT", 6, 0); r.have:SetWidth(70); r.have:SetJustifyH("LEFT")
  r.minus = ns.MakeButton(r, "-", 28, function() local l = List(); if r.id and l[r.id] then l[r.id] = math.max(1, l[r.id] - Step(l[r.id] - 1)); ns.RestockPageRefresh() end end)
  r.minus:SetPoint("LEFT", r.have, "RIGHT", 4, 0)
  r.keep = r:CreateFontString(nil, "OVERLAY", "GameFontNormal"); r.keep:SetPoint("LEFT", r.minus, "RIGHT", 4, 0); r.keep:SetWidth(46)
  r.plus = ns.MakeButton(r, "+", 28, function() local l = List(); if r.id and l[r.id] then l[r.id] = math.min(1000, l[r.id] + Step(l[r.id])); ns.RestockPageRefresh() end end)
  r.plus:SetPoint("LEFT", r.keep, "RIGHT", 4, 0)
  r.del = ns.MakeButton(r, L["Remove"], 70, function() if r.id then List()[r.id] = nil; ns.RestockPageRefresh() end end)
  r.del:SetPoint("LEFT", r.plus, "RIGHT", 8, 0)
  rows[i] = r
  return r
end
local function PickRow(i)
  if pick[i] then return pick[i] end
  local b = ns.MakeButton(page, "", 270, function(self)
    if self.id then
      local n = Count(self.id)
      List()[self.id] = math.max(n, 5)
      picking = false
      ns.RestockPageRefresh()
    end
  end)
  b.icon = b:CreateTexture(nil, "OVERLAY"); b.icon:SetSize(18, 18); b.icon:SetPoint("LEFT", 6, 0)
  pick[i] = b
  return b
end
-- what you carry that a merchant might sell: consumables, reagents, trade goods, projectiles
local PICK_CLASS = { [0] = true, [5] = true, [6] = true, [7] = true, [9] = false, [15] = true }
local function Carried()
  local out, seen = {}, {}
  local l = List()
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      local id = info and info.itemID
      if id and not seen[id] and not l[id] and not ns.IsSecret(id) then
        seen[id] = true
        local ok, _, _, _, _, _, cls = pcall(instant, id)
        if ok and PICK_CLASS[cls] and not (info.isBound and cls == 15) then out[#out + 1] = id end
      end
    end
  end
  table.sort(out, function(a, b) return a < b end)
  return out
end

function ns.RestockPageRefresh()
  if not page then return end
  local l = List()
  local ids = {}
  for id in pairs(l) do ids[#ids + 1] = id end
  table.sort(ids)
  local y = -64
  for i, id in ipairs(ids) do
    local r = Row(i)
    r.id = id
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 12, y)
    r.icon:SetTexture(Icon(id))
    r.name:SetText(ItemName(id))
    r.have:SetText(string.format(L["have %d"], Count(id)))
    r.keep:SetText(tostring(l[id]))
    r:Show()
    y = y - 28
  end
  for i = #ids + 1, #rows do rows[i]:Hide() end
  page.empty:SetShown(#ids == 0)
  page.add:ClearAllPoints(); page.add:SetPoint("TOPLEFT", 12, y - 8)
  page.add:SetText(picking and L["Close the list"] or L["Add something from your bags"])
  y = y - 44
  local n = 0
  if picking then
    for i, id in ipairs(Carried()) do
      if i > 30 then break end
      n = i
      local b = PickRow(i)
      b.id = id
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", 12 + ((i - 1) % 2) * 280, y - math.floor((i - 1) / 2) * 28)
      b.icon:SetTexture(Icon(id))
      b:SetText("      " .. ItemName(id))
      b:Show()
    end
  end
  for i = n + 1, #pick do pick[i]:Hide() end
end

ns.RegisterTab("restock", L["Restock list"], function(panel)
  page = panel
  local note = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  note:SetPoint("TOPLEFT", 12, -10); note:SetPoint("RIGHT", panel, "RIGHT", -12, 0); note:SetJustifyH("LEFT")
  note:SetText(L["What this character keeps in its bags. At every merchant that sells one of them for gold, Untamed buys what's missing when the window opens (hold Shift to skip it), or press the Restock button beside it."])
  panel.empty = panel:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  panel.empty:SetPoint("TOPLEFT", 12, -66)
  panel.empty:SetText(L["Nothing on the list yet."])
  panel.add = ns.MakeButton(panel, L["Add something from your bags"], 270, function() picking = not picking; ns.RestockPageRefresh() end)
end, function() ns.RestockPageRefresh() end)
