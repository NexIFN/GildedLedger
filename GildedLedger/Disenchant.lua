-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Disenchant values: what a green, blue or purple piece of gear breaks down into, priced from the auction house.
-- Results go by ITEM level (not the level needed to wear it), following foreverdb.net's Forever tables, which use
-- Classic data. On Forever any Enchanting skill can disenchant any item. One disenchant is random, so every value
-- is the average of many: chance x average count x material price.
local _, GL = ...
local DE = { cache = {}, dirty = true }
GL.Disenchant = DE

local MATS = {
  [10940] = "Strange Dust", [11083] = "Soul Dust", [11137] = "Vision Dust", [11176] = "Dream Dust", [16204] = "Illusion Dust",
  [10938] = "Lesser Magic Essence", [10939] = "Greater Magic Essence", [10998] = "Lesser Astral Essence",
  [11082] = "Greater Astral Essence", [11134] = "Lesser Mystic Essence", [11135] = "Greater Mystic Essence",
  [11174] = "Lesser Nether Essence", [11175] = "Greater Nether Essence", [16202] = "Lesser Eternal Essence",
  [16203] = "Greater Eternal Essence",
  [10978] = "Small Glimmering Shard", [11084] = "Large Glimmering Shard", [11138] = "Small Glowing Shard",
  [11139] = "Large Glowing Shard", [11177] = "Small Radiant Shard", [11178] = "Large Radiant Shard",
  [14343] = "Small Brilliant Shard", [14344] = "Large Brilliant Shard", [20725] = "Nexus Crystal",
}
DE.MATS = MATS
DE.ORDER = { 10940, 10938, 10939, 10998, 10978, 11083, 11082, 11084, 11134, 11138, 11137, 11135, 11139, 11174, 11177,
             11176, 11175, 11178, 16202, 14343, 16204, 16203, 14344, 20725 }
for id, n in pairs(MATS) do GL.Items[id] = GL.Items[id] or { n = n } end

-- green gear: highest item level, dust (id, min, max), essence (id, min, max), shard id,
-- then chances for armor (dust, essence, shard) and for weapons (dust, essence, shard)
local GREEN = {
  { 15, 10940, 1, 2, 10938, 1, 2, nil,   .80, .20, 0,   .20, .80, 0 },
  { 20, 10940, 2, 3, 10939, 1, 2, 10978, .75, .20, .05, .20, .75, .05 },
  { 25, 10940, 4, 6, 10998, 1, 2, 10978, .75, .15, .10, .15, .75, .10 },
  { 30, 11083, 1, 2, 11082, 1, 2, 11084, .75, .20, .05, .20, .75, .05 },
  { 35, 11083, 2, 5, 11134, 1, 2, 11138, .75, .20, .05, .20, .75, .05 },
  { 40, 11137, 1, 2, 11135, 1, 2, 11139, .75, .20, .05, .20, .75, .05 },
  { 45, 11137, 2, 5, 11174, 1, 2, 11177, .75, .20, .05, .20, .75, .05 },
  { 50, 11176, 1, 2, 11175, 1, 2, 11178, .75, .20, .05, .20, .75, .05 },
  { 55, 11176, 2, 5, 16202, 1, 2, 14343, .75, .20, .05, .22, .75, .03 },
  -- (from 56 up the shard is rarer than in Classic: 42 in 1,707 logged ones, DustFlip, MIT)
  { 60, 16204, 1, 2, 16203, 1, 2, 14344, .775, .20, .025, .225, .75, .025 },
  { 999, 16204, 2, 5, 16203, 2, 3, 14344, .775, .20, .025, .225, .75, .025 },
}
-- weapons from item level 61 give exactly 2 Greater Eternal Essence
local WEAPON_TOP_ESSENCE = { 2, 2 }
-- blue gear: highest item level, shard. Up to 20 WoW Forever gives a green's dust and essence instead (DE:Table).
-- From 66 up there is also a 0.5% chance of a Nexus Crystal.
local BLUE = { { 25, 10978 }, { 30, 11084 }, { 35, 11138 }, { 40, 11139 }, { 45, 11177 }, { 50, 11178 }, { 55, 14343 }, { 999, 14344 } }
-- purple gear: highest item level, result, fewest, most. Weapon bands sit one level higher than armor.
-- (above 60 the tables say one or two crystals; what players logged in WoW Forever was one, and guessing high makes you overpay)
local PURPLE_ARMOR = { { 45, 11177, 2, 4 }, { 50, 11178, 2, 4 }, { 55, 14343, 2, 4 }, { 60, 20725, 1, 1, .8 }, { 999, 20725, 1, 1, .75 } }
local PURPLE_WEAPON = { { 46, 11177, 2, 4 }, { 51, 11178, 2, 4 }, { 55, 14343, 2, 4 }, { 60, 20725, 1, 1, .8 }, { 999, 20725, 1, 1, .75 } }
local function row(tbl, ilvl) for _, r in ipairs(tbl) do if ilvl <= r[1] then return r end end end

