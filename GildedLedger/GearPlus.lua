-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Best in slot, everywhere else: arrows on the character sheet, upgrades in creature tooltips, and a note
-- when an upgrade lands in your bags. All of it reads the lists the Best in slot page ranks (for your own level).
local _, GL = ...
local Gear = GL.Gear
local Q = setmetatable({}, { __index = function(_, k) return GL.QoL[k] end }) -- QoL.lua loads later
local P = { byNpc = {}, byName = {}, byItem = {}, bySlot = {}, TOP = 10 }
GL.GearPlus = P

local function itemId(link) return link and tonumber(tostring(link):match("item:(%d+)")) end
local function gainOf(item, worn)
  if not worn or worn <= 0 then return nil end
  return math.floor((item.score - worn) / worn * 100 + 0.5)
end
function P.GainText(e)
  if e.empty then return "|cff73e68cempty slot|r" end
  return ("|cff73e68c+%d%%|r"):format(e.gain or 0)
end

-- ---------------------------------------------------------------- the index
-- Only real upgrades count: not one you are wearing, not one a few levels ahead, and better than what you wear.
function P:Reindex(lists, level)
  local byNpc, byName, byItem, bySlot = {}, {}, {}, {}
  local mine = UnitLevel and UnitLevel("player")
  if lists and level and level == mine then
    for i, list in ipairs(lists) do
      local worn = list.worn or 0
      local wornId = itemId(list.wornLink)
      for k = 1, math.min(#list, self.TOP) do
        local it = list[k]
        if not it.soon and it.id ~= wornId and (it.score or 0) > worn then
          local e = { item = it, slot = i, rank = k, gain = gainOf(it, worn), empty = worn <= 0, wornLink = list.wornLink }
          byItem[it.id] = byItem[it.id] or e
          bySlot[i] = bySlot[i] or e
          for _, s in ipairs(it.sources or {}) do
            if (s.kind == "Drop" or s.kind == "Vendor") and s.npc then
              local l = byNpc[s.npc]
              if not l then l = {}; byNpc[s.npc] = l end
              if #l < 6 then l[#l + 1] = { e = e, s = s } end
              if s.npcName then byName[s.npcName:lower()] = l end
            end
          end
        end
      end
    end
  end
  self.byNpc, self.byName, self.byItem, self.bySlot, self.level = byNpc, byName, byItem, bySlot, level
  GL:Fire("GEAR_INDEX")
end

-- ---------------------------------------------------------------- creature tooltips
local function npcIdOf(guid)
  if type(guid) ~= "string" then return nil end
  local ok, kind, id = pcall(string.match, guid, "^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
  if ok and (kind == "Creature" or kind == "Vehicle") then return tonumber(id) end
end
P.NpcIdOf = npcIdOf

-- lines for a creature or vendor: "Hollowed Crown  Head +18%  ~12%"
function P.UnitLines(guid, name)
  local id = npcIdOf(guid)
  local l = (id and P.byNpc[id]) or (type(name) == "string" and P.byName[name:lower()])
  if not l then return nil end
  local out = {}
  for _, x in ipairs(l) do
    local e, s = x.e, x.s
    local it = e.item
    local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
    local nm = (q and q.hex or "|cffffffff") .. (it.name or "?") .. "|r"
    local extra = ""
    if s.kind == "Vendor" then extra = "  |cffb39e7dsold here|r"
    elseif s.npcName and s.zone and GL.World and GL.World.DropChance then
      local c = GL.World.DropChance(s.zone, s.npcName, it.id)
      if c then extra = ("  |cffb39e7d~%s%% drop|r"):format(c >= 10 and math.floor(c + 0.5) or (math.floor(c * 10 + 0.5) / 10)) end
    end
    out[#out + 1] = ("%s  |cffb39e7d%s|r %s%s"):format(nm, Gear.Slots[e.slot][1], P.GainText(e), extra)
  end
  return out
end

local function unitTip(tt, data)
  if not Q.Get("qTipMobUpgrades") or tt ~= GameTooltip then return end
  local guid, name = data and Q.Plain(data.guid), nil
  local line = data and data.lines and data.lines[1]
  if line then name = Q.Plain(line.leftText) end
  if not guid and tt.GetUnit then
    local ok, _, unit = pcall(tt.GetUnit, tt)
    unit = ok and Q.Plain(unit)
    if type(unit) == "string" then
      local okG, g = pcall(UnitGUID, unit); guid = okG and Q.Plain(g) or nil
      if not name then local okN, n = pcall(UnitName, unit); name = okN and Q.Plain(n) or nil end
    end
  end
  local lines = P.UnitLines(guid, name)
  if not lines then return end
  tt:AddLine("Your upgrades here", 0.93, 0.74, 0.36)
  for _, l in ipairs(lines) do tt:AddLine(l, 1, 1, 1) end
  tt:Show()
end
P.UnitTip = unitTip

-- ---------------------------------------------------------------- the character sheet
local BUTTONS = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet", [9] = "Wrist",
  [10] = "Hands", [11] = "Finger0", [12] = "Finger1", [13] = "Trinket0", [14] = "Trinket1", [15] = "Back", [16] = "MainHand",
  [17] = "SecondaryHand", [18] = "Ranged" }
P.BUTTONS = BUTTONS

-- for rings and trinkets the upgrade replaces the weaker one: the one Gear ranked against (or an empty one)
function P.TargetInv(i, e)
  local invs = Gear.Slots[i][2]
  if #invs == 1 then return invs[1] end
  for _, inv in ipairs(invs) do
    local link = GetInventoryItemLink and GetInventoryItemLink("player", inv)
    if e.empty and not link then return inv end
    if not e.empty and link and e.wornLink and itemId(link) == itemId(e.wornLink) then return inv end
  end
  return invs[1]
end

function P:SlotFor(inv)
  for i, slot in ipairs(Gear.Slots) do
    for _, v in ipairs(slot[2]) do
      if v == inv then
        local e = self.bySlot[i]
        if e and P.TargetInv(i, e) == inv then return e, i end
        return nil, i
      end
    end
  end
end

local function slotTip(button)
  if not Q.Get("qGearArrows") or not button then return end
  local e = P:SlotFor(GL.Own(button).inv or button:GetID())
  if not e then return end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine(("Best upgrade: %s  %s"):format(e.item.name or "?", P.GainText(e)), 0.93, 0.74, 0.36)
  local s = e.item.sources and e.item.sources[1]
  if s then GameTooltip:AddLine(Gear.Describe(s), 0.75, 0.75, 0.8, true) end
  GameTooltip:AddLine("Alt-click for the whole list", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

function P:UpdateArrows()
  local on = Q.Get("qGearArrows")
  for inv, name in pairs(BUTTONS) do
    local b = _G["Character" .. name .. "Slot"]
    if b then
      if not GL.Own(b).arrow then
        local t = b:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture("Interface\\Buttons\\Arrow-Up-Up"); t:SetSize(16, 16); t:SetPoint("TOPLEFT", -2, 2)
        if t.SetVertexColor then t:SetVertexColor(0.35, 1, 0.35) end
        GL.Own(b).arrow, GL.Own(b).inv = t, inv
        if b.HookScript and not GL.Own(b).tipHooked then GL.Own(b).tipHooked = true; b:HookScript("OnEnter", function(self) pcall(slotTip, self) end) end
      end
      local e = on and P:SlotFor(inv)
      GL.Own(b).arrow:SetShown(e and true or false)
    end
  end
end

-- ---------------------------------------------------------------- a new upgrade in your bags
local seen, seeded = {}, false
function P:CheckBags()
  local fresh
  Q.EachSlot(function(_, _, link, _, _, _, _, id)
    id = id or itemId(link)
    if id and not seen[id] then
      seen[id] = true
      if seeded and not fresh and self.byItem[id] then fresh = { e = self.byItem[id], link = link, id = id } end
    end
  end)
  seeded = true
  if fresh and Q.Get("qGearToast") then self:Toast(fresh) end
  return fresh
end
function P.Forget() seen, seeded = {}, false end

function P:Toast(f)
  local t = self.toast
  if not t then
    local kit = GL.UI.kit
    t = kit.box(UIParent, 400, 74, "window")
    t:SetPoint("TOP", 0, -150); t:SetFrameStrata("DIALOG")
    t.icon = kit.icon(t, 40); t.icon:SetPoint("LEFT", 14, 0)
    GL.UI.ItemHover(t, t.icon, function() return t.id, t.link end)
    t.title = kit.text(t, 16, kit.C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); t.title:SetPoint("TOPLEFT", 64, -10); t.title:SetText("Upgrade in your bags!")
    t.name = kit.text(t, 13); t.name:SetPoint("TOPLEFT", 64, -32); t.name:SetWidth(240)
    t.sub = kit.text(t, 11, kit.C.muted); t.sub:SetPoint("TOPLEFT", 64, -50); t.sub:SetWidth(240)
    t.equip = kit.button(t, "Equip", 64, 26, function()
      if InCombatLockdown and InCombatLockdown() then GL:Print("Equip it after combat."); return end
      local fn = (C_Item and C_Item.EquipItemByName) or EquipItemByName
      if fn and t.link then fn(t.link, t.inv) end
      t:Hide()
    end)
    t.equip:SetPoint("RIGHT", -12, 0)
    t:EnableMouse(true)
    t:SetScript("OnMouseUp", function() t:Hide() end)
    self.toast = t
  end
  local e = f.e
  t.id, t.link, t.inv = f.id, f.link, P.TargetInv(e.slot, e)
  t.icon:SetTexture(GL.ItemIcon(f.id))
  t.name:SetText(f.link or e.item.name)
  t.sub:SetText(("#%d for %s  %s"):format(e.rank, Gear.Slots[e.slot][1], P.GainText(e)))
  t:Show()
  if PlaySound and SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST then pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST) end
  local mine = t
  if C_Timer then C_Timer.After(12, function() if self.toast == mine and t.link == f.link then t:Hide() end end) end
end

-- ---------------------------------------------------------------- wiring
GL:On("GEAR_INDEX", function() pcall(P.UpdateArrows, P) end)
local bagQueued
GL:On("BAG_UPDATE_DELAYED", function()
  if bagQueued then return end
  bagQueued = true
  C_Timer.After(0.5, function() bagQueued = false; P:CheckBags() end)
end)
GL:On("READY", function()
  local TP = rawget(_G, "TooltipDataProcessor")
  if TP and TP.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TP.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt, data) pcall(unitTip, tt, data) end)
  elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(tt) pcall(unitTip, tt) end)
  end
  if CharacterFrame and CharacterFrame.HookScript then
    CharacterFrame:HookScript("OnShow", function() pcall(P.UpdateArrows, P) end)
  end
  C_Timer.After(5, function() P:CheckBags() end) -- what you log in with is not news
  Q.OnChange("qGearArrows", function() pcall(P.UpdateArrows, P) end)
end)
