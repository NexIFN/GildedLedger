-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The cheapest way up: instead of one fixed guide, every skill point is priced from today's auction house
-- (and TSM, vendors, your bags), and the recipe that costs least per skill-up wins. It's worked out again
-- whenever prices, your bags or your skill change, so the plan follows the market as you level.
--
-- Which recipes: ones you know, ones a trainer you've visited offered (with its fee and skill), and the ones
-- the bundled guide uses. Recipes only found as drops or on vendors aren't suggested until you've learned them.
--
-- How likely a craft is to give a point: orange always, yellow then green less and less, grey never.
-- The game shows each known recipe's colour in the profession window; every time you open it, the colours
-- at your skill are noted, so the estimates of where each recipe turns yellow and grey get sharper as you play.
local _, GL = ...
local Planner = GL.Planner

local DIFF = { optimal = 0, medium = 1, easy = 2, trivial = 3 }
-- what a craft costs you besides materials (time, a bag slot): breaks ties toward the surer recipe, and keeps a
-- recipe the vendor pays well for from looking like money for nothing
local CRAFT_TIME = 25
local UNPRICED = 1000000 -- a recipe without prices is planned only where nothing priced gives points
local NO_RECIPE = 1e9    -- a skill point no recipe covers
Planner.Z90 = 1.2816     -- crafts enough for 9 runs in 10 (one-sided 90%)

-- recipes with days between crafts are no way to level: one a day
local COOLDOWN = { [18560] = true, [11479] = true, [11480] = true, [17187] = true, [17559] = true, [17560] = true,
  [17561] = true, [17562] = true, [17563] = true, [17564] = true, [17565] = true, [17566] = true, [25146] = true }
function Planner.OnCooldown(spell, name)
  return (spell and COOLDOWN[spell]) or (type(name) == "string" and (name:find("^Transmute") or name == "Mooncloth")) and true or false
end

-- recipes that need a campsite station (put down only at skill 300: Iron Oven, Sewing Machine) are not planned;
-- tools: what a recipe needs in your bags (Blacksmith Hammer, a runed rod ...). Data\ProfessionTools.lua (OneForAll).
-- Data\ProfessionFees.lua: what a trainer charges for a recipe { copper, skill, needs a specialization }, and the ranks
function Planner.Fee(prof, spell)
  local P = GL.PROFESSION_FEES and GL.PROFESSION_FEES[prof]
  return P and P.fees and spell and P.fees[spell] or nil
end
function Planner.RankInfo(prof, name)
  local P = GL.PROFESSION_FEES and GL.PROFESSION_FEES[prof]
  for _, r in ipairs(P and P.ranks or {}) do
    if r[1] == name then return { spell = r[2], cap = r[3], copper = r[4], skill = r[5], level = r[6], item = r.item, quest = r.quest, npcs = r.npcs } end
  end
end
-- recipe items you can't use: a specialization you don't have, or a reputation you don't have yet
local function hasSpell(id) return (IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id)) or false end
function Planner.RecipeBlocked(item)
  if not item then return nil end
  local spec = GL.RECIPE_SPEC and GL.RECIPE_SPEC[item]
  if spec and not hasSpell(spec) then return "specialization" end
  local rep = GL.RECIPE_REP and GL.RECIPE_REP[item]
  if rep and GetFactionInfoByID then
    local ok, _, _, standing = pcall(GetFactionInfoByID, rep[1])
    if ok and standing and standing < rep[2] then return "reputation" end
  end
end
function Planner.NeedsStation(spell) return spell and GL.RECIPE_STATION and GL.RECIPE_STATION[spell] or nil end
local TOOL_NAME = { [12] = "Philosopher's Stone", [14] = "Arclight Spanner", [15] = "Gyromatic Micro-Adjustor", [161] = "Gnomish Army Knife",
  [162] = "Blacksmith Hammer", [165] = "Mining Pick", [166] = "Skinning Knife", [373] = "Runed Copper Rod", [374] = "Runed Silver Rod",
  [375] = "Runed Golden Rod", [376] = "Runed Truesilver Rod", [377] = "Runed Arcanite Rod" }
