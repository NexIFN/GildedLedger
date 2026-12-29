-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- On-screen helpers: the loot feed, chat history and copy chat, free bag slots, help when the bags are full,
-- class colours on unit frames, movable Blizzard windows, thanks for buffs, and the buff reminder.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local Q = GL.QoL
local S = {}
GL.Screen = S
GL.Register("CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "CHAT_MSG_SKILL", "UNIT_AURA", "PLAYER_REGEN_DISABLED", "BAG_UPDATE")

-- ------------------------------------------------------------------ loot feed
-- what you loot floats up beside your character and fades: items (from a quality you pick), money, skill-ups
local feed, pool, live = nil, {}, {}
local function feedFrame()
  if feed then return feed end
  feed = CreateFrame("Frame", "GildedLedgerLootFeed", UIParent)
  feed:SetSize(300, 200); feed:SetPoint("CENTER", UIParent, "CENTER", 180, 40); feed:SetFrameStrata("HIGH")
  feed:SetScript("OnUpdate", function(_, dt)
    for i = #live, 1, -1 do
      local l = live[i]
      l.age = l.age + dt
      local a = l.age < 2.2 and 1 or math.max(0, 1 - (l.age - 2.2) / 1.2)
      l.fs:SetAlpha(a); l.icon:SetAlpha(a)
      l.y = l.y + dt * 18
      l.fs:ClearAllPoints(); l.fs:SetPoint("BOTTOMLEFT", feed, "BOTTOMLEFT", 24, l.y)
      l.icon:ClearAllPoints(); l.icon:SetPoint("RIGHT", l.fs, "LEFT", -4, 0)
      if a <= 0 then l.fs:Hide(); l.icon:Hide(); pool[#pool + 1] = l; table.remove(live, i) end
    end
    if #live == 0 then feed:Hide() end
  end)
  return feed
end
function S.Feed(text, icon)
  local f = feedFrame()
  local l = table.remove(pool)
  if not l then
    l = { fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"), icon = f:CreateTexture(nil, "OVERLAY") }
    l.icon:SetSize(20, 20)
  end
  for _, o in ipairs(live) do o.y = o.y + 22 end -- the older ones make room
  l.age, l.y = 0, 0
  l.fs:SetText(text); l.fs:Show()
  l.icon:SetTexture(icon); l.icon:SetShown(icon ~= nil)
  live[#live + 1] = l
  if #live > 8 then local old = table.remove(live, 1); old.fs:Hide(); old.icon:Hide(); pool[#pool + 1] = old end
  f:Show()
  S.lastFeed = text
end
local function lootPattern(fmt)
  return type(fmt) == "string" and "^" .. fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)") .. "$" or nil
end
local PAT
-- your own loot from the chat line: item id, how many, link, and how ("loot", "given" or "made")
GL:On("CHAT_MSG_LOOT", function(msg)
  msg = Q.Plain(msg)
  if type(msg) ~= "string" then return end
  PAT = PAT or { { lootPattern(rawget(_G, "LOOT_ITEM_SELF_MULTIPLE")), "loot" }, { lootPattern(rawget(_G, "LOOT_ITEM_PUSHED_SELF_MULTIPLE")), "given" },
    { lootPattern(rawget(_G, "LOOT_ITEM_SELF")), "loot" }, { lootPattern(rawget(_G, "LOOT_ITEM_PUSHED_SELF")), "given" },
    { lootPattern(rawget(_G, "LOOT_ITEM_CREATED_SELF_MULTIPLE")), "made" }, { lootPattern(rawget(_G, "LOOT_ITEM_CREATED_SELF")), "made" } }
  for i = 1, 6 do
    local link, n = nil, nil
    if PAT[i][1] then link, n = msg:match(PAT[i][1]) end
    if link then
      local id = tonumber(link:match("item:(%d+)"))
      if not id then return end
      if Q.Get("qLootFeed") then
        local _, _, quality = GL.ItemInfo(id)
        if (quality or 1) >= (Q.Get("qLootQuality") or 1) then S.Feed(link .. ((tonumber(n) or 1) > 1 and (" x" .. n) or ""), GL.ItemIcon(id)) end
      end
      return GL:Fire("LOOTED", id, tonumber(n) or 1, link, PAT[i][2])
    end
  end
end)
GL:On("CHAT_MSG_MONEY", function(msg)
  msg = Q.Plain(msg)
  if type(msg) ~= "string" then return end
  local copper = 0
  for n, unit in msg:gmatch("(%d+) (%a+)") do
    unit = unit:lower()
    copper = copper + (unit:find("^gold") and n * 10000 or unit:find("^silver") and n * 100 or unit:find("^copper") and n or 0)
  end
  if copper <= 0 then return end
  if Q.Get("qLootFeed") and Q.Get("qLootMoney") then S.Feed(GL.Money(copper), "Interface\\Icons\\INV_Misc_Coin_01") end
  GL:Fire("LOOTED_MONEY", copper)
end)
GL:On("CHAT_MSG_SKILL", function(msg)
  if not (Q.Get("qLootFeed") and Q.Get("qLootSkills")) then return end
  msg = Q.Plain(msg)
  if type(msg) ~= "string" then return end
  local skill, rank = msg:match("Your skill in (.+) has increased to (%d+)")
  if skill then S.Feed(("|cff73b6ff%s %s|r"):format(skill, rank)) end
end)

-- ------------------------------------------------------------------ chat
-- the arrow keys go through what you sent before, without holding Alt
function S.ApplyChatArrows()
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local eb = rawget(_G, "ChatFrame" .. i .. "EditBox")
    if eb and eb.SetAltArrowKeyMode then eb:SetAltArrowKeyMode(not Q.Get("qChatArrows")) end
  end
end
Q.OnChange("qChatArrows", S.ApplyChatArrows)

-- a small button on each chat window opens its text to copy
local copyButtons = {}
function S.ChatText(frame)
  local out = {}
  local n = frame.GetNumMessages and frame:GetNumMessages() or 0
  for i = math.max(1, n - 300), n do
    local t = frame:GetMessageInfo(i)
    t = Q.Plain(t)
    if type(t) == "string" then out[#out + 1] = t:gsub("|T.-|t", ""):gsub("|K.-|k", "?") end
  end
  return table.concat(out, "\n")
end
function S.ApplyCopyChat()
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local cf = rawget(_G, "ChatFrame" .. i)
    if cf then
      local b = copyButtons[i]
      if not b and Q.Get("qCopyChat") then
        b = CreateFrame("Button", nil, cf)
        b:SetSize(18, 18); b:SetPoint("TOPRIGHT", cf, "TOPRIGHT", 0, 0); b:SetAlpha(0.25); b:SetFrameStrata("HIGH")
        local t = b:CreateTexture(nil, "ARTWORK"); t:SetAllPoints(); t:SetTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
        b:SetScript("OnEnter", function(self) self:SetAlpha(1); GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine("Copy this chat"); GameTooltip:Show() end)
        b:SetScript("OnLeave", function(self) self:SetAlpha(0.25); GameTooltip:Hide() end)
        b:SetScript("OnClick", function() GL.Export.Copy("Chat - Ctrl+C to copy", S.ChatText(cf)) end)
        copyButtons[i] = b
      end
      if b then b:SetShown(Q.Get("qCopyChat")) end
    end
  end
end
Q.OnChange("qCopyChat", S.ApplyCopyChat)

-- ------------------------------------------------------------------ bags
function S.FreeSlots()
  local CC = rawget(_G, "C_Container")
  local freeOf = (CC and CC.GetContainerNumFreeSlots) or rawget(_G, "GetContainerNumFreeSlots")
  local free, total = 0, 0
  if not freeOf then return 0, 0 end
  for bag = 0, Q.LastBag() do
    local f, kind = freeOf(bag)
    if (kind or 0) == 0 then free, total = free + (f or 0), total + Q.NumSlots(bag) end -- not quivers or profession bags
  end
  return free, total
end
local slotText
function S.UpdateBagSlots()
  local bag = rawget(_G, "MainMenuBarBackpackButton")
  if not bag then return end
  if not slotText then
    slotText = bag:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    slotText:SetPoint("BOTTOMRIGHT", bag, "BOTTOMRIGHT", -2, 2)
  end
  slotText:SetShown(Q.Get("qBagSlots"))
  if Q.Get("qBagSlots") then
    local free = S.FreeSlots()
    slotText:SetText(free)
    if free <= 3 then slotText:SetTextColor(1, 0.3, 0.3) else slotText:SetTextColor(1, 1, 1) end
  end
end
local bagPending
GL:On("BAG_UPDATE", function()
  if bagPending then return end
  bagPending = true
  C_Timer.After(0.5, function() bagPending = false; S.UpdateBagSlots() end)
end)
Q.OnChange("qBagSlots", S.UpdateBagSlots)

-- When loot doesn't fit: the cheapest thing in your bags (by vendor or auction price), with a button to throw it
-- away (two clicks; never quest items, profession tools, or anything you can't sell to a vendor).
local fullBox
-- Profession tools are never offered: every tool in GL.TOOL_ITEMS (mining picks, hammers, skinning knives, runed rods,
-- spanners ...), any fishing pole, and a few more that work as tools.
S.KEEP_TOOLS = {
  [4471] = true,  -- Flint and Tinder
  [5060] = true,  -- Thieves' Tools
  [12709] = true, -- Finkle's Skinner
  [19901] = true, -- Zulian Slicer
  [6256] = true, [6365] = true, [6366] = true, [6367] = true, [12225] = true, [19022] = true, [19970] = true, -- fishing poles
}
function S.IsTool(id)
  if not id then return false end
  if S.KEEP_TOOLS[id] or (GL.TOOL_ITEMS and GL.TOOL_ITEMS[id]) then return true end
  local classID, subID = GL.ItemClass(id)
  return classID == 2 and subID == 20 -- fishing poles
end
-- Everything you could lose, cheapest first (by vendor or auction price, whole stack).
function S.Candidates(max)
  local list = {}
  Q.EachSlot(function(bag, slot, link, count, quality, noValue, locked, id)
    if locked or noValue or (quality or 0) > 2 then return end
    local classID = GL.ItemClass(id)
    if classID == 12 then return end -- quest items
    if S.IsTool(id) then return end   -- mining pick, skinning knife, fishing pole ...
    local unit = Q.SellPrice(id)
    if unit <= 0 then return end
    local ah = GL.AuctionPrice and GL.AuctionPrice(id)
    list[#list + 1] = { bag = bag, slot = slot, link = link, id = id, count = count, value = math.max(unit, ah or 0) * count }
  end)
  table.sort(list, function(a, b) if a.value ~= b.value then return a.value < b.value end return (a.bag * 100 + a.slot) < (b.bag * 100 + b.slot) end)
  for i = #list, (max or 10) + 1, -1 do list[i] = nil end
  return list
end
function S.Cheapest()
  local c = S.Candidates(1)[1]
  return c, c and c.value
end

-- The card: the item's icon (hover for its tooltip), name, amount and worth, and arrows (or the mouse wheel) to
-- go through the next-cheapest ones. Throwing away takes two clicks.
local function build()
  local kit = GL.UI.kit
  local f = kit.box(UIParent, 380, 110, "window")
  f:SetPoint("TOP", UIParent, "TOP", 0, -180); f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f.title = kit.text(f, 13, kit.C.gold, "LEFT", "Fonts\\MORPHEUS.TTF")
  f.title:SetPoint("TOPLEFT", 12, -9); f.title:SetText("Bags full - cheapest to lose")
  -- the icon: hover for the item's tooltip, shift-click to link it
  f.icon = kit.icon(f, 38)
  f.icon:SetPoint("TOPLEFT", 12, -30)
  f.hover = CreateFrame("Button", nil, f)
  f.hover:SetAllPoints(f.icon)
  f.count = kit.text(f.hover, 12, nil, "RIGHT"); f.count:SetPoint("BOTTOMRIGHT", f.icon, "BOTTOMRIGHT", -2, 2)
  f.hover:SetScript("OnEnter", function(self)
    local t = f.target
    if not t then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetBagItem then GameTooltip:SetBagItem(t.bag, t.slot) else GameTooltip:SetHyperlink(t.link) end
    GameTooltip:Show()
  end)
  f.hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.hover:SetScript("OnClick", function() if f.target and IsModifiedClick and IsModifiedClick("CHATLINK") then GL.InsertLink(f.target.link) end end)
  f.name = kit.text(f, 13); f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 10, -2); f.name:SetWidth(200)
  f.worth = kit.text(f, 11, kit.C.muted); f.worth:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -5); f.worth:SetWidth(200)
  -- cycling: < 2 of 7 >  (or the mouse wheel over the card)
  f.next = kit.button(f, ">", 26, 24, function() S.CycleFull(1) end)
  f.next:SetPoint("TOPRIGHT", -10, -32)
  f.pos = kit.text(f, 11, kit.C.muted, "CENTER"); f.pos:SetWidth(52); f.pos:SetPoint("RIGHT", f.next, "LEFT", -2, 0)
  f.prev = kit.button(f, "<", 26, 24, function() S.CycleFull(-1) end)
  f.prev:SetPoint("RIGHT", f.pos, "LEFT", -2, 0)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, d) S.CycleFull(d > 0 and -1 or 1) end)
  f.drop = kit.button(f, "Throw it away", 140, 24, function(self)
    local t = f.target
    if not t then return end
    f.hideAt = GetTime() + 15
    if not f.armed then f.armed = true; f.drop.label:SetText("Sure? Click again"); return end
    local link = Q.Slot(t.bag, t.slot)
    if link == t.link and not (InCombatLockdown and InCombatLockdown()) then
      local CC = rawget(_G, "C_Container")
      local pick = CC and CC.PickupContainerItem or PickupContainerItem
      if pick then pick(t.bag, t.slot); if DeleteCursorItem then DeleteCursorItem() end end
      GL:Print(("Threw away %s."):format(t.link))
      -- a corpse or chest still open: take what didn't fit, once the freed slot shows in the bags
      if S.lootOpen then S.lootAfter = GetTime() end
    end
    f:Hide()
  end)
  f.drop:SetPoint("BOTTOMLEFT", 10, 8)
  f.close = kit.button(f, "Keep it", 80, 24, function() f:Hide() end)
  f.close:SetPoint("BOTTOMRIGHT", -10, 8)
  f:SetScript("OnUpdate", function(self)
    if self.hideAt and GetTime() > self.hideAt and not (self.IsMouseOver and self:IsMouseOver()) then self:Hide() end
  end)
  return f
end

local function showChoice()
  local f, list = fullBox, fullBox.list
  local c = list[fullBox.index]
  f.target, f.armed = c, false
  f.icon:SetTexture(GL.ItemIcon(c.id))
  f.count:SetText(c.count > 1 and c.count or "")
  f.name:SetText(c.link)
  f.worth:SetText(("Worth %s%s"):format(GL.Money(c.value), c.count > 1 and (" for all " .. c.count) or ""))
  f.pos:SetText(("%d of %d"):format(fullBox.index, #list))
  f.prev:SetAlpha(fullBox.index > 1 and 1 or 0.4); f.next:SetAlpha(fullBox.index < #list and 1 or 0.4)
  f.drop.label:SetText("Throw it away")
end

function S.CycleFull(step)
  if not (fullBox and fullBox:IsShown() and fullBox.list) then return end
  local n = #fullBox.list
  fullBox.index = math.max(1, math.min(n, fullBox.index + step))
  fullBox.hideAt = GetTime() + 15
  showChoice()
end

function S.BagsFull()
  if not Q.Get("qBagsFull") then return end
  local list = S.Candidates(10)
  if #list == 0 then return end
  fullBox = fullBox or build()
  fullBox.list, fullBox.index, fullBox.hideAt = list, 1, GetTime() + 15
  showChoice()
  fullBox:Show()
end
S.FullBox = function() return fullBox end

-- After throwing something away with the loot window open: loot what's left (in order; if the bags fill again,
-- the card comes back for the next thing to lose).
function S.LootRest()
  S.lootAfter = nil
  if not (S.lootOpen and GetNumLootItems and LootSlot) then return end
  for i = 1, GetNumLootItems() or 0 do
    if not LootSlotHasItem or LootSlotHasItem(i) then pcall(LootSlot, i) end
  end
end
GL:On("LOOT_OPENED", function() S.lootOpen = true end)
GL:On("LOOT_READY", function() S.lootOpen = true end)
GL:On("LOOT_CLOSED", function() S.lootOpen, S.lootAfter = false, nil end)
GL:On("BAG_UPDATE_DELAYED", function()
  if S.lootAfter then S.LootRest() end
end)
GL:On("BAG_UPDATE", function()
  -- (in case BAG_UPDATE_DELAYED doesn't come: a moment after the slot changes)
  if S.lootAfter then local at = S.lootAfter; C_Timer.After(0.4, function() if S.lootAfter == at then S.LootRest() end end) end
end)
GL:On("UI_ERROR_MESSAGE", function(_, message)
  message = Q.Plain(message)
  if message and (message == rawget(_G, "ERR_INV_FULL") or message == rawget(_G, "ERR_BAG_FULL")) then S.BagsFull() end
end)

-- ------------------------------------------------------------------ class colours on the unit frames' health bars
local function classColor(bar, unit)
  if not Q.Get("qClassColors") or type(unit) ~= "string" or not bar or not bar.SetStatusBarColor then return end
  local ok, isPlayer = pcall(UnitIsPlayer, unit)
  if not (ok and Q.Plain(isPlayer)) then return end
  local _, class = UnitClass(unit)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if c then bar:SetStatusBarColor(c.r, c.g, c.b) end
end
GL:On("READY", function()
  if hooksecurefunc and rawget(_G, "UnitFrameHealthBar_Update") then
    hooksecurefunc("UnitFrameHealthBar_Update", function(bar, unit) pcall(classColor, bar, unit) end)
  end
  if hooksecurefunc and rawget(_G, "HealthBar_OnValueChanged") then
    hooksecurefunc("HealthBar_OnValueChanged", function(bar) pcall(classColor, bar, bar and bar.unit) end)
  end
end)

-- ------------------------------------------------------------------ move Blizzard windows (drag the title area)
local WINDOWS = { "CharacterFrame", "PlayerSpellsFrame", "ProfessionsBookFrame", "ProfessionsFrame", "FriendsFrame", "CommunitiesFrame",
  "MerchantFrame", "GossipFrame", "QuestFrame", "ItemTextFrame", "TaxiFrame", "FlightMapFrame", "MailFrame", "BankFrame", "TradeFrame",
  "InspectFrame", "PVEFrame", "LFGParentFrame", "DressUpFrame", "LootFrame", "ClassTrainerFrame", "AuctionHouseFrame", "MacroFrame",
  "CollectionsJournal", "AchievementFrame", "AddonList" }
local moved = {}
local function combat() return InCombatLockdown and InCombatLockdown() end
local function store() GL.db.windows = GL.db.windows or {}; return GL.db.windows end
local function sizes() GL.db.windowScale = GL.db.windowScale or {}; return GL.db.windowScale end
local function applyPos(f, name)
  local pos = Q.Get("qMoveWindows") and store()[name]
  if not pos or combat() and f:IsProtected() then return end
  f:ClearAllPoints()
  if pos.left then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.left, pos.top)
  else f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) end
end
local function applyScale(f, name)
  local sc = Q.Get("qResizeWindows") and sizes()[name]
  if sc and not (combat() and f:IsProtected()) then f:SetScale(sc) end
end
-- resizing (after OneForAll): Ctrl + right mouse button held and dragged - right or down is larger, 50 to 150 %
local sizer, sizerFrame = nil, CreateFrame("Frame")
local function sizeStop()
  local z = sizer
  if not z then return end
  sizer = nil; sizerFrame:SetScript("OnUpdate", nil)
  if GameTooltip:GetOwner() == z.f then GameTooltip:Hide() end
  if z.pct then
    local sc = z.f:GetScale()
    sizes()[z.name] = math.abs(sc - 1) > 0.001 and sc or nil
  end
end
local function sizeUpdate()
  local z = sizer
  if not z then return end
  if not z.f:IsShown() or (IsMouseButtonDown and not IsMouseButtonDown("RightButton")) then sizeStop(); return end
  local x, y = GetCursorPosition()
  local d = ((x - z.x) - (y - z.y)) / UIParent:GetEffectiveScale()
  local sc = math.floor(math.max(0.5, math.min(1.5, z.s + d / 400)) * 20 + 0.5) / 20
  local pct = math.floor(sc * 100 + 0.5)
  if pct == z.pct then return end
  z.pct = pct
  local f, old = z.f, z.f:GetScale()
  local left, top = f:GetLeft(), f:GetTop()
  f:SetScale(sc)
  if left and top then f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / sc, top * old / sc) end
  GameTooltip:SetOwner(f, "ANCHOR_CURSOR"); GameTooltip:SetText(pct .. " %", 1, 0.82, 0); GameTooltip:Show()
end
local function makeMovable(name)
  local f = rawget(_G, name)
  if not f or moved[name] or not f.SetMovable or (f.IsForbidden and f:IsForbidden()) then return end
  if combat() and f.IsProtected and f:IsProtected() then return end
  moved[name] = true
  f:SetMovable(true); f:EnableMouse(true)
  local function down(_, button)
    if button == "RightButton" then
      if Q.Get("qResizeWindows") and IsControlKeyDown and IsControlKeyDown() and not (combat() and f:IsProtected()) then
        local x, y = GetCursorPosition()
        sizer = { f = f, name = name, x = x, y = y, s = f:GetScale() or 1 }
        sizerFrame:SetScript("OnUpdate", sizeUpdate)
      end
      return
    end
    if button ~= "LeftButton" or not Q.Get("qMoveWindows") or (combat() and f:IsProtected()) then return end
    if f.IsMaximized and f:IsMaximized() then return end
    GL.Own(f).moving = true; f:StartMoving()
  end
  local function up(_, button)
    if button == "RightButton" then sizeStop(); return end
    if not GL.Own(f).moving then return end
    GL.Own(f).moving = nil; f:StopMovingOrSizing()
    if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end
    local left, top = f:GetLeft(), f:GetTop()
    if left and top then store()[name] = { left = math.floor(left + 0.5), top = math.floor(top + 0.5) } end
  end
  -- newer windows lay their title bar over the window: it is a handle too (only the title, never the whole border)
  local border = type(f.BorderFrame) == "table" and f.BorderFrame or nil
  for _, h in ipairs({ f, f.TitleContainer or false, border and border.TitleContainer or false }) do
    if type(h) == "table" and h.HookScript then
      if h ~= f and h.EnableMouse then h:EnableMouse(true) end
      h:HookScript("OnMouseDown", down); h:HookScript("OnMouseUp", up)
    end
  end
  f:HookScript("OnShow", function(self)
    applyScale(self, name); applyPos(self, name)
    C_Timer.After(0, function() applyScale(self, name); applyPos(self, name) end)
  end)
  if f:IsShown() then applyScale(f, name); applyPos(f, name) end
end
function S.ApplyWindows()
  if not (Q.Get("qMoveWindows") or Q.Get("qResizeWindows")) then return end
  for _, n in ipairs(WINDOWS) do pcall(makeMovable, n) end
  -- the game lines its windows up again whenever one opens: ours go back where you put them
  if type(rawget(_G, "UpdateUIPanelPositions")) == "function" and not S.panelHook then
    S.panelHook = true
    hooksecurefunc("UpdateUIPanelPositions", function()
      if not Q.Get("qMoveWindows") then return end
      for n in pairs(store()) do
        local w = rawget(_G, n)
        if type(w) == "table" and moved[n] and not GL.Own(w).moving and w:IsShown() then pcall(applyPos, w, n) end
      end
    end)
  end
end
function S.ResetWindows() GL.db.windows, GL.db.windowScale = {}, {}; GL:Print("Window places and sizes reset.") end
Q.OnChange("qResizeWindows", S.ApplyWindows)
Q.OnChange("qMoveWindows", S.ApplyWindows)
GL:On("ADDON_LOADED_ANY", S.ApplyWindows)

-- ------------------------------------------------------------------ thanks for buffs
-- A /thank to a player outside your group who gives you a long buff (over 2 minutes): a moment later, out of combat,
-- at most once in 5 minutes per player.
local thanked, last = {}, 0
function S.ConsiderBuff(a)
  if not Q.Get("qThanks") or type(a) ~= "table" then return end
  local helpful, duration, expires, id = Q.Plain(a.isHelpful), Q.Plain(a.duration), Q.Plain(a.expirationTime), Q.Plain(a.auraInstanceID)
  if not helpful or type(duration) ~= "number" or duration <= 120 or type(expires) ~= "number" then return end
  if math.abs((expires - duration) - GetTime()) > 3 then return end -- not just cast
  local guid
  if C_UnitAuras and C_UnitAuras.GetAuraCasterGUID and id then pcall(function() guid = C_UnitAuras.GetAuraCasterGUID("player", id) end) end
  if not guid and type(Q.Plain(a.sourceUnit)) == "string" then guid = UnitGUID(a.sourceUnit) end
  guid = Q.Plain(guid)
  if type(guid) ~= "string" or not guid:match("^Player%-") or guid == UnitGUID("player") then return end
  if UnitInParty and GetPlayerInfoByGUID then
    local name = select(6, GetPlayerInfoByGUID(guid))
    if not name or UnitInParty(name) or (UnitInRaid and UnitInRaid(name)) then return end
    if thanked[guid] and GetTime() - thanked[guid] < 300 then return end
    thanked[guid] = GetTime()
    local function go()
      if InCombatLockdown and InCombatLockdown() then C_Timer.After(3, go); return end
      if GetTime() - last < 3 then C_Timer.After(3, go); return end
      last = GetTime()
      if C_ChatInfo and C_ChatInfo.PerformEmote then pcall(C_ChatInfo.PerformEmote, "THANK", name)
      elseif DoEmote then pcall(DoEmote, "THANK", name) end
      S.lastThanks = name
    end
    C_Timer.After(1, go)
  end
end

-- ------------------------------------------------------------------ buff reminder
-- Your own buffs with a time: when one has less left (or is gone), a card with its icon; click it to cast again.
-- The list is per character: name -> seconds before it runs out (0 = only when it's gone).
function S.BuffList()
  GL.db.buffs = GL.db.buffs or {}
  return GL.MyEntry(GL.db.buffs, function() return {} end)
end
local function auraLeft(name)
  if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
    local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
    if ok and type(a) == "table" then
      local e = Q.Plain(a.expirationTime)
      return (e and e > 0) and (e - GetTime()) or math.huge
    end
    return nil
  end
  if AuraUtil and AuraUtil.FindAuraByName then
    local n, _, _, _, _, e = AuraUtil.FindAuraByName(name, "player", "HELPFUL")
    if n then return (e and e > 0) and (e - GetTime()) or math.huge end
  end
  return nil
end
local function known(name)
  if C_Spell and C_Spell.GetSpellInfo then return C_Spell.GetSpellInfo(name) ~= nil end
  return GetSpellInfo and GetSpellInfo(name) ~= nil
end
local cards, nextCheck = {}, nil
local function card(i)
  local c = cards[i]
  if c then return c end
  c = CreateFrame("Button", "GildedLedgerBuffCard" .. i, UIParent, "SecureActionButtonTemplate")
  c:SetSize(40, 40); c:SetPoint("TOP", UIParent, "TOP", (i - 1) * 46 - 46, -120)
  c:RegisterForClicks("AnyUp", "AnyDown")
  c:SetAttribute("type", "spell")
  c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetAllPoints()
  c.time = c:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); c.time:SetPoint("BOTTOM", 0, -12)
  c:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(self.spell or ""); GameTooltip:AddLine("Click to cast it again.", 1, 1, 1); GameTooltip:Show() end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  c:Hide()
  cards[i] = c
  return c
end
function S.CheckBuffs()
  if InCombatLockdown and InCombatLockdown() then S.buffsWaiting = true; return end
  local due = {}
  if Q.Get("qBuffs") and not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) and not (UnitOnTaxi and UnitOnTaxi("player"))
    and (Q.Get("qBuffsInCities") or not (IsResting and IsResting())) then
    local soonest
    for name, before in pairs(S.BuffList()) do
      if known(name) then
        local left = auraLeft(name)
        if not left or left <= before then due[#due + 1] = { name = name, left = left }
        elseif left ~= math.huge then
          local at = left - before
          if not soonest or at < soonest then soonest = at end
        end
      end
    end
    table.sort(due, function(a, b) return a.name < b.name end)
    if soonest then
      local token = {}
      nextCheck = token
      C_Timer.After(soonest + 0.2, function() if nextCheck == token then S.CheckBuffs() end end)
    end
  end
  for i = 1, math.max(#due, #cards) do
    local d = due[i]
    if d then
      local c = card(i)
      c.spell = d.name
      c:SetAttribute("spell", d.name)
      local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(d.name) or (GetSpellTexture and GetSpellTexture(d.name))
      c.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      c.time:SetText(d.left and ("%d:%02d"):format(math.floor(d.left / 60), math.floor(d.left % 60)) or "gone")
      c:Show()
    elseif cards[i] then cards[i]:Hide() end
  end
  S.due = due
end
local auraPending
GL:On("UNIT_AURA", function(unit, info)
  if unit ~= "player" then return end
  if Q.Get("qThanks") and type(info) == "table" and not Q.Plain(info.isFullUpdate) and type(info.addedAuras) == "table" then
    for _, a in ipairs(info.addedAuras) do pcall(S.ConsiderBuff, a) end
  end
  if Q.Get("qBuffs") and not auraPending then
    auraPending = true
    C_Timer.After(0.5, function() auraPending = false; S.CheckBuffs() end)
  end
end)
GL:On("PLAYER_REGEN_DISABLED", function()
  for _, c in ipairs(cards) do if c:IsShown() then c:Hide() end end -- (a protected card can't be hidden once combat starts)
end)
GL:On("PLAYER_REGEN_ENABLED", function() S.buffsWaiting = false; if Q.Get("qBuffs") then S.CheckBuffs() end end)
GL:On("PLAYER_UPDATE_RESTING", function() if Q.Get("qBuffs") then S.CheckBuffs() end end)
Q.OnChange("qBuffs", S.CheckBuffs)

GL:On("READY", function()
  S.ApplyChatArrows(); S.ApplyCopyChat(); S.ApplyWindows()
  C_Timer.After(2, S.UpdateBagSlots)
  if Q.Get("qBuffs") then C_Timer.After(5, S.CheckBuffs) end
end)
