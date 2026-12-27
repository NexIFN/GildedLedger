-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The gear wish list, per character (Gear > Wish list, or the star next to an item in the dungeon loot, the BiS lists and
-- the gear finder). When a wished item comes up for a roll the card gets a gold banner and a pulsing frame, the edges of
-- the screen light up and a sound plays. A wished Tier 1 piece also counts when the token for it drops.
-- Nothing here ever takes the mouse except the stars you click.
local _, GL = ...
local W = {}
GL.Wish = W
GL.defaults.wishFlash = true
GL.defaults.wishSound = true

local function store()
  GL.db.wish = GL.db.wish or {}
  return (GL.MyEntry(GL.db.wish, function() return {} end))
end
W.Store = store
function W.Has(id) return id ~= nil and store()[id] ~= nil end
function W.Set(id, on, note)
  id = tonumber(id)
  if not id then return end
  local s = store()
  if on then s[id] = s[id] or { added = time and time() or 0, note = note }; GL.Load(id) else s[id] = nil end
  GL:Fire("WISH_CHANGED")
end
function W.Toggle(id, note) W.Set(id, not W.Has(id), note); return W.Has(id) end
function W.Count() local n = 0; for _ in pairs(store()) do n = n + 1 end return n end

-- ------------------------------------------------------------------ Tier 1 tokens
-- one token per slot for three classes each: { Harbinger, Sentinel, Warden }, boss, raid
W.TOKENS = {
  Head = { { 279033, 279032, 279031 }, "Onyxia", "Onyxia's Lair", "Corrupted Helm" },
  Shoulder = { { 279030, 279029, 279028 }, "Kathris the Haunted", "Hyjal Summit", "Corrupted Pauldrons" },
  Chest = { { 279026, 279025, 279024 }, "The Wild King", "Hyjal Summit", "Corrupted Chestguard" },
  Hands = { { 279036, 279035, 279034 }, "Ravus and Darlissa", "Barrow Deeps", "Corrupted Gloves" },
  Legs = { { 279039, 279038, 279037 }, "Sonya Darkhallow", "Barrow Deeps", "Corrupted Leggings" },
  Feet = { { 279042, 279041, 279040 }, "Tracker Stillwind", "Hyjal Summit", "Corrupted Boots" },
}
local GROUP = { WARRIOR = 1, SHAMAN = 1, WARLOCK = 1, PALADIN = 2, ROGUE = 2, PRIEST = 2, HUNTER = 3, MAGE = 3, DRUID = 3 }
local GROUP_NAME = { "Harbinger", "Sentinel", "Warden" }
local pieces
local function tier()
  if pieces then return pieces end
  pieces = {}
  for _, s in ipairs(GL.ARMORY_SETS or {}) do
    if s.sub == "Forever Tier 1" and s.cls and s.cls[1] then
      local g = GROUP[s.cls[1]]
      for _, it in ipairs(s.i or {}) do
        local t = W.TOKENS[it[3]]
        if g and t then pieces[it[1]] = { token = t[1][g], boss = t[2], raid = t[3], name = t[4] .. " of the " .. GROUP_NAME[g] } end
      end
    end
  end
  return pieces
end
function W.Token(id) return tier()[id] end

-- ------------------------------------------------------------------ is this one I want?
-- the wished item an item stands for: itself, or the Tier 1 piece its token makes. nil once you have it.
function W.Match(id)
  id = tonumber(id)
  if not id or not GL.db then return nil end
  local s = store()
  if s[id] then return GL.Owned(id) == 0 and id or nil end
  if id >= 279024 and id <= 279042 then
    for piece in pairs(s) do
      local t = tier()[piece]
      if t and t.token == id and GL.Owned(piece) == 0 and GL.Owned(id) == 0 then return piece, true end
    end
  end
end

