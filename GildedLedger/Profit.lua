-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- What each craft costs in materials versus what the result sells for.
local _, GL = ...
local Profit = {}
GL.Profit = Profit

GL.CraftProfessions = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring", "Cooking", "First Aid", "Mining", "Poisons" }

local function charKey()
  GL.db.known = GL.db.known or {}
  GL.db.difficulty = GL.db.difficulty or {}
  GL.MyEntry(GL.db.known); GL.MyEntry(GL.db.difficulty)
  return GL.CharKey()
end

function Profit:Known()
  GL.db.known = GL.db.known or {}
  local key = charKey()
  GL.db.known[key] = GL.db.known[key] or {}
  return GL.db.known[key]
end

-- How the game colors a known recipe: 0 orange, 1 yellow, 2 green, 3 grey. Read from the profession window.
function Profit:Difficulty(spell)
  local all = GL.db.difficulty and GL.db.difficulty[charKey()]
  return all and all[spell]
end

-- Crafts known to make more than one item. Opening the profession window gives exact numbers for the rest.
local YIELDS = {
  [2841] = 2,    -- Bronze Bar
  [4358] = 2,    -- Rough Dynamite
  [4365] = 3,    -- Coarse Dynamite
  [18641] = 2,   -- Dense Dynamite
  [8067] = 200, [8068] = 200, [8069] = 200, -- Crafted Light, Heavy and Solid Shot
  [10512] = 200, [10513] = 200, [15997] = 200, -- Hi-Impact Mithril Slugs, Mithril Gyro-Shot, Thorium Shells
}
for item, info in pairs(GL.Parts or {}) do
  if (info.yield or 1) > 1 and not YIELDS[item] then YIELDS[item] = info.yield end
end

