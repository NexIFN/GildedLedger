-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
local _, GL = ...
local Planner = {}
GL.Planner = Planner

local function copy(t) local n = {}; for k, v in pairs(t) do n[k] = v end; return n end
local function clone(s)
  return { stock = copy(s.stock), owned = copy(s.owned), ah = copy(s.ah), vendor = copy(s.vendor),
           make = copy(s.make), used = copy(s.used), est = copy(s.est), short = copy(s.short), missing = copy(s.missing) }
end

-- Cost of the first n units on the auction house, walking up the price levels.
-- Returns cost, how many are not listed, and whether it is only a lowest-price estimate.
function Planner:AHCost(id, n)
  local e = GL.Lowest(id)
  -- an old scan (or none): TSM's current lowest price, when TSM is installed
  if GL.TSM:Prefer(e, id) then
    local v, from = GL.OutsidePrice(id)
    if v then return v * math.max(n, 0), 0, true, from end
  end
  if not e then return end
  if n <= 0 then return 0, 0, false end
  if not e.depth then return e.min * n, math.max(n - (e.qty or n), 0), true end
  if #e.depth == 0 then return end
  local cost, left = 0, n
  for _, t in ipairs(e.depth) do
    local q = math.min(left, t[2])
    cost, left = cost + q * t[1], left - q
    if left == 0 then break end
  end
  if left > 0 then cost = cost + left * e.depth[#e.depth][1] end
  return cost, left, false
end

-- Cheapest way to get n of an item: leftovers, your bags, vendor, auction house, or craft it.
function Planner:Acquire(s, id, n, prof, depth)
  local take = math.min(n, s.stock[id] or 0)
  if take > 0 then s.stock[id], n = s.stock[id] - take, n - take end
  if GL.settings.useOwned then
    if s.owned[id] == nil then s.owned[id] = GL.Owned(id) end
    take = math.min(n, s.owned[id])
    if take > 0 then s.owned[id], n = s.owned[id] - take, n - take; s.used[id] = (s.used[id] or 0) + take end
  end
  if n <= 0 then return s, 0, 0 end

  local best -- { state, cost, rank }  rank: 0 fully priced, 1 not enough listed, 2 no price
  local function offer(state, cost, rank)
    if not best or rank < best.rank or (rank == best.rank and cost < best.cost) then
      best = { state = state, cost = cost, rank = rank }
    end
  end

  local vendor, guess = GL:VendorPrice(id)
  if vendor and not GL:VendorStocked(id) then vendor = nil end
  if vendor then
    local v = clone(s)
    v.vendor[id] = (v.vendor[id] or 0) + n
    if guess then v.est[id] = true end
    offer(v, vendor * n, 0)
  end

  local before = s.ah[id] or 0
  local after, short, est = self:AHCost(id, before + n)
  if after then
    local a = clone(s)
    a.ah[id] = before + n
    if est then a.est[id] = true end
    if short > 0 then a.short[id] = short end
    offer(a, after - self:AHCost(id, before), short > 0 and 1 or 0)
  end

  local r = GL.Parts[id]
  if r and depth < 4 and GL.settings.craftParts and (r.prof == prof or (r.prof == "Smelting" and GL.settings.smelt)) then
    local c, total, rank = clone(s), 0, 0
    local batches = math.ceil(n / r.yield)
    for mat, per in pairs(r.mats) do
      local cost, mrank
      c, cost, mrank = self:Acquire(c, mat, per * batches, prof, depth + 1)
      total, rank = total + cost, math.max(rank, mrank or 0)
    end
    c.make[id] = (c.make[id] or 0) + n
    c.stock[id] = (c.stock[id] or 0) + batches * r.yield - n
    offer(c, total, rank)
  end

  -- the other size of an essence, when that saves at least 5%
  local x = GL.ESSENCE[id]
  if x and depth < 4 then
    local batches = math.ceil(n / x[3])
    local c, cost, rank = self:Acquire(clone(s), x[1], batches * x[2], prof, 9)
    if not best or rank < best.rank or (rank == best.rank and cost < best.cost * 0.95) then
      c.make[id] = (c.make[id] or 0) + n
      c.stock[id] = (c.stock[id] or 0) + batches * x[3] - n
      if rank < 2 then best = { state = c, cost = cost, rank = rank } end
    end
  end

  if best then return best.state, best.cost, best.rank end
  local m = clone(s)
  m.missing[id] = (m.missing[id] or 0) + n
  return m, 0, 2
end

local function sortedMats(mats)
  local ids = {}
  for id in pairs(mats) do ids[#ids + 1] = id end
  table.sort(ids)
  return ids
end

function Planner:RunOption(s, option, prof, skill, target)
  local rows, total, rank = {}, 0, 0
  for _, p in ipairs(option) do
    local lo, hi = math.max(p.from, skill), math.min(p.to, target)
    if hi > lo then
      local crafts = math.max(1, math.ceil(p.crafts * (hi - lo) / (p.to - p.from) - 1e-9))
      local row = { from = lo, to = hi, name = p.name, crafts = crafts, source = p.source, note = p.note,
                    estimate = p.estimate, cost = 0, rank = 0, mats = {} }
      for _, id in ipairs(sortedMats(p.mats)) do
        local need, cost, r = p.mats[id] * crafts
        s, cost, r = self:Acquire(s, id, need, prof, 1)
        row.cost, row.rank = row.cost + cost, math.max(row.rank, r or 0)
        row.mats[#row.mats + 1] = { id = id, n = need, cost = cost, rank = r or 0 }
      end
      -- recipes that only drop in the world have to be bought off the auction house
      if p.recipeAH then
        local cost, r
        s, cost, r = self:Acquire(s, p.recipeAH, 1, prof, 1)
        row.cost, row.rank = row.cost + cost, math.max(row.rank, r or 0)
        row.mats[#row.mats + 1] = { id = p.recipeAH, n = 1, cost = cost, rank = r or 0 }
      end
      if p.makes then s.stock[p.makes] = (s.stock[p.makes] or 0) + crafts * (p.yield or 1) end
      rows[#rows + 1], total, rank = row, total + row.cost, math.max(rank, row.rank)
    end
  end
  return s, rows, total, rank
end

function Planner:Build(prof, skill, target)
  if GL.settings.levelMode ~= "guide" then
    local plan = self:Cheapest(prof, skill, target)
    if plan then return plan end
  end
  return self:Guide(prof, skill, target)
end

-- Where guides offer alternative recipes, price each one and keep the cheapest.
function Planner:Guide(prof, skill, target)
  local s = { stock = {}, owned = {}, ah = {}, vendor = {}, make = {}, used = {}, est = {}, short = {}, missing = {} }
  local plan = { rows = {}, total = 0, rank = 0, prof = prof, mode = "guide" }
  for _, step in ipairs(GL.Routes[prof]) do
    local best
    for i, option in ipairs(step) do
      local state, rows, total, rank = self:RunOption(clone(s), option, prof, skill, target)
      if #rows > 0 and (not best or rank < best.rank or (rank == best.rank and total < best.total)) then
        best = { state = state, rows = rows, total = total, rank = rank, i = i }
      end
    end
    if best then
      s = best.state
      for _, row in ipairs(best.rows) do
        if #step > 1 then row.choice = ("Cheapest of %d options"):format(#step) end
        plan.rows[#plan.rows + 1] = row
      end
      plan.total, plan.rank = plan.total + best.total, math.max(plan.rank, best.rank)
    end
  end
  plan.shop = self:ShopList(s)
  return plan
end

function Planner:ShopList(s)
  local shop = {}
  local function add(map, how)
    for id, n in pairs(map) do
      if n > 0 then
        local cost = 0
        if how == "Auction" then cost = self:AHCost(id, n)
        elseif how == "Vendor" then cost = GL:VendorPrice(id) * n
        elseif how ~= "No price" then cost = nil end
        if how == "No price" then cost = nil end
        shop[#shop + 1] = { id = id, n = n, how = how, cost = cost, name = GL.ItemName(id), est = s.est[id], short = how == "Auction" and s.short[id] or nil }
      end
    end
  end
  add(s.ah, "Auction"); add(s.vendor, "Vendor"); add(s.missing, "No price"); 
  local made, turned = {}, {}
  for id, n in pairs(s.make) do (GL.ESSENCE[id] and turned or made)[id] = n end
  add(made, "Craft"); add(turned, "Convert"); add(s.used, "In bags")
  local order = { Auction = 1, Vendor = 2, ["No price"] = 3, Craft = 4, Convert = 4.5, ["In bags"] = 5 }
  table.sort(shop, function(a, b)
    if a.how ~= b.how then return order[a.how] < order[b.how] end
    if (a.cost or 0) ~= (b.cost or 0) then return (a.cost or 0) > (b.cost or 0) end
    return a.id < b.id
  end)
  return shop
end

-- Everything one profession's routes can use, including what goes into crafted parts.
function Planner:Materials(prof)
  local set, ids = {}, {}
  local function add(id)
    if set[id] then return end
    set[id] = true
    ids[#ids + 1] = id
    for mat in pairs(GL.Parts[id] and GL.Parts[id].mats or {}) do add(mat) end
    if GL.ESSENCE[id] then add(GL.ESSENCE[id][1]) end
  end
  for _, step in ipairs(GL.Routes[prof] or {}) do
    for _, option in ipairs(step) do
      for _, p in ipairs(option) do
        for id in pairs(p.mats) do add(id) end
        if p.recipeAH then add(p.recipeAH) end
      end
    end
  end
  -- recipe items that could be bought, so their prices are known - and what those recipes take, since buying one can put
  -- it in the cheapest plan
  local buyable = {}
  for _, d in pairs((GL.PROFESSION_DATA or {})[prof] or {}) do
    if d.recipeItemID then add(d.recipeItemID); if d.spellID then buyable[d.spellID] = true end; if d.name then buyable[d.name] = true end end
  end
  for _, r in ipairs(GL.Recipes or {}) do
    if r[2] == prof and (buyable[r[1]] or buyable[r[3]]) and type(r[7]) == "table" then
      for i = 1, #r[7], 2 do add(r[7][i]) end
    end
  end
  -- the cheapest plan can use any recipe you know or a trainer offered
  if self.Candidates then
    for _, c in ipairs(self:Candidates(prof)) do
      for _, m in ipairs(c.mats) do add(m[1]) end
    end
  end
  table.sort(ids)
  return ids
end

-- mine = only the professions your characters have (any character Gilded Ledger has seen); all of them if none is known
function GL.MaterialSet(mine)
  local set, profs = {}, nil
  if mine and GL.Chars and GL.Chars.All then
    for _, c in pairs(GL.Chars:All()) do
      for _, p in ipairs(type(c) == "table" and c.profs or {}) do profs = profs or {}; profs[p.name] = true end
    end
  end
  for prof, steps in pairs(GL.Routes) do
    if not profs or profs[prof] then
    for _, step in ipairs(steps) do
      for _, option in ipairs(step) do
        for _, p in ipairs(option) do
          for id in pairs(p.mats) do set[id] = true end
          if p.recipeAH then set[p.recipeAH] = true end
        end
      end
    end
    end
  end
  for _, r in pairs(GL.Parts) do for id in pairs(r.mats) do set[id] = true end end
  for id, x in pairs(GL.ESSENCE) do if set[id] then set[x[1]] = true end end
  return set
end
