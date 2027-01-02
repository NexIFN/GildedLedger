-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The crafting list: what you plan to make, what you already have (every character), and what to buy.
local _, GL = ...
local Lists = {}
GL.Lists = Lists

local function charKey()
  GL.db.inv = GL.db.inv or {}
  GL.MyEntry(GL.db.inv)
  return GL.CharKey()
end
local function faction() return (UnitFactionGroup and UnitFactionGroup("player")) or "Neutral" end

function Lists:Queue()
  GL.db.queue = GL.db.queue or {}
  return GL.db.queue
end

function Lists:Add(spell, n)
  local q = self:Queue()
  local v = math.min((q[spell] or 0) + n, 999)
  q[spell] = v > 0 and v or nil
  self:Trim(spell)
  GL:Fire("LIST_CHANGED", n > 0 and "added")
end

-- (2.106.0) Leveling guides on the list: { [profession] = { [spell] = how many of the list's are for it } }. The list stays one
-- list; a guide can be looked at, updated or cleared by itself.
function Lists:Guides()
  GL.db.queueGuides = GL.db.queueGuides or {}
  return GL.db.queueGuides
end
-- a guide never holds more of a craft than the list does
function Lists:Trim(spell)
  local left = self:Queue()[spell] or 0
  for prof, g in pairs(self:Guides()) do
    if g[spell] then
      local n = math.min(g[spell], left)
      left = left - n
      g[spell] = n > 0 and n or nil
      if not next(g) then self:Guides()[prof] = nil end
    end
  end
end
-- want = { [spell] = crafts }: put a guide on the list, in place of the same guide from before (so pressing it twice doesn't double it)
function Lists:SetGuide(prof, want)
  self:DropGuide(prof, true)
  local q, g = self:Queue(), {}
  for spell, n in pairs(want) do
    local was = q[spell] or 0
    q[spell] = math.min(was + n, 999)
    if q[spell] > was then g[spell] = q[spell] - was end
  end
  self:Guides()[prof] = next(g) and g or nil
  GL:Fire("LIST_CHANGED", "added")
end
function Lists:DropGuide(prof, quiet)
  local q, g = self:Queue(), self:Guides()[prof]
  if g then
    self:Guides()[prof] = nil
    for spell, n in pairs(g) do
      local v = (q[spell] or 0) - n
      q[spell] = v > 0 and v or nil
    end
  end
  if not quiet then GL:Fire("LIST_CHANGED") end
end

function Lists:Clear()
  GL.db.queue, GL.db.queueGuides = {}, {}
  GL:Fire("LIST_CHANGED")
end

-- You made one: one less to make. (Its materials left your bags; without this the list would ask for them again.)
function Lists:Made(spell)
  if spell and self:Queue()[spell] then self:Add(spell, -1); return true end
end

function Lists:Recipe(spell)
  local all = GL.Profit:All()
  if self.indexed ~= all then
    self.index, self.indexed = {}, all
    for _, r in ipairs(all) do self.index[r.spell] = r end
  end
  return self.index[spell]
end

-- ---------------------------------------------------------------- inventories
local function materials()
  local all = GL.Profit:All()
  if Lists.matsFor ~= all then
    local set = {}
    for _, r in ipairs(all) do for _, m in ipairs(r.mats) do set[m[1]] = true end end
    Lists.mats, Lists.matsFor = set, all
  end
  return Lists.mats
end

local function mine()
  GL.db.inv = GL.db.inv or {}
  local key = charKey()
  GL.db.inv[key] = GL.db.inv[key] or { counts = {}, mail = {} }
  GL.db.inv[key].faction = faction()
  return GL.db.inv[key]
end

-- Remember what this character holds (bags and bank) so other characters can see it.
function Lists:Snapshot()
  local inv, counts = mine(), {}
  for id in pairs(materials()) do
    local n = GL.Owned(id)
    if n > 0 then counts[id] = n end
    -- things bought earlier have been collected from the mail
    local gained = n - (inv.counts[id] or 0)
    if inv.mail[id] and gained > 0 then
      local left = inv.mail[id] - gained
      inv.mail[id] = left > 0 and left or nil
    end
  end
  inv.counts = counts
end

function Lists:Bought(id, n)
  self:Snapshot() -- so the next count can tell when this arrives
  local inv = mine()
  inv.mail[id] = (inv.mail[id] or 0) + n
  GL:Fire("LIST_CHANGED")
end

function Lists:Mail(id) return mine().mail[id] or 0 end

function Lists:Alts(id)
  local total, who, me = 0, {}, charKey()
  for key, inv in pairs(GL.db.inv or {}) do
    if key ~= me and inv.faction == faction() and (inv.counts[id] or 0) > 0 then
      total = total + inv.counts[id]
      local c = GL.Chars and GL.Chars:All()[key]
      who[#who + 1] = { name = c and c.name or key:match("^[^-]+"), n = inv.counts[id] }
    end
  end
  return total, who
end

local pending
GL:On("BAG_UPDATE_DELAYED", function()
  if pending then return end
  pending = true
  C_Timer.After(3, function() pending = false; Lists:Snapshot(); GL:Fire("LIST_CHANGED") end)
end)
-- (not at logout: the bags can already read empty then, and an alt's materials would be forgotten)

-- ---------------------------------------------------------------- the plan
-- only: { [spell] = crafts } in place of the whole list; lite: leave out what the results sell for
function Lists:Plan(only, lite)
  local plan = { crafts = {}, buy = {}, make = {}, auction = 0, vendor = 0, unknown = 0, sales = 0, spend = 0 }
  local stock, buy, make = {}, {}, {}
  local function available(id)
    if stock[id] == nil then
      stock[id] = GL.Owned(id) + self:Mail(id) + (GL.settings.useAlts and (self:Alts(id)) or 0)
    end
    return stock[id]
  end
  local function need(id, n, recipe, depth)
    local row = buy[id] or make[id]
    if not row then row = { id = id, need = 0, short = 0 } end
    row.need = row.need + n
    local take = math.min(n, available(id))
    stock[id], n = stock[id] - take, n - take
    if n <= 0 then buy[id] = not make[id] and row or nil; return end
    local _, from, _, parts = GL.Profit:Material(id, n, recipe, nil, 0, {})
    if (from == "you craft it" or from == GL.CONVERT) and depth < 3 then
      row.convert = from == GL.CONVERT or nil
      row.short = row.short + n
      make[id], buy[id] = row, nil
      for _, m in ipairs(parts) do need(m.id, m.n, recipe, depth + 1) end
    else
      row.short = row.short + n
      buy[id] = row
    end
  end

  local queued = {}
  for spell, qty in pairs(only or self:Queue()) do
    local r = self:Recipe(spell)
    if r then queued[#queued + 1] = { recipe = r, qty = qty } end
  end
  table.sort(queued, function(a, b) return a.recipe.name < b.recipe.name end)
  local cut = GL.Cut() / 100
  for _, c in ipairs(queued) do
    local price
    for _, e in pairs(lite and {} or GL:Market().items) do
      if e.itemID == c.recipe.item and (not price or e.min < price) then price = e.min end
    end
    if price then plan.sales = plan.sales + math.floor(price * c.recipe.yield * c.qty * (1 - cut)) end
    plan.crafts[#plan.crafts + 1] = c
    for _, m in ipairs(c.recipe.mats) do need(m[1], m[2] * c.qty, c.recipe, 0) end
  end

  for id, row in pairs(buy) do
    row.have, row.alts, row.mail = GL.Owned(id), self:Alts(id), self:Mail(id)
    if row.short > 0 then
      local vendor = GL:VendorPrice(id)
      local ah = GL.Planner:AHCost(id, row.short)
      if vendor and (not ah or vendor * row.short <= ah) then
        row.source, row.cost = "Vendor", vendor * row.short
        plan.vendor = plan.vendor + row.cost
      elseif ah then
        row.source, row.cost = "Auction", ah
        plan.auction = plan.auction + ah
      else
        row.source = "No price"
        plan.unknown = plan.unknown + 1
      end
    else row.source, row.cost = "You have it", 0 end
    plan.buy[#plan.buy + 1] = row
  end
  for id, row in pairs(make) do
    row.have, row.alts, row.mail, row.source = GL.Owned(id), self:Alts(id), self:Mail(id), row.convert and "Convert" or "Craft first"
    plan.make[#plan.make + 1] = row
  end
  local order = { Auction = 1, Vendor = 2, ["No price"] = 3, ["Craft first"] = 4, Convert = 4.5, ["You have it"] = 5 }
  for _, row in ipairs(plan.make) do plan.buy[#plan.buy + 1] = row end
  table.sort(plan.buy, function(a, b)
    if a.source ~= b.source then return order[a.source] < order[b.source] end
    return a.id < b.id
  end)
  plan.spend = plan.auction + plan.vendor
  return plan
end

-- ---------------------------------------------------------------- vendors
-- What the open merchant sells that the list still needs.
function Lists:AtVendor(plan)
  local want, out = {}, {}
  for _, row in ipairs(plan.buy) do
    if row.short > 0 and (row.source == "Vendor" or row.source == "Auction" or row.source == "No price") then want[row.id] = row.short end
  end
  if not (self.merchant and GetMerchantNumItems) then return out, 0 end
  local total = 0
  for i = 1, GetMerchantNumItems() do
    local id = GetMerchantItemID(i)
    local info = id and want[id] and GL.MerchantInfo(i)
    if info and info.price and info.price > 0 and not info.hasExtendedCost then
      local stack = math.max(info.stackCount or 1, 1)
      local count = math.ceil(want[id] / stack) * stack
      if (info.numAvailable or -1) >= 0 then count = math.min(count, info.numAvailable * stack) end
      if count > 0 then
        out[#out + 1] = { index = i, id = id, count = count, cost = info.price / stack * count }
        total, want[id] = total + info.price / stack * count, nil
      end
    end
  end
  return out, total
end

function Lists:BuyFromVendor(rows)
  -- through the vendor window's buyer, which counts in lots (r.count is items, already rounded up to whole lots)
  for _, r in ipairs(rows) do
    local info = GL.MerchantInfo(r.index)
    local per = math.max(info and info.stackCount or 1, 1)
    GL.VendorUI.Buy(r.index, math.ceil(r.count / per), "shopping list")
  end
end

GL:On("MERCHANT_SHOW", function() Lists.merchant = true; GL:Fire("LIST_CHANGED") end)
GL:On("MERCHANT_CLOSED", function() Lists.merchant = false; GL:Fire("LIST_CHANGED") end)
GL.Register("UNIT_SPELLCAST_SUCCEEDED")
GL:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spell)
  if unit == "player" then Lists:Made(GL.QoL and GL.QoL.Plain(spell)) end
end)