-- ------------------------------------------------------------------ where an item comes from
local drops
local function dropIndex()
  if drops then return drops end
  drops = {}
  local function add(id, dungeon, boss)
    local l = drops[id]
    if not l then l = {}; drops[id] = l end
    l[#l + 1] = { dungeon, boss }
  end
  for dungeon, bosses in pairs(GL.DUNGEON_DROP_CHANCE or {}) do for boss, items in pairs(bosses) do for id in pairs(items) do add(id, dungeon, boss) end end end
  for dungeon, bosses in pairs(GL.DUNGEON_EXTRA_LOOT or {}) do for boss, items in pairs(bosses) do for _, id in ipairs(items) do add(id, dungeon, boss) end end end
  for _, l in pairs(drops) do
    table.sort(l, function(a, b)
      if (a[2] == "Trash") ~= (b[2] == "Trash") then return b[2] == "Trash" end
      if a[1] ~= b[1] then return a[1] < b[1] end
      return a[2] < b[2]
    end)
  end
  return drops
end
local STANDING = { ["4"] = "Friendly", ["5"] = "Honored", ["6"] = "Revered", ["7"] = "Exalted", ["8"] = "Exalted" }
local function zoneName(z) return z ~= "" and z ~= "0" and GL.ItemDB and GL.ItemDB.AreaName and GL.ItemDB.AreaName(z) or nil end
local TEXT = {
  c = function(a, b) return a .. (b ~= "" and b ~= "0" and (" " .. b) or "") .. " craft" end,
  r = function(a, b) return ("%s, Booty Bay%s"):format(a, b ~= "" and (" (" .. b .. " Undermine Reals)") or " (Undermine Reals)") end,
  p = function(a, b) return a .. (STANDING[b] and (", " .. STANDING[b]) or "") .. " reputation" end,
  h = function(a) return a:find("^Rank") and ("PvP: " .. a) or a:find("^PvP") and a or ("PvP: " .. a) end,
  s = function(a) return "Dungeon Set 2 quests" .. (a ~= "" and (": " .. a) or "") end,
  q = function(a) return "Quest: " .. a end,
  v = function(a, b) local z = zoneName(b); return "Sold by " .. a .. (z and (", " .. z) or "") end,
  n = function(a, b) local z = zoneName(b); return "Dropped by " .. a .. (z and (", " .. z) or "") end,
  o = function(a, b) local z = zoneName(b); return "In " .. a .. (z and (", " .. z) or "") end,
  w = function() return "World drop" end,
}
local cache = {}
-- { { text, dungeon, boss, side } }, the best first; empty when nobody knows yet
function W.Sources(id)
  if cache[id] then return cache[id] end
  local out = {}
  local t = W.Token(id)
  if t then out[1] = { text = ("%s, %s (%s)"):format(t.boss, t.raid, t.name), dungeon = t.raid, boss = t.boss, token = t.name, short = ("%s, %s (token)"):format(t.boss, t.raid) } end
  local l = dropIndex()[id]
  if l then
    local byDungeon, order = {}, {}
    for _, d in ipairs(l) do
      if not byDungeon[d[1]] then byDungeon[d[1]] = {}; order[#order + 1] = d[1] end
      table.insert(byDungeon[d[1]], d[2])
    end
    for _, dungeon in ipairs(order) do
      local b = byDungeon[dungeon]
      local who = #b > 2 and "several bosses" or #b == 2 and b[2] ~= "Trash" and (b[1] .. " or " .. b[2]) or b[1] == "Trash" and "trash" or b[1]
      out[#out + 1] = { text = who .. ", " .. dungeon, dungeon = dungeon, boss = b[1] ~= "Trash" and b[1] or nil }
    end
  end
  local raw = GL.BIS_SOURCES and GL.BIS_SOURCES[id]
  if raw then
    for part in (raw:match("^[^;]*;(.*)$") or ""):gmatch("[^;]+") do
      local k, a, b, side = part:match("^(%a)|([^|]*)|([^|]*)|(%a?)$")
      if k and TEXT[k] then out[#out + 1] = { text = TEXT[k](a, b), side = side ~= "" and side or nil } end
    end
  end
  cache[id] = out
  return out
end
function W.Name(id)
  local n = GL.ItemInfo(id)
  if n then return n end
  local raw = GL.BIS_SOURCES and GL.BIS_SOURCES[id]
  n = raw and raw:match("^([^;]+)")
  return n or GL.ItemName(id)
end
-- "A" or "H" when every way to get it is the other side's; nil when you can get it (or nobody knows)
function W.OtherSide(id)
  local mine = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A"
  local src = W.Sources(id)
  if #src == 0 then return nil end
  for _, s in ipairs(src) do if not s.side or s.side == mine then return nil end end
  return src[1].side
end
function W.SourceText(id)
  local mine = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A"
  local first
  for _, s in ipairs(W.Sources(id)) do
    if not s.side or s.side == mine then return s.text, s end
    first = first or s
  end
  if first then return first.text .. (first.side == "A" and " (Alliance only)" or " (Horde only)"), first end
  return "Source not known yet", nil
end

-- the list for the page: by dungeon, the one with most of your wishes first; everything else after
function W.ByDungeon()
  local groups, order = {}, {}
  for id, e in pairs(store()) do
    local text, s = W.SourceText(id)
    local key = s and s.dungeon or "Elsewhere"
    if not groups[key] then groups[key] = { name = key, items = {}, open = 0 }; order[#order + 1] = groups[key] end
    local got = GL.Owned(id) > 0
    if not got then groups[key].open = groups[key].open + 1 end
    table.insert(groups[key].items, { id = id, e = e, text = text, boss = s and s.boss, got = got })
  end
  for _, g in ipairs(order) do
    table.sort(g.items, function(a, b) if a.got ~= b.got then return b.got end; if (a.boss or "") ~= (b.boss or "") then return (a.boss or "") < (b.boss or "") end return W.Name(a.id) < W.Name(b.id) end)
  end
  table.sort(order, function(a, b)
    if (a.name == "Elsewhere") ~= (b.name == "Elsewhere") then return b.name == "Elsewhere" end
    if a.open ~= b.open then return a.open > b.open end
    return a.name < b.name
  end)
  return order
end

-- ------------------------------------------------------------------ the alert
local flash
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
W.STAR = STAR
-- gold light round the edges of the screen, three beats (it can't be clicked: the mouse goes straight through)
function W.Flash()
  if GL.settings.wishFlash == false then return end
  if not flash then
    flash = CreateFrame("Frame", nil, UIParent); flash:SetAllPoints(UIParent); flash:SetFrameStrata("FULLSCREEN"); flash:EnableMouse(false)
    flash.t = flash:CreateTexture(nil, "BACKGROUND"); flash.t:SetAllPoints(); flash.t:SetTexture("Interface\\FullScreenTextures\\LowHealth")
    flash.t:SetBlendMode("ADD"); flash.t:SetVertexColor(1, 0.78, 0.2)
    flash:SetScript("OnUpdate", function(self, dt)
      self.at = self.at + dt
      if self.at >= 3 then self:Hide(); return end
      self:SetAlpha(math.abs(math.sin(self.at * math.pi)))
    end)
    W.flash = flash
  end
  flash.at = 0; flash:SetAlpha(0); flash:Show()
end
function W.Sound()
  if GL.settings.wishSound == false or not PlaySound then return end
  pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master")
end

-- a pulsing gold frame round something: four thick bars and a soft one outside them
local function bars(parent, out, size, alpha)
  local list = {}
  for i = 1, 4 do
    local t = parent:CreateTexture(nil, "OVERLAY"); t:SetColorTexture(1, 0.8, 0.2, alpha)
    if i == 1 then t:SetPoint("BOTTOMLEFT", parent, "TOPLEFT", -out, out - size); t:SetPoint("BOTTOMRIGHT", parent, "TOPRIGHT", out, out - size); t:SetHeight(size)
    elseif i == 2 then t:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", -out, size - out); t:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", out, size - out); t:SetHeight(size)
    elseif i == 3 then t:SetPoint("TOPRIGHT", parent, "TOPLEFT", size - out, out); t:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", size - out, -out); t:SetWidth(size)
    else t:SetPoint("TOPLEFT", parent, "TOPRIGHT", out - size, out); t:SetPoint("BOTTOMLEFT", parent, "BOTTOMRIGHT", out - size, -out); t:SetWidth(size) end
    list[i] = t
  end
  return list
end
W.LEAD = 42 -- the room the banner takes above a card
-- the look of a wished item on a roll card (or the stand-alone banner); wish = nil takes it off again
function W.Dress(c, wish, words)
  local f = c.wishFrame
  if not wish then
    c.lead = nil
    if f then f:Hide() end
    return
  end
  if not f then
    f = CreateFrame("Frame", nil, c); f:SetAllPoints(c); f:EnableMouse(false); f:SetFrameLevel(c:GetFrameLevel() + 8)
    c.wishFrame = f
    f.edge = bars(f, 4, 4, 1); f.soft = bars(f, 9, 5, 0.4)
    f.ribbon = CreateFrame("Frame", nil, f); f.ribbon:SetPoint("BOTTOMLEFT", f, "TOPLEFT", -9, 4); f.ribbon:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 9, 4); f.ribbon:SetHeight(32)
    f.ribbon:EnableMouse(false)
    f.back = f.ribbon:CreateTexture(nil, "BACKGROUND"); f.back:SetAllPoints(); f.back:SetColorTexture(1, 0.78, 0.16, 1)
    f.words = GL.UI.kit.text(f.ribbon, 18, { 0.12, 0.06, 0.02, 1 }, "CENTER"); f.words:SetPoint("CENTER", 0, 0); f.words:SetShadowOffset(0, 0)
    for i, side in ipairs({ "LEFT", "RIGHT" }) do
      local s = f.ribbon:CreateTexture(nil, "ARTWORK"); s:SetTexture(STAR); s:SetSize(26, 26); s:SetPoint(side, i == 1 and 14 or -14, 0)
    end
    f:SetScript("OnUpdate", function(self, dt)
      self.at = (self.at or 0) + dt
      local p = self.calm and 1 or 0.35 + 0.65 * math.abs(math.sin(self.at * 3.2))
      for _, t in ipairs(self.edge) do t:SetAlpha(p) end
      for _, t in ipairs(self.soft) do t:SetAlpha(self.calm and 0 or p) end
      self.back:SetAlpha(self.calm and 1 or 0.75 + 0.25 * p)
    end)
  end
  f.calm, f.at = nil, 0
  f.words:SetText(words or "ON YOUR WISH LIST!")
  c.lead = W.LEAD
  f:Show()
end

-- with the game's own roll window: a banner of its own near the top, for as long as the roll lasts (20 seconds at most)
local banner
function W.Banner(id, link, seconds)
  if not banner then
    local kit = GL.UI.kit
    banner = kit.box(UIParent, 420, 62, "window"); banner:SetFrameStrata("HIGH"); banner:EnableMouse(false)
    banner:SetPoint("TOP", UIParent, "TOP", 0, -190)
    banner.icon = kit.icon(banner, 40); banner.icon:SetPoint("LEFT", 14, 0)
    banner.name = kit.text(banner, 16, kit.C.text); banner.name:SetPoint("LEFT", 66, 8); banner.name:SetWidth(340)
    banner.sub = kit.text(banner, 11, kit.C.muted); banner.sub:SetPoint("LEFT", 66, -12); banner.sub:SetWidth(340)
    banner:SetScript("OnUpdate", function(self, dt) self.left = self.left - dt; if self.left <= 0 then self:Hide() end end)
    W.banner = banner
  end
  banner.icon:SetTexture(GL.ItemIcon(id))
  banner.name:SetText(link or W.Name(id)); banner.sub:SetText("It's up for a roll now.")
  banner.left = math.min(20, seconds or 20)
  W.Dress(banner, id)
  banner:Show()
end
function W.Alert(what)
  W.Flash(); W.Sound()
  GL:Print(("|cffffd36aWish list:|r %s is up for a roll!"):format(what or "something you want"))
end

GL.MarketInfo.extraLines[#GL.MarketInfo.extraLines + 1] = function(id, _, lines)
  if not id or not GL.db then return end
  if W.Has(id) then lines[#lines + 1] = { "Wish list", GL.Owned(id) > 0 and "|cff73e68cgot it|r" or "|cffffd36ayou want this|r" }; return end
  local piece, token = W.Match(id)
  if token then lines[#lines + 1] = { "Wish list", "|cffffd36amakes " .. W.Name(piece) .. "|r" } end
end

-- /gl wish: the page; /gl wish [item link or number]: on or off the list
function W.Slash(arg)
  local id = arg and tonumber(arg:match("item:(%d+)") or arg:match("^%s*(%d+)%s*$"))
  if id then
    local on = W.Toggle(id)
    GL:Print(("%s %s your wish list."):format(W.Name(id) or ("Item " .. id), on and "is on" or "is off"))
  elseif arg and arg:match("test") then W.Test()
  else GL.UI:Show("wishlist") end
end
-- a pretend roll on something you want
function W.Test()
  local id
  for x in pairs(store()) do if GL.Owned(x) == 0 then id = x; break end end
  GL.LootRoll.Test(id or 12590, true)
end
