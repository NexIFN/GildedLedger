-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Recipe Finder: every recipe of a profession you haven't learned, the skill it needs, and where to get it -
-- a trainer you've visited (with its fee), the recipe item's vendors or the creatures that drop it (from Questie,
-- read in the game), or the auction house when one is listed. Go sends the arrow to the nearest of them.
local _, GL = ...
local RF = {}
GL.RecipeFinder = RF
local Nav = GL.Nav

-- what a profession's recipe items are called: "Plans: Thorium Belt" teaches "Thorium Belt"
RF.PREFIX = { Alchemy = { "Recipe" }, Cooking = { "Recipe" }, Blacksmithing = { "Plans" }, Leatherworking = { "Pattern" },
  Tailoring = { "Pattern" }, Engineering = { "Schematic" }, Enchanting = { "Formula" }, ["First Aid"] = { "Manual" },
  Mining = { "Plans" }, Poisons = { "Recipe" } }

local function lib() return GL.GearSources and GL.GearSources.Lib and GL.GearSources.Lib() end
local function get(kind, id, key) local Src = GL.GearSources; return Src and Src.Get and Src.Get(kind, id, key) end

-- recipe items by what they teach, read once a session from Questie in the background: [prefix][name] = itemID
function RF:Index(done)
  if self.index then if done then done() end; return end
  if done then self.waiters = self.waiters or {}; table.insert(self.waiters, done) end
  if self.building then return end
  local L = lib()
  local function finish()
    local w = self.waiters or {}
    self.waiters, self.building = nil, false
    for _, fn in ipairs(w) do fn() end
  end
  if not (L and L.Item and L.Item.GetAllIds) then self.index = {}; return finish() end
  self.building = true
  GL.Run("recipeindex", function()
    local ok, ids = pcall(L.Item.GetAllIds, true)
    local index = {}
    if ok and type(ids) == "table" then
      for id in pairs(ids) do
        GL.Yield()
        local name = get("Item", id, "name")
        local prefix, rest
        if type(name) == "string" then prefix, rest = name:match("^(%a+): (.+)$") end
        if prefix and rest then
          index[prefix] = index[prefix] or {}
          index[prefix][rest] = index[prefix][rest] or id
        end
      end
    end
    self.index = index
    finish()
  end)
end

local function mySide()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end
local function friendly(npc)
  local side, f = mySide(), get("Npc", npc, "friendlyToFaction")
  return not side or not f or tostring(f):find(side, 1, true) ~= nil
end

-- the recipe item that teaches a recipe: the profession data's, else by name
function RF.RecipeItem(prof, name, spell)
  for _, d in pairs((GL.PROFESSION_DATA or {})[prof] or {}) do
    if d.spellID == spell and d.recipeItemID then return d.recipeItemID end
  end
  local index = RF.index or {}
  for _, prefix in ipairs(RF.PREFIX[prof] or {}) do
    local id = index[prefix] and index[prefix][name]
    if id then return id end
  end
end

