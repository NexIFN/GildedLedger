-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gear hunts: items you chose to go after. Each keeps the way you picked to get it; the one you follow drives
-- the arrow. When the item lands in your bags (or on you), a toast celebrates and the hunt moves to Completed.
local _, GL = ...
local Hunts = {}
GL.Hunts = Hunts

function Hunts:Data()
  GL.db.hunts = GL.db.hunts or {}
  return (GL.MyEntry(GL.db.hunts, function() return { active = {}, done = {}, removed = {} } end))
end

-- sources are saved without big tables (recipes are found again by spell)
local function pack(s)
  local c = {}
  for k, v in pairs(s) do
    if k == "recipe" then c.spell = v.spell
    elseif k == "entry" then -- auction entries are looked up again
    elseif k == "npcs" then c.npcs = { unpack(v, 1, math.min(#v, 15)) }
    elseif type(v) ~= "table" and type(v) ~= "function" then c[k] = v end
  end
  return c
end
local function unpackSource(c)
  if c.kind == "Crafted" and c.spell and not c.recipe then
    for _, r in ipairs(GL.Profit:All()) do if r.spell == c.spell then c.recipe = r; break end end
  end
  if c.kind == "Auction" then
    local e = GL.Lowest(c.id or 0)
    if e then c.price = e.min end
  end
  return c
end

function Hunts:Find(id, where)
  local d = self:Data()
  for _, list in ipairs(where and { d[where] } or { d.active, d.done, d.removed }) do
    for i, h in ipairs(list) do if h.id == id then return h, list, i end end
  end
end

function Hunts:IsHunted(id) return self:Find(id, "active") ~= nil end

-- item: a ranked item (id, link, name, sources); way: which of its sources to follow
function Hunts:Add(item, slot, way)
  local d = self:Data()
  local old, list, i = self:Find(item.id)
  if old then table.remove(list, i) end
  local sources = {}
  for _, s in ipairs(item.sources or {}) do local c = pack(s); c.id = item.id; sources[#sources + 1] = c end
  local h = { id = item.id, link = item.link, name = item.name, quality = item.quality, slot = slot, sources = sources, minLevel = item.minLevel,
              way = math.max(1, math.min(way or 1, #sources)), added = time() }
  table.insert(d.active, 1, h)
  d.follow = h.id
  self:Changed(true)
  GL:Print(("Hunting %s. %s Best in Slot > Hunting lists your hunts."):format(item.link or item.name,
    GL.settings.arrow ~= false and "The arrow shows the way." or ""))
  return h
end

function Hunts:Remove(id)
  local d = self:Data()
  local h, list, i = self:Find(id, "active")
  if not h then return end
  table.remove(list, i)
  table.insert(d.removed, 1, h)
  while #d.removed > 30 do table.remove(d.removed) end
  if d.follow == id then d.follow = d.active[1] and d.active[1].id or nil end
  self:Changed(true)
end

function Hunts:Restore(id)
  local d = self:Data()
  local h, list, i = self:Find(id)
  if not h or list == d.active then return end
  table.remove(list, i)
  h.finished = nil
  table.insert(d.active, 1, h)
  self:Changed(true)
end

function Hunts:Follow(id)
  local d = self:Data()
  d.follow = id
  GL.db.arrowFollow = "hunt"
  if GL.settings.arrow == false then GL.settings.arrow = true end
  self:Changed(true)
end

function Hunts:Way(h, n)
  h.way = ((n - 1) % #h.sources) + 1
  self:Changed(true)
end

function Hunts:Source(h) return h and h.sources[h.way] and unpackSource(h.sources[h.way]) end

-- a hunt as an item for the Best in Slot list and detail view
function Hunts:Item(h)
  local sources = {}
  for i, s in ipairs(h.sources) do sources[i] = unpackSource(s) end
  return { id = h.id, name = h.name or GL.ItemName(h.id), link = h.link, quality = h.quality or 1, minLevel = h.minLevel or 0,
           score = 0, sources = sources, hunt = h }
end

function Hunts:Followed()
  local d = self:Data()
  if not d.follow then return nil end
  return (self:Find(d.follow, "active"))
end

-- the step to do now for a hunt
function Hunts:Now(h)
  local text, step, steps = GL.Guide:Now(h, self:Source(h))
  return text, step, steps
end

-- ---------------------------------------------------------------- owning it
local function owned(id)
  if IsEquippedItem then if IsEquippedItem(id) then return true end
  elseif GetInventoryItemID then
    for slot = 1, 19 do if GetInventoryItemID("player", slot) == id then return true end end
  end
  local count = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id, true)) or (GetItemCount and GetItemCount(id, true)) or 0
  return count > 0
end

function Hunts:Check()
  if not GL.db then return end
  local d = self:Data()
  for i = #d.active, 1, -1 do
    local h = d.active[i]
    if owned(h.id) then
      table.remove(d.active, i)
      h.finished = time()
      table.insert(d.done, 1, h)
      while #d.done > 50 do table.remove(d.done) end
      if d.follow == h.id then d.follow = d.active[1] and d.active[1].id or nil end
      self:Toast(h)
    end
  end
end

function Hunts:Toast(h)
  local t = self.toast
  if not t then
    local kit = GL.UI.kit
    t = kit.box(UIParent, 360, 70, "window")
    t:SetPoint("TOP", 0, -150); t:SetFrameStrata("DIALOG")
    t.icon = kit.icon(t, 40); t.icon:SetPoint("LEFT", 14, 0)
    GL.UI.ItemHover(t, t.icon, function() return t.id, t.link end)
    t.title = kit.text(t, 16, kit.C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); t.title:SetPoint("TOPLEFT", 64, -12); t.title:SetText("Hunt complete!")
    t.name = kit.text(t, 13); t.name:SetPoint("TOPLEFT", 64, -36); t.name:SetWidth(200)
    t.equip = kit.button(t, "Equip", 64, 26, function()
      if InCombatLockdown and InCombatLockdown() then GL:Print("Equip it after combat."); return end
      local fn = (C_Item and C_Item.EquipItemByName) or EquipItemByName
      if fn and t.id then fn(t.id) end
      t:Hide()
    end)
    t.equip:SetPoint("RIGHT", -12, 0)
    t:EnableMouse(true)
    t:SetScript("OnMouseUp", function() t:Hide() end)
    self.toast = t
  end
  t.id, t.link = h.id, h.link
  t.icon:SetTexture(GL.ItemIcon(h.id))
  t.name:SetText(h.link or h.name)
  t:Show()
  if GL.Art and GL.Art.sound then GL.Art.sound("done") end
  if PlaySound and SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST then pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST) end
  GL:Print(("Hunt complete: %s."):format(h.link or h.name))
  local shown = t
  C_Timer.After(10, function() if shown.id == h.id then shown:Hide() end end)
end

-- ---------------------------------------------------------------- keeping everything current
function Hunts:Changed(now)
  local function go()
    self.pendingChange = nil
    self:Check()
    GL:Fire("HUNTS_CHANGED")
  end
  if now then go(); return end
  if self.pendingChange then return end
  self.pendingChange = true
  C_Timer.After(0.5, go)
end

for _, event in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "QUEST_REMOVED", "UNIT_QUEST_LOG_CHANGED",
                         "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP" }) do
  GL:On(event, function() if GL.db then Hunts:Changed() end end)
end
GL:On("GEAR_SOURCES_READY", function() Hunts:Changed() end)

-- tooltips: say when an item is on your hunt list
GL:On("READY", function()
  local M = GL.MarketInfo
  if not (M and M.extraLines) then return end
  table.insert(M.extraLines, function(id, _, lines)
    local h = Hunts:Find(id, "active")
    if h then lines[#lines + 1] = { "Gear hunt", (Hunts:Now(h)) } end
    local rank = GL.UI and GL.UI.GearRankOf and GL.UI.GearRankOf(id)
    if rank then lines[#lines + 1] = { "Best in slot", rank } end
  end)
end)
