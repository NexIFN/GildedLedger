-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Things to collect: Library Books, Tarnished Undermine Reals and Merchant's Favor.
-- Nothing here is a copied list: the books are found in Questie's database (the librarian's quests and where each book
-- lies), and the Reals and the Favor are learned as you play (which bosses give Reals, what the rewards cost, what each
-- crate is worth and which bundles it takes).
local _, GL = ...
local Q = GL.QoL
local Nav = GL.Nav
local Src = GL.GearSources
local CO = {}
GL.Collect = CO
GL.Register("QUEST_TURNED_IN", "CURRENCY_DISPLAY_UPDATE", "LOOT_READY")

local function lib() return Src and Src.Lib and Src.Lib() end
local function done(q) return q and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(q) or false end
local function npcOf(guid)
  guid = Q.Plain(guid)
  if type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
  return kind == "Creature" and tonumber(id) or nil
end
local function today()
  local left = GetQuestResetTime and GetQuestResetTime()
  local now = (GetServerTime and GetServerTime()) or time()
  if type(left) == "number" and left > 0 and left <= 86400 then return math.floor((now + left) / 86400) end -- the next reset names the day
  return math.floor(now / 86400)
end
CO.Today = today

-- ================================================================== Library Books
-- The librarian is whoever takes "Friend of the Library"; every other quest of theirs that asks for one item is a book.
function CO.Books(cb)
  if CO.books then if cb then cb(CO.books) end; return end
  CO.waiting = CO.waiting or {}
  if cb then CO.waiting[#CO.waiting + 1] = cb end
  if CO.building then return end
  local L = lib()
  local function finish(list)
    CO.books, CO.building = list, nil
    local w = CO.waiting or {}; CO.waiting = nil
    for _, f in ipairs(w) do f(list) end
  end
  if not (L and L.Quest and L.Quest.GetAllIds) then CO.noDB = true; finish({}); return end
  CO.building = true
  local get = Src.Get
  GL.Run("books", function()
    local ok, ids = pcall(L.Quest.GetAllIds, true)
    ids = ok and type(ids) == "table" and ids or {}
    local librarians, tiers = {}, {}
    for id in pairs(ids) do
      GL.Yield()
      local name = get("Quest", id, "name")
      if type(name) == "string" and name:find("Friend of the Library", 1, true) then
        tiers[#tiers + 1] = id
        for _, key in ipairs({ "finishedBy", "startedBy" }) do
          local by = get("Quest", id, key)
          for _, npc in ipairs(type(by) == "table" and type(by[1]) == "table" and by[1] or {}) do librarians[npc] = true end
        end
      end
    end
    local isTier = {}
    for _, t in ipairs(tiers) do isTier[t] = true end
    local list = {}
    if next(librarians) then
      for id in pairs(ids) do
        GL.Yield()
        if not isTier[id] then
          local by = get("Quest", id, "finishedBy")
          local mine = false
          for _, npc in ipairs(type(by) == "table" and type(by[1]) == "table" and by[1] or {}) do if librarians[npc] then mine = true end end
          if mine then
            local obj = get("Quest", id, "objectives")
            local items = type(obj) == "table" and obj[3]
            if type(items) == "table" and #items == 1 then
              local item = type(items[1]) == "table" and items[1][1] or items[1]
              local book = { quest = id, item = item, name = get("Item", item, "name") or get("Quest", id, "name") or ("Book " .. id) }
              -- where it lies: the objects it drops from, or the creatures
              local points = {}
              for _, o in ipairs(get("Item", item, "objectDrops") or {}) do
                for _, p in ipairs(Nav.Points("object", o, book.name)) do points[#points + 1] = p end
              end
              for _, n in ipairs(get("Item", item, "npcDrops") or {}) do
                for _, p in ipairs(Nav.Points("npc", n, book.name)) do points[#points + 1] = p end
              end
              book.points = points
              book.zone = points[1] and Nav.MapName(points[1]) or nil
              list[#list + 1] = book
            end
          end
        end
      end
    end
    table.sort(list, function(a, b) if (a.zone or "~") ~= (b.zone or "~") then return (a.zone or "~") < (b.zone or "~") end return a.name < b.name end)
    list.tiers = tiers
    finish(list)
  end)
end
-- "done" (turned in), "bags" (have it), "missing"
function CO.BookState(b)
  if done(b.quest) then return "done" end
  if GL.Owned(b.item) > 0 then return "bags" end
  return "missing"
end
function CO.BookCounts(list)
  local n, have, got = #list, 0, 0
  for _, b in ipairs(list) do
    local s = CO.BookState(b)
    if s == "done" then got = got + 1 elseif s == "bags" then have = have + 1 end
  end
  return got, have, n
end
function CO.GoTo(name, points, text)
  if not points or #points == 0 then GL:Print("I don't know where that is."); return end
  GL.db.trip = { name = name, title = text or name, points = points, text = text or name }
  GL.settings.arrow = true
  GL:Fire("TRIP_CHANGED")
  local p = Nav.Nearest(points)
  local where = p and Nav.MapName(p)
  GL:Print(("Heading to %s%s."):format(name, where and (" in " .. where) or ""))
end

-- a book nearby: one line in chat, once per book per session
local told, ticker = {}, nil
function CO.CheckNearby()
  if not GL.settings.bookAlerts or not CO.books or (IsInInstance and IsInInstance()) then return end
  if UnitOnTaxi and UnitOnTaxi("player") then return end
  for _, b in ipairs(CO.books) do
    if not told[b.quest] and CO.BookState(b) == "missing" then
      for _, p in ipairs(b.points or {}) do
        local d, _, far = Nav.Measure(p)
        if d and not far and d <= 120 then
          told[b.quest] = true
          GL:Print(("Library book nearby: |cffffd36a%s|r (%s %s, about %d yards)."):format(b.name, Nav.MapName(p) or "?", Nav.Coords(p), d))
          break
        end
      end
    end
  end
end
function CO.ApplyAlerts()
  if ticker then ticker:Cancel(); ticker = nil end
  if GL.settings.bookAlerts and C_Timer.NewTicker then
    CO.Books()
    ticker = C_Timer.NewTicker(2, CO.CheckNearby)
  end
end
GL.defaults.bookAlerts = true
GL:On("READY", function() C_Timer.After(10, CO.ApplyAlerts) end)

-- ================================================================== Tarnished Undermine Reals
-- Dungeon bosses give one a day each; Pix Xizzix in Booty Bay sells rewards for them.
CO.REAL = 226404
local function reals()
  GL.db.reals = GL.db.reals or { bosses = {}, costs = {}, vendor = nil }
  return GL.db.reals
end
local function myReals()
  GL.db.realsChar = GL.db.realsChar or {}
  local d = GL.MyEntry(GL.db.realsChar, function() return { day = 0, got = {}, total = 0 } end)
  if d.day ~= today() then d.day, d.got, d.total = today(), {}, 0 end
  return d
end
CO.RealsData, CO.MyReals = reals, myReals
function CO.RealCount() return GL.Owned(CO.REAL) end

local lastSeen
local function countReals()
  local n = CO.RealCount()
  if lastSeen and n > lastSeen then
    local gained = n - lastSeen
    local d, r = myReals(), reals()
    d.total = d.total + gained
    local npc = CO.pendingBoss and GetTime() - CO.pendingAt < 30 and CO.pendingBoss
    if npc then
      d.got[npc] = (d.got[npc] or 0) + gained
      local b = r.bosses[npc] or { n = 0 }
      b.n, b.name = math.max(b.n, d.got[npc]), b.name or CO.pendingName
      r.bosses[npc] = b
    end
    CO.pendingBoss = nil
    GL:Fire("REALS_CHANGED")
  elseif lastSeen and n < lastSeen then GL:Fire("REALS_CHANGED") end
  lastSeen = n
end
GL:On("BAG_UPDATE_DELAYED", countReals)
GL:On("READY", function() C_Timer.After(3, function() lastSeen = CO.RealCount() end) end)
-- the loot window names the corpse a Real came from
GL:On("LOOT_READY", function()
  if not (GetNumLootItems and GetLootSlotLink) then return end
  for slot = 1, GetNumLootItems() or 0 do
    local link = Q.Plain(GetLootSlotLink(slot))
    if type(link) == "string" and link:find("item:" .. CO.REAL .. ":", 1, true) then
      local guid = GetLootSourceInfo and (GetLootSourceInfo(slot))
      local npc = npcOf(guid)
      if npc then
        CO.pendingBoss, CO.pendingAt = npc, GetTime()
        CO.pendingName = (Src:Available() and Src.Get("Npc", npc, "name")) or Q.Plain(UnitName("target")) or ("Creature " .. npc)
      end
    end
  end
end)

-- ================================================================== merchants: Real and Favor prices
CO.FAVOR = "Merchant's Favor"
local function favorData()
  GL.db.favor = GL.db.favor or { crates = {}, rewards = {} }
  return GL.db.favor
end
CO.FavorData = favorData
function CO.ReadMerchant()
  if not (GetMerchantNumItems and GetMerchantItemCostInfo and GetMerchantItemCostItem and GetMerchantItemID) then return end
  local r, f = reals(), favorData()
  local vendor = npcOf(UnitGUID and Q.Plain(UnitGUID("npc")))
  local vendorName = Q.Plain(UnitName("npc"))
  local changed = false
  for i = 1, GetMerchantNumItems() or 0 do
    local id = GetMerchantItemID(i)
    for k = 1, id and (GetMerchantItemCostInfo(i) or 0) or 0 do
      local _, value, link, name = GetMerchantItemCostItem(i, k)
      link, name = Q.Plain(link), Q.Plain(name)
      if type(value) == "number" and value > 0 then
        if type(link) == "string" and link:find("item:" .. CO.REAL .. ":", 1, true) then
          r.costs[id] = value; r.vendor = { id = vendor, name = vendorName }; changed = true
        elseif name == CO.FAVOR then
          f.rewards[id] = { cost = value, vendor = vendorName }; changed = true
        end
      end
    end
  end
  if changed then GL:Fire("REALS_CHANGED") end
end
GL:On("MERCHANT_SHOW", function() CO.ReadMerchant() end)

-- ================================================================== Merchant's Favor
function CO.FavorBalance()
  local C = rawget(_G, "C_CurrencyInfo")
  if not (C and C.GetCurrencyListSize and C.GetCurrencyListInfo) then return nil end
  for i = 1, C.GetCurrencyListSize() or 0 do
    local info = C.GetCurrencyListInfo(i)
    if info and info.name == CO.FAVOR then return info.quantity or 0 end
  end
  return nil
end
-- A crate in your bags: its tooltip lists the bundles it takes ("20 Linen Cloth" or "Linen Cloth x20").
-- Each line whose name is an item the game knows becomes one bundle.
-- an item's ID from its name: the game's item cache, else Gilded Ledger's own item list
local byName
function CO.ItemIdByName(name)
  local _, link = GL.ItemInfo(name)
  local id = link and tonumber(tostring(link):match("item:(%d+)"))
  if id then return id end
  if not byName then
    byName = {}
    for iid, it in pairs(GL.Items or {}) do if it.n then byName[it.n:lower()] = iid end end
  end
  return byName[name:lower()]
end
local function isCrate(name) return type(name) == "string" and name:find("Crate", 1, true) ~= nil end
function CO.ParseBundles(lines)
  local out = {}
  for _, t in ipairs(lines) do
    t = type(t) == "string" and t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s*[%-%*]?%s*", "") or ""
    local n, name = t:match("^(%d+)%s*x?%s+(.+)$")
    if not n then name, n = t:match("^(.-)%s*x%s*(%d+)$") end
    if n and name then
      local id = CO.ItemIdByName(name)
      if id then out[#out + 1] = { id, tonumber(n) } end
    end
  end
  return out
end
function CO.ReadCrates()
  local f = favorData()
  local seen = {}
  Q.EachSlot(function(bag, slot, link, count, quality, noValue, locked, id)
    local name = GL.ItemInfo(id)
    if seen[id] or not isCrate(name) then return end
    seen[id] = true
    local lines = {}
    if C_TooltipInfo and C_TooltipInfo.GetBagItem then
      local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
      for _, l in ipairs(ok and type(data) == "table" and data.lines or {}) do lines[#lines + 1] = Q.Plain(l.leftText) end
    end
    local bundles = CO.ParseBundles(lines)
    local c = f.crates[id] or { name = name }
    if #bundles > 0 then c.bundles = bundles end
    f.crates[id] = c
  end)
end
-- the Favor a hand-in brought, put to the crate that left your bags
local before, crateCounts
local function snapshot()
  before = CO.FavorBalance()
  crateCounts = {}
  for id in pairs(favorData().crates) do crateCounts[id] = GL.Owned(id) end
end
GL:On("QUEST_DETAIL", snapshot)
GL:On("QUEST_PROGRESS", snapshot)
GL:On("QUEST_COMPLETE", snapshot)
GL:On("QUEST_TURNED_IN", function()
  if not before then return end
  local was, counts = before, crateCounts
  before = nil
  C_Timer.After(1, function()
    local now = CO.FavorBalance()
    if not (now and now > was) then return end
    local gained = now - was
    local f = favorData()
    for id, n in pairs(counts or {}) do
      if GL.Owned(id) < n then
        local c = f.crates[id]
        -- the first hand-in ever brings a one-time bonus; the smallest amount seen is the crate's own
        c.favor = c.favor and math.min(c.favor, gained) or gained
        c.handIns = (c.handIns or 0) + 1
        GL:Print(("%s brought %d Merchant's Favor."):format(c.name or "The crate", gained))
        GL:Fire("FAVOR_CHANGED")
        return
      end
    end
  end)
end)
GL:On("BAG_UPDATE_DELAYED", function() if CO.crateScan then return end; CO.crateScan = true; C_Timer.After(2, function() CO.crateScan = false; CO.ReadCrates() end) end)

-- what n more of an item costs (your bags first, then up the auction house's price list); used = how many are taken already
local function costOf(id, n, used)
  local own = GL.Owned(id)
  local before = used[id] or 0
  used[id] = before + n
  local boughtBefore, boughtAfter = math.max(0, before - own), math.max(0, before + n - own)
  if boughtAfter == boughtBefore then return 0 end
  local after = GL.Planner:AHCost(id, boughtAfter)
  if not after then return nil end
  return after - (GL.Planner:AHCost(id, boughtBefore) or 0)
end
-- ------------------------------------------------------------------ the reference (ForeverData.lua)
function CO.Faction()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Horde" and "Horde" or "Alliance"
end
-- your faction's trade hub: { name, zone, place, x, y, handin, handinX, handinY }
function CO.Hub() return GL.TRADE_HUBS and GL.TRADE_HUBS[CO.Faction()] end
local function hubPoint(x, y)
  local hub = CO.Hub()
  local map = hub and Nav.MapByName(hub.zone)
  return map and x and y and { map = map, x = x / 100, y = y / 100, zone = hub.zone } or nil
end
-- where to hand crates in
function CO.HandIn()
  local hub = CO.Hub()
  return hub and hub.handin, hubPoint(hub and hub.handinX, hub and hub.handinY)
end
-- a profession's quartermaster (sells its Favor recipes) for your faction: name, point
function CO.Quartermaster(prof)
  local horde = CO.Faction() == "Horde"
  for _, v in ipairs(GL.PROFESSION_VENDORS or {}) do
    if v.profession == prof then
      if horde then return v.horde, hubPoint(v.hx, v.hy) end
      return v.alliance, hubPoint(v.ax, v.ay)
    end
  end
end
-- every Favor recipe: the reference list, with the prices you've seen at a quartermaster on top, and anything you've
-- seen that the list doesn't have. { name, item, id, prof, skill, cost, seen }
function CO.FavorRecipes(prof)
  local f, out, have = favorData(), {}, {}
  for _, r in ipairs(GL.MERCHANT_RECIPES or {}) do
    if not prof or r.profession == prof then
      local item = ((GL.RECIPE_PREFIX or {})[r.profession] or "") .. r.name
      local id = CO.ItemIdByName(item)
      local seen = id and f.rewards[id]
      if id then have[id] = true end
      out[#out + 1] = { name = r.name, item = item, id = id, prof = r.profession, skill = r.skill, cost = seen and seen.cost or r.cost, seen = seen ~= nil }
    end
  end
  if not prof then
    for id, r in pairs(f.rewards) do
      if not have[id] then out[#out + 1] = { name = GL.ItemName(id), item = GL.ItemName(id), id = id, cost = r.cost, seen = true } end
    end
  end
  table.sort(out, function(a, b)
    if (a.prof or "~") ~= (b.prof or "~") then return (a.prof or "~") < (b.prof or "~") end
    if (a.skill or 0) ~= (b.skill or 0) then return (a.skill or 0) < (b.skill or 0) end
    return a.name < b.name
  end)
  return out
end
-- the Favor a crate brings: what you saw when handing one in, else the reported reward for its tier and quality
-- the crates you've seen, and every Waylaid Crate from Data\FavorCrates.lua (its bundles, the reported Favor)
function CO.AllCrates()
  local f = favorData()
  local out = {}
  for id, c in pairs(f.crates) do out[id] = c end
  for _, d in ipairs(GL.FAVOR_CRATES or {}) do
    local c = out[d.id]
    local merged = { name = c and c.name or GL.ItemName(d.id), favor = c and c.favor, bundles = c and c.bundles or d.bundles,
      refFavor = d.favor, tier = d.tier, kind = d.kind, seen = c ~= nil }
    if not merged.name or merged.name == "" then merged.name = "Waylaid Crate (" .. ({ "Apprentice", "Journeyman", "Expert", "Artisan" })[d.tier or 1] .. ")" end
    out[d.id] = merged
  end
  return out
end
-- the cheapest bundle for a crate at today's prices: bundle, gold
function CO.CheapestBundle(c)
  local best, bestCost
  for _, b in ipairs(c and c.bundles or {}) do
    local p = GL.AuctionPrice and GL.AuctionPrice(b[1])
    if p and (not bestCost or p * b[2] < bestCost) then best, bestCost = b, p * b[2] end
  end
  return best, bestCost
end
function CO.CrateFavor(id, c)
  if c and c.favor then return c.favor, false end
  if c and c.refFavor then return c.refFavor, true end
  local name = (c and c.name) or GL.ItemName(id) or ""
  local quality = select(3, GL.ItemInfo(id)) or 1
  local colour = quality >= 2 and "green" or "white"
  for _, g in ipairs(GL.FAVOR_GUIDE or {}) do
    local tier, col = g.tier:match("^(%a+) %((%a+)%)$")
    local n = tonumber((g.reward or ""):match("^(%d+) Favor"))
    if tier and n and name:find(tier, 1, true) and col == colour then return n, true end
  end
  return nil
end

-- Cheapest way to `want` Favor: one crate at a time, always the one with the least gold per Favor (crate + its cheapest
-- bundle). Returns { favor, cost, rows = { { crate, bundle, n, cost } }, buy = { [item] = n }, short }
-- the one-time "Shipping Label" quest: your first crate ever brings 50 Favor more (after OneForAll's FavorCalc)
CO.LABEL_QUESTS = { Alliance = 98247, Horde = 98248 }
function CO.LabelBonus()
  local q = CO.LABEL_QUESTS[CO.Faction()]
  if q and GL.World and GL.World.Done and not GL.World.Done(q) then return 50 end
  return 0
end
GL.defaults.favorBonus = false -- the Legacy "Performance Bonus" (3/3): 15% more Favor from crates
function CO.FavorPlan(want)
  favorData()
  local plan = { favor = 0, cost = 0, rows = {}, buy = {} }
  local mult = GL.settings.favorBonus and 1.15 or 1
  local label = CO.LabelBonus()
  plan.label = label > 0 and label or nil
  local used, byKey = {}, {}
  local guard = 0
  while plan.favor < want and guard < 400 do
    guard = guard + 1
    local best
    for id, c in pairs(CO.AllCrates()) do
      local fv = CO.CrateFavor(id, c)
      fv = fv and math.floor(fv * mult + 0.5)
      if fv and plan.favor == 0 and not plan.labelUsed then fv = fv + label end
      if (fv or 0) > 0 and c.bundles then
        local probe = {}
        for k, v in pairs(used) do probe[k] = v end
        local crateCost = costOf(id, 1, probe)
        if crateCost then
          for bi, b in ipairs(c.bundles) do
            local p2 = {}
            for k, v in pairs(probe) do p2[k] = v end
            local mat = costOf(b[1], b[2], p2)
            if mat then
              local per = (crateCost + mat) / fv
              if not best or per < best.per then best = { per = per, id = id, c = c, fv = fv, bi = bi, cost = crateCost + mat, used = p2 } end
            end
          end
        end
      end
    end
    if not best then plan.short = true; break end
    used = best.used
    local key = best.id .. ":" .. best.bi
    local row = byKey[key]
    if not row then row = { crate = best.id, name = best.c.name, bundle = best.c.bundles[best.bi], n = 0, cost = 0 }; byKey[key] = row; plan.rows[#plan.rows + 1] = row end
    row.n, row.cost = row.n + 1, row.cost + best.cost
    plan.favor, plan.cost = plan.favor + best.fv, plan.cost + best.cost
    plan.labelUsed = true
    if not best.c.favor then plan.estimated = true end
  end
  for id, n in pairs(used) do
    local buy = n - GL.Owned(id)
    if buy > 0 then plan.buy[id] = buy end
  end
  return plan
end