-- Bundled recipes, overlaid with whatever the game itself has told us.
function Profit:All()
  if self.cache then return self.cache end
  local live, out, seen = GL.db.recipes or {}, {}, {}
  for n, r in ipairs(GL.Recipes) do
    if n % 20 == 0 then GL.Yield() end -- built once, but in a scan's job it should not hold the frame
    local spell, l = r[1], live[r[1]]
    local mats = {}
    for i = 1, #r[7], 2 do mats[#mats + 1] = { r[7][i], r[7][i + 1] } end
    out[#out + 1] = { spell = spell, prof = r[2], name = r[3], item = l and l.item or r[4], skill = r[5], trainer = r[6],
                      mats = l and l.mats or mats, yield = l and l.yield or YIELDS[r[4]] or 1, confirmed = l ~= nil }
    seen[spell] = true
  end
  -- recipes taught by a recipe item (WoW Forever's own), with their skill levels: see ProfessionData.lua
  local extra = {}
  for prof, list in pairs(GL.PROFESSION_DATA or {}) do
    for name, d in pairs(list) do extra[d.spellID] = { prof = prof, name = name, d = d } end
  end
  for _, r in ipairs(out) do
    local e = extra[r.spell]
    if e then
      r.recipeItem = e.d.recipeItemID
      if (r.skill or 0) == 0 and e.d.requiredSkill then r.skill = e.d.requiredSkill end
    end
  end
  for spell, l in pairs(live) do -- recipes newer than the bundled list
    if not seen[spell] then
      out[#out + 1] = { spell = spell, prof = l.prof, name = l.name, item = l.item, skill = 0, mats = l.mats, yield = l.yield, confirmed = true }
    end
  end
  -- enchants make no item: they level Enchanting (Profit:Spells), but there is nothing to sell
  local items, all = {}, out
  for _, r in ipairs(out) do if r.item then items[#items + 1] = r end end
  self.cache, self.every = items, all
  return items
end
-- every recipe, enchants too
function Profit:Spells() self:All(); return self.every end

-- Read the open profession window: which recipes you know, their materials and output amounts.
function Profit:ReadWindow()
  local T = C_TradeSkillUI
  if not (T and T.GetAllRecipeIDs) then return end
  if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
     or (T.IsNPCCrafting and T.IsNPCCrafting()) then return end
  local ids = T.GetAllRecipeIDs()
  if not ids or #ids == 0 then return end
  local read = 0
  local bundled = {}
  for _, r in ipairs(GL.Recipes) do bundled[r[1]] = r[2] end
  local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
  local openName = base and base.professionName
  local openSkill = base and base.skillLevel
  if (not openSkill or openSkill <= 0) and openName and GetProfessions and GetProfessionInfo then
    for _, i in ipairs({ GetProfessions() }) do
      local n, _, rank = GetProfessionInfo(i)
      if n == openName then openSkill = rank end
    end
  end
  local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
  local known, learned = self:Known(), {}
  GL.db.recipes = GL.db.recipes or {}
  for _, id in ipairs(ids) do
    local info = T.GetRecipeInfo(id)
    local prof = bundled[id] or openName
    if info and prof then
      read = read + 1
      learned[prof] = learned[prof] or {}
      if info.learned then
        learned[prof][id] = true
        GL.db.difficulty = GL.db.difficulty or {}
        GL.db.difficulty[charKey()] = GL.db.difficulty[charKey()] or {}
        GL.db.difficulty[charKey()][id] = info.relativeDifficulty
        if openSkill and GL.Planner.Observe then GL.Planner:Observe(id, info.relativeDifficulty, openSkill) end
      end
      local s = T.GetRecipeSchematic and T.GetRecipeSchematic(id, false)
      if s and s.outputItemID then
        local mats = {}
        for _, slot in ipairs(s.reagentSlotSchematics or {}) do
          local first = slot.reagents and slot.reagents[1]
          if slot.reagentType == basic and first and first.itemID and (slot.quantityRequired or 0) > 0 then
            mats[#mats + 1] = { first.itemID, slot.quantityRequired }
          end
        end
        if #mats > 0 then
          local lo = s.quantityMin or 1
          GL.db.recipes[id] = { prof = prof, name = info.name, item = s.outputItemID, mats = mats,
                                yield = (lo + (s.quantityMax or lo)) / 2 }
        end
      end
    end
  end
  for prof, set in pairs(learned) do known[prof] = set end
  self.cache = nil
  GL:Fire("RECIPES_CHANGED")
  return read > 0
end

-- Lowest current price for every item, whatever its item level or suffix.
local function priceIndex()
  local out, items = {}, GL:Market().items
  -- the entries are listed first, so a background job can pause between them without walking a table that changes
  local list = GL.ListOf(items, true)
  for n, e in ipairs(list) do
    if n % 20 == 0 then GL.Yield() end
    local p = out[e.itemID]
    if not p then out[e.itemID] = { min = e.min, qty = e.qty, key = GL.Key(e) }
    else
      p.qty = p.qty + e.qty
      if e.min < p.min then p.min, p.key = e.min, GL.Key(e) end
    end
  end
  return out
end

-- More things trade-goods vendors sell. Estimates until you open that vendor.
for id, item in pairs({
  [159] = { "Refreshing Spring Water", 5 }, [1179] = { "Ice Cold Milk", 25 }, [2604] = { "Red Dye", 50 },
  [2678] = { "Mild Spices", 10 }, [4341] = { "Yellow Dye", 500 }, [4342] = { "Purple Dye", 2500 }, [4399] = { "Wooden Stock", 200 },
  [4400] = { "Heavy Stock", 2000 }, [10290] = { "Pink Dye", 2500 }, [10647] = { "Engineer's Ink", 2000 },
  [10648] = { "Blank Parchment", 500 }, [11291] = { "Star Wood", 4500 },
}) do
  GL.Items[id] = GL.Items[id] or { n = item[1], v = item[2] }
end

function Profit:ByItem()
  local all = self:All()
  if self.indexed ~= all then
    local index = {}
    for _, r in ipairs(all) do index[r.item] = index[r.item] or {}; table.insert(index[r.item], r) end
    self.index, self.indexed = index, all
  end
  return self.index
end

-- Cheapest way to get n of a material: vendor, auction house, or make it yourself first.
-- Returns cost, where from, rank (0 fine, 1 not enough listed), the sub-materials, and whether it is an estimate.
function Profit:Material(id, n, recipe, known, depth, busy)
  GL.Yield() -- one recipe's chain of materials (each with a price lookup, TSM's too) could take 11 ms in one go
  local cost, from, rank, parts, estimate
  local function offer(c, f, r, p, e)
    if not cost or r < rank or (r == rank and c < cost) then cost, from, rank, parts, estimate = c, f, r, p, e end
  end
  local vendor, guess = GL:VendorPrice(id)
  if vendor then offer(vendor * n, guess and "vendor estimate" or "vendor", 0, nil, guess) end
  local ah, short, _, via = GL.Planner:AHCost(id, n)
  if ah then offer(ah, via and ("auction (" .. (GL.Prices.WORDS[via] or via) .. ")") or "auction", short > 0 and 1 or 0) end
  local x = GL.ESSENCE[id]
  if x and not busy[id] then -- the other size, when that saves at least 5%
    local q = math.ceil(n / x[3]) * x[2]
    local c, short2 = GL.Planner:AHCost(x[1], q)
    if c and (not cost or c < cost * 0.95) then
      local r = short2 > 0 and 1 or 0
      offer(c, GL.CONVERT, r, { { id = x[1], n = q, cost = c, from = "auction" } })
    end
  end
  -- only vendor-sold materials are never worth crafting
  if not vendor and depth < 3 and not busy[id] then
    for _, r in ipairs(self:ByItem()[id] or {}) do
      local can = r.prof == recipe.prof or (r.prof == "Mining" and GL.settings.smelt)
      if can and (not known or (known[r.prof] and known[r.prof][r.spell])) then
        busy[id] = true
        local batches, total, worst, lines, rough = math.ceil(n / r.yield), 0, 0, {}, false
        for _, m in ipairs(r.mats) do
          local c, f, mr, p, e = self:Material(m[1], m[2] * batches, recipe, known, depth + 1, busy)
          lines[#lines + 1] = { id = m[1], n = m[2] * batches, cost = c, from = f, parts = p }
          if not c then total = nil; break end
          total, worst, rough = total + c, math.max(worst, mr), rough or e
        end
        busy[id] = nil
        if total then offer(total, "you craft it", worst, lines, rough) end
      end
    end
  end
  return cost, from, rank or 0, parts, estimate
end

-- Materials for one craft. total is nil when something has no price; those are listed in `missing`.
function Profit:Cost(recipe, known)
  local total, lines, flags, missing = 0, {}, {}, {}
  for _, m in ipairs(recipe.mats) do
    local id, n = m[1], m[2]
    local cost, from, rank, parts, estimate = self:Material(id, n, recipe, known, 0, {})
    lines[#lines + 1] = { id = id, n = n, cost = cost, from = from, parts = parts }
    if estimate then flags.estimate = true end
    if rank == 1 then flags.short = true end
    if cost then total = total and total + cost else total = nil; missing[#missing + 1] = id end
  end
  return total, lines, flags, missing
end

-- What a vendor pays for one of an item: 0 when vendors won't buy it, nil while the game is still sending it.
function Profit:VendorPays(id)
  local name, _, _, _, sell = GL.ItemInfo(id)
  if not name then return GL.TSM:Get("vendorSell", id) end -- TSM knows it before the game sends the item
  return sell or 0
end

-- The sale price of a crafted item: our scan, or TSM's when ours is old (see TSM.lua)
local function sale(prices, id)
  local p = prices[id]
  local price, from = GL.AuctionPrice(id)
  if not price then return nil end
  if from ~= "scan" then return { min = price, qty = p and p.qty or 0, key = p and p.key or tostring(id), tsm = true, from = from } end
  return p
end
Profit.Sale = sale

-- Every craft that matches the filters is listed, priced or not.
function Profit:Query(opts)
  local prices, known, market = priceIndex(), self:Known(), GL:Market()
  local cut, needle = GL.Cut() / 100, (opts.search or ""):lower()
  local out, count = {}, { matched = 0, priced = 0, unlisted = 0, nomats = 0 }
  local owned = {}
  local function craftable(r)
    for _, m in ipairs(r.mats) do
      owned[m[1]] = owned[m[1]] or GL.Owned(m[1])
      if owned[m[1]] < m[2] then return false end
    end
    return true
  end
  for _, r in ipairs(self:All()) do
    GL.Yield()
    if (opts.prof == "All" or r.prof == opts.prof)
       and (not opts.knownOnly or (known[r.prof] and known[r.prof][r.spell]))
       and (needle == "" or r.name:lower():find(needle, 1, true)) then
      count.matched = count.matched + 1
      local p = sale(prices, r.item)
      local cost, lines, flags, missing = self:Cost(r, opts.knownOnly and known or nil)
      local row = { recipe = r, name = r.name, cost = cost, yield = r.yield, supply = p and p.qty or 0,
                    lines = lines, missing = missing }
      -- where to sell: the auction house (after its cut), a vendor (what it pays, no cut), or whichever pays more
      local to = opts.sellTo or "ah"
      -- (what it would really sell for: a lone listing far over its usual price made crafts look rich, 2.81.0)
      local worth = p and p.min
      if p and not p.tsm and market.items[p.key] then worth = GL.Worth(market.items[p.key]) or worth end
      local ahNet = p and math.floor(worth * r.yield * (1 - cut)) or nil
      local vendor = (to ~= "ah") and self:VendorPays(r.item) or nil
      local vendorNet = vendor and vendor > 0 and math.floor(vendor * r.yield) or nil
      local net
      if to == "vendor" or (to == "best" and vendorNet and (not ahNet or vendorNet >= ahNet)) then
        net, row.sale, row.where = vendorNet, vendor and vendor > 0 and vendor or nil, "vendor"
      else
        net, row.sale, row.where = ahNet, worth, "auction"
        row.tsm = p and p.tsm
      end
      if to ~= "ah" and vendor == nil then row.loading = true end
      if net and cost then
        count.priced = count.priced + 1
        row.profit = net - cost
        row.roi = cost > 0 and row.profit / cost or 0
        if row.where == "auction" and not row.tsm then
          local h = market.history[p.key]
          local usual, samples
          if h then usual, samples = GL.Median(h, true) end
          if usual and samples >= 3 and p.min > usual * 2 then row.warn = "Price is far above usual"
          elseif flags.short then row.warn = "Not enough materials listed"
          elseif p.qty <= 2 then row.warn = "Very few listed" end
        elseif flags.short then row.warn = "Not enough materials listed" end
      elseif not cost then
        count.nomats = count.nomats + 1
      else
        count.unlisted = count.unlisted + 1
      end
      local diff = opts.skillUps and self:Difficulty(r.spell)
      if (not opts.profitOnly or (row.profit and row.profit > 0)) and (not opts.canCraft or craftable(r))
         and (not opts.skillUps or (diff and diff < 3 and known[r.prof] and known[r.prof][r.spell])) then
        out[#out + 1] = row
      end
    end
  end
  local field, desc = opts.sort or "profit", opts.desc ~= false
  table.sort(out, function(a, b)
    local x, y = a[field], b[field]
    if field == "name" then x, y = x:lower(), y:lower() end
    if x == y then -- rows missing this value: the better-known ones first
      if (a.cost == nil) ~= (b.cost == nil) then return b.cost == nil end
      if a.name ~= b.name then return a.name < b.name end
      return a.recipe.spell < b.recipe.spell
    end
    if x == nil or y == nil then return y == nil end
    if desc then return x > y end
    return x < y
  end)
  return out, count.unlisted + count.nomats, count.matched, count
end

-- Materials worth a detailed price check: those of crafts that look profitable at lowest prices.
function Profit:ReagentsWorthChecking()
  local prices, set = priceIndex(), {}
  local function add(lines)
    for _, m in ipairs(lines) do set[m.id] = true; if m.parts then add(m.parts) end end
  end
  for _, r in ipairs(self:All()) do
    GL.Yield()
    local p = sale(prices, r.item)
    if p then
      local cost, lines = self:Cost(r)
      if cost and p.min * r.yield > cost then add(lines) end
    end
  end
  return set
end

-- Crafting fires these constantly, so read a profession window at most every few seconds.
local pending, lastRead = false, {}
local function later()
  if pending then return end
  pending = true
  C_Timer.After(0.5, function()
    local base = C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
    local name = base and base.professionName or "?"
    local wait = (lastRead[name] or -100) + 15 - GetTime()
    if wait > 0 then C_Timer.After(wait, function() pending = false; later() end); return end
    pending = false
    if Profit:ReadWindow() then lastRead[name] = GetTime() end
  end)
end
GL:On("TRADE_SKILL_SHOW", later)
GL:On("TRADE_SKILL_LIST_UPDATE", later)
GL:On("TRADE_SKILL_DATA_SOURCE_CHANGED", later)
