-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The gear planner's long view (2.52.0): your upgrade path from your level to 60 (what to pick up at which level, slot
-- by slot), and gear sets - save what you wear, save the planner's picks as a wish list, see where each piece is,
-- equip a set in one click and compare it with what you have on.
local _, GL = ...
local Gear = GL.Gear

-- ---------------------------------------------------------------- the upgrade path
Gear.PATH_WINDOW = 16 -- an item stays in the running this many levels after you can wear it
local function sourcesFor(rec, faction)
  local out = {}
  for _, s in ipairs(GL.ItemDB.Sources(rec, faction)) do if Gear.Allowed(s) then out[#out + 1] = s end end
  return out
end
-- Every level from `from` to `to`: the best item per slot you can have by then. Returns the levels where something
-- changes: { { level, slot (index in Gear.Slots), item, prev, gain (score), pct } ... } plus the start (vs what you wear).
-- Runs as a background job (it yields).
function Gear:Path(class, role, from, to)
  Gear.UseSpecs()
  local weights = (Gear.Roles[class][role] or Gear.Roles[class][1])[2]
  local DB = GL.ItemDB
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local idx = DB.ByReq()
  local pool = {}  -- slot index -> { item ... }
  for i = 1, #self.Slots do pool[i] = {} end
  local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local n = 0
  local function place(it)
    for i, slot in ipairs(self.Slots) do
      if slot[3][it.inv] and (i ~= 14 or Gear.OffHandOK(class, it.inv)) then table.insert(pool[i], it) end
    end
  end
  for req = 0, to do
    for _, id in ipairs(idx[req] or {}) do
      local rec = DB.Get(id)
      if rec and rec.inv and Gear.CanUse(class, math.max(req, 1), id) then
        local srcs = sourcesFor(rec, faction)
        if #srcs > 0 then
          local _, link = getInfo(id)
          if rec.live and not link then GL.Load(id) end
          place({ id = id, rec = rec, link = link, req = req, inv = rec.inv, name = rec.name, quality = rec.quality, sources = srcs })
        end
      end
      n = n + 1
      if n % 60 == 0 then GL.Yield() end
    end
  end
  -- Questie's items the database doesn't have (WoW Forever's new gear), once the game has sent them
  local Src = GL.GearSources
  if Src and Src.items then
    for id, it in pairs(Src.items) do
      if not DB.Get(id) and it.sources and #it.sources > 0 then
        local name, link, quality, _, minLevel = getInfo(id)
        local loc = Gear.Instant(id)
        if name and loc and (minLevel or 0) <= to and Gear.CanUse(class, math.max(minLevel or 1, 1), id) then
          local srcs = {}
          for _, s in ipairs(it.sources) do if Gear.Allowed(s) then srcs[#srcs + 1] = s end end
          if #srcs > 0 then place({ id = id, link = link, req = minLevel or 0, inv = loc, name = name, quality = quality or 2, sources = srcs }) end
        end
      end
      n = n + 1
      if n % 60 == 0 then GL.Yield() end
    end
  end
  local function scoreAt(it, L) return Gear.ItemScore(it.id, it.link, weights, L, class) end
  -- what you wear now, per slot (rings and trinkets: both)
  local worn = {}
  for i, slot in ipairs(self.Slots) do
    worn[i] = {}
    for _, inv in ipairs(slot[2]) do
      local link = GetInventoryItemLink and GetInventoryItemLink("player", inv)
      local id = link and tonumber(tostring(link):match("item:(%d+)"))
      if id then worn[i][#worn[i] + 1] = { id = id, link = link, score = scoreAt({ id = id, link = link }, from), worn = true } end
    end
  end
  local events, prev = {}, {}
  for L = from, to do
    local best = {}
    for i, slot in ipairs(self.Slots) do
      local pair = #slot[2] > 1
      local top1, top2
      for _, it in ipairs(pool[i]) do
        if it.req <= L and it.req >= L - Gear.PATH_WINDOW then
          local sc = scoreAt(it, L)
          if sc > 0 then
            local e = { it = it, score = sc }
            if not top1 or sc > top1.score then top1, top2 = e, top1
            elseif pair and (not top2 or sc > top2.score) and not (it.rec and it.rec.unique and top1.it.id == it.id) then top2 = e end
          end
        end
        n = n + 1
        if n % 80 == 0 then GL.Yield() end
      end
      best[i] = { top1, pair and top2 or nil }
    end
    -- hands: a one-hander counts with the best off hand, a two-hander alone
    local mh, oh = best[13][1], best[14][1]
    if mh and oh and mh.it.inv ~= "INVTYPE_2HWEAPON" then mh.combo = mh.score + oh.score end
    for i in ipairs(self.Slots) do
      for k = 1, 2 do
        local e = best[i][k]
        local before = prev[i] and prev[i][k]
        local base = before or (L == from and worn[i][k]) or nil
        if e and (not before or before.it.id ~= e.it.id) then
          local baseScore = base and (base.score or 0) or 0
          if not base or e.score > baseScore * 1.005 then
            -- (an upgrade at the start only counts if it beats what you wear)
            local wornNow = L == from and worn[i][k] and worn[i][k].id == e.it.id
            if not wornNow then
              events[#events + 1] = { level = L, slot = i, pick = k, item = e.it, score = e.score, prev = base and (base.it or base),
                gain = e.score - baseScore, pct = baseScore > 0 and (e.score - baseScore) / baseScore or nil, start = L == from }
            end
          end
        end
      end
      prev[i] = { best[i][1] or (prev[i] and prev[i][1]), best[i][2] or (prev[i] and prev[i][2]) }
    end
  end
  return { events = events, from = from, to = to, class = class, role = role }
end

-- ---------------------------------------------------------------- gear sets
local Sets = {}
GL.GearSets = Sets
-- inventory slots in the order the character sheet shows them
Sets.SLOTS = { { 1, "Head" }, { 2, "Neck" }, { 3, "Shoulders" }, { 15, "Back" }, { 5, "Chest" }, { 9, "Wrists" }, { 10, "Hands" },
  { 6, "Waist" }, { 7, "Legs" }, { 8, "Feet" }, { 11, "Ring 1" }, { 12, "Ring 2" }, { 13, "Trinket 1" }, { 14, "Trinket 2" },
  { 16, "Main hand" }, { 17, "Off hand" }, { 18, "Ranged" } }
function Sets:Store()
  GL.db.gearSets = GL.db.gearSets or {}
  return (GL.MyEntry(GL.db.gearSets, function() return {} end))
end
function Sets:List() return self:Store() end
local function idOf(link) return link and tonumber(tostring(link):match("item:(%d+)")) end
Sets.IdOf = idOf
function Sets:SaveWorn(name, role)
  local items = {}
  for _, s in ipairs(self.SLOTS) do
    local link = GetInventoryItemLink and GetInventoryItemLink("player", s[1])
    if link then items[s[1]] = link end
  end
  local list = self:Store()
  list[#list + 1] = { name = name or ("Set " .. (#list + 1)), role = role, items = items, made = time and time() or 0, kind = "worn" }
  GL:Fire("GEAR_SETS_CHANGED")
  return #list
end
-- the planner's top pick for every slot (a wish list to work towards)
function Sets:SaveBest(lists, name, role)
  if not lists then return nil end
  local items = {}
  local function link(it) return it.link or ("item:" .. it.id) end
  local function firstNow(list, skip)
    for _, it in ipairs(list or {}) do if not it.soon and it.id ~= skip then return it end end
  end
  local map = { [1] = 1, [2] = 2, [3] = 3, [4] = 15, [5] = 5, [6] = 9, [7] = 10, [8] = 6, [9] = 7, [10] = 8 }
  for i, inv in pairs(map) do local it = firstNow(lists[i]); if it then items[inv] = link(it) end end
  local r1 = firstNow(lists[11]); local r2 = firstNow(lists[11], r1 and r1.id)
  if r1 then items[11] = link(r1) end
  if r2 then items[12] = link(r2) end
  local t1 = firstNow(lists[12]); local t2 = firstNow(lists[12], t1 and t1.id)
  if t1 then items[13] = link(t1) end
  if t2 then items[14] = link(t2) end
  local mh = firstNow(lists[13])
  if mh then
    items[16] = link(mh)
    if mh.inv ~= "INVTYPE_2HWEAPON" then local oh = (mh.withOH and mh.withOH.id ~= mh.id) and mh.withOH or firstNow(lists[14], mh.id); if oh then items[17] = link(oh) end end
  end
  local rg = firstNow(lists[15]); if rg then items[18] = link(rg) end
  local list = self:Store()
  list[#list + 1] = { name = name or "Best in slot", role = role, items = items, made = time and time() or 0, kind = "plan" }
  GL:Fire("GEAR_SETS_CHANGED")
  return #list
end
function Sets:Delete(i)
  local list = self:Store()
  if list[i] then table.remove(list, i); GL:Fire("GEAR_SETS_CHANGED") end
end
function Sets:Rename(i, name)
  local set = self:Store()[i]
  if set and name and name ~= "" then set.name = name; GL:Fire("GEAR_SETS_CHANGED") end
end
-- where a set's piece is: worn, in your bags (or bank), or still to get
function Sets:Where(inv, link)
  local id = idOf(link)
  if not id then return "empty" end
  local wornLink = GetInventoryItemLink and GetInventoryItemLink("player", inv)
  if idOf(wornLink) == id then return "worn" end
  for _, s in ipairs(self.SLOTS) do
    local other = GetInventoryItemLink and GetInventoryItemLink("player", s[1])
    if idOf(other) == id then return "worn" end
  end
  local bags = (C_Item and C_Item.GetItemCount or GetItemCount)
  local inBags = bags and bags(id, false) or 0
  if inBags > 0 then return "bags" end
  if GL.Owned(id) > 0 then return "bank" end
  return "missing"
end
-- put the set on: everything you have with you goes on; says what's missing. Not in combat.
function Sets:Equip(i)
  local set = self:Store()[i]
  if not set then return end
  if InCombatLockdown and InCombatLockdown() then GL:Print("Not in combat - try again after the fight."); return end
  local missing, done = {}, 0
  for _, s in ipairs(self.SLOTS) do
    local link = set.items[s[1]]
    if link then
      local where = self:Where(s[1], link)
      if where == "bags" and EquipItemByName then
        pcall(EquipItemByName, link, s[1]); done = done + 1
      elseif where == "bank" or where == "missing" then
        missing[#missing + 1] = (link:match("%[(.-)%]") or GL.ItemName(idOf(link)) or "?") .. (where == "bank" and " (in the bank)" or "")
      end
    end
  end
  GL:Print(("%s: %d piece%s put on.%s"):format(set.name, done, done == 1 and "" or "s",
    #missing > 0 and (" Still to get: " .. table.concat(missing, ", ")) or ""))
end
-- a set's total score, and per slot against what you wear
function Sets:Compare(i, weights, level, class)
  local set = self:Store()[i]
  if not set then return nil end
  local rows, total, wornTotal = {}, 0, 0
  for _, s in ipairs(self.SLOTS) do
    local link = set.items[s[1]]
    local wornLink = GetInventoryItemLink and GetInventoryItemLink("player", s[1])
    local sc = link and Gear.ItemScore(idOf(link), link:find("|H") and link or nil, weights, level, class) or 0
    local wsc = wornLink and Gear.ItemScore(idOf(wornLink), wornLink, weights, level, class) or 0
    total, wornTotal = total + sc, wornTotal + wsc
    rows[#rows + 1] = { inv = s[1], slot = s[2], link = link, id = idOf(link), score = sc, wornLink = wornLink, worn = wsc,
      where = link and self:Where(s[1], link) or "empty" }
  end
  return rows, total, wornTotal
end
