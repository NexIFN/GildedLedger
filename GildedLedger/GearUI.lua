-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Best in Slot tab.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, Gear, Art = GL.UI, GL.Gear, GL.Art
local kit = UI.kit
local C, box, text, icon, button, input, list = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.input, kit.list
local state = { slot = 1, kind = "All", role = 1, way = 1 } -- kind stays "All": every source in one list
UI.gearState = state

local function color(item)
  local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[item.quality]
  return q and (q.hex .. item.name .. "|r") or item.name
end

local function howTo(item, row)
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  if item.link then GameTooltip:SetHyperlink(item.link) else GameTooltip:SetItemByID(item.id) end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("How to get it", 0.93, 0.74, 0.36)
  for _, s in ipairs(item.sources) do
    GameTooltip:AddLine(Gear.Describe(s), 1, 1, 1, true)
    if s.kind == "Quest" then
      if s.giver then GameTooltip:AddLine("  Talk to " .. s.giver .. (s.pick and " and pick this reward." or "."), 0.7, 0.72, 0.8, true) end
    elseif s.kind == "Crafted" then
      local _, lines = GL.Profit:Cost(s.recipe)
      for _, m in ipairs(lines) do
        GameTooltip:AddDoubleLine(("  %d x %s"):format(m.n, GL.ItemName(m.id)), m.cost and GL.Money(m.cost, true) or "no price", 0.7, 0.72, 0.8, 1, 1, 1)
      end
    end
  end
  GameTooltip:Show()
end

