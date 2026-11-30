local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- Settings > Leftover quest items (2.72.0, the idea from OneForAll 6.5.0): quest items in your bags that no quest of
-- yours needs any more. The game itself says which quest an item is for: an item a quest in your log still needs has
-- that quest's title and objective lines in its tooltip (tooltip line types QuestTitle and QuestObjective). So a
-- quest item (item class 12) with neither, that doesn't start a quest (C_Container.GetContainerItemQuestInfo), is
-- left over: from a quest you finished or dropped. A quest you haven't picked up yet can't show either, so an item
-- you're collecting ahead of time shows up here too; the page says so, and deleting asks a second press.
---------------------------------------------------------------------------

local QUEST_CLASS = 12
local T_QUEST_OBJ, T_QUEST_TITLE = 8, 17

local function Needed(tip)
  if type(tip) ~= "table" or ns.IsSecret(tip) or type(tip.lines) ~= "table" or ns.IsSecret(tip.lines) then return true end
  local ot = (Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective) or T_QUEST_OBJ
  local tt = (Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestTitle) or T_QUEST_TITLE
  for _, line in ipairs(tip.lines) do
    if type(line) == "table" and (line.type == ot or line.type == tt) then return true end
  end
  return false
end

-- { { bag, slot, id, count, link } } of what's left over
function ns.QuestJunkScan()
  local out = {}
  if not (C_Container and C_Container.GetContainerNumSlots and C_TooltipInfo and C_TooltipInfo.GetBagItem) then return out end
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      local id = info and info.itemID
      if id and not ns.IsSecret(id) then
        local ok, _, _, _, _, _, cls = pcall(instant, id)
        if ok and cls == QUEST_CLASS then
          local starts = false
          if C_Container.GetContainerItemQuestInfo then
            local okQ, q = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
            starts = okQ and type(q) == "table" and q.questID ~= nil and q.questID ~= 0
          end
          if not starts then
            local okT, tip = pcall(C_TooltipInfo.GetBagItem, bag, slot)
            if okT and not Needed(tip) then
              out[#out + 1] = { bag = bag, slot = slot, id = id, count = info.stackCount or 1, link = info.hyperlink }
            end
          end
        end
      end
    end
  end
  return out
end

local page, rows, sure = nil, {}, nil
local function Refresh()
  if not page then return end
  local list = ns.QuestJunkScan()
  local y = -96
  for i, e in ipairs(list) do
    local r = rows[i]
    if not r then
      r = CreateFrame("Frame", nil, page)
      r:SetSize(560, 26)
      r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(22, 22); r.icon:SetPoint("LEFT", 2, 0)
      r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
      r.name:SetWidth(360); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
      r.del = ns.MakeButton(r, L["Delete"], 110, function()
        local e2 = r.e
        if not e2 or InCombatLockdown() then return end
        if sure ~= e2.bag * 1000 + e2.slot then sure = e2.bag * 1000 + e2.slot; Refresh() return end
        sure = nil
        -- the same item still in that slot?
        local now = C_Container.GetContainerItemInfo(e2.bag, e2.slot)
        if not (now and now.itemID == e2.id) then Refresh() return end
        ClearCursor()
        C_Container.PickupContainerItem(e2.bag, e2.slot)
        if CursorHasItem and CursorHasItem() then DeleteCursorItem() end
        ns.Print(string.format(L["Deleted %s."], e2.link or e2.id))
        if C_Timer and C_Timer.After then C_Timer.After(0.3, Refresh) else Refresh() end
      end)
      r.del:SetPoint("RIGHT", 0, 0)
      r:EnableMouse(true)
      r:SetScript("OnEnter", function(self)
        if self.e and self.e.link then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(self.e.link); GameTooltip:Show() end
      end)
      r:SetScript("OnLeave", function() GameTooltip:Hide() end)
      rows[i] = r
    end
    r.e = e
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 12, y)
    local icon = (C_Item and C_Item.GetItemIconByID) and C_Item.GetItemIconByID(e.id)
    r.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    r.name:SetText((e.link or ("item " .. e.id)) .. ((e.count or 1) > 1 and ("  |cff9a9aa8x" .. e.count .. "|r") or ""))
    r.del:SetText(sure == e.bag * 1000 + e.slot and L["Sure? Press again"] or L["Delete"])
    r:Show()
    y = y - 28
  end
  for i = #list + 1, #rows do rows[i]:Hide() end
  page.empty:SetShown(#list == 0)
end

ns.RegisterTab("questjunk", L["Leftover quest items"], function(panel)
  page = panel
  local note = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  note:SetPoint("TOPLEFT", 12, -10); note:SetPoint("RIGHT", panel, "RIGHT", -12, 0); note:SetJustifyH("LEFT")
  note:SetText(L["Quest items in your bags that no quest in your log needs: from quests you finished or dropped. Something you're collecting for a quest you haven't picked up yet shows here too, so look before you delete. Delete asks a second press."])
  local scan = ns.MakeButton(panel, L["Scan bags again"], 160, function() sure = nil; Refresh() end)
  scan:SetPoint("TOPLEFT", 12, -60)
  panel.empty = panel:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  panel.empty:SetPoint("TOPLEFT", 12, -100)
  panel.empty:SetText(L["No leftover quest items in your bags."])
end, function() sure = nil; Refresh() end)
