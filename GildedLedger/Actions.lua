-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- One-button helpers: pick every lockbox, and disenchant everything worth disenchanting.
-- Blizzard lets an addon cast only from a real click or key press, so the big button always aims at the
-- NEXT item: click it (or press its key, set under Key Bindings > AddOns) once per item. It retargets itself.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, Art = GL.UI, GL.Art
local kit = UI.kit
local C, box, text, icon, button = kit.C, kit.box, kit.text, kit.icon, kit.button
local Actions = {}
GL.Actions = Actions

BINDING_HEADER_GILDEDLEDGER = "Gilded Ledger"
_G["BINDING_NAME_CLICK GildedLedgerPickButton:LeftButton"] = "Pick or open the next lockbox"
_G["BINDING_NAME_CLICK GildedLedgerDisenchantButton:LeftButton"] = "Disenchant the next item"

local PICK_LOCK, DISENCHANT = 1804, 13262
local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  if GetSpellInfo then return (GetSpellInfo(id)) end
end
local function knows(id)
  return (IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id)) or false
end
local function combat() return InCombatLockdown and InCombatLockdown() end

-- every bag slot with an item: { bag, slot, info }
local function slots()
  local out, CC = {}, C_Container
  if not (CC and CC.GetContainerNumSlots) then return out end
  for bag = 0, GL.QoL.LastBag() do
    for slot = 1, CC.GetContainerNumSlots(bag) or 0 do
      local info = CC.GetContainerItemInfo(bag, slot)
      if info and info.itemID then out[#out + 1] = { bag = bag, slot = slot, info = info } end
    end
  end
  return out
end

-- the text lines of a bag item's tooltip
-- (2.84.0) an item whose tooltip was read and says nothing about a lock never will: only lockboxes are read again. Reading
-- every item's tooltip after every ability you used was a hitch each time.
local noLock = {}
local scanTip
local function tipLines(bag, slot)
  local lines = {}
  if C_TooltipInfo and C_TooltipInfo.GetBagItem then
    local data = C_TooltipInfo.GetBagItem(bag, slot)
    for _, l in ipairs(data and data.lines or {}) do lines[#lines + 1] = l.leftText or "" end
    return lines
  end
  if not scanTip then
    scanTip = CreateFrame("GameTooltip", "GildedLedgerScanTip", nil, "GameTooltipTemplate")
    scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
  end
  scanTip:ClearLines(); scanTip:SetBagItem(bag, slot)
  for i = 1, scanTip:NumLines() or 0 do
    local fs = _G["GildedLedgerScanTipTextLeft" .. i]
    lines[#lines + 1] = fs and fs:GetText() or ""
  end
  return lines
end

-- ---------------------------------------------------------------- the popup window
local function popup(key, title, art, buttonName, height)
  local p = box(UIParent, 330, height or 370, "window")
  p:SetFrameStrata("HIGH"); p:SetClampedToScreen(true)
  p:EnableMouse(true); p:SetMovable(true); p:RegisterForDrag("LeftButton")
  p:SetScript("OnDragStart", p.StartMoving)
  p:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    GL.settings.popups = GL.settings.popups or {}
    GL.settings.popups[key] = { point, rel, x, y }
  end)
  local pos = GL.settings.popups and GL.settings.popups[key]
  if pos then p:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else p:SetPoint("CENTER", key == "pick" and -200 or 200, 60) end
  local ic = icon(p, 28); ic:SetPoint("TOPLEFT", 14, -14); ic:SetTexture("Interface\\Icons\\" .. art)
  p.title = text(p, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); p.title:SetPoint("TOPLEFT", 52, -14); p.title:SetText(title)
  p.sub = text(p, 10, C.muted); p.sub:SetPoint("TOPLEFT", 52, -34); p.sub:SetWidth(240)
  p.close = button(p, "X", 22, 22, function() p:Hide() end); p.close:SetPoint("TOPRIGHT", -12, -12)
  p.rows = {}
  for i = 1, 8 do
    local r = CreateFrame("Button", nil, p); r:SetSize(302, 26); r:SetPoint("TOPLEFT", 14, -56 - (i - 1) * 27)
    r:RegisterForClicks("AnyUp")
    r.bg = Art.image(r, "row", "BACKGROUND"); r.bg:SetAllPoints(); Art.tint(r.bg, i % 2 == 0 and C.rowAlt or C.row)
    r.icon = icon(r, 18); r.icon:SetPoint("LEFT", 5, 0)
    r.name = text(r, 11, C.text); r.name:SetPoint("LEFT", 28, 0); r.name:SetWidth(170)
    r.info = text(r, 10, C.muted, "RIGHT"); r.info:SetPoint("RIGHT", -6, 0); r.info:SetWidth(110)
    r:SetScript("OnEnter", function(self)
      if not self.d then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetBagItem(self.d.bag, self.d.slot); GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.rows[i] = r
  end
  p.more = text(p, 10, C.muted); p.more:SetPoint("TOPLEFT", 16, -276)
  -- The secure button: its click is the cast. It is NOT a child of the window: a window holding a secure button
  -- becomes protected, and then the game won't let it move or close in combat. The button sits over the window
  -- out of combat and steps aside (hidden, unanchored) when combat starts - it can't cast in combat anyway.
  local b = CreateFrame("Button", buttonName, UIParent, "SecureActionButtonTemplate")
  b:SetSize(302, 40)
  b:SetFrameStrata("HIGH"); b:SetFrameLevel(p:GetFrameLevel() + 10)
  b.window = p
  function b:Dock()
    if combat() then return end
    self:ClearAllPoints(); self:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 14, 42)
    self:SetShown(p:IsShown())
  end
  function b:Undock()
    self:Hide(); self:ClearAllPoints(); self:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
  p:HookScript("OnShow", function() b:Dock() end)
  p:HookScript("OnHide", function() if not combat() then b:Hide() end; C_Timer.After(0, function() Actions.RefreshNudges() end) end)
  b:Dock()
  b:RegisterForClicks("AnyUp", "AnyDown")
  b:SetAttribute("type", "macro")
  b.art = Art.round(b, "button_on")
  b.glow = Art.nine(b, "glow", 0.3, 12, "BORDER"); b.glow:Blend("ADD"); b.glow:SetShown(false)
  b:HookScript("OnEnter", function() b.glow:SetShown(true) end)
  b:HookScript("OnLeave", function() b.glow:SetShown(false) end)
  b.label = text(b, 13, C.ink, "CENTER"); b.label:SetPoint("CENTER"); b.label:SetWidth(290)
  p.action = b
  b:HookScript("PreClick", function()
    -- a click while still casting (or looting) is just early, not a refusal
    local busy = (UnitCastingInfo and UnitCastingInfo("player")) or (UnitChannelInfo and UnitChannelInfo("player"))
    Actions.lastClick = { key = key, t = GetTime(), busy = busy and true or false }
  end)
  -- (in combat, where the button was)
  p.wait = text(p, 12, C.muted, "CENTER"); p.wait:SetPoint("BOTTOMLEFT", 14, 54); p.wait:SetWidth(302)
  p.wait:SetText("In combat - the button comes back when it ends"); p.wait:Hide()
  p.status = text(p, 10, C.muted); p.status:SetPoint("BOTTOMLEFT", 16, 26); p.status:SetWidth(300)
  p.foot = text(p, 10, C.muted); p.foot:SetPoint("BOTTOMLEFT", 16, 12); p.foot:SetWidth(300)
  p:Hide()
  return p
end

-- point the secure button at a macro (only possible outside combat)
local function aim(p, macro, label)
  if combat() then return false end
  p.action:SetAttribute("macrotext", macro or "")
  p.action.label:SetText(label)
  p.action.art:Set(macro and "button_on" or "button")
  return true
end

Actions.Popup, Actions.Aim = popup, aim

local function fill(p, list, describe)
  for i, r in ipairs(p.rows) do
    local d = list[i]
    r.d = d
    r:SetShown(d ~= nil)
    if d then
      r.icon:SetTexture(d.icon or GL.ItemIcon(d.id))
      local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.quality or 1]
      r.name:SetText((q and q.hex or "") .. (d.name or "?") .. (q and "|r" or "") .. ((d.count or 1) > 1 and ("  x" .. d.count) or ""))
      r.info:SetText(describe(d))
    end
  end
  p.more:SetText(#list > #p.rows and ("and %d more"):format(#list - #p.rows) or "")
end

-- ---------------------------------------------------------------- lockboxes
local Pick = {}
Actions.Pick = Pick
-- boxes that stay worth opening once unlocked; others are learned the first time they're seen locked
local BOXES = { [4632] = true, [4633] = true, [4634] = true, [4636] = true, [4637] = true, [4638] = true, [5758] = true,
                [5759] = true, [5760] = true, [16882] = true, [16883] = true, [16884] = true, [16885] = true }

-- Pick Lock by spell ID, by its name in the spellbook, or simply being a rogue (the spell ID may differ on Forever)
local function canPick()
  if knows(PICK_LOCK) then return true end
  local name = spellName(PICK_LOCK) or "Pick Lock"
  if C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name) then return true end
  if GetSpellInfo and GetSpellInfo(name) then return true end
  return UnitClass and select(2, UnitClass("player")) == "ROGUE" or false
end
Pick.CanPick = canPick
Pick.picked = {} -- bag:slot:itemID of boxes your Pick Lock succeeded on
Pick.failed = {} -- bag:slot:itemID -> how often the game refused it (twice: skipped, so the button moves on)
local function slotKey(d) return d.bag .. ":" .. d.slot .. ":" .. d.id end

local function lockpickSkill()
  if GL.LockGuide then local n = GL.LockGuide.Skill(); if n and n > 0 then return n end end
  return (GL.SkillLine(633))
end

function Pick:Scan()
  local locked, unlocked, learned = {}, {}, GL.db.lockboxes or {}
  GL.db.lockboxes = learned
  for _, s in ipairs(slots()) do
    local id, info = s.info.itemID, s.info
    if not noLock[id] then
    local lines = tipLines(s.bag, s.slot)
    local word = LOCKED or "Locked"
    local isLocked, need, readable = false, nil, #lines > 0
    for _, l in ipairs(lines) do
      local plain = l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      if plain == word or plain:find("^%s*" .. word .. "%s*$") then isLocked = true end
      local n = plain:match("Lockpicking%D*(%d+)")
      if n then need = tonumber(n) end
    end
    local isBox = isLocked or need ~= nil or BOXES[id] or learned[id]
    local d = { bag = s.bag, slot = s.slot, id = id, link = info.hyperlink, icon = info.iconFileID, quality = info.quality,
                name = GL.ItemName(id), need = need }
    if isBox then
      learned[id] = true
      -- Unlocked only when your Pick Lock worked on it, or its tooltip shows neither "Locked" nor a
      -- Lockpicking requirement. Anything uncertain counts as locked, so the button casts Pick Lock on it.
      local picked = self.picked[slotKey(d)]
      local clearlyOpen = readable and not isLocked and need == nil
      -- (your Pick Lock worked on it: unlocked, even if the tooltip still says "Locked" for a moment - that made
      -- the button cast Pick Lock on it again and get stuck)
      if picked or (not isLocked and clearlyOpen) then unlocked[#unlocked + 1] = d
      else d.locked = true; locked[#locked + 1] = d end
    elseif #lines > 1 then noLock[id] = true end
    end
  end
  table.sort(locked, function(a, b)
    if (a.need or 1000) ~= (b.need or 1000) then return (a.need or 1000) < (b.need or 1000) end
    return a.bag * 100 + a.slot < b.bag * 100 + b.slot
  end)
  local skill = lockpickSkill()
  for _, d in ipairs(locked) do d.tooHard = skill and d.need and d.need > skill end
  return locked, unlocked, skill
end

function Pick:Update()
  local p = self.panel
  if not p or not p:IsShown() then return end
  local locked, unlocked, skill = self:Scan()
  local list = {}
  for _, d in ipairs(locked) do list[#list + 1] = d end
  for _, d in ipairs(unlocked) do list[#list + 1] = d end
  fill(p, list, function(d)
    if (Pick.failed[slotKey(d)] or 0) >= 2 then return "|cfff26b6bcouldn't - skipped|r" end
    if not d.locked then return "|cff73e68cunlocked: open it|r" end
    return d.tooHard and ("|cfff26b6bneeds %d|r"):format(d.need) or (d.need and ("skill %d"):format(d.need) or "locked")
  end)
  local name = spellName(PICK_LOCK) or "Pick Lock"
  local nextLocked
  for _, d in ipairs(locked) do if not d.tooHard and (Pick.failed[slotKey(d)] or 0) < 2 then nextLocked = d; break end end
  if self.choice then
    for _, d in ipairs(list) do
      if slotKey(d) == self.choice then if d.locked then nextLocked = d else nextLocked = nil; unlocked = { d } end end
    end
  end
  local target = nextLocked or unlocked[1]
  p.sub:SetText(("%d locked, %d ready to open%s"):format(#locked, #unlocked, skill and (", your skill " .. skill) or ""))
  if combat() then p.status:SetText("|cfffab84dIn combat: you can still move or close this window.|r"); p.wait:Show(); return end
  self.target = nil
  if nextLocked and canPick() then
    self.target = slotKey(nextLocked)
    aim(p, ("/cast %s\n/use %d %d"):format(name, nextLocked.bag, nextLocked.slot), ("%s: %s  (%d left)"):format(name, nextLocked.name, #locked))
  elseif unlocked[1] then
    local u
    for _, d in ipairs(unlocked) do if (Pick.failed[slotKey(d)] or 0) < 2 then u = d; break end end
    if u then
      self.target = slotKey(u)
      aim(p, ("/use %d %d"):format(u.bag, u.slot), ("Open: %s  (%d left)"):format(u.name, #unlocked))
    else aim(p, nil, "These boxes couldn't be opened") end
  else
    aim(p, nil, #locked > 0 and "Your Lockpicking is too low for these" or "No lockboxes in your bags")
  end
  p.status:SetText(target and "Click once per box, or set a key under Key Bindings > AddOns." or "")
  p.foot:SetText(canPick() and "Click a box to do it next. Unlocked boxes stay until you open them." or "Pick Lock is a rogue ability; this can still open unlocked boxes.")
end

function Pick:Show()
  if not self.panel and combat() then self.wantShow = true; return GL:Print("You're in combat; the lockbox window opens when it ends.") end
  if not self.panel then
    self.panel = popup("pick", "Lockboxes", "INV_Misc_Bag_10_Black", "GildedLedgerPickButton")
    for _, r in ipairs(self.panel.rows) do
      r:SetScript("OnClick", function(row) if row.d and not combat() then Pick.choice = slotKey(row.d); Pick:Update() end end)
    end
  end
  self.failed = {} -- reopening the window tries skipped boxes again
  self.panel:Show()
  if Actions.RefreshNudges then Actions.RefreshNudges() end
  self.panel.wait:SetShown(combat() and true or false)
  self:Update()
end
function Pick:Toggle() if self.panel and self.panel:IsShown() then self.panel:Hide() else self:Show() end end

-- ---------------------------------------------------------------- disenchanting bags
local Bag = { failed = {} }
Actions.Disenchant = Bag

function Bag:Scan()
  local DE, out, keep = GL.Disenchant, {}, GL.db.deKeep or {}
  GL.db.deKeep = keep
  local cut, mode = 1 - GL.Cut() / 100, GL.settings.deMode or "worth"
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  for _, s in ipairs(slots()) do
    local info, id = s.info, s.info.itemID
    local inSet = C_Container.GetContainerItemEquipmentSetInfo and C_Container.GetContainerItemEquipmentSetInfo(s.bag, s.slot)
    local de = not keep[id] and not inSet and DE:Info({ itemID = id, link = info.hyperlink })
    if de and (de.quality < 4 or GL.settings.dePurple) then
      local value = DE:Value(DE:Outcomes(de.quality, de.ilvl, de.weapon))
      local net = value and math.floor(value * cut)
      local vendor = de.sell or 0
      local e = not info.isBound and GL.Lowest(id)
      local ah = e and e.min and math.floor(e.min * cut) or 0
      local better = net and math.max(vendor, ah) > net
      local unknownWorth = not net and de.quality > 2 -- blues and better aren't destroyed on a guess
      if mode == "all" or not (better or unknownWorth) then
        out[#out + 1] = { bag = s.bag, slot = s.slot, id = id, link = info.hyperlink, icon = info.iconFileID, quality = de.quality,
                          name = (fn and fn(info.hyperlink or id)) or GL.ItemName(id), value = net, vendor = vendor, ah = ah }
      end
    end
  end
  table.sort(out, function(a, b) return (a.value or 0) > (b.value or 0) end)
  return out
end

function Bag:Update()
  local p = self.panel
  if not p or not p:IsShown() then return end
  local list = self:Scan()
  local total = 0
  for _, d in ipairs(list) do total = total + (d.value or 0) end
  fill(p, list, function(d)
    if (Bag.failed[slotKey(d)] or 0) >= 2 then return "|cfff26b6bcouldn't - skipped|r" end
    return d.value and ("~" .. GL.Money(d.value, true)) or "|cffb39e7dvalue unknown|r"
  end)
  p.sub:SetText(("%d to disenchant, about %s in materials"):format(#list, GL.Money(total, true)))
  p.modeAll:Refresh(); p.purple:Refresh()
  if combat() then p.status:SetText("|cfffab84dIn combat: you can still move or close this window.|r"); p.wait:Show(); return end
  -- the first one the game hasn't refused twice (a refused one used to hold the button for good)
  local d
  for _, x in ipairs(list) do if (Bag.failed[slotKey(x)] or 0) < 2 then d = x; break end end
  self.target = d and slotKey(d)
  if d and knows(DISENCHANT) then
    local name = spellName(DISENCHANT) or "Disenchant"
    aim(p, ("/cast %s\n/use %d %d"):format(name, d.bag, d.slot), ("%s: %s  (%d left)"):format(name, d.name, #list))
    p.status:SetText("Click once per item. Right-click a row to keep that item.")
  else
    aim(p, nil, not knows(DISENCHANT) and "You don't know Disenchant (Enchanting)" or "Nothing to disenchant")
    p.status:SetText("")
  end
end

function Bag:Show()
  if not self.panel and combat() then self.wantShow = true; return GL:Print("You're in combat; the disenchant window opens when it ends.") end
  if not self.panel then
    local p = popup("de", "Disenchant my bags", "INV_Enchant_Disenchant", "GildedLedgerDisenchantButton", 420)
    p.modeAll = kit.check(p, "Everything, even when selling pays more", "deModeAll", function()
      GL.settings.deMode = GL.settings.deModeAll and "all" or "worth"; Bag:Update()
    end)
    p.modeAll:SetWidth(300); p.modeAll:SetPoint("TOPLEFT", 16, -296)
    p.purple = kit.check(p, "Include purple (epic) items", "dePurple", function() Bag:Update() end)
    p.purple:SetWidth(300); p.purple:SetPoint("TOPLEFT", 16, -318)
    p.foot:SetText("Gear in equipment sets and items you keep are never touched.")
    for _, r in ipairs(p.rows) do
      r:RegisterForClicks("RightButtonUp")
      r:SetScript("OnClick", function(self)
        if self.d and not combat() then
          GL.db.deKeep[self.d.id] = true
          GL:Print(self.d.name .. " will be kept. Tools clears the keep list.")
          Bag:Update()
        end
      end)
    end
    self.panel = p
  end
  self.failed = {} -- reopening the window tries skipped items again
  self.panel:Show()
  if Actions.RefreshNudges then Actions.RefreshNudges() end
  self.panel.wait:SetShown(combat() and true or false)
  self:Update()
end
function Bag:Toggle() if self.panel and self.panel:IsShown() then self.panel:Hide() else self:Show() end end

-- ---------------------------------------------------------------- when new work lands: the window, a small button, or nothing
-- pickPopupMode / dePopupMode: "button" (a small button with the count - click it when you're ready), "window"
-- (the window opens by itself), "off"
GL.defaults.pickPopupMode = "button"
GL.defaults.dePopupMode = "window"
Actions.MODES = { button = { "Small button", "window" }, window = { "Open the window", "off" }, off = { "Nothing", "button" } }
function Actions.Mode(key)
  local s = GL.settings
  local m = s[key .. "PopupMode"]
  if not m then m = s[key .. "Popup"] == false and "off" or GL.defaults[key .. "PopupMode"] end
  return Actions.MODES[m] and m or "button"
end
function Actions.CycleMode(key)
  GL.settings[key .. "PopupMode"] = Actions.MODES[Actions.Mode(key)][2]
  GL.settings[key .. "Popup"] = nil
  Actions.RefreshNudges()
end
Actions.nudges = {}
local function nudge(key)
  local b = Actions.nudges[key]
  if b then return b end
  local who = key == "pick" and Pick or Bag
  b = CreateFrame("Button", "GildedLedgerNudge" .. key, UIParent)
  b:SetSize(38, 38); b:SetFrameStrata("MEDIUM"); b:SetClampedToScreen(true)
  b:SetMovable(true); b:RegisterForDrag("LeftButton"); b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
  b.icon:SetTexture(key == "pick" and "Interface\\Icons\\INV_Misc_Bag_10_Black" or "Interface\\Icons\\INV_Enchant_Disenchant")
  b.border = b:CreateTexture(nil, "OVERLAY"); b.border:SetPoint("TOPLEFT", -3, 3); b.border:SetPoint("BOTTOMRIGHT", 3, -3)
  b.border:SetColorTexture(0.85, 0.68, 0.3, 0.9); b.border:SetDrawLayer("BACKGROUND")
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  b:SetScript("OnDragStart", b.StartMoving)
  b:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    GL.settings.nudgePos = GL.settings.nudgePos or {}
    GL.settings.nudgePos[key] = { point, rel, x, y }
  end)
  local pos = GL.settings.nudgePos and GL.settings.nudgePos[key]
  if pos then b:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else b:SetPoint("CENTER", UIParent, "CENTER", key == "pick" and 300 or 346, -120) end
  b:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then who.nudgeHidden = who.nudgeCount; self:Hide(); return end
    who:Show(); self:Hide()
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(key == "pick" and ("%d lockbox%s to open"):format(who.nudgeCount or 0, (who.nudgeCount or 0) == 1 and "" or "es")
      or ("%d item%s to disenchant"):format(who.nudgeCount or 0, (who.nudgeCount or 0) == 1 and "" or "s"), 1, 0.82, 0.3)
    GameTooltip:AddLine("Click: open the window.  Right-click: hide until more come.  Drag: move.", 1, 1, 1, true)
    GameTooltip:AddLine("Change what happens in Settings or on Tools.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:Hide()
  Actions.nudges[key] = b
  return b
end
-- the small buttons: shown while there's work, the window is closed and the mode is "button"
function Actions.RefreshNudges()
  for _, key in ipairs({ "pick", "de" }) do
    local who = key == "pick" and Pick or Bag
    local n = who.nudgeCount or 0
    local want = Actions.Mode(key) == "button" and n > 0 and not (who.panel and who.panel:IsShown())
      and not (who.nudgeHidden and n <= who.nudgeHidden)
    if want then local b = nudge(key); b.count:SetText(n); b:Show()
    elseif Actions.nudges[key] then Actions.nudges[key]:Hide() end
    if n == 0 then who.nudgeHidden = nil end
  end
end

-- ---------------------------------------------------------------- keeping them current
local queued = false
local later = false
local function refresh()
  if queued then return end
  -- in combat nothing here can be clicked: one look when it ends (2.84.0)
  local open = Pick.panel and Pick.panel:IsShown() or Bag.panel and Bag.panel:IsShown()
  if combat() then later = true; if not open then return end end
  -- nobody to do it for: no Pick Lock, no Disenchant, no window open
  if not canPick() and not knows(DISENCHANT) and not open and not next(Actions.nudges or {}) then return end
  queued = true
  C_Timer.After(0.3, function()
    queued = false
    if combat() then later = true; Pick:Update(); Bag:Update() return end
    Pick:Update(); Bag:Update()
    -- how much work there is, for the small buttons
    Pick.nudgeCount = canPick() and #Pick:Scan() or 0
    Bag.nudgeCount = knows(DISENCHANT) and #Bag:Scan() or 0
    Actions.RefreshNudges()
    if combat() then return end
    -- open by themselves when new work turns up (only if you chose that)
    if Actions.Mode("pick") == "window" and canPick() and not (Pick.panel and Pick.panel:IsShown()) then
      local n = Pick.nudgeCount
      if Pick.seen ~= nil and n > Pick.seen then Pick:Show() end
      Pick.seen = n
    else Pick.seen = Pick.nudgeCount end
    if Actions.Mode("de") == "window" and knows(DISENCHANT) and not (Bag.panel and Bag.panel:IsShown()) then
      local n = Bag.nudgeCount
      if n > (Bag.seen or 0) and Bag.seen ~= nil and n > 0 then Bag:Show() end
      Bag.seen = n
    else Bag.seen = Bag.nudgeCount end
  end)
end
GL:On("BAG_UPDATE_DELAYED", refresh)
GL:On("PLAYER_REGEN_ENABLED", function() if later then later = false; refresh() end end)
GL.Register("ITEM_LOCK_CHANGED", "LOOT_CLOSED", "UNIT_SPELLCAST_FAILED", "UI_ERROR_MESSAGE")
GL:On("ITEM_LOCK_CHANGED", refresh)
GL:On("LOOT_CLOSED", refresh)
-- The game refused the click (an error, or the cast failed) within a few seconds: count it against that box or item.
-- errors that mean "not now", not "not this item"
local NOT_NOW_NAMES = { "SPELL_FAILED_SPELL_IN_PROGRESS", "SPELL_FAILED_NOT_READY", "ERR_SPELL_COOLDOWN", "ERR_ABILITY_COOLDOWN",
  "ERR_ITEM_COOLDOWN", "SPELL_FAILED_INTERRUPTED", "SPELL_FAILED_MOVING", "ERR_INV_FULL", "ERR_BAG_FULL", "ERR_ITEM_LOCKED",
  "SPELL_FAILED_AFFECTING_COMBAT", "ERR_NOT_IN_COMBAT", "ERR_LOOT_GONE", "ERR_OBJECT_IS_BUSY", "SPELL_FAILED_CASTER_DEAD" }
local function notNow(message)
  for _, g in ipairs(NOT_NOW_NAMES) do if rawget(_G, g) == message then return true end end
  return false
end
local function refused(message)
  local c = Actions.lastClick
  if not c or c.counted or c.busy or GetTime() - c.t > 3 then return end
  if message and notNow(message) then return end
  c.counted = true
  local who = c.key == "pick" and Pick or Bag
  local target = who.target
  if not target then return end
  who.failed[target] = (who.failed[target] or 0) + 1
  refresh()
end
GL:On("UI_ERROR_MESSAGE", function(_, message) refused(GL.QoL.Plain(message)) end)
GL:On("UNIT_SPELLCAST_FAILED", function(unit) if unit == "player" then refused() end end)
GL:On("PLAYER_ENTERING_WORLD", function() Pick.seen = nil; Bag.seen = nil; refresh() end)
GL:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
  if unit ~= "player" then return end
  if (spellID == PICK_LOCK or (spellID and spellName(spellID) == (spellName(PICK_LOCK) or "Pick Lock"))) and Pick.target then
    Pick.picked[Pick.target] = true
    Pick.choice = nil
  end
  if Actions.lastClick then Actions.lastClick.counted = true end -- it worked
  -- (2.84.0) only after a cast that has to do with bags: these two, or a click on one of the buttons just before
  local name = spellID and spellName(spellID)
  if spellID and not (spellID == PICK_LOCK or spellID == DISENCHANT or name and (name == spellName(PICK_LOCK) or name == spellName(DISENCHANT))
    or Actions.lastClick and GetTime() - (Actions.lastClick.t or 0) < 5) then return end
  refresh()
  -- and once more a moment later: the bags and tooltips catch up after the cast, not with it
  C_Timer.After(1.2, refresh)
end)
-- combat starting: the buttons step aside while that's still allowed, so the windows stay free to move and close
GL.Register("PLAYER_REGEN_DISABLED")
GL:On("PLAYER_REGEN_DISABLED", function()
  for _, w in ipairs({ Pick, Bag }) do
    local p = w.panel
    if p then p.action:Undock(); p.wait:SetShown(p:IsShown()) end
  end
end)
GL:On("PLAYER_REGEN_ENABLED", function()
  for _, w in ipairs({ Pick, Bag }) do
    local p = w.panel
    if p then p.wait:Hide(); p.action:Dock() end
  end
  if Pick.wantShow then Pick.wantShow = false; Pick:Show() end
  if Bag.wantShow then Bag.wantShow = false; Bag:Show() end
  refresh()
end)