-- you, standing between your slots (2.74.0; it was a list of fifteen buttons). Each slot shows what you wear in it, its
-- quality around the edge and, when something better is known, how much better. Click one for its list; drag to turn.
local DOLL_W, DOLL_H, SLOT = 262, 402, 42
local LEFT, RIGHT, LOW = { 1, 2, 3, 4, 5, 6 }, { 7, 8, 9, 10, 11, 12 }, { 13, 14, 15 }
local STATS = { "Str", "Agi", "Sta", "Int", "Spi" }
local function slotButton(page, doll, i)
  local slot = Gear.Slots[i]
  local b = CreateFrame("Button", nil, doll); b:SetSize(SLOT, SLOT)
  b.sel = Art.nine(b, "glow", 0.3, 14, "BACKGROUND", 0, 6); b.sel:Blend("ADD"); b.sel:SetShown(false)
  b.edge = b:CreateTexture(nil, "BACKGROUND", nil, 1); b.edge:SetAllPoints(); b.edge:SetColorTexture(0.3, 0.3, 0.32, 1)
  b.pic = b:CreateTexture(nil, "ARTWORK"); b.pic:SetPoint("TOPLEFT", 2, -2); b.pic:SetPoint("BOTTOMRIGHT", -2, 2); b.pic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.under = b:CreateTexture(nil, "OVERLAY"); b.under:SetPoint("BOTTOMLEFT", 2, 2); b.under:SetSize(SLOT - 4, 13); b.under:SetColorTexture(0, 0, 0, 0.72)
  b.gain = text(b, 10, C.green, "CENTER"); b.gain:SetPoint("BOTTOM", 0, 3); b.gain:SetWidth(SLOT)
  b.label = text(b, 1, C.muted); b.label:SetText(slot[1]); b.label:Hide()
  b.item = text(b, 1, C.text); b.item:Hide() -- (what the best piece is: in the tooltip)
  b:SetScript("OnClick", function() Art.sound("click"); state.slot, state.open = i, nil; UI:RefreshGear() end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local worn = false
    for _, id in ipairs(slot[2]) do if not worn and GetInventoryItemLink and GetInventoryItemLink("player", id) then GameTooltip:SetInventoryItem("player", id); worn = true end end
    if worn then GameTooltip:AddLine(" ") else GameTooltip:AddLine(slot[1], 1, 0.82, 0.3); GameTooltip:AddLine("Nothing worn here.", 0.7, 0.7, 0.7) end
    GameTooltip:AddLine("Best for you: " .. (self.item:GetText() or "?"), 1, 1, 1)
    GameTooltip:AddLine("Click for the list.", 0.6, 0.6, 0.6); GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  function b:SetActive(on) self.active = on; self.sel:SetShown(on and true or false) end
  function b:Paint(list, top)
    local link, file
    for _, id in ipairs(slot[2]) do
      if not file then file = GetInventoryItemTexture and GetInventoryItemTexture("player", id); link = file and GetInventoryItemLink and GetInventoryItemLink("player", id) end
    end
    self.pic:SetTexture(file or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
    self.pic:SetAlpha(file and 1 or 0.45)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local quality = link and getInfo and select(3, getInfo(link))
    local q = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if q and q.r then self.edge:SetVertexColor(1, 1, 1, 1); self.edge:SetColorTexture(q.r, q.g, q.b, 1) else self.edge:SetColorTexture(0.32, 0.32, 0.36, 1) end
    local better = ""
    if top and not top.soon and not (list.wornLink and tostring(list.wornLink):match("item:(%d+)") == tostring(top.id)) then
      if (list.worn or 0) <= 0 then better = "new"
      elseif top.score > list.worn then better = ("+%d%%"):format(math.min(999, math.floor((top.score - list.worn) / list.worn * 100 + 0.5))) end
    end
    self.gain:SetText(better); self.under:SetShown(better ~= "")
  end
  return b
end
function UI.BuildDoll(page)
  local d = box(page, DOLL_W, DOLL_H, "field"); d:SetPoint("TOPLEFT", 0, -34)
  page.doll = d
  d.back = Art.Banner(d, DOLL_W - 6, DOLL_H - 6, "BORDER", 0, 0.62, nil, 0.75, 0.3); d.back:SetPoint("TOPLEFT", 3, -3)
  local dark = d:CreateTexture(nil, "BORDER", nil, 2); dark:SetTexture("Interface\\AddOns\\GildedLedger\\Media\\fadeup.png"); dark:SetVertexColor(0, 0, 0, 0.8)
  dark:SetPoint("BOTTOMLEFT", 3, 3); dark:SetSize(DOLL_W - 6, 150)
  local m = CreateFrame("PlayerModel", nil, d); m:SetPoint("TOPLEFT", 48, -6); m:SetPoint("BOTTOMRIGHT", -48, 56)
  d.model = m
  local facing, drag = 0.35, nil
  m:EnableMouse(true)
  m:SetScript("OnMouseDown", function() drag = GetCursorPosition and select(1, GetCursorPosition()) end)
  m:SetScript("OnMouseUp", function() drag = nil end)
  m:SetScript("OnUpdate", function(self)
    if not (drag and GetCursorPosition) then return end
    local x = GetCursorPosition(); facing = facing + (x - drag) * 0.012; drag = x
    if self.SetRotation then self:SetRotation(facing) end
  end)
  function d:Dress()
    if m.SetUnit then pcall(m.SetUnit, m, "player") end
    if m.SetRotation then pcall(m.SetRotation, m, facing) end
  end
  m:SetScript("OnShow", function() d:Dress() end)
  page.slots = {}
  local top = CreateFrame("Frame", nil, d); top:SetAllPoints(); top:SetFrameLevel(d:GetFrameLevel() + 5)
  for i = 1, #Gear.Slots do page.slots[i] = slotButton(page, top, i) end
  for k, i in ipairs(LEFT) do page.slots[i]:SetPoint("TOPLEFT", 8, -8 - (k - 1) * 56) end
  for k, i in ipairs(RIGHT) do page.slots[i]:SetPoint("TOPRIGHT", -8, -8 - (k - 1) * 56) end
  for k, i in ipairs(LOW) do page.slots[i]:SetPoint("BOTTOM", (k - 2) * 50, 8) end
  -- your five stats under it
  d.stats = {}
  for k, name in ipairs(STATS) do
    local n = text(page, 9, C.muted, "CENTER"); n:SetPoint("TOPLEFT", (k - 1) * 52 + 2, -440); n:SetWidth(48); n:SetText(name)
    local v = text(page, 13, C.text, "CENTER"); v:SetPoint("TOPLEFT", (k - 1) * 52 + 2, -451); v:SetWidth(48)
    d.stats[k] = { n = n, v = v }
  end
  function d:Refresh()
    for k, s in ipairs(self.stats) do
      local base, now = nil, nil
      if UnitStat then local ok, a, b = pcall(UnitStat, "player", k); if ok then base, now = GL.QoL.Plain(a), GL.QoL.Plain(b) end end
      s.v:SetText(type(now) == "number" and tostring(math.floor(now)) or "-")
      s.v:SetTextColor(unpack(type(now) == "number" and type(base) == "number" and now > base and C.green or C.text))
    end
  end
  function d:SetView(on) self:SetShown(on); for _, s in ipairs(self.stats) do s.n:SetShown(on); s.v:SetShown(on) end; if on then self:Refresh() end end
end
GL:On("PLAYER_EQUIPMENT_CHANGED", function() local p = UI.pages and UI.pages.gear; if p and p.doll and UI.frame:IsShown() and p.doll:IsVisible() then p.doll:Dress(); p.doll:Refresh() end end)

function UI.BuildGear(page)
  local lv = text(page, 11, C.muted); lv:SetPoint("TOPLEFT", 0, -7); lv:SetText("Level")
  page.level = input(page, 44, "", function(v) state.level = tonumber(v); UI:RefreshGear(true) end, true)
  page.level:SetPoint("TOPLEFT", 36, 0)
  local mine = button(page, "Mine", 46, 26, function() state.level = nil; UI:RefreshGear() end); mine:SetPoint("TOPLEFT", 84, 0)
  page.roles = {}
  for i = 1, 4 do
    local b = button(page, "", 84, 26, function()
      state.role = i
      GL.db.gearRole = GL.db.gearRole or {}; GL.db.gearRole[GL.Gear.PlayerClass()] = i
      UI:RefreshGear()
    end)
    b:SetPoint("TOPLEFT", 142 + (i - 1) * 88, 0); page.roles[i] = b
  end
  page.filterButton = button(page, "Filters", 70, 26, function() page.filters:SetShown(not page.filters:IsShown()) end)
  page.filterButton:SetPoint("TOPRIGHT", 0, 0)
  -- what the little pictures on each row mean
  page.legend = text(page, 10, C.muted, "RIGHT"); page.legend:SetPoint("TOPRIGHT", -80, -8); page.legend:SetWidth(330)
  local function pic(path) return "|T" .. path .. ":14:14|t " end
  page.legend:SetText(pic("Interface\\GossipFrame\\AvailableQuestIcon") .. "Quest  " .. pic("Interface\\Icons\\INV_Misc_Head_Dragon_01") .. "Dungeon  "
    .. pic("Interface\\Icons\\INV_Misc_Pelt_Wolf_01") .. "Drop  " .. pic("Interface\\GossipFrame\\VendorGossipIcon") .. "Vendor  "
    .. pic("Interface\\Icons\\INV_Misc_Coin_01") .. "AH  " .. pic("Interface\\Icons\\Trade_BlackSmithing") .. "Craft")
  local fl = box(page, 300, 132, "window"); fl:SetPoint("TOPRIGHT", 0, -30); fl:SetFrameLevel(page:GetFrameLevel() + 30); fl:Hide()
  fl:EnableMouse(true)
  page.filters = fl
  local ft = text(fl, 12, C.gold); ft:SetPoint("TOPLEFT", 12, -10); ft:SetText("Play style")
  fl.checks = {}
  local function changed(key)
    -- the two dungeon choices turn each other off
    if key == "gearNoDungeon" and GL.settings.gearNoDungeon then GL.settings.gearDungeonOnly = false end
    if key == "gearDungeonOnly" and GL.settings.gearDungeonOnly then GL.settings.gearNoDungeon = false end
    for _, c in ipairs(fl.checks) do c:Refresh() end
    Gear.dirty = true; UI:RefreshGear()
  end
  for i, def in ipairs({ { "No dungeons", "gearNoDungeon" }, { "Dungeons only", "gearDungeonOnly" },
                         { "Get it now: vendors, auction house, crafting", "gearBuyable" }, { "Only this zone", "gearZone" } }) do
    local c = kit.check(fl, def[1], def[2], function() changed(def[2]) end)
    c:SetWidth(280); c:SetPoint("TOPLEFT", 14, -12 - i * 24); c:Refresh(); fl.checks[i] = c
  end

  UI.BuildDoll(page)
  -- Quest tab: everything you are hunting, from every slot
  local hb = button(page, "", 262, 29, function() state.slot, state.open = "hunts", nil; UI:RefreshGear() end) -- your hunts, every slot
  hb:SetPoint("TOPLEFT", 0, -476)
  hb.label:ClearAllPoints(); hb.label:SetPoint("LEFT", 8, 0); hb.label:SetWidth(250); hb.label:SetJustifyH("LEFT")
  page.huntButton = hb

  local W = 908 - 272
  page.list = list(page, W, 46, 10, function(r)
    r.rank = text(r, 12, C.gold, "CENTER"); r.rank:SetPoint("LEFT", 2, 0); r.rank:SetWidth(24)
    r.icon = icon(r, 28); r.icon:SetPoint("LEFT", 30, 0)
    r.name = text(r, 13); r.name:SetPoint("TOPLEFT", 66, -6); r.name:SetWidth(290)
    r.ways = {}
    for k = 1, 5 do
      local t = r:CreateTexture(nil, "OVERLAY"); t:SetSize(16, 16); t:SetPoint("TOPLEFT", 362 + (k - 1) * 19, -5); r.ways[k] = t
    end
    r.src = text(r, 11, C.muted); r.src:SetPoint("BOTTOMLEFT", 66, 7); r.src:SetWidth(380)
    r.gain = text(r, 13, C.green, "RIGHT"); r.gain:SetPoint("TOPRIGHT", -10, -6); r.gain:SetWidth(150)
    r.cost = text(r, 11, C.muted, "RIGHT"); r.cost:SetPoint("BOTTOMRIGHT", -10, 7); r.cost:SetWidth(150)
    r:SetScript("OnClick", function(self)
      if IsShiftKeyDown() then kit.findInAH(self.d.item.name, self.d.item.link) return end
      state.open, state.way = self.d.item, self.d.hunt and self.d.hunt.way or 1
      UI:RefreshGearDetail()
    end)
  end, function(r, d)
    local item = d.item
    r.d = d
    r.tip = function(self) howTo(item, self) end
    -- one picture per kind of source (quest, dungeon, drop, vendor, auction house, craft)
    local seen, k = {}, 0
    for _, s in ipairs(item.sources or {}) do
      local key, path = Gear.SourceIcon(s)
      if not seen[key] and k < 5 then seen[key] = true; k = k + 1; r.ways[k]:SetTexture(path); r.ways[k]:Show() end
    end
    for j = k + 1, 5 do r.ways[j]:Hide() end
    if d.hunt then
      local h = d.hunt
      r.rank:SetText(d.followed and ">>" or "")
      r.icon:SetTexture(GL.ItemIcon(item.id))
      r.name:SetText(color(item) .. (d.done and "  |cff8a7a62(got it)|r" or ""))
      r.src:SetText(d.done and ("Got it " .. date("%b %d", h.finished or time())) or ("Next: " .. (GL.Hunts:Now(h))))
      r.gain:SetText(h.slot or ""); r.gain:SetTextColor(unpack(C.gold))
      local s = h.sources[h.way]
      r.cost:SetText(s and ("Way: " .. (s.world and "World drop" or s.kind) .. (#h.sources > 1 and (" (" .. h.way .. " of " .. #h.sources .. ")") or "")) or "")
      return
    end
    r.rank:SetText(d.rank)
    r.icon:SetTexture(GL.ItemIcon(item.id))
    local bags = GL.Owned(item.id) > 0 and "  |cff73e68c(in bags)|r" or ""
    r.name:SetText(color(item) .. (item.minLevel > 0 and ("  |cffb39e7dlevel " .. item.minLevel .. "|r") or "") .. bags)
    local more = #item.sources > 1 and ("  (+" .. (#item.sources - 1) .. " more)") or ""
    local hunting = GL.Hunts and GL.Hunts:IsHunted(item.id) and "|cffffd36aHunting:|r " or ""
    local s1 = item.sources[1]
    local chance = s1 and s1.kind == "Drop" and s1.npcName and s1.zone and GL.World and GL.World.DropChance and GL.World.DropChance(s1.zone, s1.npcName, item.id)
    if not chance and s1 and s1.chance and s1.chance > 0 and not s1.world then chance = s1.chance end
    if chance then more = ("  |cffb39e7d~%s%%|r"):format(chance >= 10 and math.floor(chance + 0.5) or chance >= 1 and (math.floor(chance * 10 + 0.5) / 10) or (math.floor(chance * 100 + 0.5) / 100)) .. more end
    if s1 and (s1.quest or s1.npc) and GL.GearSources:Available() then
      r.src:SetText(hunting .. "Next: " .. (GL.Guide:Now(item, s1)) .. more)
    else
      r.src:SetText(hunting .. Gear.Describe(s1) .. more)
    end
    local gain, wearing = item.score - d.worn, d.wornLink and tostring(d.wornLink):match("item:(%d+)") == tostring(item.id)
    if item.soon then r.gain:SetText("At level " .. item.minLevel); r.gain:SetTextColor(unpack(C.gold))
    elseif wearing then r.gain:SetText("Equipped"); r.gain:SetTextColor(unpack(C.gold))
    elseif d.worn == 0 then r.gain:SetText("Upgrade"); r.gain:SetTextColor(unpack(C.green))
    else
      r.gain:SetText((item.estimated and "about " or "") .. ("%+d%% vs yours"):format(math.floor(gain / d.worn * 100 + 0.5)))
      r.gain:SetTextColor(unpack(gain > 0 and C.green or C.red))
    end
    local cost = Gear.Cost(item.sources)
    local note = item.withOH and ("with " .. (item.withOH.name or "an off hand")) or item.random and "random roll: scored on average"
      or (state.slot == 14 and d.twoHander and "your best is a two-hander") or nil
    r.cost:SetText(cost and cost > 0 and ("Get it for " .. GL.Money(cost, true)) or note and ("|cff8a7a62" .. note .. "|r") or "")
  end)
  page.list:SetPoint("TOPLEFT", 272, -34)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", 292, -200); page.empty:SetWidth(580); page.empty:SetWordWrap(true)
  page.foot = text(page, 11, C.muted); page.foot:SetPoint("BOTTOMLEFT", 272, 4); page.foot:SetWidth(632); page.foot:SetWordWrap(true)
  UI.BuildGearDetail(page)
  UI.BuildGearPlan(page)
end

GL:On("SPEC_CHANGED", function() state.roleRead = nil end) -- (your talents were read, or changed)
-- what the ranking is for (class, level, role, filters); the same key means the cached lists still hold
local function params()
  local class, level = Gear.PlayerClass(), state.level or (UnitLevel and UnitLevel("player")) or 60
  level = math.max(1, math.min(level, 60))
  Gear.UseSpecs()
  local roles = Gear.Roles[class]
  if not state.roleRead then state.roleRead = true; state.role = (GL.db.gearRole or {})[GL.Gear.PlayerClass()] or Gear.MySpec(class) or state.role end
  if not roles[state.role] then state.role = 1 end
  return class, level, roles, table.concat({ class, level, state.role, state.kind, Gear.FilterKey() }, ":")
end
local function gearShown()
  local page = UI.pages and UI.pages.gear
  return UI.frame and UI.frame:IsShown() and UI.current == "gear" and page and page:IsShown() and true or false
end
GL.Focus("gear", gearShown)
-- rank in the background; done(lists, loading) when finished
local function rank(want, class, level, done)
  Gear.dirty, state.pending = false, want
  GL.Run("gear", function()
    local lists, loading = Gear:Rank(class, level, state.role, state.kind)
    state.cache, state.loading, state.key, state.pending = lists, loading, want, nil
    state.rankedAt = GetTime and GetTime() or 0
    if GL.GearPlus then GL.GearPlus:Reindex(lists, level) end
    if done then done(lists, loading) end
  end)
end

function UI:RefreshGear(keep)
  local page = self.pages and self.pages.gear
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  local class, level, roles, want = params()
  for i, b in ipairs(page.roles) do
    b:SetShown(roles[i] ~= nil); if roles[i] then b.label:SetText(roles[i][1]); b:SetActive(i == state.role) end
  end
  if not state.level then page.level:SetText(tostring(level)) end
  state.levelUsed = level
  -- (2.52.0) the Level path and Sets views draw themselves; the ranking still runs for them below
  UI:GearView()
  local function render(lists, loading)
  if state.view ~= "up" then if state.view == "sets" then UI:RefreshGearSets() end return end
  local hunts = GL.Hunts:Data()
  page.huntButton:Show()
  page.huntButton:SetActive(state.slot == "hunts")
  page.huntButton.label:SetText(("|cffffd36aHunting|r   %d item%s%s"):format(#hunts.active, #hunts.active == 1 and "" or "s",
    #hunts.done > 0 and (", " .. #hunts.done .. " done") or ""))
  for i, b in ipairs(page.slots) do
    b:SetActive(i == state.slot)
    local list = lists[i]
    local top = list[1]
    local tag = ""
    if top and not top.soon then
      local wearing = list.wornLink and tostring(list.wornLink):match("item:(%d+)") == tostring(top.id)
      if wearing then tag = "  |cff8a7a62worn|r"
      elseif (list.worn or 0) <= 0 then tag = "  |cff73e68cnew|r"
      elseif top.score > list.worn then tag = ("  |cff73e68c+%d%%|r"):format(math.floor((top.score - list.worn) / list.worn * 100 + 0.5)) end
    end
    b.item:SetText(top and (color(top) .. tag) or "|cff8a7a62nothing known yet|r")
    b:Paint(list, top)
  end
  page.filterButton:SetActive(Gear.FilterKey() ~= "")
  local rows = {}
  if state.slot == "hunts" then
    for _, h in ipairs(hunts.active) do -- the one the arrow follows first
      local row = { hunt = h, item = GL.Hunts:Item(h), followed = hunts.follow == h.id }
      if row.followed then table.insert(rows, 1, row) else rows[#rows + 1] = row end
    end
    for _, h in ipairs(hunts.done) do rows[#rows + 1] = { hunt = h, item = GL.Hunts:Item(h), done = true } end
  else
    local current = lists[state.slot]
    for i = 1, math.min(#current, 10) do rows[i] = { rank = i, item = current[i], worn = current.worn, wornLink = current.wornLink, twoHander = current.twoHander } end
  end
  page.list:Set(rows, keep)
  page.empty:SetShown(#rows == 0)
  page.empty:SetText(state.slot == "hunts" and "You're not hunting anything yet.\n\nPick a slot, click a quest item and press Hunt it. The arrow then leads you step by step: pick up, objectives, turn in."
    or not (GL.GearSources and GL.GearSources:Available()) and not GL.ITEMDB and not (lists and lists[state.slot] and lists[state.slot][1]) and
      ("Quest, dungeon, drop and vendor gear comes from Questie's database. " .. (GL.GearSources and GL.GearSources:Problem() or "") .. " Then /reload.")
    or not (GL.GearSources and GL.GearSources:Available()) and GL.ITEMDB and
      ("Nothing for this slot between levels %d and %d that this character can wear."):format(math.max(1, level - 20), level + Gear.AHEAD)
    or GL.GearSources:Available() and GL.GearSources.state ~= "ready" and
      (GL.GearSources.state == "failed" and ("Questie's database could not be read. " .. (GL.GearSources:Problem() or "") .. " Settings > Run diagnostics shows more.")
        or "Reading quest, dungeon, drop and vendor gear from Questie... the list fills in by itself in a few seconds.")
    or Gear.FilterKey() == "" and GL.GearSources:Available() and
      ("Nothing for this slot between levels %d and %d. Try another slot or level."):format(math.max(1, level - 15), level + Gear.AHEAD)
    or Gear.FilterKey() ~= "" and "Nothing here with these filters. Try Filters and turn some off."
    or (GL.GearSources and GL.GearSources:Available() and "Nothing for this slot near this level. Try another level, or scan the auction house."
      or "Nothing known for this slot yet. Scan the auction house and visit vendors and quest givers, or install Questie to see every quest, drop and vendor item."))
  local Src = GL.GearSources
  local db = Src and Src:Available()
  page.foot:SetText(state.slot == "hunts" and "Hunts finish by themselves when the item is in your bags. >> marks the one the arrow follows."
    or loading > 0 and (loading .. " items still loading from the server...")
    or db and Src.state == "building" and "Reading quest, drop and vendor gear from Questie..."
    or db and ("Top 10 from every classic piece of gear, %d Questie items, the auction house and recipes, up to %d levels ahead. Click one for its steps."):format(Src.count or 0, Gear.AHEAD)
    or GL.ITEMDB and ("Top 10 from every classic piece of gear, the auction house and recipes, up to %d levels ahead. Questie adds quest steps, maps and WoW Forever's new gear%s"):format(Gear.AHEAD,
      Src and Src:Problem() and (": " .. Src:Problem()) or ".")
    or ("Only gear you've seen, the auction house and recipes. Quest, dungeon and vendor gear needs Questie: " .. (Src and Src:Problem() or "")))
  if state.open then UI:RefreshGearDetail() else page.detail:Hide(); page.list:Show() end
  end
  -- picking another slot just redraws; the ranking is only redone when something changed
  if state.cache and state.key == want then
    render(state.cache, state.loading)
    if not Gear.dirty then return end
    -- items keep arriving from the server: re-rank at most every 2 seconds, so clicking around stays instant
    local since = (GetTime and GetTime() or 0) - (state.rankedAt or -99)
    -- (2.96.1) every 2 seconds only while the list itself waits for items; thousands arriving for a scan don't matter to it
    local wait = Gear.dirty == "items" and (GL.Scanner.state ~= "idle" and 15 or (state.loading or 0) > 0 and 2 or 6) or Gear.dirty == "prices" and 30 or 0
    if since < wait then
      if not state.later then
        state.later = true
        C_Timer.After(wait - since, function() state.later = false; if gearShown() then UI:RefreshGear(true) end end)
      end
      return
    end
  end
  if state.pending == want and GL.jobs.gear then return end
  if state.key ~= want then
    -- something changed (level, role, filters): clear the old rows at once rather than show stale ones
    page.foot:SetText("Ranking gear...")
    if state.cache then page.list:Set({}, false) end
  end
  rank(want, class, level, function(lists, loading) if page:IsShown() then render(lists, loading) end end)
end

-- Rank ahead of time, so the page opens with its lists ready: once Questie's gear is read, on level up and after
-- gear changes. Out of combat only, at the small background budget.
local warmQueued
function UI.WarmGear(delay)
  if warmQueued then return end
  warmQueued = true
  C_Timer.After(delay or 2, function()
    warmQueued = false
    if InCombatLockdown and InCombatLockdown() then UI.WarmGear(10); return end
    if gearShown() then UI:RefreshGear(true); return end
    if not (GL.db and Gear.Roles and UnitClass) then return end
    local class, level, _, want = params()
    if state.cache and state.key == want and not Gear.dirty then return end
    if state.pending == want and GL.jobs.gear then return end
    rank(want, class, level)
  end)
end
GL:On("GEAR_SOURCES_READY", function() UI.WarmGear(gearShown() and 0 or 2) end)
GL:On("PLAYER_LEVEL_UP", function() UI.WarmGear(3) end)
GL:On("PLAYER_EQUIPMENT_CHANGED", function() UI.WarmGear(GL.Quiet() and 60 or 5) end) -- (weapon swaps in a dungeon: not each time)
GL:On("READY", function()
  -- without Questie there is nothing to wait for: rank what you've seen once things settle
  C_Timer.After(30, function() if not (GL.GearSources and GL.GearSources:Available()) then UI.WarmGear(0) end end)
end)

-- ---------------------------------------------------------------- one item in detail: every way to get it, step by step
local Nav = GL.Nav
local DONE, NOW = "|TInterface\\RaidFrame\\ReadyCheck-Ready:13|t ", "|TInterface\\RaidFrame\\ReadyCheck-Waiting:13|t "

-- fill pairs of font strings with steps; returns how many were shown
function UI.FillSteps(lines, steps)
  local n = #lines
  for i, l in ipairs(lines) do
    local st = steps[i]
    if i == n and #steps > n then
      l.main:SetText(("|cff8a7a62...and %d more steps|r"):format(#steps - n + 1)); l.sub:SetText("")
    elseif st then
      local mark = st.done and DONE or st.current and NOW or "      "
      local color = st.done and "|cff8a7a62" or st.current and "|cffffd36a" or "|cffb39e7d"
      l.main:SetText(mark .. color .. st.text .. "|r" .. (st.warn and ("  |cfff26b6b" .. st.warn .. "|r") or ""))
      local where = ""
      if st.current and st.points and st.points[1] then
        local p = Nav.Nearest(st.points)
        if p then
          local d, _, far = Nav.Measure(p)
          where = "  " .. (Nav.MapName(p) or "") .. " " .. Nav.Coords(p) .. (d and not far and (", %d yd away"):format(d) or "")
        end
      end
      l.sub:SetText((st.sub or "") .. where)
    else
      l.main:SetText(""); l.sub:SetText("")
    end
  end
end

function UI.StepLines(parent, x, y, w, count, gap)
  local lines = {}
  for i = 1, count do
    local main = text(parent, 12); main:SetPoint("TOPLEFT", x, y - (i - 1) * gap); main:SetWidth(w)
    local sub = text(parent, 10, C.muted); sub:SetPoint("TOPLEFT", x + 18, y - (i - 1) * gap - 15); sub:SetWidth(w - 18)
    lines[i] = { main = main, sub = sub }
  end
  return lines
end

-- what a source is, in a few facts
local function facts(item, s, steps)
  local out = {}
  local Src = GL.GearSources
  if s.kind == "Quest" and s.quest then
    out[#out + 1] = ("Quest: %s. Quest level %s%s."):format(Src.Get("Quest", s.quest, "name") or "?", s.level or "?",
      s.req and s.req > 0 and (", you can take it at level " .. s.req) or "")
    out[#out + 1] = steps.chain and ("The last of a %d-quest chain: the steps start with the first one you still need."):format(steps.chain)
      or "A single quest, no chain before it."
    local status = GL.Guide.Completed(s.quest) and "You already finished it." or GL.Guide.InLog(s.quest) and "It's in your quest log."
      or "Not started yet."
    out[#out + 1] = status .. (s.zone and (" Quest area: " .. s.zone .. ".") or "")
  elseif s.kind == "Drop" and s.npc then
    local n = Src.Npc(s.npc)
    local pts = Nav.Points("npc", s.npc)
    local dungeon = pts[1] and pts[1].dungeon and Nav.DungeonName(pts[1].dungeon)
    out[#out + 1] = ("Drops from %s%s%s."):format(n and n.name or "?", n and n.min and (", level " .. n.min .. (n.max and n.max ~= n.min and ("-" .. n.max) or "")) or "",
      n and n.rank == 1 and ", elite" or n and n.rank == 3 and ", a dungeon boss" or n and (n.rank == 2 or n.rank == 4) and ", a rare spawn" or "")
    out[#out + 1] = dungeon and ("Inside %s. The arrow leads to the entrance in %s."):format(dungeon, Nav.MapName(pts[1]) or "?")
      or (#pts > 0 and ("Found in %s, %d spawn point%s known."):format(Nav.MapName(pts[1]) or s.zone or "?", #pts, #pts == 1 and "" or "s"))
      or ("Found in " .. (s.zone or "an unknown place") .. ".")
    out[#out + 1] = "Drops are random: it may take a few tries. Check Find in AH too."
  elseif s.kind == "Drop" and s.world then
    out[#out + 1] = "A world drop: many creatures can drop it, none reliably."
    out[#out + 1] = "Buying it is usually quicker. Find in AH searches for it."
  elseif s.kind == "Vendor" then
    out[#out + 1] = Gear.Describe(s) .. "."
    out[#out + 1] = "Vendors sell it every time: no luck needed."
  elseif s.kind == "Auction" then
    out[#out + 1] = Gear.Describe(s) .. " at your last scan."
    out[#out + 1] = "Open the auction house and press Find in AH to buy it."
  elseif s.kind == "Crafted" then
    local cost = GL.Profit:Cost(s.recipe)
    out[#out + 1] = Gear.Describe(s) .. (cost and (", materials about " .. GL.Money(cost, true)) or "") .. "."
    out[#out + 1] = "Add materials puts everything you need on the shopping list."
  else
    out[#out + 1] = Gear.Describe(s) .. "."
  end
  return out
end

function UI.BuildGearDetail(page)
  local d = box(page, 636, 476, "panel"); d:SetPoint("TOPLEFT", 272, -34)
  d:SetFrameLevel(page:GetFrameLevel() + 10); d:EnableMouse(true); d:Hide()
  local under = d:CreateTexture(nil, "BACKGROUND", nil, -8); under:SetAllPoints(); under:SetColorTexture(0.05, 0.035, 0.04, 0.97)
  page.detail = d
  d.icon = icon(d, 36); d.icon:SetPoint("TOPLEFT", 14, -12)
  d.name = text(d, 17, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); d.name:SetPoint("TOPLEFT", 60, -12); d.name:SetWidth(470)
  d.sub = text(d, 11, C.muted); d.sub:SetPoint("TOPLEFT", 60, -34); d.sub:SetWidth(470)
  local back = button(d, "Back", 64, 26, function() state.open = nil; d:Hide(); page.list:Show(); UI:RefreshGear(true) end); back:SetPoint("TOPRIGHT", -12, -12)
  local ways = text(d, 11, C.muted); ways:SetPoint("TOPLEFT", 14, -66); ways:SetText("Ways to get it")
  d.ways = {}
  for i = 1, 5 do
    local b = button(d, "", 92, 24, function()
      state.way = i
      local h = state.open and GL.Hunts:Find(state.open.id, "active")
      if h then GL.Hunts:Way(h, i) end
      UI:RefreshGearDetail()
    end)
    b:SetPoint("TOPLEFT", 110 + (i - 1) * 96, -60); d.ways[i] = b
  end
  d.facts = {}
  for i = 1, 3 do
    local f = text(d, 12); f:SetPoint("TOPLEFT", 14, -88 - (i - 1) * 16); f:SetWidth(606); d.facts[i] = f
  end
  local head = text(d, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); head:SetPoint("TOPLEFT", 14, -156); head:SetText("Step by step")
  d.steps = UI.StepLines(d, 16, -178, 600, 8, 31)
  d.hunt = button(d, "Hunt it", 120, 28, function()
    local item = state.open
    if not item then return end
    if GL.Hunts:IsHunted(item.id) then GL.Hunts:Follow(item.id)
    else GL.Hunts:Add(item, item.hunt and item.hunt.slot or Gear.Slots[state.slot][1], state.way) end
    UI:RefreshGearDetail()
  end)
  d.hunt:SetPoint("BOTTOMLEFT", 12, 12)
  d.map = button(d, "Show on map", 110, 28, function()
    local steps = state.steps
    for _, st in ipairs(steps or {}) do
      if st.current and st.points then Nav.ShowOnMap(Nav.Nearest(st.points), state.open and state.open.name); return end
    end
    GL:Print("This step has no place on the map.")
  end)
  d.map:SetPoint("BOTTOMLEFT", 138, 12)
  d.find = button(d, "Find in AH", 100, 28, function() if state.open then kit.findInAH(state.open.name, state.open.link) end end)
  d.find:SetPoint("BOTTOMLEFT", 254, 12)
  d.mats = button(d, "Add materials", 116, 28, function()
    local s = state.open and state.open.sources[state.way]
    if s and s.recipe then GL.Lists:Add(s.recipe.spell, 1); GL.ShopWindow.Open(s.recipe.spell); GL:Print("Added the materials for " .. state.open.name .. " to the shopping list.") end
  end)
  d.mats:SetPoint("BOTTOMLEFT", 360, 12)
  d.remove = button(d, "Stop hunting", 112, 28, function()
    if state.open then GL.Hunts:Remove(state.open.id) end
    if state.slot == "hunts" then state.open = nil; d:Hide(); page.list:Show(); UI:RefreshGear(true) else UI:RefreshGearDetail() end
  end)
  d.remove:SetPoint("BOTTOMRIGHT", -12, 12)
  d.note = text(d, 10, C.muted, "RIGHT"); d.note:SetPoint("BOTTOMRIGHT", -14, 46); d.note:SetWidth(250)
end

function UI:RefreshGearDetail()
  local page = self.pages and self.pages.gear
  local d, item = page and page.detail, state.open
  if not d then return end
  d:SetShown(item ~= nil)
  page.list:SetShown(item == nil)
  if item then page.empty:Hide() end
  if not item then return end
  if state.way > #item.sources then state.way = 1 end
  local s = item.sources[state.way]
  d.icon:SetTexture(GL.ItemIcon(item.id))
  d.hover = d.hover or UI.ItemHover(d, d.icon, function() local o = state.open; if o then return o.id, o.link end end)
  if d.wish then d.wish:Paint() end
  local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[item.quality]
  d.name:SetText((q and q.hex or "") .. item.name .. "|r")
  local h = item.hunt
  if h then
    d.sub:SetText(("%s  |  requires level %d  |  %s"):format(h.slot or "?", item.minLevel or 0,
      h.finished and ("got it " .. date("%b %d", h.finished)) or ("hunting since " .. date("%b %d", h.added or time()))))
  else
    local list = state.cache and state.cache[state.slot]
    local worn = list and list.worn or 0
    local gain = worn > 0 and ("%+d%% over what you wear"):format(math.floor((item.score - worn) / worn * 100 + 0.5)) or "an upgrade for an empty slot"
    d.sub:SetText(("%s  |  requires level %d  |  %s"):format(Gear.Slots[state.slot][1], item.minLevel or 0, gain))
  end
  for i, b in ipairs(d.ways) do
    local w = item.sources[i]
    b:SetShown(w ~= nil)
    if w then
      local key, path = Gear.SourceIcon(w)
      local name = ({ quest = "Quest", vendor = "Vendor", auction = "Auction", craft = "Crafted", world = "World drop", dungeon = "Dungeon", drop = "Drop", rep = "Reputation", pvp = "PvP" })[key] or "Other"
      b.label:SetText("|T" .. path .. ":14:14|t " .. name); b:SetActive(i == state.way)
    end
  end
  local rec = GL.ItemDB.Get(item.id)
  local extra = {}
  local fx = Gear.EffectText(rec)
  if fx then extra[#extra + 1] = "Effect: " .. fx end
  if rec and rec.random then
    local class = Gear.PlayerClass()
    local weights = (Gear.Roles[class][state.role] or Gear.Roles[class][1])[2]
    local avg, best, sid = Gear.SuffixScore(rec, weights, state.levelUsed)
    local name = sid and Gear.SuffixName(item.id, sid)
    local chance
    for _, sf in ipairs(rec.suffixes) do if sf[1] == sid then chance = sf[2] end end
    extra[#extra + 1] = name and ("Random roll - best for you: \"" .. name .. "\"" .. (chance and (", about %s%% of drops"):format(chance >= 1 and math.floor(chance + 0.5) or chance) or "")
      .. (avg and best and avg > 0 and (" (%+d%% over an average roll)"):format(math.floor((best - avg) / avg * 100 + 0.5)) or ""))
      or "Random roll: the stats come with its suffix (\"of the Bear\"...). Scored on an average roll."
  end
  if item.withOH then extra[#extra + 1] = "Counted with " .. (item.withOH.name or "your best off hand") .. " in the other hand." end
  d.extra:SetText(table.concat(extra, "   "))
  local steps = GL.Guide:Steps(item, s)
  state.steps = steps
  local f = facts(item, s, steps)
  for i, fs in ipairs(d.facts) do fs:SetText(f[i] or "") end
  UI.FillSteps(d.steps, steps)
  local hunted = GL.Hunts:IsHunted(item.id)
  local followed = GL.Hunts:Followed()
  d.hunt.label:SetText(hunted and (followed and followed.id == item.id and "Following" or "Follow") or (h and h.finished and "Hunt again" or "Hunt it"))
  d.hunt:SetActive(hunted)
  d.remove:SetShown(hunted)
  d.mats:SetShown(s and s.kind == "Crafted" and s.recipe ~= nil)
  local hasMap
  for _, st in ipairs(steps) do if st.current and st.points and st.points[1] then hasMap = true end end
  d.map:SetShown(hasMap == true)
  d.note:SetText(GL.GearSources:Available() and "" or "Install Questie for maps and quest steps")
  UI:FillGearCompare()
end

-- tooltips: an item's place in your current Best in Slot list
function UI.GearRankOf(id)
  local lists = state.cache
  local mine = UnitLevel and UnitLevel("player")
  if not lists or state.level or state.levelUsed ~= mine then return nil end
  for i, slot in ipairs(Gear.Slots) do
    for k = 1, math.min(#lists[i], 10) do
      if lists[i][k].id == id then return ("#%d for %s at your level"):format(k, slot[1]) end
    end
  end
end

-- Best in Slot > Quest > Hunting
function UI:ShowHunts()
  state.slot, state.open = "hunts", nil
  self:Show("gear")
end

-- Alt-click a slot on the character sheet: its upgrades, here
function UI:GearForSlot(inv)
  for i, slot in ipairs(Gear.Slots) do
    for _, v in ipairs(slot[2]) do
      if v == inv then state.slot, state.open = i, nil; self:Show("gear"); return true end
    end
  end
end
GL:On("READY", function()
  if hooksecurefunc and rawget(_G, "PaperDollItemSlotButton_OnModifiedClick") then
    hooksecurefunc("PaperDollItemSlotButton_OnModifiedClick", function(self)
      if IsAltKeyDown and IsAltKeyDown() and self.GetID then UI:GearForSlot(self:GetID()) end
    end)
  end
end)
GL:On("HUNTS_CHANGED", function()
  if UI.frame and UI.frame:IsShown() and UI.current == "gear" then UI:RefreshGear(true) end
end)
