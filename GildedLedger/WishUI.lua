-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gear > BiS lists: the best item for every slot, before the raids or with Tier 1, for every class and spec, each with
-- where it comes from and the next best ones; a star puts an item on your wish list.
-- Gear > Wish list: what you want, by the dungeon it drops in (Wish.lua has the list and the roll alert).
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, W, Bis = GL.UI, GL.Wish, GL.Bis
local kit = UI.kit
local C, text, icon, button, list = kit.C, kit.text, kit.icon, kit.button, kit.list

local function colored(id)
  local q = select(3, GL.ItemInfo(id))
  local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 4]
  return (c and c.hex or "|cffffffff") .. (W.Name(id) or "?") .. "|r"
end

-- a star that puts an item on the wish list; get() gives the item, after() runs once it changed
function UI.WishStar(parent, size, get, after)
  local b = CreateFrame("Button", nil, parent); b:SetSize(size, size)
  b.t = b:CreateTexture(nil, "ARTWORK"); b.t:SetAllPoints(); b.t:SetTexture(W.STAR)
  function b:Paint()
    local id = get()
    self:SetShown(id ~= nil)
    local on = W.Has(id)
    self.t:SetDesaturated(not on); self.t:SetAlpha(on and 1 or 0.35)
  end
  b:SetScript("OnClick", function(self)
    local id, note = get()
    if not id then return end
    W.Toggle(id, note); self:Paint()
    if after then after() end
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(W.Has(get()) and "On your wish list" or "Add to my wish list", 1, 0.82, 0)
    GameTooltip:AddLine("You get a big gold alert when it comes up for a roll.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

local function short(id) local s, src = W.SourceText(id); return src and src.short or s end
local function rowClick(self)
  local id = self.d and self.d.id
  if not id then return end
  local link = select(2, GL.ItemInfo(id))
  if IsShiftKeyDown() and link then GL.InsertLink(link)
  elseif IsControlKeyDown() and link and DressUpItemLink then DressUpItemLink(link) end
end
local function tip(self, id, last)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(id); GameTooltip:AddLine(" ")
  local src = W.Sources(id)
  if #src == 0 then GameTooltip:AddLine("Nobody has written down where this comes from yet.", 0.7, 0.7, 0.7, true) end
  for i = 1, math.min(#src, 6) do
    local s = src[i]
    GameTooltip:AddLine(s.text .. (s.side == "A" and "  (Alliance)" or s.side == "H" and "  (Horde)" or ""), 1, 1, 1, true)
  end
  GameTooltip:AddLine(last or "Shift-click: link.  Ctrl-click: try it on.", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

-- ------------------------------------------------------------------ BiS lists
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local SLOTS = { { "head", "Head" }, { "neck", "Neck" }, { "shoulder", "Shoulders" }, { "back", "Back" }, { "chest", "Chest" }, { "wrist", "Wrists" },
  { "hands", "Hands" }, { "waist", "Waist" }, { "legs", "Legs" }, { "feet", "Feet" }, { "finger1", "Ring 1" }, { "finger2", "Ring 2" },
  { "trinket1", "Trinket 1" }, { "trinket2", "Trinket 2" }, { "weapon", "Weapon" }, { "offhand", "Off hand" }, { "ranged", "Ranged" } }
local st = { list = "preraid" }
UI.bisState = st
local function className(c) return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c] or (c:sub(1, 1) .. c:sub(2):lower()) end
local function specs(class)
  local out = {}
  for s in pairs(GL.BIS_LISTS and GL.BIS_LISTS[class] or {}) do out[#out + 1] = s end
  table.sort(out)
  return out
end
-- the class and spec to open on: yours
local function defaults()
  if st.class then return end
  st.class = GL.Gear.PlayerClass()
  local role = GL.Upgrades and GL.Upgrades.Role()
  local mine = role and Bis.ListSpec(role[1])
  local lists = GL.BIS_LISTS and GL.BIS_LISTS[st.class] or {}
  st.spec = lists[mine or ""] and mine or specs(st.class)[1]
end
-- a slot's items, best first; the ones only the other side can get go last
function Bis.Slot(class, spec, which, slot)
  local s = GL.BIS_LISTS and GL.BIS_LISTS[class] and GL.BIS_LISTS[class][spec]
  local ids = s and s[which] and s[which][slot]
  if not ids then return nil end
  local out, later, seen = {}, {}, {}
  for pass = 1, 2 do
    for _, id in ipairs(ids) do
      if (pass == 1) == (id < 0) then
        id = math.abs(id)
        if not seen[id] then seen[id] = true; table.insert(W.OtherSide(id) and later or out, id) end
      end
    end
  end
  for _, id in ipairs(later) do out[#out + 1] = id end
  return out
end

function UI.BuildBisLists(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("BiS lists"); page.title:SetWidth(100)
  page.lists = {}
  for i, l in ipairs({ { "preraid", "Pre-raid" }, { "t1", "Tier 1" } }) do
    local b = button(page, l[2], 100, 26, function() st.list = l[1]; UI:RefreshBisLists() end)
    b:SetPoint("TOPLEFT", 104 + (i - 1) * 106, 0); b.key = l[1]; page.lists[i] = b
  end
  page.sum = text(page, 12, C.muted, "RIGHT"); page.sum:SetPoint("TOPRIGHT", 0, -7); page.sum:SetWidth(560)
  page.classes = {}
  for i, c in ipairs(CLASSES) do
    local b = button(page, className(c), 96, 24, function() st.class, st.spec, st.slot = c, specs(c)[1], nil; UI:RefreshBisLists() end)
    b:SetPoint("TOPLEFT", (i - 1) * 101.5, -34); b.key = c; page.classes[i] = b
  end
  page.specs = {}
  for i = 1, 5 do
    local b = button(page, "", 130, 24, function(self) st.spec, st.slot = page.specs[i].key, nil; UI:RefreshBisLists() end)
    b:SetPoint("TOPLEFT", (i - 1) * 136, -64); page.specs[i] = b
  end
  local LW = 616
  page.list = list(page, LW, 25, 17, function(r)
    r.slot = text(r, 11, C.muted); r.slot:SetPoint("LEFT", 8, 0); r.slot:SetWidth(66)
    r.icon = icon(r, 19); r.icon:SetPoint("LEFT", 76, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 102, 0); r.name:SetWidth(214)
    r.src = text(r, 10, C.muted); r.src:SetPoint("LEFT", 320, 0); r.src:SetWidth(254)
    r.star = UI.WishStar(r, 18, function() return r.d and r.d.id, r.d and r.d.note end, function() UI:RefreshBisLists() end)
    r.star:SetPoint("RIGHT", -8, 0)
    r:SetScript("OnClick", function(self)
      if IsShiftKeyDown() or IsControlKeyDown() then rowClick(self); return end
      st.slot = self.d.slot; UI:RefreshBisLists()
    end)
  end, function(r, d)
    r.d = d
    r.slot:SetText(d.label); r.slot:SetTextColor(unpack(st.slot == d.slot and C.gold or C.muted))
    r.icon:SetShown(d.id ~= nil)
    if d.id then
      GL.Load(d.id)
      r.icon:SetTexture(GL.ItemIcon(d.id))
      r.name:SetText((d.have and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t " or "") .. colored(d.id))
      r.src:SetText(d.have and "|cff73e68cyou have it|r" or short(d.id))
      r.tip = function(self) tip(self, d.id, "Click: the next best ones.  Shift-click: link.  Ctrl-click: try it on.") end
    else r.name:SetText("|cff8a7a62none: the weapon takes both hands|r"); r.src:SetText(""); r.tip = nil end
    r.star:Paint()
  end)
  page.list:SetPoint("TOPLEFT", 0, -96)
  local X, RW = LW + 12, 908 - LW - 12
  page.altHead = text(page, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.altHead:SetPoint("TOPLEFT", X, -68); page.altHead:SetWidth(RW)
  page.alts = list(page, RW, 38, 11, function(r)
    r.rank = text(r, 11, C.gold, "CENTER"); r.rank:SetPoint("LEFT", 2, 0); r.rank:SetWidth(22)
    r.icon = icon(r, 22); r.icon:SetPoint("LEFT", 26, 0)
    r.name = text(r, 11); r.name:SetPoint("TOPLEFT", 56, -5); r.name:SetWidth(RW - 96)
    r.src = text(r, 9, C.muted); r.src:SetPoint("BOTTOMLEFT", 56, 6); r.src:SetWidth(RW - 96)
    r.star = UI.WishStar(r, 18, function() return r.d and r.d.id, r.d and r.d.note end, function() UI:RefreshBisLists() end)
    r.star:SetPoint("RIGHT", -8, 0)
    r:SetScript("OnClick", rowClick)
  end, function(r, d)
    r.d = d
    GL.Load(d.id)
    r.rank:SetText(d.rank == 1 and "BiS" or "#" .. d.rank)
    r.icon:SetTexture(GL.ItemIcon(d.id)); r.name:SetText(colored(d.id))
    r.src:SetText(d.have and "|cff73e68cyou have it|r" or short(d.id))
    r.tip = function(self) tip(self, d.id) end
    r.star:Paint()
  end)
  page.alts:SetPoint("TOPLEFT", X, -96)
  page.addAll = button(page, "Wish for everything I'm missing", 250, 26, function()
    local n = 0
    for _, d in ipairs(page.list.data) do if d.id and not d.have and not W.Has(d.id) then W.Set(d.id, true, d.note); n = n + 1 end end
    GL:Print(("%d item%s added to your wish list."):format(n, n == 1 and "" or "s"))
    UI:RefreshBisLists()
  end)
  page.addAll:SetPoint("TOPLEFT", 0, -526)
  page.foot = text(page, 10, C.muted); page.foot:SetPoint("TOPLEFT", 262, -526); page.foot:SetWidth(646); page.foot:SetWordWrap(true)
  page.foot:SetText("The lists are wowtbc.gg's for WoW Forever, at level 60. They rank by average value: your talents, race and hit rating can change an order. Click a slot for its next best items, the star to put one on your wish list.")
end

function UI:RefreshBisLists()
  local page = self.pages and self.pages.bislists
  if not page or not page:IsShown() then return end
  defaults()
  for _, b in ipairs(page.lists) do b:SetActive(b.key == st.list) end
  for _, b in ipairs(page.classes) do b:SetActive(b.key == st.class) end
  local sp = specs(st.class)
  for i, b in ipairs(page.specs) do b.key = sp[i]; b:SetShown(sp[i] ~= nil); if sp[i] then b.label:SetText(sp[i]); b:SetActive(sp[i] == st.spec) end end
  local mine = st.class == GL.Gear.PlayerClass()
  local note = st.spec .. " " .. (Bis.LIST[st.list] or st.list)
  local rows, have, all = {}, 0, 0
  for _, s in ipairs(SLOTS) do
    local ids = Bis.Slot(st.class, st.spec, st.list, s[1])
    if ids or s[1] == "offhand" then
      local id = ids and ids[1]
      local got = mine and id and GL.Owned(id) > 0 or false
      if id then all = all + 1; if got then have = have + 1 end end
      rows[#rows + 1] = { slot = s[1], label = s[2], id = id, ids = ids, have = got, note = note }
    end
  end
  if not st.slot then st.slot = "head" end
  page.list:Set(rows, true)
  local alts = {}
  for _, r in ipairs(rows) do
    if r.slot == st.slot then
      page.altHead:SetText(r.label .. ", best first")
      for i, id in ipairs(r.ids or {}) do alts[i] = { id = id, rank = i, have = mine and GL.Owned(id) > 0, note = note } end
    end
  end
  local key = st.class .. st.spec .. st.list .. st.slot
  page.alts:Set(alts, page.altKey == key); page.altKey = key
  page.sum:SetText(mine and ("You have |cffe6c98c%d of %d|r pieces of this list"):format(have, all) or ("%s %s, %s"):format(st.spec, className(st.class), Bis.LIST[st.list]))
  page.addAll:SetShown(mine and have < all)
end

-- ------------------------------------------------------------------ Wish list
local function dungeonArea(name)
  for area, d in pairs(GL.World and GL.World.index and GL.World.index.dungeons or {}) do
    if d.name == name or (GL.World.Info and select(2, GL.World.Info(d.name)) == name) then return area, d end
  end
end
local function openDungeon(name, boss)
  UI:Show("dungeons")
  local area, d = dungeonArea(name)
  if not area then return end
  local id
  for _, b in ipairs(d.bosses or {}) do if b.name == boss then id = b.id end end
  UI.ShowDungeon(area, id)
end
function UI.BuildWishList(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Wish list"); page.title:SetWidth(110)
  page.sum = text(page, 12, C.muted); page.sum:SetPoint("TOPLEFT", 112, -8); page.sum:SetWidth(400)
  page.test = button(page, "Show me the alert", 140, 26, function() W.Test() end); page.test:SetPoint("TOPRIGHT", 0, 0)
  page.sound = button(page, "", 100, 26, function() GL.settings.wishSound = GL.settings.wishSound == false; UI:RefreshWishList() end); page.sound:SetPoint("TOPRIGHT", -146, 0)
  page.flash = button(page, "", 130, 26, function() GL.settings.wishFlash = GL.settings.wishFlash == false; UI:RefreshWishList() end); page.flash:SetPoint("TOPRIGHT", -252, 0)
  page.list = list(page, 908, 34, 13, function(r)
    r.head = text(r, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); r.head:SetPoint("LEFT", 10, 0); r.head:SetWidth(560)
    r.n = text(r, 12, C.text, "RIGHT"); r.n:SetPoint("RIGHT", -12, 0); r.n:SetWidth(280)
    r.icon = icon(r, 24); r.icon:SetPoint("LEFT", 14, 0)
    r.name = text(r, 13); r.name:SetPoint("LEFT", 46, 0); r.name:SetWidth(320)
    r.src = text(r, 11, C.muted); r.src:SetPoint("LEFT", 372, 0); r.src:SetWidth(360)
    r.note = text(r, 11, C.muted, "RIGHT"); r.note:SetPoint("RIGHT", -40, 0); r.note:SetWidth(140)
    r.star = UI.WishStar(r, 20, function() return r.d and r.d.id end); r.star:SetPoint("RIGHT", -12, 0)
    r:SetScript("OnClick", function(self)
      local d = self.d
      if IsShiftKeyDown() or IsControlKeyDown() then rowClick(self); return end
      if d.dungeon and d.dungeon ~= "Elsewhere" then openDungeon(d.dungeon, d.boss) end
    end)
  end, function(r, d)
    r.d = d
    local head = d.id == nil
    r.head:SetShown(head); r.n:SetShown(head)
    for _, w in ipairs({ r.icon, r.icon.ring, r.name, r.src, r.note }) do if w then w:SetShown(not head) end end
    r.star:Paint()
    r.bg:SetAlpha(head and 0.3 or 1)
    if head then
      r.head:SetText(d.dungeon); r.n:SetText(d.open > 0 and ("%d to get"):format(d.open) or "|cff73e68call done|r"); r.tip = nil
      return
    end
    GL.Load(d.id)
    r.icon:SetTexture(GL.ItemIcon(d.id)); r.name:SetText(colored(d.id))
    r.src:SetText(d.text); r.note:SetText(d.got and "|cff73e68cgot it|r" or d.note or "")
    r.tip = function(self) tip(self, d.id, (d.dungeon ~= "Elsewhere" and "Click: its boss.  " or "") .. "Shift-click: link.  Ctrl-click: try it on.") end
  end)
  page.list:SetPoint("TOPLEFT", 0, -36)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", 150, -170); page.empty:SetWidth(600); page.empty:SetWordWrap(true)
  page.empty:SetText("Nothing on it yet.\n\nClick the star next to an item: in a dungeon's loot, on the BiS lists, or in the gear finder. When one of them comes up for Need or Greed, the roll gets a gold banner, the edges of your screen light up and a sound plays.")
  page.goD = button(page, "Dungeon loot", 130, 26, function() UI:Show("dungeons") end); page.goD:SetPoint("TOPLEFT", 312, -270)
  page.goB = button(page, "BiS lists", 130, 26, function() UI:Show("bislists") end); page.goB:SetPoint("TOPLEFT", 452, -270)
  page.foot = text(page, 11, C.muted); page.foot:SetPoint("TOPLEFT", 0, -486); page.foot:SetWidth(900); page.foot:SetWordWrap(true)
  page.foot:SetText("A wished Tier 1 piece also lights up when its token drops. Once you have an item it stops alerting; click its star to take it off.")
end
function UI:RefreshWishList()
  local page = self.pages and self.pages.wishlist
  if not page or not page:IsShown() then return end
  page.sound.label:SetText("Sound: " .. (GL.settings.wishSound ~= false and "on" or "off")); page.sound:SetActive(GL.settings.wishSound ~= false)
  page.flash.label:SetText("Screen glow: " .. (GL.settings.wishFlash ~= false and "on" or "off")); page.flash:SetActive(GL.settings.wishFlash ~= false)
  local rows, open, n = {}, 0, 0
  for _, g in ipairs(W.ByDungeon()) do
    rows[#rows + 1] = { dungeon = g.name, open = g.open }
    for _, it in ipairs(g.items) do
      n = n + 1; if not it.got then open = open + 1 end
      rows[#rows + 1] = { id = it.id, dungeon = g.name, boss = it.boss, text = it.text, got = it.got, note = it.e.note }
    end
  end
  page.list:Set(rows, true)
  page.empty:SetShown(n == 0); page.goD:SetShown(n == 0); page.goB:SetShown(n == 0); page.foot:SetShown(n > 0)
  page.sum:SetText(n > 0 and ("%d item%s, %d still to get"):format(n, n == 1 and "" or "s", open) or "")
end

UI.AddPage("bislists", "BiS lists", "gear", UI.BuildBisLists, function() UI:RefreshBisLists() end)
UI.AddPage("wishlist", "Wish list", "gear", UI.BuildWishList, function() UI:RefreshWishList() end)
local function soon() UI:RefreshBisLists(); UI:RefreshWishList() end
GL:On("WISH_CHANGED", function()
  soon()
  local d = UI.pages and UI.pages.dungeons
  if d and d.loot and d:IsShown() then d.loot:Render() end
end)
-- names and pictures arriving from the game: redraw at most once a second
local waiting
GL:On("ITEM_LOADED", function()
  if waiting or not (UI.frame and UI.frame:IsShown()) or (UI.current ~= "bislists" and UI.current ~= "wishlist") then return end
  waiting = true
  C_Timer.After(1, function() waiting = nil; soon() end)
end)
GL:On("BAG_UPDATE_DELAYED", function() if UI.frame and UI.frame:IsShown() and (UI.current == "bislists" or UI.current == "wishlist") then soon() end end)
