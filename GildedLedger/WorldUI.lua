-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Dungeons and Attunements pages (under More).
local _, GL = ...
local UI = GL.UI
local WD = GL.World
local Nav = GL.Nav
local kit = UI.kit
local C, box, text, icon, button, list = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.list
local W = 908
local dstate = { near = true } -- (open: showing one dungeon instead of the list)
local P = GL.Prep

local function qColor(id)
  local _, _, q = GL.ItemInfo(id)
  local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  return c and c.hex or "|cffffffff", q
end

-- ------------------------------------------------------------------ Dungeons
-- 2.75.0: a list with each dungeon's picture, level, zone, key and how many of its quests you've done; click one to open
-- it: its bosses and, for the boss you pick, what it drops; what else lives there; its map; and Get ready, all its
-- quests with what to do before you go in (DungeonPrep.lua).
local DIFF_COLORS = { red = "ffff4040", orange = "ffff8040", yellow = "ffffff00", green = "ff40c040", grey = "ff808080" }
local function diffColor(min, max)
  local me = UnitLevel and UnitLevel("player") or 1
  if not min then return DIFF_COLORS.grey end
  if me < min - 2 then return DIFF_COLORS.red elseif me < min then return DIFF_COLORS.orange
  elseif me <= max then return DIFF_COLORS.yellow elseif me <= max + 5 then return DIFF_COLORS.green end
  return DIFF_COLORS.grey
end
local SLOT_NAME = function(id)
  local classID, _, loc = GL.ItemClass(id)
  local slot = loc and loc ~= "" and rawget(_G, loc)
  if type(slot) == "string" and slot ~= "" then return slot end
  if classID == 9 then return "Recipe" elseif classID == 7 then return "Trade goods" elseif classID == 0 then return "Consumable" end
  return ""
end

local RANK_NAME = { [0] = "", [1] = "Elite", [2] = "Rare elite", [3] = "Boss", [4] = "Rare" }
local function itemName(id)
  return GL.ItemInfo(id) or (GL.GearSources:Available() and GL.GearSources.Get("Item", id, "name")) or GL.ItemName(id)
end
local function commas(n) local s = tostring(math.floor(n)); while true do local k; s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2"); if k == 0 then return s end end end
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"

-- a dungeon's picture from the game's loading screens, cut to a w x h strip: false when it has none
local function setPicture(t, info, w, h)
  local ls = GL.DUNGEON_LOADSCREENS and info and info.key and GL.DUNGEON_LOADSCREENS[info.key]
  if not (ls and type(ls[1]) == "number") then t:Hide() return false end
  t:SetTexture(ls[1])
  local l, r, top, b = ls[2], ls[3], ls[4], ls[5]
  local have, want = ls[6] or 2, w / h
  if want >= have then -- a band across it
    local part = (b - top) * have / want
    local mid = top + (b - top) * (ls[8] or 0.5)
    local a = math.max(top, math.min(b - part, mid - part / 2))
    t:SetTexCoord(l, r, a, a + part)
  else
    local part = (r - l) * want / have
    local mid = l + (r - l) * (ls[7] or 0.5)
    local a = math.max(l, math.min(r - part, mid - part / 2))
    t:SetTexCoord(a, a + part, top, b)
  end
  t:Show()
  return true
end
local function openDungeon(area, view)
  dstate.open, dstate.area, dstate.boss = true, area, nil
  if view then dstate.view = view end
  UI:RefreshDungeons()
end
local function entrance(d) GL.Collect.GoTo(d and d.name or "the dungeon", WD.EntrancePoints(d), "Dungeon entrance") end
local MEDIA = "Interface\\AddOns\\GildedLedger\\Media\\"