-- the tool a recipe needs: name, whether you have one that fits (an item fits a category of the same type when its mask
-- covers the category's), and an item that would do
function Planner.Tool(spell)
  local cat = spell and GL.RECIPE_TOOLS and GL.RECIPE_TOOLS[spell]
  local plain = spell and GL.RECIPE_TOOL_ITEMS and GL.RECIPE_TOOL_ITEMS[spell]
  if plain then return GL.ItemName(plain), GL.Owned(plain) > 0, plain end
  if not cat then return nil end
  local want = GL.TOOL_CATS[cat]
  local fit
  for item, c in pairs(GL.TOOL_ITEMS or {}) do
    local have = GL.TOOL_CATS[c]
    if have and want and have[1] == want[1] and math.floor(have[2] / 1) % 1 == 0 then
      -- the item's mask must cover every bit of the category's
      local ok, a, b = true, have[2], want[2]
      while b > 0 do
        if b % 2 == 1 and a % 2 ~= 1 then ok = false; break end
        a, b = math.floor(a / 2), math.floor(b / 2)
      end
      if ok then
        if GL.Owned(item) > 0 then return TOOL_NAME[cat] or GL.ItemName(item), true, item end
        if not fit or (GL.TOOL_BOP[fit] and not GL.TOOL_BOP[item]) then fit = item end
      end
    end
  end
  return TOOL_NAME[cat] or "a tool", false, fit
end

-- recipes you told the planner to leave out, per profession (every character)
function Planner:Skipped(prof)
  if type(GL.db.levelSkip) ~= "table" then GL.db.levelSkip = {} end
  if type(GL.db.levelSkip[prof]) ~= "table" then GL.db.levelSkip[prof] = {} end -- (an old or damaged entry starts over)
  return GL.db.levelSkip[prof]
end
function Planner:SetSkipped(prof, name, on) self:Skipped(prof)[name] = on and true or nil end
function Planner:SkippedCount(prof) local n = 0; for _ in pairs(self:Skipped(prof)) do n = n + 1 end; return n end

local function colors() GL.db.recipeColors = GL.db.recipeColors or {}; return GL.db.recipeColors end

-- the game told us this recipe's colour at this skill
function Planner:Observe(spell, difficulty, skill)
  if not (spell and skill) then return end
  local d = type(difficulty) == "number" and difficulty or DIFF[difficulty]
  if not d then return end
  local o = colors()[spell] or {}
  if d == 0 then o.yLo = math.max(o.yLo or 0, skill + 1)                       -- still orange: yellow starts later
  elseif d == 1 then o.yHi = math.min(o.yHi or 999, skill); o.gLo = math.max(o.gLo or 0, skill + 1)
  elseif d == 2 then o.yHi = math.min(o.yHi or 999, skill); o.gLo = math.max(o.gLo or 0, skill + 1); o.green = true
  else o.gHi = math.min(o.gHi or 999, skill) end                                -- grey: no more points
  o.at, o.atColor = skill, d
  colors()[spell] = o
end

-- a trainer listed this recipe: what skill it needs and what it costs to learn
function Planner:NoteTrainerRecipe(prof, name, skill, fee, npc)
  if not (prof and name) then return end
  GL.db.trainerRecipes = GL.db.trainerRecipes or {}
  local p = GL.db.trainerRecipes[prof] or {}
  local npcs = p[name] and p[name].npcs or {}
  if npc then npcs[npc] = true end
  p[name] = { skill = skill or 0, fee = fee or 0, npcs = npcs }
  GL.db.trainerRecipes[prof] = p
end

-- where a recipe turns yellow and grey: estimated from the skill it's learned at, then fitted to what
-- the game has shown and what the guide relies on
local function thresholds(c)
  local L = c.learn
  local Y = L + (L < 100 and 20 or 15)
  local G = L + (L < 100 and 55 or 40)
  local o = c.spell and colors()[c.spell]
  if o and o.gHi and o.gHi <= L then L = o.gHi - 1 end
  local yLo, yHi, gLo, gHi = L + 1, 999, L + 2, 999
  -- the guide uses it up to here, so it's probably not grey before; what the game showed wins
  if c.guideTo then gLo = math.max(gLo, math.min(c.guideTo + 1, o and o.gHi or 999)) end
  local seen = false
  if o then
    seen = true
    yLo, yHi = math.max(yLo, o.yLo or 0), math.min(yHi, o.yHi or 999)
    gLo, gHi = math.max(gLo, o.gLo or 0), math.min(gHi, o.gHi or 999)
  end
  yHi = math.min(yHi, gHi - 1)       -- it can't still be yellow where it's grey
  if yHi < yLo then yLo = yHi end
  Y = math.max(yLo, math.min(Y, yHi))
  gLo = math.max(gLo, Y + 1)
  if gHi < gLo then gHi = gLo end
  G = math.max(gLo, math.min(G, gHi))
  local sure = o and o.yHi and o.gHi and true or false
  return Y, G, sure, seen
end

local function chance(c, s)
  if s < c.learn then return nil end
  local o = c.spell and colors()[c.spell]
  if o and o.at == s then -- the game showed this exact skill
    if o.atColor == 0 then return 1 elseif o.atColor == 3 then return 0 end
  end
  if s < c.Y then return 1 end
  if s >= c.G then return 0 end
  return (c.G - s) / (c.G - c.Y)
end
Planner.Chance = chance

-- every recipe worth considering for a profession, with its price per craft right now
function Planner:Candidates(prof)
  local known = GL.Profit:Known()[prof] or {}
  local taught = (GL.db.trainerRecipes or {})[prof] or {}
  local guide = {}
  for _, step in ipairs(GL.Routes[prof] or {}) do
    for _, option in ipairs(step) do
      for _, p in ipairs(option) do
        local g = guide[p.name]
        if g then g.from, g.to = math.min(g.from, p.from), math.max(g.to, p.to)
        else guide[p.name] = { from = p.from, to = p.to, source = p.source, mats = p.mats, note = p.note, recipeAH = p.recipeAH } end
      end
    end
  end
  -- a recipe item you could get right now (auction house, a vendor you've seen, your bags): what it costs
  local function recipePrice(id)
    if not id then return nil end
    if GL.Owned(id) > 0 then return 0 end
    local s = { stock = {}, owned = {}, ah = {}, vendor = {}, make = {}, used = {}, est = {}, short = {}, missing = {} }
    local _, cost, rank = self:Acquire(s, id, 1, prof, 4)
    if rank and rank < 2 then return cost end
  end
  local out, used, spells = {}, {}, {}
  local skip = self:Skipped(prof)
  local function add(c)
    if not c.learn or #c.mats == 0 then return end
    if skip[c.name] or self.OnCooldown(c.spell, c.name) or Planner.NeedsStation(c.spell) then return end
    if c.spell and GL.CRAFT_COOLDOWN and GL.CRAFT_COOLDOWN[c.spell] then return end
    if c.recipeAH and not c.known and Planner.RecipeBlocked(c.recipeAH) then return end
    c.Y, c.G, c.sure, c.seen = thresholds(c)
    out[#out + 1] = c
  end
  for _, r in ipairs(GL.Profit:All()) do
    if r.prof == prof then
      spells[r.spell] = true
      local isKnown, t, g = known[r.spell], taught[r.name], guide[r.name]
      -- a recipe every trainer teaches (Data\ProfessionFees.lua), with its fee, unless it needs a specialization
      local fee = not t and Planner.Fee(prof, r.spell)
      if fee and not fee[3] then t = { skill = fee[2], fee = fee[1], data = true } end
      local buy = not isKnown and not t and not g and recipePrice(r.recipeItem)
      if buy then
        used[r.name] = true
        add({ spell = r.spell, name = r.name, item = r.item, yield = r.yield or 1, learn = r.skill or 1, known = false, fee = 0,
              mats = r.mats, source = "Recipe: " .. (GL.ItemName(r.recipeItem) or "recipe item"), recipeAH = r.recipeItem, recipeCost = buy })
      elseif isKnown or t or g then
        used[r.name] = true
        local learn = (t and t.skill and t.skill > 0 and t.skill) or (r.skill and r.skill > 0 and r.skill) or (g and g.from)
        local o = colors()[r.spell]
        if not learn and isKnown and o then learn = math.min(o.at or 1, o.yLo and o.yLo - 1 or 999) end
        if not learn and isKnown then learn = 1 end
        add({ spell = r.spell, name = r.name, item = r.item, yield = r.yield or 1, learn = learn, known = isKnown and true or false,
              fee = (not isKnown and t and t.fee) or 0, mats = r.mats, guideTo = g and g.to,
              source = isKnown and "You know it" or t and "Trainer" or g and g.source or "Trainer", note = g and g.note,
              recipeAH = not isKnown and g and g.recipeAH or nil })
      end
    end
  end
  -- recipes only in the WoW Forever profession data (enchants that make no item)
  for name, d in pairs((GL.PROFESSION_DATA or {})[prof] or {}) do
    if not spells[d.spellID] and not used[name] then
      local isKnown = known[d.spellID]
      local buy = not isKnown and recipePrice(d.recipeItemID)
      if isKnown or buy then
        used[name] = true
        local mats = {}
        for id, n in pairs(d.reagents or {}) do mats[#mats + 1] = { id, n } end
        table.sort(mats, function(a, b) return a[1] < b[1] end)
        add({ spell = d.spellID, name = name, item = d.craftedItemID, yield = 1, learn = d.requiredSkill or 1, known = isKnown and true or false,
              fee = 0, mats = mats, source = isKnown and "You know it" or ("Recipe: " .. (GL.ItemName(d.recipeItemID) or "recipe item")),
              recipeAH = not isKnown and d.recipeItemID or nil, recipeCost = buy or nil })
      end
    end
  end
  -- guide steps whose recipe isn't in the recipe list
  for name, g in pairs(guide) do
    if not used[name] then
      local mats = {}
      for id, n in pairs(g.mats) do mats[#mats + 1] = { id, n } end
      table.sort(mats, function(a, b) return a[1] < b[1] end)
      add({ name = name, learn = g.from, mats = mats, guideTo = g.to, source = g.source, note = g.note, recipeAH = g.recipeAH, fee = 0, yield = 1 })
    end
  end
  return out
end

-- price of one craft: materials the cheapest way (bags, vendor, auction house, or crafting the parts),
-- less what the vendor pays for the result
function Planner:UnitCost(c, prof)
  local BATCH = 10
  local s = { stock = {}, owned = {}, ah = {}, vendor = {}, make = {}, used = {}, est = {}, short = {}, missing = {} }
  local total, rank = 0, 0
  for _, m in ipairs(c.mats) do
    local cost, r
    s, cost, r = self:Acquire(s, m[1], m[2] * BATCH, prof, 1)
    total, rank = total + cost, math.max(rank, r or 0)
  end
  local unit = total / BATCH
  c.back = 0
  if c.item and GL.settings.levelSellBack ~= false then
    c.back = (GL.Profit:VendorPays(c.item) or 0) * (c.yield or 1)
    unit = unit - c.back
  end
  c.unit, c.rank = unit, rank
  return unit, rank
end

-- The cheapest way through every skill point. best[s] is the least it costs to reach skill s; run[c][s] the least
-- with recipe c being crafted at that point, so its fee or recipe is paid once when you start it, not again for
-- every point. One pass up the skill points, then back down to read the route.
function Planner:Cheapest(prof, skill, target)
  local cands = self:Candidates(prof)
  if #cands == 0 then return nil end
  for _, c in ipairs(cands) do self:UnitCost(c, prof) end

  local best, came, run, how = { [skill] = 0 }, {}, {}, {}
  for _, c in ipairs(cands) do run[c], how[c] = {}, {} end
  for s = skill, target - 1 do
    local b = best[s]
    local nb, nc
    for _, c in ipairs(cands) do
      local ch = chance(c, s)
      if ch and ch > 0 then
        local per = (c.rank < 2 and math.max(c.unit or 0, 0) or UNPRICED) + CRAFT_TIME
        local fresh = b + (c.fee or 0) + (c.recipeCost or 0)
        local prev = run[c][s]
        local base, kept = fresh, false
        if prev and prev <= fresh then base, kept = prev, true end
        local v = base + per / ch
        run[c][s + 1], how[c][s + 1] = v, kept
        if not nb or v < nb then nb, nc = v, c end
      end
    end
    if not nb then nb = b + NO_RECIPE end
    best[s + 1], came[s + 1] = nb, nc
  end
  -- back down: which recipe made each point
  local picks, s = {}, target
  while s > skill do
    local c = came[s]
    if not c then
      picks[s - skill] = { s = s - 1 }
      s = s - 1
    else
      repeat
        picks[s - skill] = { s = s - 1, c = c, ch = chance(c, s - 1) }
        local kept = how[c][s]
        s = s - 1
      until not kept or s <= skill
    end
  end

  -- runs of points with the same recipe become steps
  local segs, totalVar = {}, 0
  local i = 1
  while i <= #picks do
    local c, j, expect, var, lo, hi = picks[i].c, i, 0, 0, 1, 0
    while j <= #picks and picks[j].c == c do
      if c then
        local ch = picks[j].ch
        expect, var = expect + 1 / ch, var + (1 - ch) / (ch * ch)
        lo, hi = math.min(lo, ch), math.max(hi, ch)
      end
      j = j + 1
    end
    segs[#segs + 1] = { c = c, from = picks[i].s, to = picks[j - 1].s + 1, expect = expect, var = var, lo = lo, hi = hi }
    totalVar = totalVar + var
    i = j
  end
  -- Bad luck: each craft is a coin toss, so the expected count runs short about half the time. The extra crafts
  -- that cover 9 runs in 10 go where the luck is (yellow and green steps), none to sure orange ones.
  local buffer = self.Z90 * math.sqrt(totalVar)
  local safeMode = GL.settings.levelSafe ~= false

  local plan = { rows = {}, total = 0, rank = 0, prof = prof, mode = "cheapest", gaps = 0, skipped = self:SkippedCount(prof) }
  local st = { stock = {}, owned = {}, ah = {}, vendor = {}, make = {}, used = {}, est = {}, short = {}, missing = {} }
  for _, g in ipairs(segs) do
    local c, from, to = g.c, g.from, g.to
    if not c then
      plan.gaps = plan.gaps + (to - from)
      plan.rows[#plan.rows + 1] = { from = from, to = to, name = "No recipe known for this range", crafts = 0, source = "Visit a trainer to see more recipes",
                                    cost = 0, rank = 2, mats = {}, gap = true }
    else
      local crafts = math.max(1, math.ceil(g.expect - 1e-9))
      local safe = math.max(crafts, math.ceil(g.expect + (totalVar > 0 and buffer * g.var / totalVar or 0) - 1e-9))
      local buy = safeMode and safe or crafts
      local row = { from = from, to = to, name = c.name, crafts = crafts, safe = safe, buy = buy, source = c.source, note = c.note, cost = 0, rank = 0, mats = {},
                    estimate = not c.sure, chanceLo = g.lo, chanceHi = g.hi, per = c.unit, back = c.back, fee = c.fee, known = c.known,
                    spell = c.spell, item = c.item }
      for _, m in ipairs(c.mats) do
        local need, cost, r = m[2] * buy
        st, cost, r = self:Acquire(st, m[1], need, prof, 1)
        row.cost, row.rank = row.cost + cost, math.max(row.rank, r or 0)
        row.mats[#row.mats + 1] = { id = m[1], n = need, cost = cost, rank = r or 0 }
      end
      if c.recipeAH and not c.boughtRecipe then
        local cost, r
        st, cost, r = self:Acquire(st, c.recipeAH, 1, prof, 1)
        row.cost, row.rank = row.cost + cost, math.max(row.rank, r or 0)
        row.mats[#row.mats + 1] = { id = c.recipeAH, n = 1, cost = cost, rank = r or 0 }
        c.boughtRecipe = true
      end
      if (c.fee or 0) > 0 and not c.paid then row.cost = row.cost + c.fee; c.paid = true; row.feeHere = c.fee end
      row.sale = (c.back or 0) * crafts
      row.cost = row.cost - row.sale
      plan.rows[#plan.rows + 1] = row
      plan.total, plan.rank = plan.total + row.cost, math.max(plan.rank, row.rank)
    end
  end
  plan.shop = self:ShopList(st)
  plan.built = GetTime()
  return plan
end

-- the recipe to craft right now, at your current skill (for the reminder in chat)
function Planner:Now(prof, skill)
  local plan = self:Cheapest(prof, skill, math.min(skill + 40, 300))
  local row = plan and plan.rows[1]
  return row and not row.gap and row or nil
end