-- How to get one recipe: { kind = trainer / vendor / drop / auction / unknown, where, points, price, fee, item }
function RF.Source(prof, r)
  local src = { kind = "unknown", where = "Where to learn it: not known yet", points = {} }
  -- a trainer you've visited
  local taught = ((GL.db.trainerRecipes or {})[prof] or {})[r.name]
  if taught then
    src.kind, src.fee = "trainer", taught.fee
    local names = {}
    for npc in pairs(taught.npcs or {}) do
      local t = GL.db.trainers and GL.db.trainers[npc]
      if t and t.map then src.points[#src.points + 1] = { map = t.map, x = t.x, y = t.y, label = t.name } end
      for _, p in ipairs(Nav.Points("npc", npc, t and t.name)) do src.points[#src.points + 1] = p end
      names[#names + 1] = t and t.name or get("Npc", npc, "name") or "a trainer"
    end
    src.where = ("Trainer%s%s"):format(#names > 0 and (": " .. names[1]) or "", (taught.fee or 0) > 0 and ("  (" .. GL.Money(taught.fee, true) .. ")") or "")
    return src
  end
  local item = RF.RecipeItem(prof, r.name, r.spell)
  if not item then return src end
  src.item = item
  src.price = GL.AuctionPrice and GL.AuctionPrice(item)
  -- vendors that sell the recipe item (your side)
  local vendors = {}
  for _, npc in ipairs(get("Item", item, "vendors") or {}) do
    if friendly(npc) then vendors[#vendors + 1] = npc end
  end
  if #vendors > 0 then
    src.kind = "vendor"
    local first = get("Npc", vendors[1], "name") or "a vendor"
    local zone = get("Npc", vendors[1], "zoneID")
    local zname = zone and Nav.AreaName(zone)
    src.where = ("Sold by %s%s%s"):format(first, zname and (" in " .. zname) or "", #vendors > 1 and ("  +%d more"):format(#vendors - 1) or "")
    for _, npc in ipairs(vendors) do for _, p in ipairs(Nav.Points("npc", npc, get("Npc", npc, "name"))) do src.points[#src.points + 1] = p end end
    return src
  end
  if src.price then
    src.kind, src.where = "auction", ("Auction house: %s"):format(GL.Money(src.price, true))
  end
  local drops = get("Item", item, "npcDrops") or {}
  if #drops > 0 then
    if src.kind ~= "auction" then src.kind = "drop" end
    local first = get("Npc", drops[1], "name") or "a creature"
    local where = #drops > 6 and "Drops from creatures all over" or ("Drops from %s%s"):format(first, #drops > 1 and ("  +%d more"):format(#drops - 1) or "")
    src.where = src.kind == "auction" and (src.where .. ",  or " .. where:lower()) or where
    if #drops <= 6 then
      for _, npc in ipairs(drops) do for _, p in ipairs(Nav.Points("npc", npc, get("Npc", npc, "name"))) do src.points[#src.points + 1] = p end end
    end
  elseif src.kind == "unknown" then
    src.where = ("Recipe item: %s"):format(GL.ItemName(item))
  end
  return src
end

-- Everything for one profession: { known, total, rows = the recipes you're missing }
function RF:Missing(prof, skill)
  local known = GL.Profit:Known()[prof] or {}
  local out = { known = 0, total = 0, rows = {} }
  local seen = {}
  for _, r in ipairs(GL.Profit:All()) do
    if r.prof == prof and not seen[r.name] then
      seen[r.name] = true
      out.total = out.total + 1
      if known[r.spell] then out.known = out.known + 1
      else
        local src = RF.Source(prof, r)
        local taught = ((GL.db.trainerRecipes or {})[prof] or {})[r.name]
        local need = (taught and taught.skill and taught.skill > 0 and taught.skill) or (r.skill and r.skill > 0 and r.skill) or nil
        out.rows[#out.rows + 1] = { name = r.name, spell = r.spell, item = r.item, skill = need, src = src,
                                    now = skill and need and need <= skill or false }
      end
    end
  end
  local order = { trainer = 1, vendor = 2, auction = 3, drop = 4, unknown = 5 }
  table.sort(out.rows, function(a, b)
    local sa, sb = a.skill or 999, b.skill or 999
    if sa ~= sb then return sa < sb end
    if order[a.src.kind] ~= order[b.src.kind] then return order[a.src.kind] < order[b.src.kind] end
    return a.name < b.name
  end)
  return out
end

-- the arrow to the nearest place for a recipe
function RF.Go(prof, row)
  local src = row.src
  if #src.points == 0 then
    if src.kind == "auction" and src.item then GL:Print(("%s is on the auction house for %s."):format(GL.ItemName(src.item), GL.Money(src.price, true))) end
    return false
  end
  GL.db.trip = { name = row.name, title = prof .. " recipe", points = src.points,
                 text = ("Get %s: %s"):format(row.name, src.where) }
  GL.settings.arrow = true
  GL:Fire("TRIP_CHANGED")
  return true
end