function UI.BuildDungeons(page)
  page.title = text(page, 18, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -3); page.title:SetText("Dungeons and raids")
  page.filters = {}
  local fx = 200
  for _, f in ipairs({ { "near", "Around my level" }, { "all", "All" }, { "raids", "Raids" } }) do
    local b = button(page, f[2], f[1] == "near" and 130 or 70, 24, function() dstate.filter = f[1]; UI:RefreshDungeons() end)
    b:SetPoint("TOPLEFT", fx, -1); fx = fx + (f[1] == "near" and 136 or 76)
    b.key = f[1]; page.filters[#page.filters + 1] = b
  end
  page.find = kit.input(page, 220, "Search name, zone or boss...", function(v) dstate.find = v; UI:RefreshDungeons() end)
  page.find:SetPoint("TOPRIGHT", 0, 0)

  -- the list, by level
  page.heads = {}
  for _, h in ipairs({ { "Dungeon", 146, 200, "LEFT" }, { "Level", 392, 70, "CENTER" }, { "Zone", 474, 150, "LEFT" }, { "Key", 622, 40, "CENTER" }, { "Quests", 668, 60, "CENTER" } }) do
    local t = text(page, 11, C.muted, h[4]); t:SetPoint("TOPLEFT", h[2], -36); t:SetWidth(h[3]); t:SetText(h[1]); page.heads[#page.heads + 1] = t
  end
  local ROW = 46
  page.list = list(page, W, ROW, 10, function(r)
    r.back = r:CreateTexture(nil, "BORDER"); r.back:SetPoint("TOPLEFT", 2, -2); r.back:SetSize(132, ROW - 6); r.back:SetColorTexture(0, 0, 0, 0.35)
    r.pic = r:CreateTexture(nil, "ARTWORK"); r.pic:SetPoint("TOPLEFT", 2, -2); r.pic:SetSize(132, ROW - 6)
    r.skull = r:CreateTexture(nil, "ARTWORK"); r.skull:SetSize(26, 26); r.skull:SetPoint("LEFT", 54, 0); r.skull:SetTexture(SKULL)
    r.name = text(r, 14, C.gold); r.name:SetPoint("LEFT", 146, 0); r.name:SetWidth(244)
    r.lvl = text(r, 12, C.muted, "CENTER"); r.lvl:SetPoint("LEFT", 392, 0); r.lvl:SetWidth(70)
    r.zone = text(r, 12, C.text); r.zone:SetPoint("LEFT", 474, 0); r.zone:SetWidth(146)
    r.key = r:CreateTexture(nil, "ARTWORK"); r.key:SetSize(18, 18); r.key:SetPoint("LEFT", 633, 0); r.key:SetTexture("Interface\\Icons\\INV_Misc_Key_14")
    r.quests = text(r, 12, C.text, "CENTER"); r.quests:SetPoint("LEFT", 668, 0); r.quests:SetWidth(60)
    r.prep = button(r, "Get ready", 82, 24, function() local d = WD.index.dungeons[r.d.area]; openDungeon(r.d.area, "quests"); P.Start(d) end); r.prep:SetPoint("LEFT", 736, 0)
    r.go = button(r, "Arrow", 58, 24, function() entrance(WD.index.dungeons[r.d.area]) end); r.go:SetPoint("LEFT", 824, 0)
    r.head = text(r, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); r.head:SetPoint("LEFT", 12, -3); r.head:SetWidth(400)
    r.many = text(r, 11, C.muted, "RIGHT"); r.many:SetPoint("RIGHT", -16, -3); r.many:SetWidth(160)
    r:SetScript("OnClick", function(self) if self.d.area then openDungeon(self.d.area) end end)
  end, function(r, d)
    r.d = d
    local head = d.header ~= nil
    r.head:SetShown(head); r.many:SetShown(head)
    for _, w in ipairs({ r.back, r.pic, r.skull, r.name, r.lvl, r.zone, r.key, r.quests, r.prep, r.go }) do w:SetShown(not head) end
    r.tip = nil
    if head then r.head:SetText(d.header); r.many:SetText(d.many or ""); r.bg:SetAlpha(0.35); r.hi:Hide(); return end
    r.bg:SetAlpha(1)
    r.skull:SetShown(not setPicture(r.pic, d.info, 132, ROW - 6))
    r.name:SetText(d.name .. (d.info and d.info.betaNew and "  |cff73e68cNEW|r" or "") .. (d.raid and "  |cffb39e7draid|r" or "") .. (d.saved and "  |cffff8080saved|r" or ""))
    r.lvl:SetText(d.min and (d.open and ("|c%s%d+|r"):format(diffColor(d.min, d.max), d.min) or ("|c%s%d-%d|r"):format(diffColor(d.min, d.max), d.min, d.max)) or "")
    r.zone:SetText(d.zone or "")
    r.key:SetShown(d.key ~= nil); r.key:SetDesaturated(d.key == "have")
    r.quests:SetText(d.of > 0 and ("%s%d / %d|r"):format(d.did == d.of and "|cff73e68c" or "|cffffffff", d.did, d.of) or "|cff8a7a62-|r")
    r.prep:SetShown(d.of > 0 and d.did < d.of); r.prep:SetActive(P.Active() == d.name)
    r.go:SetShown(d.go)
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR"); GameTooltip:AddLine(d.name, 1, 0.82, 0)
      if d.key then GameTooltip:AddLine(d.key == "have" and "You have its key." or d.key == "need" and "It needs a key." or "A key opens a shortcut.", 1, 1, 1) end
      if d.of > 0 then GameTooltip:AddLine(("%d of its %d quests done. Get ready: a list of the rest, and the arrow to each."):format(d.did, d.of), 1, 1, 1, true) end
      GameTooltip:AddLine("Click: bosses, loot, map and quests.", 0.6, 0.6, 0.6); GameTooltip:Show()
    end
  end)
  page.list:SetPoint("TOPLEFT", 0, -54)
  page.legend = text(page, 10, C.muted); page.legend:SetPoint("TOPLEFT", 2, -522); page.legend:SetWidth(700)
  page.legend:SetText("Level:  |cffff4040too hard|r   |cffff8040hard|r   |cffffff00yours|r   |cff40c040easy|r   |cff808080trivial|r")
  page.listWidgets = { page.title, page.find, page.list, page.legend }
  for _, w in ipairs(page.filters) do table.insert(page.listWidgets, w) end
  for _, w in ipairs(page.heads) do table.insert(page.listWidgets, w) end

  -- back, and the dungeon before and after it in the list
  page.back = button(page, "< All dungeons", 120, 24, function() dstate.open = false; UI:RefreshDungeons(true) end); page.back:SetPoint("TOPLEFT", 0, -1)
  local function hop(by)
    local rows, at = {}, 1
    for _, r in ipairs(page.list.data or {}) do if r.area then rows[#rows + 1] = r.area; if r.area == dstate.area then at = #rows end end end
    if #rows > 0 then openDungeon(rows[(at - 1 + by) % #rows + 1]) end
  end
  page.prevD = button(page, "<", 28, 24, function() hop(-1) end); page.prevD:SetPoint("LEFT", page.back, "RIGHT", 6, 0)
  page.nextD = button(page, ">", 28, 24, function() hop(1) end); page.nextD:SetPoint("LEFT", page.prevD, "RIGHT", 4, 0)
  page.backWidgets = { page.back, page.prevD, page.nextD }

  -- the dungeon you picked
  local X, RW = 0, W
  local card = box(page, RW, 84, "card"); card:SetPoint("TOPLEFT", X, -34)
  page.card = card
  -- the dungeon's loading screen picture, faint behind the card (Data\DungeonLoadscreens.lua)
  page.cardArt = card:CreateTexture(nil, "BACKGROUND", nil, 2); page.cardArt:SetPoint("TOPLEFT", 3, -3); page.cardArt:SetPoint("BOTTOMRIGHT", -3, 3)
  page.cardArt:SetAlpha(0.62); page.cardArt:Hide()
  local shadeL = card:CreateTexture(nil, "BACKGROUND", nil, 3); shadeL:SetTexture(MEDIA .. "fade.png"); shadeL:SetVertexColor(0, 0, 0, 0.88); shadeL:SetPoint("TOPLEFT", 3, -3); shadeL:SetSize(560, 78)
  local shadeR = card:CreateTexture(nil, "BACKGROUND", nil, 3); shadeR:SetTexture(MEDIA .. "fade.png"); shadeR:SetTexCoord(1, 0, 0, 1); shadeR:SetVertexColor(0, 0, 0, 0.7); shadeR:SetPoint("TOPRIGHT", -3, -3); shadeR:SetSize(420, 78)
  page.name = text(card, 20, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.name:SetPoint("TOPLEFT", 14, -10); page.name:SetWidth(RW - 270)
  page.sub = text(card, 12, C.text); page.sub:SetPoint("TOPLEFT", 14, -38); page.sub:SetWidth(RW - 28)
  page.where = text(card, 11, C.muted); page.where:SetPoint("TOPLEFT", 14, -58); page.where:SetWidth(RW - 400)
  page.go = button(card, "Arrow to the entrance", 170, 24, function()
    entrance(WD.index and WD.index.dungeons[dstate.area])
  end)
  page.go:SetPoint("TOPRIGHT", -12, -10)
  page.key = button(card, "Key", 64, 24, function() UI:Show("attune") end)
  page.key:SetPoint("TOPRIGHT", -188, -10)
  page.key:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    for i, k in ipairs(self.keys or {}) do
      if i > 1 then GameTooltip:AddLine(" ") end
      local have = k.item and GL.Owned(k.item) > 0
      GameTooltip:AddDoubleLine(k.name, have and "you have it" or (k.required and "needed" or "a shortcut"), 1, 0.82, 0,
        have and 0.45 or 1, have and 0.9 or 0.6, have and 0.55 or 0.4)
      if k.summary then GameTooltip:AddLine(k.summary, 1, 1, 1, true) end
    end
    GameTooltip:AddLine("Click: the steps on the Attunements page.", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  page.key:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.views = {}
  local vx = RW - 12
  for _, v in ipairs({ { "map", "Map", 48 }, { "quests", "Get ready", 116 }, { "trash", "Trash", 84 }, { "bosses", "Bosses", 90 } }) do
    vx = vx - v[3]
    local b = button(card, v[2], v[3], 22, function() dstate.view = v[1]; dstate.open = true; UI:RefreshDungeons(true) end)
    b:SetPoint("TOPLEFT", vx, -54); vx = vx - 6
    b.key = v[1]; page.views[#page.views + 1] = b
  end

  -- bosses: the list, and the one you pick with its picture, facts and loot
  local BW = 300
  page.bosses = list(page, BW, 40, 10, function(r)
    r.skull = r:CreateTexture(nil, "ARTWORK"); r.skull:SetSize(18, 18); r.skull:SetPoint("LEFT", 8, 0); r.skull:SetTexture(SKULL)
    r.name = text(r, 13); r.name:SetPoint("TOPLEFT", 32, -5); r.name:SetWidth(BW - 44)
    r.info = text(r, 10, C.muted); r.info:SetPoint("BOTTOMLEFT", 32, 6); r.info:SetWidth(BW - 44)
    r:SetScript("OnClick", function(self) dstate.boss = self.d.id; UI:RefreshDungeons(true) end)
  end, function(r, b)
    r.d = b
    r.name:SetText((b.at and ("|cffb39e7d%d.|r  "):format(b.at) or "") .. b.name); r.name:SetTextColor(unpack(b.id == dstate.boss and C.gold or C.text))
    local wing = GL.DMap and GL.DMap.Wing(b.id)
    r.info:SetText(("%s%s%d item%s%s"):format(b.level and ("level " .. b.level .. "  -  ") or "", b.rare and "rare  -  " or "", #b.drops, #b.drops == 1 and "" or "s",
      wing and ("  -  " .. wing) or ""))
    r.skull:SetVertexColor(b.rare and 0.7 or 1, b.rare and 0.8 or 1, b.rare and 1 or 1)
    r.hi:SetShown(b.id == dstate.boss)
  end)
  page.bosses:SetPoint("TOPLEFT", X, -128)
  local DX, DW = X + BW + 10, W - X - BW - 10
  local frameBox = box(page, 150, 150, "card"); frameBox:SetPoint("TOPLEFT", DX, -128)
  page.modelBox = frameBox
  local model = CreateFrame("PlayerModel", nil, frameBox); model:SetPoint("TOPLEFT", 4, -4); model:SetPoint("BOTTOMRIGHT", -4, 4)
  page.model = model
  page.modelIcon = frameBox:CreateTexture(nil, "ARTWORK"); page.modelIcon:SetSize(64, 64); page.modelIcon:SetPoint("CENTER")
  page.modelIcon:SetTexture(SKULL); page.modelIcon:Hide()
  page.bName = text(page, 17, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.bName:SetPoint("TOPLEFT", DX + 162, -132); page.bName:SetWidth(DW - 166)
  page.bTitle = text(page, 11, C.muted); page.bTitle:SetPoint("TOPLEFT", DX + 162, -156); page.bTitle:SetWidth(DW - 166)
  page.bFacts = text(page, 12, C.text); page.bFacts:SetPoint("TOPLEFT", DX + 162, -176); page.bFacts:SetWidth(DW - 166)
  page.bQuests = text(page, 11, C.text); page.bQuests:SetPoint("TOPLEFT", DX + 162, -198); page.bQuests:SetWidth(DW - 166)
  page.bQuests:SetWordWrap(true)
  -- what it casts: hover one for the game's own text
  page.spellHead = text(page, 11, C.gold); page.spellHead:SetPoint("TOPLEFT", DX + 162, -238); page.spellHead:SetText("Abilities")
  page.spells = {}
  for i = 1, 10 do
    local s = icon(page, 22); s:SetPoint("TOPLEFT", DX + 163 + (i - 1) * 28, -254)
    local h = CreateFrame("Button", nil, page); h:SetSize(24, 24); h:SetPoint("CENTER", s, "CENTER", 0, 0)
    local e = { pic = s, SetShown = function(_, on) s:SetShown(on); s.ring:SetShown(on); h:SetShown(on) end, Hide = function(e) e:SetShown(false) end, Show = function(e) e:SetShown(true) end, hover = h }
    h:SetScript("OnEnter", function()
      GameTooltip:SetOwner(h, "ANCHOR_RIGHT")
      if GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, e.d[1]) and (GameTooltip:NumLines() or 0) > 0 then
      else GameTooltip:AddLine(e.d[2], 1, 0.82, 0) end
      if e.classic then GameTooltip:AddLine("From Classic: WoW Forever may have changed it.", 0.6, 0.6, 0.6, true) end
      GameTooltip:Show()
    end)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
    page.spells[i] = e
  end
  page.lootHead = text(page, 13, C.gold); page.lootHead:SetPoint("TOPLEFT", DX, -286); page.lootHead:SetWidth(DW)
  page.loot = list(page, DW, 30, 7, function(r)
    r.icon = icon(r, 22); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 34, 4); r.name:SetWidth(DW - 150)
    r.slot = text(r, 10, C.muted); r.slot:SetPoint("LEFT", 34, -8); r.slot:SetWidth(DW - 150)
    r.price = text(r, 11, C.text, "RIGHT"); r.price:SetPoint("RIGHT", -10, 0); r.price:SetWidth(100)
    r:SetScript("OnClick", function(self)
      local link = select(2, GL.ItemInfo(self.d))
      if IsShiftKeyDown() and link and ChatEdit_InsertLink then ChatEdit_InsertLink(link)
      elseif IsControlKeyDown() and link and DressUpItemLink then DressUpItemLink(link) end
    end)
  end, function(r, id)
    r.d = id
    GL.Load(id)
    r.icon:SetTexture(GL.ItemIcon(id))
    r.name:SetText(qColor(id) .. itemName(id) .. "|r")
    local dg = WD.index and WD.index.dungeons[dstate.area]
    local bossName
    for _, b in ipairs(dg and dg.bosses or {}) do if b.id == dstate.boss then bossName = b.name end end
    local ch, kills
    if dg and bossName then ch, kills = WD.DropChance(dg.name, bossName, id) end
    r.slot:SetText(SLOT_NAME(id) .. (ch and ((SLOT_NAME(id) ~= "" and "  -  " or "") .. "|cffe6c98c%s%% drop|r%s"):format(ch >= 1 and math.floor(ch + 0.5) or ch, kills and kills > 0 and " (Forever)" or "") or ""))
    local p = GL.AuctionPrice(id)
    r.price:SetText(p and GL.Money(p, true) or "")
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetItemByID(id)
      GameTooltip:AddLine("Shift-click: link.  Ctrl-click: try it on.", 0.7, 0.7, 0.7)
      GameTooltip:Show()
    end
  end)
  page.loot:SetPoint("TOPLEFT", DX, -308)
  page.lootEmpty = text(page, 12, C.muted); page.lootEmpty:SetPoint("TOPLEFT", DX + 10, -320); page.lootEmpty:SetWidth(DW - 20); page.lootEmpty:SetWordWrap(true)
  page.bossWidgets = { page.spellHead, page.bosses, frameBox, page.bName, page.bTitle, page.bFacts, page.bQuests, page.lootHead, page.loot, page.lootEmpty }
  for _, s in ipairs(page.spells) do table.insert(page.bossWidgets, s) end

  -- trash
  page.trash = list(page, RW, 36, 11, function(r)
    r.name = text(r, 12); r.name:SetPoint("TOPLEFT", 10, -4); r.name:SetWidth(260)
    r.info = text(r, 10, C.muted); r.info:SetPoint("BOTTOMLEFT", 10, 4); r.info:SetWidth(260)
    r.drops = text(r, 11, C.text); r.drops:SetPoint("LEFT", 280, 0); r.drops:SetWidth(RW - 300)
  end, function(r, t)
    r.name:SetText(t.name .. (t.rank >= 1 and ("  |cffb39e7d" .. (RANK_NAME[t.rank] or "") .. "|r") or ""))
    local lv = t.min and t.level and t.min ~= t.level and ("level %d-%d"):format(t.min, t.level) or t.level and ("level " .. t.level) or ""
    local wing = GL.DMap and GL.DMap.Wing(t.id)
    r.info:SetText(("%s%s%s"):format(lv, (t.spawns or 0) > 1 and ("  -  about %d in here"):format(t.spawns) or "",
      wing and ("  -  |cffe6c98c" .. wing .. "|r") or ""))
    local names = {}
    for i = 1, math.min(3, #t.drops) do names[i] = qColor(t.drops[i]) .. itemName(t.drops[i]) .. "|r"; GL.Load(t.drops[i]) end
    r.drops:SetText(#t.drops > 0 and (table.concat(names, ", ") .. (#t.drops > 3 and (" +" .. (#t.drops - 3)) or "")) or "|cffb39e7dnothing special|r")
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(t.name, 1, 0.82, 0)
      if t.health then GameTooltip:AddLine(commas(t.health) .. " health", 1, 1, 1) end
      for _, id in ipairs(t.drops) do GameTooltip:AddLine(qColor(id) .. itemName(id) .. "|r") end
      GameTooltip:Show()
    end
  end)
  page.trash:SetPoint("TOPLEFT", X, -128)
  page.trashEmpty = text(page, 12, C.muted); page.trashEmpty:SetPoint("TOPLEFT", X + 10, -150); page.trashEmpty:SetWidth(RW - 20)

  -- Get ready: every quest of yours here and what's next for it; the next thing to do on the right
  local QW = 592
  page.quests = list(page, QW, 38, 9, function(r)
    r.pic = r:CreateTexture(nil, "ARTWORK"); r.pic:SetSize(18, 18); r.pic:SetPoint("LEFT", 8, 0)
    r.name = text(r, 13); r.name:SetPoint("TOPLEFT", 34, -4); r.name:SetWidth(QW - 210)
    r.info = text(r, 11, C.muted); r.info:SetPoint("BOTTOMLEFT", 34, 5); r.info:SetWidth(QW - 180)
    r.lvl = text(r, 11, C.muted, "RIGHT"); r.lvl:SetPoint("TOPRIGHT", -132, -5); r.lvl:SetWidth(40)
    r.go = button(r, "Go", 50, 22, function()
      local s = r.d.s
      local t = s.tasks[1]
      if P.Active() == r.d.dungeon.name then P.Pick(s.id) return end
      if t then GL.Collect.GoTo(s.name, t.points, t.text) end
    end)
    r.go:SetPoint("RIGHT", -66, 0); r.go.label:SetWidth(46)
    r.out = button(r, "Skip", 50, 22, function() P.Skip(r.d.s.id, not r.d.s.skipped); UI:RefreshDungeons(true) end); r.out:SetPoint("RIGHT", -10, 0)
    r.head = text(r, 15, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); r.head:SetPoint("LEFT", 8, -4); r.head:SetWidth(QW - 40)
  end, function(r, d)
    r.d = d
    local s = d.s
    r.head:SetShown(not s)
    for _, w in ipairs({ r.pic, r.name, r.info, r.lvl, r.go, r.out }) do w:SetShown(s ~= nil) end
    r.tip = nil
    if not s then r.head:SetText(d.head); r.bg:SetAlpha(0.25) return end
    r.bg:SetAlpha(1)
    local pic, line = P.Line(s)
    local miss = GL.QUEST_MISSABLE and GL.QUEST_MISSABLE[s.id]
    r.pic:SetTexture(pic)
    r.name:SetText(("|c%s%s|r%s%s"):format(P.COLOR[s.phase], s.name, miss and s.phase ~= "done" and "  |cfffab84d(missable)|r" or "",
      s.chain > 0 and s.phase ~= "skip" and ("  |cffb39e7d%d before it|r"):format(s.chain) or ""))
    r.info:SetText(line); r.lvl:SetText(s.level or "")
    r.go:SetShown(s.tasks[1] ~= nil and not s.skipped and #s.tasks[1].points > 0)
    r.out:SetShown(s.phase ~= "done" and s.phase ~= "closed"); r.out.label:SetText(s.skipped and "Add" or "Skip")
    r.tip = function(self)
      P.Tip(self, s, "ANCHOR_RIGHT")
      if miss then
        local names = {}
        for id in tostring(miss):gmatch("%d+") do local c = P.Rec(tonumber(id)); names[#names + 1] = c and c.n or ("quest " .. id) end
        GameTooltip:AddLine("Closes for good once you do: " .. table.concat(names, " or "), 1, 0.6, 0.3, true)
      end
      GameTooltip:Show()
    end
  end)
  page.quests:SetPoint("TOPLEFT", X, -128)
  local side = box(page, W - QW - 12, 342, "card"); side:SetPoint("TOPLEFT", QW + 12, -128)
  page.prep = side
  local SW = W - QW - 12
  side.head = text(side, 15, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); side.head:SetPoint("TOPLEFT", 14, -12); side.head:SetWidth(SW - 28)
  side.sub = text(side, 12, C.text); side.sub:SetPoint("TOPLEFT", 14, -36); side.sub:SetWidth(SW - 28); side.sub:SetWordWrap(true)
  side.track = kit.tex(side, { 0, 0, 0, 0.5 }); side.track:SetPoint("TOPLEFT", 14, -58); side.track:SetSize(SW - 28, 6)
  side.bar = kit.tex(side, C.gold, "OVERLAY"); side.bar:SetPoint("TOPLEFT", 14, -58); side.bar:SetSize(1, 6)
  side.nextL = text(side, 10, C.muted); side.nextL:SetPoint("TOPLEFT", 14, -78); side.nextL:SetWidth(120); side.nextL:SetJustifyH("LEFT"); side.nextL:SetText("NEXT")
  side.pic = side:CreateTexture(nil, "ARTWORK"); side.pic:SetSize(28, 28); side.pic:SetPoint("TOPLEFT", 14, -96)
  side.step = text(side, 13, C.text); side.step:SetPoint("TOPLEFT", 52, -94); side.step:SetWidth(SW - 66); side.step:SetWordWrap(true)
  side.where = text(side, 11, C.gold); side.where:SetPoint("TOPLEFT", 14, -146); side.where:SetWidth(SW - 28)
  side.more = text(side, 11, C.muted); side.more:SetPoint("TOPLEFT", 14, -166); side.more:SetWidth(SW - 28); side.more:SetWordWrap(true)
  side.way = P.WayRows(side, SW - 28, 6); side.way:At(14, -166)
  side.start = button(side, "", SW - 28, 30, function()
    local d = WD.index and WD.index.dungeons[dstate.area]
    if d and P.Active() == d.name then P.Stop() elseif d then P.Start(d) end
    UI:RefreshDungeons(true)
  end)
  side.start:SetPoint("BOTTOMLEFT", 14, 44)
  side.map = button(side, "Show on the map", SW - 28, 24, function() local t = side.t; if t and t.target then Nav.ShowOnMap(t.target, t.text) end end)
  side.map:SetPoint("BOTTOMLEFT", 14, 12)
  page.questFoot = text(page, 11, C.muted); page.questFoot:SetPoint("TOPLEFT", X + 2, -482); page.questFoot:SetWidth(W); page.questFoot:SetWordWrap(true)
  page.questFoot:SetText("Gold: something to do before you go in. Green: ready, finish it inside. Blue: hand it in. Hover a quest for everything it needs; Skip leaves it out.")

  -- the map
  local mapBox = box(page, RW, 400, "card"); mapBox:SetPoint("TOPLEFT", X, -128)
  page.mapBox = mapBox
  local canvas = CreateFrame("Frame", nil, mapBox); canvas:SetPoint("TOPLEFT", 4, -4); canvas:SetSize(RW - 8, 392)
  if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end
  local bg = canvas:CreateTexture(nil, "BACKGROUND", nil, -8); bg:SetAllPoints(); bg:SetColorTexture(0.04, 0.035, 0.03, 1)
  page.canvas = canvas
  page.parts = {}
  for i = 1, 4 do
    local b = button(mapBox, "", 90, 20, function(self) dstate.part = self.key; UI:RefreshDungeons(true) end)
    b:SetPoint("TOPLEFT", 10 + (i - 1) * 96, -10); b:SetFrameLevel(canvas:GetFrameLevel() + 8)
    page.parts[i] = b
  end
  page.mapLegend = text(mapBox, 10, C.muted, "LEFT"); page.mapLegend:SetPoint("TOPLEFT", mapBox, "BOTTOMLEFT", 4, -6); page.mapLegend:SetWidth(RW - 8); page.mapLegend:SetWordWrap(true) -- (below: the map covers anything on its box)
  local over = CreateFrame("Frame", nil, mapBox); over:SetAllPoints(); over:SetFrameLevel(canvas:GetFrameLevel() + 9); if over.EnableMouse then over:EnableMouse(false) end
  page.mapEmpty = text(over, 12, C.muted, "CENTER"); page.mapEmpty:SetPoint("CENTER"); page.mapEmpty:SetWidth(RW - 60); page.mapEmpty:SetWordWrap(true)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOP", 0, -200); page.empty:SetWidth(600); page.empty:SetWordWrap(true)
end
-- the Get ready page of a dungeon, by name (the arrow and the window open it)
function UI.ShowPrep(name)
  WD.Build(function(ix) for area, d in pairs(ix.dungeons) do if d.name == name then openDungeon(area, "quests") end end end)
end
function UI.ShowDungeon(area, boss)
  area = WD.Area(area, boss)
  dstate.open, dstate.area, dstate.boss = true, area, boss
  if boss then dstate.view = "bosses" end
  if dstate.filter == "near" then dstate.filter = "all" end
  UI:RefreshDungeons()
end

local function showBoss(page, b)
  local m = page.model
  page.modelIcon:Hide()
  page.modelToken = nil
  if b and m.SetCreature and type(b.id) == "number" then
    m:Show(); m:SetAlpha(1)
    if m.ClearModel then m:ClearModel() end
    local ok = pcall(m.SetCreature, m, b.id)
    if m.SetPortraitZoom then m:SetPortraitZoom(0) end
    if m.SetCamDistanceScale then m:SetCamDistanceScale(1.25) end
    if m.SetRotation then m:SetRotation(0.35) end
    -- The game knows a creature's look only once the server has sent it, so the first try often comes back
    -- empty: show a skull meanwhile and try again for a few seconds (it used to stay a skull until clicked again).
    local token = {}
    page.modelToken = token
    local tries = 0
    local function check()
      if page.modelToken ~= token then return end -- another boss is showing now
      local file = m.GetModelFileID and m:GetModelFileID()
      if ok and file and file ~= 0 then m:SetAlpha(1); page.modelIcon:Hide(); return end
      m:SetAlpha(0); page.modelIcon:Show() -- kept shown (see-through): a hidden model may not load at all
      tries = tries + 1
      if tries > 6 then return end
      if m.ClearModel then m:ClearModel() end
      ok = pcall(m.SetCreature, m, b.id)
      if m.SetCamDistanceScale then m:SetCamDistanceScale(1.25) end
      if m.SetRotation then m:SetRotation(0.35) end
      C_Timer.After(0.5 * tries, check)
    end
    C_Timer.After(0.3, check)
  else m:Hide(); page.modelIcon:Show() end
  if not b then return end
  page.bName:SetText(b.name)
  page.bTitle:SetText(b.title and ("<" .. b.title .. ">") or (RANK_NAME[b.rank] ~= "" and RANK_NAME[b.rank] or ""))
  local facts = {}
  if b.level then facts[#facts + 1] = b.min and b.min ~= b.level and ("Level %d-%d"):format(b.min, b.level) or ("Level " .. b.level) end
  facts[#facts + 1] = b.rare and "Rare" or "Boss"
  local ctype = GL.BOSS_TYPES and GL.BOSS_TYPES[b.id]
  if ctype then facts[#facts + 1] = ctype end
  if GL.BOSS_SUMMONED and GL.BOSS_SUMMONED[b.id] then facts[#facts + 1] = "|cfffab84dsummoned|r" end
  if b.health then facts[#facts + 1] = commas(b.health) .. " health" end
  if b.builtIn and #facts == 1 then facts[1] = #b.drops > 0 and ("%d items known"):format(#b.drops) or "Loot not known yet" end
  page.bFacts:SetText(table.concat(facts, "  -  "))
  local q = {}
  for _, x in ipairs(b.quests or {}) do q[#q + 1] = ("%s %s"):format(x.name or "?", WD.Done(x.id) and "|cff73e68c(done)|r" or "") end
  local lines = {}
  if #q > 0 then lines[#lines + 1] = "|cffe6c98cQuests that want it dead:|r " .. table.concat(q, ", ") end
  -- Tarnished Undermine Reals: learned from your loot (once a day per boss); a level 55+ dungeon boss probably gives one
  local CO = GL.Collect
  local known = CO and CO.RealsData and CO.RealsData().bosses[b.id]
  local today = CO and CO.MyReals and CO.MyReals().got[b.id]
  local d = WD.index and WD.index.dungeons[dstate.area]
  if known or ((b.level or 0) >= 55 and d and not d.raid) then
    lines[#lines + 1] = ("|cffe6c98cUndermine Real:|r %s%s"):format(known and ("gives %d a day"):format(known.n or 1) or "probably gives one a day",
      today and "  |cff73e68c(got it today)|r" or "")
  end
  local ago = WD.KilledAgo(b.name)
  if ago then lines[#lines + 1] = "|cff73e68cYou killed it " .. WD.Ago(ago) .. ".|r" end
  local abil, classic
  for _, n in ipairs(d and { d.name, unpack(GL.DMap.Keys(d.name)) } or {}) do
    abil = abil or (GL.BOSS_ABILITIES and GL.BOSS_ABILITIES[n] and GL.BOSS_ABILITIES[n][b.name])
    classic = classic or (GL.BOSS_ABILITIES_CLASSIC and GL.BOSS_ABILITIES_CLASSIC[n] and GL.BOSS_ABILITIES_CLASSIC[n][b.name])
  end
  for i, s in ipairs(page.spells) do
    local a = (abil or classic or {})[i]
    s:SetShown(a ~= nil)
    if a then
      s.d = a; s.classic = not abil
      s.pic:SetTexture((C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(a[1])) or (GetSpellTexture and GetSpellTexture(a[1]))
        or a[3] and "Interface\\Icons\\" .. a[3] or "Interface\\Icons\\INV_Misc_QuestionMark")
    end
  end
  page.spellHead:SetShown(abil ~= nil or classic ~= nil)
  page.bQuests:SetText(table.concat(lines, "\n"))
end

UI.ShowBossForTest = showBoss
function UI:RefreshDungeons(keep)
  local page = self.pages and self.pages.dungeons
  if not page or not page:IsShown() then return end
  dstate.filter = dstate.filter or "near"
  if dstate.view ~= "trash" and dstate.view ~= "quests" and dstate.view ~= "map" then dstate.view = "bosses" end
  for _, b in ipairs(page.filters) do b:SetActive(b.key == dstate.filter) end
  for _, b in ipairs(page.views) do b:SetActive(b.key == dstate.view) end
  page.empty:SetText("Reading Questie's database (a few seconds the first time)...")
  page.empty:Show()
  WD.Build(function(ix)
    if not page:IsShown() then return end
    local saved = WD.Saved()
    local me = UnitLevel and UnitLevel("player") or 1
    -- by level: one heading per ten levels, raids among them
    local all = {}
    local words = (dstate.find or ""):lower()
    local function matches(d)
      if words:find("^%s*$") then return true end
      local hay = { d.name, d.info and d.info.mapZone or "" }
      for _, b in ipairs(d.bosses) do hay[#hay + 1] = b.name end
      return table.concat(hay, " "):lower():find(words, 1, true) ~= nil
    end
    local searching = not words:find("^%s*$")
    for area, d in pairs(ix.dungeons) do
      local near = not d.min or (d.max >= me - 3 and d.min <= me + 6)
      local show = dstate.filter == "all" or (dstate.filter == "raids" and d.raid) or (dstate.filter == "near" and near)
      if searching then show = matches(d) end -- (a search looks through all of them)
      if show then
        local did, of = P.Count(d)
        local key
        for _, k in ipairs(WD.Keys(d.name)) do key = (k.item and GL.Owned(k.item) > 0) and "have" or key ~= "need" and (k.required and "need" or "extra") or key end
        local e = WD.EntrancePoints(d)[1]
        all[#all + 1] = { area = area, name = d.name, min = d.min, max = d.max, raid = d.raid, saved = saved[d.name],
          open = d.open, sort = d.rec or d.min, info = d.info, did = did, of = of, key = key, go = e ~= nil, zone = d.info and d.info.mapZone or e and Nav.MapName(e) }
      end
    end
    table.sort(all, function(a, b)
      if (a.sort or 99) ~= (b.sort or 99) then return (a.sort or 99) < (b.sort or 99) end
      if (a.max or 99) ~= (b.max or 99) then return (a.max or 99) < (b.max or 99) end
      return a.name < b.name
    end)
    local rows, band, top = {}, nil, nil
    for _, r in ipairs(all) do
      local b = r.sort and math.floor(r.sort / 10) or 99
      if b ~= band then
        band = b
        rows[#rows + 1] = { header = b == 99 and "Level unknown" or b >= 6 and "Level 60" or ("Levels %d - %d"):format(math.max(1, b * 10), b * 10 + 9), n = 0 }
        top = rows[#rows]
      end
      rows[#rows + 1] = r
      top.n = top.n + 1; top.many = ("%d dungeon%s"):format(top.n, top.n == 1 and "" or "s")
    end
    local shown = {}
    for _, r in ipairs(all) do shown[r.area] = true end
    if not dstate.area or (not dstate.open and not shown[dstate.area]) then dstate.area, dstate.boss = all[1] and all[1].area, nil end
    page.list:Set(rows, keep)
    local open = dstate.open and dstate.area and ix.dungeons[dstate.area] and true or false
    for _, w in ipairs(page.listWidgets) do w:SetShown(not open) end
    for _, w in ipairs(page.backWidgets) do w:SetShown(open) end
    page.empty:SetShown(#rows == 0 and not open)
    page.empty:SetText(searching and "No dungeon, zone or boss by that name." or dstate.filter == "near" and "No dungeon around your level. Press All." or "Nothing to show.")
    local d = open and ix.dungeons[dstate.area] or nil
    page.card:SetShown(d ~= nil)
    for _, w in ipairs(page.bossWidgets) do w:SetShown(d ~= nil and dstate.view == "bosses") end
    page.trash:SetShown(d ~= nil and dstate.view == "trash"); page.trashEmpty:SetShown(false)
    page.quests:SetShown(d ~= nil and dstate.view == "quests"); page.prep:SetShown(d ~= nil and dstate.view == "quests"); page.questFoot:SetShown(d ~= nil and dstate.view == "quests")
    page.mapBox:SetShown(d ~= nil and dstate.view == "map")
    if not d then return end
    page.name:SetText(d.name)
    local reset = saved[d.name]
    local info = d.info or {}
    page.sub:SetText(("%s%s%s  -  %d boss%s, %d quest%s%s"):format(
      d.raid and (info.size and ("Raid for %d,  "):format(info.size) or "Raid,  ") or "",
      d.min and (d.open and ("|c%slevel %d+|r"):format(diffColor(d.min, d.max), d.min)
        or ("|c%slevel %d-%d|r"):format(diffColor(d.min, d.max), d.min, d.max)) or "level unknown",
      d.rec and not d.open and ("  (recommended %d+)"):format(d.rec) or "",
      #d.bosses, #d.bosses == 1 and "" or "es", #d.quests, #d.quests == 1 and "" or "s",
      reset and ("  -  |cffff8080saved, resets in %dh|r"):format(math.floor(reset / 3600)) or ""))
    local e = WD.EntrancePoints(d)[1]
    page.where:SetText(e and ("Entrance: %s  %.1f, %.1f%s%s"):format(e.zone or Nav.MapName(e) or "?", e.x * 100, e.y * 100,
      e.unverified and "  |cffb39e7d(not checked in game yet)|r" or "", info.betaNew and "   |cff73e68cnew in WoW Forever|r" or "")
      or (GL.DUNGEON_NOTES and GL.DUNGEON_NOTES[select(2, WD.Info(d.name)) or d.name]) or "Entrance not known")
    local note = GL.DUNGEON_NOTES and (GL.DUNGEON_NOTES[select(2, WD.Info(d.name)) or d.name] or GL.DUNGEON_NOTES[d.name])
    page.where.tip = note and function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(d.name, 1, 0.82, 0); GameTooltip:AddLine(note, 1, 1, 1, true); GameTooltip:Show()
    end
    page.go:SetShown(e ~= nil)
    local keys = WD.Keys(d.name)
    page.key.keys = keys
    page.key:SetShown(#keys > 0)
    local needed = false
    for _, k in ipairs(keys) do if k.required and not (k.item and GL.Owned(k.item) > 0) then needed = true end end
    page.key.label:SetText(needed and "|cffff9060Key!|r" or "Key")
    setPicture(page.cardArt, info, W - 6, 78)
    do local did, of = P.Count(d); page.views[2].label:SetText(("Get ready (%d/%d)"):format(did, of)) end
    page.views[3].label:SetText(("Trash (%d)"):format(#d.trash))
    page.views[4].label:SetText(("Bosses (%d)"):format(#d.bosses))
    local parts = GL.DMap.Keys(d.name)
    page.views[1]:SetShown(#parts > 0)
    if dstate.view == "map" then
      if #parts == 0 then dstate.view = "bosses"; return UI:RefreshDungeons(keep) end
      local key = parts[1]
      for _, k in ipairs(parts) do if k == dstate.part then key = k end end
      for i, b in ipairs(page.parts) do
        b:SetShown(#parts > 1 and parts[i] ~= nil)
        if parts[i] then b.key = parts[i]; b.label:SetText(GL.DMap.PartLabel(parts[i])); b:SetActive(parts[i] == key) end
      end
      local ok = GL.DMap.Draw(page.canvas, key, { bossClick = function(name)
        for _, b in ipairs(d.bosses) do if b.name == name then dstate.boss = b.id end end
        dstate.view = "bosses"; UI:RefreshDungeons(true)
      end })
      page.mapEmpty:SetShown(not ok); page.mapEmpty:SetText("No map for this part.")
      local mp = GL.DUNGEON_MAPS and GL.DUNGEON_MAPS[key]
      local lacks = mp and (mp.noPicture and "\n|cffb39e7dNo room pictures for this one yet: the way and the bosses only.|r"
        or mp.noBosses and "\n|cffb39e7dNew dungeon: the bosses' places aren't known yet.|r") or ""
      page.mapLegend:SetText("|cffc01f1a■|r boss (click for its loot)   |cff33b340■|r entrance   |cfff2bf1a■|r quest giver   |cff8c59d9■|r rare   "
        .. "|cffffc740—|r the way through   |cffbfbfbf—|r side way" .. (GL.DUNGEON_ROUTES and GL.DUNGEON_ROUTES[key] and GL.DUNGEON_ROUTES[key].approx and "   (way approximate)" or "") .. lacks)
      return
    end
    if dstate.view == "quests" then UI:RefreshPrep(page, d, keep) return end
    if dstate.view == "trash" then
      page.trash:Set(d.trash, keep)
      page.trashEmpty:SetShown(#d.trash == 0); page.trashEmpty:SetText("No other creatures for this one in Questie's database.")
      return
    end
    for i, b in ipairs(d.bosses) do b.at = i end
    page.bosses:Set(d.bosses, keep)
    local boss
    for _, b in ipairs(d.bosses) do if b.id == dstate.boss then boss = b end end
    boss = boss or d.bosses[1]
    local changed = (boss and boss.id) ~= page.shownBoss
    dstate.boss, page.shownBoss = boss and boss.id, boss and boss.id
    if changed or not keep then showBoss(page, boss) end
    for _, w in ipairs({ page.modelBox, page.bName, page.bTitle, page.bFacts, page.bQuests }) do w:SetShown(boss ~= nil) end
    local items = {}
    for _, id in ipairs(boss and boss.drops or {}) do items[#items + 1] = id end
    table.sort(items, function(a, b)
      local qa, qb = select(3, GL.ItemInfo(a)) or 0, select(3, GL.ItemInfo(b)) or 0
      if qa ~= qb then return qa > qb end
      return itemName(a) < itemName(b)
    end)
    page.loot:Set(items, keep)
    page.lootHead:SetText(boss and "Loot" or "")
    page.lootEmpty:SetShown(#items == 0)
    page.lootEmpty:SetText(boss and boss.builtIn and "No loot known for this one yet."
      or WD.noDB and #d.bosses == 0 and "Nothing known about this one yet."
      or #d.bosses == 0 and (#d.trash > 0 and "Questie's database has no bosses for this one. Look under Trash."
        or "Questie's database doesn't have this one yet. It fills in when Questie adds it.")
      or "No loot of its own in Questie's database.")
  end)
end
-- the Get ready view: the quests in the order they matter, and what's next
local GROUP = { before = "Before you go in", after = "Hand in", inside = "Ready: finish inside", level = "When you're higher", done = "Done", closed = "Not for you any more", skip = "Left out" }
function UI:RefreshPrep(page, d, keep)
  local on = P.Active() == d.name
  local plan = on and P.plan and P.plan.dungeon == d and P.plan or P.Plan(d)
  local rows, last = {}, nil
  for _, s in ipairs(plan.rows) do
    if s.phase ~= last then last = s.phase; rows[#rows + 1] = { head = ("%s  |cffb39e7d%d|r"):format(GROUP[s.phase], plan.n[s.phase]) } end
    rows[#rows + 1] = { s = s, dungeon = d }
  end
  page.quests:Set(rows, keep)
  local side, n = page.prep, plan.n
  local chosen, pick = P.chosen, P.pick
  local old, order = P.next, P.order
  if not on then P.chosen, P.pick, P.next, P.order = nil, nil, nil, nil end
  local t = on and P.next or P.Next(plan)
  if not on then P.chosen, P.pick, P.next, P.order = chosen, pick, old, order end -- (only looking: don't disturb the one being followed)
  side.t = t
  local room = math.max(1, plan.total - n.level)
  side.head:SetText(on and "Tracking" or "Get ready")
  side.sub:SetText(plan.total == 0 and "No quests known for you here." or P.Headline(plan))
  side.bar:SetWidth(math.max(1, side.track:GetWidth() * math.min(1, (n.inside + n.after + n.done) / room)))
  side.nextL:SetShown(t ~= nil); side.pic:SetShown(t ~= nil)
  if t then side.pic:SetTexture(P.ICON[t.kind]) end
  side.step:SetText(t and t.text or ""); side.where:SetText(t and P.Where(t) or "")
  local bits, lines = {}, side.way:Fill(t)
  side.more:ClearAllPoints(); side.more:SetPoint("TOPLEFT", 14, -168 - (lines > 0 and lines * 17 + 6 or 0))
  if lines > 4 then t = t and { sub = nil } end -- (no room for more)
  if t and t.sub then bits[#bits + 1] = t.sub:sub(1, 1):upper() .. t.sub:sub(2) end
  if t and (t.also or 0) > 0 then bits[#bits + 1] = ("%d more to do at the same spot."):format(t.also) end
  if n.level > 0 then bits[#bits + 1] = ("%d quest%s need a higher level."):format(n.level, n.level == 1 and "" or "s") end
  side.more:SetText(table.concat(bits, "\n"))
  side.start.label:SetText(on and "Stop tracking" or "Get ready for this dungeon"); side.start:SetActive(on)
  side.start:SetShown(on or n.before + n.after + n.inside > 0)
  side.map:SetShown(t ~= nil and t.target ~= nil)
end
GL:On("PREP_CHANGED", function() if UI.current == "dungeons" and UI.frame and UI.frame:IsShown() and dstate.open and dstate.view == "quests" then UI:RefreshDungeons(true) end end)
local itemsPending
GL:On("ITEM_LOADED", function()
  if UI.current ~= "dungeons" or itemsPending then return end
  itemsPending = true
  C_Timer.After(0.5, function() itemsPending = false; if UI.current == "dungeons" then UI:RefreshDungeons(true) end end)
end)

-- ------------------------------------------------------------------ Attunements
function UI.BuildAttune(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Attunements and quest chains")
  page.note = text(page, 11, C.muted); page.note:SetPoint("TOPLEFT", 280, -8); page.note:SetWidth(620)
  page.note:SetText("Raid attunements and special quest chains, step by step; Go points the arrow at the next step.")
  page.list = list(page, W, 44, 11, function(r)
    r.name = text(r, 13, C.gold); r.name:SetPoint("TOPLEFT", 10, -6); r.name:SetWidth(330)
    r.bar = UI.Bar and UI.Bar(r, 160, 8) or nil
    if r.bar then r.bar:SetPoint("TOPLEFT", 350, -11) end
    r.count = text(r, 11, C.text); r.count:SetPoint("TOPLEFT", 520, -6); r.count:SetWidth(80)
    r.guild = text(r, 11, C.muted, "RIGHT"); r.guild:SetPoint("TOPRIGHT", -66, -6); r.guild:SetWidth(240)
    r.next = text(r, 11, C.muted); r.next:SetPoint("BOTTOMLEFT", 10, 6); r.next:SetWidth(700)
    r.go = button(r, "Go", 50, 22, function()
      local nx = r.d.next
      -- already on it: where its objective is done (Data\QuestObjectives.lua)
      if not nx.id and not nx.point then GL:Print(("%s: %s"):format(nx.name, nx.objective or nx.pickup or "")); return end
      local inLog = nx.id and C_QuestLog and C_QuestLog.GetLogIndexForQuestID and (C_QuestLog.GetLogIndexForQuestID(nx.id) or 0) > 0
      local loc = GL.QUEST_OBJECTIVE_LOCS and GL.QUEST_OBJECTIVE_LOCS[nx.id]
      if inLog and loc then GL.Collect.GoTo(nx.name, { { map = loc[1], x = loc[2] / 100, y = loc[3] / 100 } }, "Do: " .. nx.name); return end
      if nx.point then GL.Collect.GoTo(nx.pickup or nx.name, { nx.point }, nx.name); return end
      local who, pts = WD.Giver(nx.id)
      GL.Collect.GoTo(who or nx.name, pts, nx.name)
    end)
    r.go:SetPoint("RIGHT", -8, 0); r.go.label:SetWidth(46)
  end, function(r, a)
    r.d = a
    r.name:SetText(a.name)
    if r.bar then r.bar:Set(#a.chain > 0 and a.done / #a.chain or 0) end
    r.count:SetText(("%d / %d"):format(a.done, #a.chain))
    r.next:SetText(a.next and ("Next: %s%s%s"):format(a.next.name, a.next.level and ("  (level %d)"):format(a.next.level) or "",
      a.next.pickup and ("  |cffb39e7dfrom %s|r"):format(a.next.pickup) or "") or ("|cff73e68c%s|r"):format(a.have and "You have the key" or a.special and "Done" or "Attuned"))
    r.go:SetShown(a.next ~= nil)
    local g = WD.GuildOn(a)
    local attuned = 0
    for _, m in ipairs(g) do if m.done >= m.of then attuned = attuned + 1 end end
    r.guild:SetText(#g > 0 and ("Guild: |cff73e68c%d attuned|r, %d on the way"):format(attuned, #g - attuned) or "")
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(a.name, 1, 0.82, 0)
      if a.summary then GameTooltip:AddLine(a.summary, 0.8, 0.8, 0.8, true) end
      for _, s in ipairs(a.chain) do GameTooltip:AddDoubleLine(s.name, (a.have or (s.id and WD.Done(s.id))) and "done" or "", 1, 1, 1, 0.45, 0.9, 0.55) end
      if a.next and a.next.objective then GameTooltip:AddLine(" "); GameTooltip:AddLine("Next: " .. a.next.objective, 1, 1, 1, true) end
      if #g > 0 then
        GameTooltip:AddLine(" "); GameTooltip:AddLine("Your guild (with Gilded Ledger)", 1, 0.82, 0)
        for _, m in ipairs(g) do
          local step = a.chain[m.done + 1]
          GameTooltip:AddDoubleLine(m.name, m.done >= m.of and "attuned" or ("at: " .. (step and step.name or "?")), 1, 1, 1, 0.8, 0.8, 0.8)
        end
      end
      GameTooltip:Show()
    end
  end)
  page.list:SetPoint("TOPLEFT", 0, -34)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOP", 0, -200); page.empty:SetWidth(600); page.empty:SetWordWrap(true)
end
function UI:RefreshAttune()
  local page = self.pages and self.pages.attune
  if not page or not page:IsShown() then return end
  page.empty:SetText("Reading Questie's database...")
  WD.AskAttune()
  if WD.noDB or not GL.GearSources:Available() then
    local rows = WD.Attunements()
    page.list:Set(rows, true); page.empty:SetShown(#rows == 0); page.empty:SetText("Nothing to show.")
    return
  end
  WD.Build(function()
    if not page:IsShown() then return end
    local rows = WD.Attunements()
    page.list:Set(rows, true)
    page.empty:SetShown(#rows == 0)
    page.empty:SetText(WD.noDB and "Install Questie: the attunement quests come from its database." or "No attunement quests found in Questie's database.")
  end)
end

-- ------------------------------------------------------------------ Boats, zeppelins and the tram
function UI.BuildBoats(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Boats, zeppelins and the tram")
  page.note = text(page, 11, C.muted); page.note:SetPoint("TOPLEFT", 290, -8); page.note:SetWidth(620)
  page.note:SetText("Worked out from the server's clock: no need to have seen one. Those leaving from where you are come first.")
  page.list = list(page, W, 32, 15, function(r)
    r.head = text(r, 13, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); r.head:SetPoint("LEFT", 8, -2); r.head:SetWidth(600)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 12, 0); r.name:SetWidth(470)
    r.state = text(r, 12, C.text, "RIGHT"); r.state:SetPoint("RIGHT", -12, 0); r.state:SetWidth(380)
  end, function(r, d)
    r.head:SetShown(d.header ~= nil); r.name:SetShown(not d.header); r.state:SetShown(not d.header)
    if d.header then r.head:SetText(d.header); r.bg:SetAlpha(0.25); r.hi:Hide(); r.tip = nil; return end
    r.bg:SetAlpha(1)
    r.name:SetText(("%s%s%s"):format(d.kind and "|cffb39e7d[Tram]|r " or "", d.here and (d.from .. "  |cffb39e7dto|r  ") or "|cffb39e7dto|r  ", d.to))
    local GLT = GL.Transport
    r.state:SetText(d.state == "dock" and ("|cff73e68cat the dock|r, leaves in |cffffd36a%s|r"):format(GLT.Clock(d.secs))
      or ("arrives in |cffffd36a%s|r"):format(GLT.Clock(d.secs)))
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(d.from .. " to " .. d.to, 1, 0.82, 0)
      GameTooltip:AddLine(("Times can be off by up to %d seconds."):format(d.q or 0), 0.8, 0.8, 0.8)
      GameTooltip:Show()
    end
  end)
  page.list:SetPoint("TOPLEFT", 0, -34)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOP", 0, -200); page.empty:SetWidth(600)
  page:SetScript("OnShow", function(self)
    if self.ticker then self.ticker:Cancel() end
    if C_Timer.NewTicker then self.ticker = C_Timer.NewTicker(1, function() if self:IsShown() then UI:RefreshBoats(true) end end) end
  end)
  page:SetScript("OnHide", function(self) if self.ticker then self.ticker:Cancel(); self.ticker = nil end end)
end
function UI:RefreshBoats(keep)
  local page = self.pages and self.pages.boats
  if not page or not page:IsShown() then return end
  local rows, out, lastHere = GL.Transport.Rows(), {}, nil
  for _, r in ipairs(rows) do
    local group = r.here and "From where you are" or r.from
    if group ~= lastHere then out[#out + 1] = { header = group }; lastHere = group end
    out[#out + 1] = r
  end
  page.list:Set(out, keep)
  page.empty:SetShown(#rows == 0); page.empty:SetText("The game didn't give the server time.")
end

UI.AddPage("dungeons", "Dungeons", "gear", UI.BuildDungeons, function(keep) UI:RefreshDungeons(keep) end)
UI.AddPage("attune", "Attunements", "list", UI.BuildAttune, function() UI:RefreshAttune() end)
UI.AddPage("boats", "Boats", "hunt", UI.BuildBoats, function(keep) UI:RefreshBoats(keep) end)
GL:On("GUILD_ATTUNE_CHANGED", function() if UI.current == "attune" then UI:RefreshAttune() end end)