-- What one disenchant gives on average: { { itemID, chance, average count, min, max }, ... }
-- (2.97.0) your own disenchants are mixed in, from the first one: the table above counts as 20 of them. (Idea and weight from
-- Forever Flip, GPL-3.0: 15 of your own alone miss a 5% shard almost half the time.)
DE.TABLE_WEIGHT = 20
function DE.Band(quality, ilvl, weapon)
  local t = (quality == 2 or quality == 3 and ilvl <= 20) and GREEN or quality == 3 and BLUE or quality == 4 and (weapon and PURPLE_WEAPON or PURPLE_ARMOR)
  local r = t and row(t, ilvl)
  return r and quality .. (weapon and "w" or "a") .. r[1] or nil
end
function DE:Outcomes(quality, ilvl, weapon)
  local out = self:Table(quality, ilvl, weapon)
  local band = GL.db and GL.db.deSeen and DE.Band(quality, ilvl, weapon)
  local seen = band and GL.db.deSeen[band]
  if not (out and seen and (seen.n or 0) > 0) then return out end
  local w, mixed = DE.TABLE_WEIGHT, {}
  for i, o in ipairs(out) do
    local times, units = seen.t[o[1]] or 0, seen.u[o[1]] or 0
    local chance = (o[2] * w + times) / (w + seen.n)
    mixed[i] = { o[1], chance, chance > 0 and (o[2] * o[3] * w + units) / (w + seen.n) / chance or o[3], o[4], o[5] }
  end
  return mixed, seen.n
end
-- one of yours: { [material] = count }. Two kinds at once, or one that isn't in the table, says nothing about the item (an
-- Arcane Salvager nearby adds a material): left out.
function DE:Learn(quality, ilvl, weapon, got)
  local id, n = next(got)
  if not id or next(got, id) then return false end
  local known
  for _, o in ipairs(self:Table(quality, ilvl, weapon) or {}) do if o[1] == id then known = o end end
  if not known or n > known[5] then return false end
  local band = DE.Band(quality, ilvl, weapon)
  GL.db.deSeen = GL.db.deSeen or {}
  local s = GL.db.deSeen[band] or { n = 0, t = {}, u = {} }
  GL.db.deSeen[band] = s
  s.n, s.t[id], s.u[id] = s.n + 1, (s.t[id] or 0) + 1, (s.u[id] or 0) + n
  self.known, self.dirty = nil, true
  return true
end
-- The chance that one gives materials worth at least this much, after the cut.
function DE:Chance(outcomes, price)
  if not outcomes then return 0 end
  local keep, p = 1 - GL.Cut() / 100, 0
  for _, o in ipairs(outcomes) do
    local each = self:Price(o[1])
    if each then
      local n, good = o[5] - o[4] + 1, 0
      for k = o[4], o[5] do if each * k * keep >= price then good = good + 1 end end
      p = p + o[2] * good / n
    end
  end
  return p
end
-- (below these levels the game breaks nothing down: green and blue 5, purple 40)
function DE:Table(quality, ilvl, weapon)
  if ilvl < (quality == 4 and 40 or 5) then return nil end
  if quality == 2 or quality == 3 and ilvl <= 20 then
    local r = row(GREEN, ilvl)
    local o = weapon and 12 or 9
    local eLo, eHi = r[6], r[7]
    if weapon and r[1] == 999 then eLo, eHi = WEAPON_TOP_ESSENCE[1], WEAPON_TOP_ESSENCE[2] end
    -- green weapons of item level 21 to 30 give Greater Magic Essence, not an astral one (logged by players in WoW Forever)
    local essence = weapon and ilvl >= 21 and ilvl <= 30 and 10939 or r[5]
    local out = {
      { r[2], r[o], (r[3] + r[4]) / 2, r[3], r[4] },
      { essence, r[o + 1], (eLo + eHi) / 2, eLo, eHi },
    }
    if r[8] and r[o + 2] > 0 then out[3] = { r[8], r[o + 2], 1, 1, 1 } end
    return out
  elseif quality == 3 then
    local r = row(BLUE, ilvl)
    if ilvl >= 66 then return { { 14344, .995, 1, 1, 1 }, { 20725, .005, 1, 1, 1 } } end
    return { { r[2], 1, 1, 1, 1 } }
  elseif quality == 4 then
    local r = row(weapon and PURPLE_WEAPON or PURPLE_ARMOR, ilvl)
    -- (a Nexus Crystal isn't certain: else a few Large Brilliant Shards)
    if r[5] then return { { r[2], r[5], (r[3] + r[4]) / 2, r[3], r[4] }, { 14344, 1 - r[5], 3, 2, 4 } } end
    return { { r[2], 1, (r[3] + r[4]) / 2, r[3], r[4] } }
  end
end

-- What a material really sells for (2.81.0): the price you'd get for yours now (GL.Worth in Market.lua), which skips a stray
-- cheap listing and doesn't believe a price far over the usual. Three lesser essences make a greater one and back, so one
-- prices the other when it isn't listed, and a greater one can't be worth much more than three lesser.
-- Returns that price, the lowest listing, and whether only the lowest listing was known (no full price levels).
local GREATER, LESSER = {}, {}
for id, x in pairs(GL.ESSENCE) do if x[3] == 3 then GREATER[id] = x[1] else LESSER[id] = x[1] end end
function DE:Price(id)
  local v, low, rough = self:Listed(id)
  local l, g = LESSER[id], GREATER[id]
  if l then
    local p, _, r = self:Listed(l)
    if p and (not v or v > p * 3.75) then return math.floor(p * (v and 3.75 or 3)), low or p * 3, rough or r end
  elseif g then
    -- three of them made into a greater one can sell for more (a greater price far off the lesser's isn't believed)
    local p, _, r = self:Listed(g)
    if p and not v then return math.floor(p / 3), math.floor(p / 3), r end
    if p and not r and p / 3 > v * 1.05 then return math.floor(math.min(p / 3, v * 1.25)), low, rough end
  end
  return v, low, rough
end
function DE:Listed(id)
  local e = GL.Lowest(id)
  if GL.TSM:Prefer(e, id) then
    local v = GL.OutsidePrice(id)
    if v then return v, v, true end
  end
  if not e or not e.min then return end
  local v, low, rough = GL.Worth(e)
  return v, low, rough
end

-- Average value of one disenchant before the auction cut. nil when a likely result has no price.
-- Rare results (shards on greens, crystals on blues) with no price count as nothing and set `partial`.
function DE:Value(outcomes)
  if not outcomes then return nil end -- (below item level 5, purple 40: it can't be disenchanted)
  local total, partial = 0, false
  for _, o in ipairs(outcomes) do
    local p = self:Price(o[1])
    if p then total = total + p * o[2] * o[3]
    elseif o[2] >= 0.15 then return nil, true, o[1]
    else partial = true end
  end
  return math.floor(total), partial
end

-- Lowest and highest result of a single disenchant (only priced results count).
function DE:Range(outcomes)
  if not outcomes then return nil end
  local lo, hi
  for _, o in ipairs(outcomes) do
    local p = self:Price(o[1])
    if p then
      local a, b = p * o[4], p * o[5]
      if o[2] >= 0.15 and (not lo or a < lo) then lo = a end
      if not hi or b > hi then hi = b end
    end
  end
  return lo and math.floor(lo), hi and math.floor(hi)
end

local EXCLUDED = { INVTYPE_BODY = true, INVTYPE_TABARD = true, INVTYPE_BAG = true, INVTYPE_AMMO = true, INVTYPE_QUIVER = true }

-- Quality, item level and type of an auction entry; nil while the item is still loading or can't be disenchanted.
function DE:Info(e)
  if GL.NO_DISENCHANT and GL.NO_DISENCHANT[e.itemID] then return false end
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not fn then return end
  local name, _, quality, level, _, _, _, _, equipLoc, _, sell, classID = fn(e.link or e.itemID)
  if not name then
    local class, _, loc = GL.ItemClass(e.itemID)
    if class and class ~= 2 and class ~= 4 then return false end -- (known without loading: never disenchantable)
    -- (2.97.0) the auction house said its quality and level: enough, no waiting for the rest
    if class and loc and e.quality and (e.itemLevel or 0) > 0 then
      if e.quality < 2 or e.quality > 4 or loc == "" or EXCLUDED[loc] then return false end
      return { quality = e.quality, ilvl = e.itemLevel, weapon = class == 2, sell = (GL.SellOf(e.itemID)) or 0 }
    end
    GL.Load(e.itemID); return
  end
  if not (classID == 2 or classID == 4) or not quality or quality < 2 or quality > 4 or EXCLUDED[equipLoc] or not equipLoc or equipLoc == "" then
    return false
  end
  local ilvl = (e.itemLevel or 0) > 0 and e.itemLevel or level or 0
  return { quality = quality, ilvl = ilvl, weapon = classID == 2, sell = sell or 0 }
end

-- Value per item after the auction cut, for an auction entry. Used by the scanner to pick what to check.
function DE:NetValue(e)
  local info = self:Info(e)
  if not info then return end
  local v = self:Value(self:Outcomes(info.quality, info.ilvl, info.weapon))
  return v and math.floor(v * (1 - GL.Cut() / 100))
end

local MAX_UNITS = 20
-- one disenchant is random and materials move: a deal has to make 10% on average, or what you set on the page
GL.defaults.deMargin = 10
function DE.Most(net) return math.ceil(net / (1 + (GL.settings.deMargin or 10) / 100)) - 1 end
-- Every listing far enough below the item's disenchant value.
function DE.Flip(tiers, net, most)
  local units, cost, maxUnit = 0, 0, 0
  most = most or DE.Most(net)
  for _, t in ipairs(tiers or {}) do
    if t[1] > most or units >= MAX_UNITS then break end
    local q = math.min(t[2], MAX_UNITS - units)
    units, cost, maxUnit = units + q, cost + t[1] * q, t[1]
  end
  if units > 0 then
    return { kind = "Disenchant", units = units, cost = cost, maxUnit = maxUnit, sellAt = net, profit = net * units - cost, conf = "Average" }
  end
end

-- One auction entry: its deal, or nil and why ("loading", "unpriced", "no", "dear"). known: what each kind and level of gear
-- gives, worked out and priced once for all of it.
function DE:One(key, e, known)
  if not (e and e.min) or MATS[e.itemID] then return nil, "no" end
  local info = self:Info(e)
  if info == nil then return nil, "loading" elseif not info then return nil, "no" end
  known = known or {}
  local kind = info.quality * 10000 + info.ilvl * 2 + (info.weapon and 1 or 0)
  local k = known[kind]
  if not k then
    local o, own = self:Outcomes(info.quality, info.ilvl, info.weapon)
    local g, p = self:Value(o)
    k = { o, g, p, own }; known[kind] = k
  end
  local outcomes, gross, partial = k[1], k[2], k[3]
  if not gross then return nil, "unpriced" end
  local net = math.floor(gross * (1 - GL.Cut() / 100))
  -- selling to a vendor pays more: that is a vendor flip, not a disenchant
  -- without the full listings, only the cheapest one is known for sure
  -- (2.98.2) the least profit set for flips no longer counts here: one green makes a silver or two, and most were left out
  local tiers = e.depth or { { e.min, 1 } }
  local deal = net > info.sell and DE.Flip(tiers, net)
  local close
  if not deal and net > info.sell then deal = DE.Flip(tiers, net, net - 1); close = deal ~= nil end -- pays, but less than you asked for
  if not deal then return nil, "dear" end
  deal.key, deal.itemID, deal.ref, deal.samples = key, e.itemID, net, 0
  GL.Flips.Describe(deal, e)
  -- after Describe, which fills in name, icon and link but has its own idea of quality
  deal.quality, deal.ilvl, deal.weapon, deal.outcomes, deal.gross, deal.partial = info.quality, info.ilvl, info.weapon, outcomes, gross, partial
  deal.sell, deal.unconfirmed, deal.own = info.sell, not e.depth, k[4]
  deal.roi = deal.cost > 0 and deal.profit / deal.cost or 0
  -- what to pay at most, and what the cheapest one makes: a click buys one, so that's what a click is worth
  deal.most, deal.first, deal.close = close and net - 1 or DE.Most(net), net - e.min, close or nil
  -- as gear it may bring more: its own usual price, if it really sells
  local st = GL.MarketInfo:Stats(key)
  local asGear = st and st.usual and (st.samples or 0) >= 3 and (st.perDay or 0) >= 0.5 and math.floor(st.usual * (1 - GL.Cut() / 100))
  if asGear and asGear > net then deal.asGear = asGear end
  return deal
end

function DE:Compute()
  local market, out = GL:Market(), {}
  local stats, known = { checked = 0, loading = 0, unpriced = 0 }, {}
  local keys = GL.ListOf(market.items)
  for _, key in ipairs(keys) do
    GL.Yield()
    local deal, why = self:One(key, market.items[key], known)
    if deal then out[#out + 1] = deal end
    if why == "loading" then stats.loading = stats.loading + 1 end
    if deal and deal.close then stats.close = (stats.close or 0) + 1 end
    if deal or why == "unpriced" or why == "dear" then stats.checked = stats.checked + 1 end
    if why == "unpriced" then stats.unpriced = stats.unpriced + 1 end
  end
  return out, stats
end
-- One item's listings changed (bought, or looked at again): only its own deal is worked out again. (Everything was, all 30,000
-- items, after every purchase.) A material's price touches every deal: that does need all of it, once things are quiet.
function DE:Touch(key)
  local e = GL:Market().items[key]
  local id = e and e.itemID or tonumber(tostring(key):match("^%d+"))
  if MATS[id] then self.known, self.dirty, self.itemsOnly = nil, true, false return end
  if not self.known or GetTime() - self.knownAt > 60 then self.known, self.knownAt = {}, GetTime() end
  local deal = e and self:One(key, e, self.known) or nil
  local at
  for i, d in ipairs(self.cache) do if d.key == key then at = i break end end
  if at and deal then self.cache[at] = deal
  elseif at then table.remove(self.cache, at)
  elseif deal then self.cache[#self.cache + 1] = deal
  else return end
  GL:Fire("DISENCHANT_CHANGED", key)
end

GL.Focus("disenchant", function()
  local UI = GL.UI
  return UI and UI.frame and UI.frame:IsShown() and UI.current == "dis" or false
end)
function DE:Refresh()
  if self.running and GL.jobs.disenchant and (not self.dirty or self.itemsOnly or GL.Scanner.state ~= "idle") then return end
  -- (only more items loaded: every ten seconds is enough)
  if self.dirty and self.itemsOnly and #self.cache > 0 and GetTime() - (self.lastAt or -99) < 10 then return end
  self.lastAt = GetTime()
  self.running, self.dirty, self.itemsOnly = true, false, false
  GL.Run("disenchant", function()
    self.cache, self.stats = self:Compute()
    self.running = false
    GL:Fire("DISENCHANT_READY")
  end, true)
end

local QUALITY = { Green = 2, Blue = 3, Purple = 4 }
DE.QUALITY = QUALITY
-- opts: quality ("All", "Green", "Blue", "Purple"), search, sort ("profit", "cost", "value"), desc
function DE:Query(opts)
  if self.dirty then self:Refresh() end
  local out, needle, q = {}, (opts.search or ""):lower(), QUALITY[opts.quality or "All"]
  for _, d in ipairs(self.cache) do
    if (not q or d.quality == q) and (needle == "" or (d.name or ""):lower():find(needle, 1, true)) then
      -- (one of them: what a click pays and makes)
      d.price, d.each = d.sellAt - d.first, d.first
      d.back = d.each / math.max(1, d.price)
      out[#out + 1] = d
    end
  end
  local field, desc = opts.sort or "profit", opts.desc ~= false
  table.sort(out, function(a, b)
    local x, y = a[field] or 0, b[field] or 0
    if x == y then return (a.name or "") < (b.name or "") end
    if desc then return x > y end
    return x < y
  end)
  return out
end

-- ("one", "scan": single items, already seen to by Touch)
GL:On("DATA_CHANGED", function(what) if what ~= "one" and what ~= "scan" then DE.dirty, DE.itemsOnly = true, false end end)
GL:On("ITEM_LOADED", function() DE.itemsOnly = not DE.dirty or DE.itemsOnly; DE.dirty = true end)

-- ------------------------------------------------------------------ learning from your own
-- The cast starts: the item it's aimed at is locked in the bags. The loot that follows is what it gave.
GL.Register("UNIT_SPELLCAST_START", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED", "LOOT_READY", "LOOT_OPENED")
local SPELL, casting = 13262, nil
local function lockedGear()
  local CC, found = C_Container, nil
  if not (CC and CC.GetContainerNumSlots) then return nil end
  for bag = 0, 4 do
    for slot = 1, CC.GetContainerNumSlots(bag) or 0 do
      local i = CC.GetContainerItemInfo(bag, slot)
      if i and i.isLocked and i.itemID then
        local info = DE:Info({ itemID = i.itemID, link = i.hyperlink })
        if info then
          if found then return nil end -- (two: no telling which)
          found = info
        end
      end
    end
  end
  return found
end
GL:On("UNIT_SPELLCAST_START", function(unit, _, spell) if unit == "player" and spell == SPELL then casting = lockedGear(); if casting then casting.at = GetTime() end end end)
local function forget(unit, _, spell) if unit == "player" and spell == SPELL then casting = nil end end
GL:On("UNIT_SPELLCAST_INTERRUPTED", forget)
local function looted()
  local c = casting
  if not c or GetTime() - c.at > 8 or not GetNumLootItems then return end
  local got = {}
  for i = 1, GetNumLootItems() or 0 do
    local link = GetLootSlotLink and GL.QoL.Plain(GetLootSlotLink(i))
    local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    local _, _, n = GetLootSlotInfo(i)
    n = GL.QoL.Plain(n)
    if id and type(n) == "number" then got[id] = (got[id] or 0) + math.max(1, n) end
  end
  if not next(got) then return end
  casting = nil
  for id in pairs(got) do if not MATS[id] then return end end
  DE:Learn(c.quality, c.ilvl, c.weapon, got)
end
DE.Looted = looted
GL:On("LOOT_READY", looted)
GL:On("LOOT_OPENED", looted)
