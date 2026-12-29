-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Buying gear to disenchant, one click each (2.97.0). The buyout of a piece of gear never changes while it's listed, so the
-- listings of the best deal are fetched before you click, and the click buys at once: no search to wait for and nothing to
-- confirm. (The game sells only from the last item searched, so it is always one deal ahead, not a dozen as in 2.97.0.) If somebody was faster the purchase just fails and no gold is spent. Every purchase is one
-- real click, key press or wheel notch: the game asks for that, and nothing here goes around it.
-- Also: the quick gear scan, which asks only for green, blue and purple weapons and armor, cheapest first.
local ADDON, GL = ...
local Q = { state = "idle", lots = {}, skip = {}, bought = {}, asked = {} }
GL.QuickBuy = Q
local DE = GL.Disenchant
local AH = function() return C_AuctionHouse end
Q.FRESH = 60       -- seconds fetched listings count as good
Q.PER_MIN = 80     -- searches a minute at most (the game allows about 100)
Q.MATS_AGE = 1800  -- a material's price older than this is looked up first
Q.ARM = 0.15       -- after the button changes to another item
GL.defaults.deLimit, GL.defaults.deWatch = 0, false
local function gold() return GetMoney and GetMoney() or math.huge end

function Q.Active()
  local UI = GL.UI
  return GL.ahOpen and UI and UI.frame and UI.frame:IsShown() and UI.current == "dis" and true or false
end
local function changed() Q.stale = true; GL:Fire("QUICK_CHANGED") end

-- ------------------------------------------------------------------ this visit
function Q:Session()
  if not self.session then self.session = { n = 0, spent = 0, worth = 0, mats = {} } end
  return self.session
end
-- gold still allowed: what you have, or what's left of your limit
function Q:Budget()
  local limit = (GL.settings.deLimit or 0) * 10000
  return limit > 0 and math.min(gold(), limit - self:Session().spent) or gold()
end

-- ------------------------------------------------------------------ what to buy next
-- One click buys one item, so the deal that makes most per item goes first. With too little gold for all of them it's the one
-- that makes most for each gold spent.
function Q:Order()
  if self.order and not self.stale then return self.order end
  local out, cost = {}, 0
  local quality = Q.quality
  for _, d in ipairs(DE.cache) do
    if not self.skip[d.key] and not d.needsKey and not d.asGear and not d.close and (not quality or d.quality == quality) then
      out[#out + 1] = d
      cost = cost + d.cost
    end
  end
  local tight = cost > self:Budget()
  for _, d in ipairs(out) do
    local lot = self.lots[d.key]
    local price = lot and lot.rows[1] and lot.rows[1].price or d.sellAt - d.first
    d.each = d.sellAt - price
    d.rank = tight and d.each / math.max(price, 1) or d.each
  end
  table.sort(out, function(a, b) if a.rank ~= b.rank then return a.rank > b.rank end return a.key < b.key end)
  self.order, self.stale, self.tight = out, false, tight
  return out
end
function Q:Lot(d)
  local lot = self.lots[d.key]
  if not lot or GetTime() - lot.at > Q.FRESH then return nil end
  return lot
end
-- "ready" (a click buys it), "asking", "silent" (no answer: most likely sold), "dear", "wait"
function Q:State(d)
  local lot = self:Lot(d)
  if not lot then return self.asking == d.key and "asking" or "wait" end
  local r = lot.rows[1]
  if lot.silent then return "silent" elseif not r then return "dear" elseif not r.id then return "asking" end
  if r.price > d.most then return "dear" end
  if lot.search ~= GL.AHQ.searches then return "asking" end -- (something else was searched since)
  return "ready", r
end
-- the row you clicked goes first, for half a minute: until it's bought, gone or too dear
function Q:Picked()
  local d = self.pick and DE.cache and self:Find(self.pick)
  if not d or GetTime() - self.pickAt > 30 then self.pick = nil return nil end
  local s, r = self:State(d)
  if s == "silent" or s == "dear" then self.pick = nil return nil end
  return d, s, r
end
function Q:Next()
  local budget, short = self:Budget(), nil
  local p, ps, pr = self:Picked()
  if p then
    if ps ~= "ready" then return nil end
    if pr.price <= budget then return p, pr end
  end
  for _, d in ipairs(self:Order()) do
    local s, r = self:State(d)
    if s == "ready" then
      if r.price <= budget then return d, r end
      short = true
    end
  end
  return nil, short and "gold" or nil
end
function Q:Ready() local n = 0; for _, d in ipairs(self:Order()) do if self:State(d) == "ready" then n = n + 1 end end return n end

-- ------------------------------------------------------------------ looking ahead
local sent = {}
local function room()
  local now = GetTime()
  while sent[1] and now - sent[1] > 60 do table.remove(sent, 1) end
  return #sent < Q.PER_MIN
end
-- a material nobody looked at for half an hour: what the best deals are priced with first, then all the others.
-- (2.98.2: only the deals' own were looked at, so a price too low hid every deal that hangs on it, and it was never put right.)
function Q:OldMaterial()
  local items, need = GL:Market().items, {}
  for _, id in ipairs(DE.ORDER) do need[id] = 0 end
  for i, d in ipairs(self:Order()) do
    if i > 20 then break end
    for _, o in ipairs(d.outcomes) do if o[2] >= 0.1 then need[o[1]] = (need[o[1]] or 0) + 1 end end
  end
  local best
  self.matsLeft = 0
  for id, n in pairs(need) do
    local e = items[tostring(id)]
    local old = not e or not e.depth or time() - (e.depthAt or 0) > Q.MATS_AGE
    old = old and GetTime() - (self.asked[id] or -1e9) > 600
    if old then self.matsLeft = self.matsLeft + 1 end
    if old and (not best or n > need[best] or n == need[best] and id < best) then best = id end
  end
  return best
end
function Q:Ask(key, itemKey, id, mat)
  sent[#sent + 1] = GetTime()
  self.asking = key
  local E = Enum and Enum.AuctionHouseSortOrder
  GL.AHQ.zero.quick = nil
  GL.AHQ:Send({ owner = "quick", timeout = 4, retries = 0,
    send = function() AH().SendSearchQuery(itemKey, { { sortOrder = mat and (E and E.Price or 0) or (E and E.Buyout or 4), reverseSort = false } }, false) end,
    done = function(event, a)
      return (event == "COMMODITY_SEARCH_RESULTS_UPDATED" and a == id) or (event == "ITEM_SEARCH_RESULTS_UPDATED" and type(a) == "table" and a.itemID == id)
    end,
    fail = function()
      -- (on this client a search for something no longer listed often gets no answer at all)
      if self.asking ~= key then return end
      self.asking = nil
      if not mat then self.lots[key] = { at = GetTime(), rows = {}, silent = true } end
      changed(); self:Pump()
    end })
  GL:Fire("QUICK_CHANGED")
end
function Q:Pump()
  if self.asking and not GL.AHQ:Busy("quick") then self.asking = nil end
  if not Q.Active() or self.asking or self.state == "buying" or self.scan or not room() then return end
  if GL.Scanner.state == "browse" or GL.FullScan.state ~= "idle" then return end
  local mat = self:OldMaterial()
  if mat then
    self.asked[mat] = GetTime()
    return self:Ask(tostring(mat), GL.ItemKey({ itemID = mat }), mat, true)
  end
  if self.matsNew then self.matsNew = nil; DE.known, DE.dirty, DE.itemsOnly = nil, true, false; DE:Refresh() end -- (every deal hangs on them)
  if self.wanted then self.wanted = nil; return self:Scan() end
  local first
  local p, ps = self:Picked()
  if p then
    if ps == "ready" then return end
    first = p
  end
  -- the best deal that isn't known to be gone or too dear; ready already: nothing to do until it's bought
  for _, d in ipairs(self:Order()) do
    if first then break end
    local s, r = self:State(d)
    if s == "ready" and r.price <= self:Budget() then return end
    if s == "asking" or s == "wait" then first = d end
  end
  if not first then return end
  -- (a search for a key the game doesn't know yet is often ignored: asking about it first makes it known)
  local k = GL.ItemKey(first)
  if first.itemKey then k = first.itemKey end
  if AH().GetItemKeyInfo then
    local ok, info = pcall(AH().GetItemKeyInfo, k)
    if ok and not info and (first.tries or 0) < 6 then first.tries = (first.tries or 0) + 1; return end
  end
  self:Ask(first.key, k, first.itemID)
end
function Q:Find(key) for _, d in ipairs(DE.cache) do if d.key == key then return d end end end

-- listings of a piece of gear arrived, whoever asked
GL:On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey)
  if type(itemKey) ~= "table" or not GL.db then return end
  local key = GL.Key(itemKey)
  local mine = Q.asking
  if mine and mine ~= key and tonumber(mine:match("^%d+")) == itemKey.itemID then key = mine end
  if key ~= mine and not (Q.Active() and Q:Find(key)) then return end
  local rows, tiers, link = {}, {}, nil
  for i = 1, AH().GetNumItemSearchResults(itemKey) or 0 do
    local r = AH().GetItemSearchResultInfo(itemKey, i)
    if r and (r.buyoutAmount or 0) > 0 and not r.containsOwnerItem and not r.containsAccountItem and not Q.bought[r.auctionID] then
      local unit, n = GL.ItemRow(r, itemKey.itemID)
      rows[#rows + 1] = { id = r.auctionID, price = unit, n = n, link = r.itemLink }
      GL.Scanner.AddTier(tiers, unit, n)
    end
  end
  if #rows == 0 and AH().HasFullItemSearchResults and not AH().HasFullItemSearchResults(itemKey) then
    if AH().RequestMoreItemSearchResults then pcall(AH().RequestMoreItemSearchResults, itemKey) end
    return
  end
  table.sort(rows, function(a, b) return a.price < b.price end)
  table.sort(tiers, function(a, b) return a[1] < b[1] end)
  if key == mine then Q.asking = nil end
  Q.lots[key] = { at = GetTime(), rows = rows, search = GL.AHQ.searches }
  local items = GL:Market().items
  local e = items[key]
  if e then
    if rows[1] then
      local qty = 0
      for _, t in ipairs(tiers) do qty = qty + t[2] end
      e.min, e.qty, e.t, e.depth, e.depthAt, e.link = rows[1].price, qty, time(), tiers, time(), rows[1].link or e.link
    else items[key] = nil end
    GL.Flips:Touch(key)
  end
  changed()
  C_Timer.After(0, function() Q:Pump() end)
end)
-- a material's: kept as a scan would
GL:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(id)
  if Q.asking ~= tostring(id) or not DE.MATS[id] then return end
  if GL.AHQ.AllZeroCommodity(id) and GL.AHQ:ZeroRetry("quick", id) then return end
  Q.asking = nil
  local tiers, qty = {}, 0
  for i = 1, AH().GetNumCommoditySearchResults(id) or 0 do
    local r = AH().GetCommoditySearchResultInfo(id, i)
    if r then
      local n = r.quantity - (r.numOwnerItems or 0)
      GL.Scanner.AddTier(tiers, r.unitPrice, n); qty = qty + math.max(0, n)
    end
  end
  table.sort(tiers, function(a, b) return a[1] < b[1] end)
  if tiers[1] and qty > 0 then
    local m = GL:Market()
    local key = tostring(id)
    local e = m.items[key] or { itemID = id }
    m.items[key] = e
    e.min, e.qty, e.t, e.depth, e.depthAt = tiers[1][1], qty, time(), tiers, time()
    GL.AddHistory(m.history, key, e.min, qty)
    GL.Flips:Touch(key)
    Q.matsNew = true -- (the deals are worked out again once no more of them are due)
  end
  C_Timer.After(0, function() Q:Pump() end)
end)

-- ------------------------------------------------------------------ the click
local function after()
  Q.state, Q.now, Q.pick = "idle", nil, nil
  Q.armed = GetTime() + Q.ARM
  GL.AHQ:Release()
  changed()
  C_Timer.After(0, function() Q:Pump() end)
end
-- key: buy that deal's cheapest; without it, the best one that's ready. Only ever called from a click, key or wheel notch.
function Q:Click(key)
  if self.state == "buying" or not GL.ahOpen then return false end
  if GetTime() < (self.armed or 0) and not key then return false end
  local d, r
  if key then
    d = self:Find(key)
    local s
    if d then s, r = self:State(d) end
    if s ~= "ready" then self.pick, self.pickAt = key, GetTime(); self.skip[key] = nil; if s ~= "asking" then self.lots[key] = nil end; changed(); self:Pump(); return false end
    if r.price > self:Budget() then self.note = "|cfffab84dNot enough gold, or past your limit.|r"; changed() return false end
  else
    d, r = self:Next()
    if not d then return false end
  end
  self.state, self.now, self.note = "buying", { d = d, r = r, before = gold(), at = GetTime() }, nil
  local now = self.now
  GL.AHQ:Cancel("quick"); self.asking = nil
  GL.AHQ:Hold(8)
  if not GL.AHQ:Bid(r.id, r.price) then -- the game never took it: fetch the listings again
    self.lots[d.key] = nil
    self.note = "|cfffab84dThe game didn't take that click. Fetching it again.|r"
    after()
    return false
  end
  C_Timer.After(8, function()
    if self.now == now then if self:Paid() then self:Done() else self:Missed("No answer. Check your mailbox.") end end
  end)
  GL:Fire("QUICK_CHANGED")
  return true
end
function Q:Paid() local n = self.now; return n and n.before - gold() >= n.r.price and n.r.price > 0 end
function Q:Done()
  local n = self.now
  if not n then return end
  local d, r, s = n.d, n.r, self:Session()
  self.bought[r.id] = true
  s.n, s.spent, s.worth = s.n + 1, s.spent + r.price, s.worth + d.sellAt
  for _, o in ipairs(d.outcomes) do s.mats[o[1]] = (s.mats[o[1]] or 0) + o[2] * o[3] end
  s.last = { name = d.name, price = r.price }
  local lot = self.lots[d.key]
  if lot and lot.rows[1] == r then
    -- (a row of several alike: the next one has a number of its own, which only a new search tells)
    if (r.n or 1) > 1 then lot.rows[1] = { price = r.price, n = r.n - 1 } else table.remove(lot.rows, 1) end
  end
  if GL.Lists then GL.Lists:Bought(d.itemID, 1) end
  if GL.Ledger then GL.Ledger:Bought(d.itemID, d.name, 1, r.price, "Disenchant") end
  local e = GL:Market().items[d.key]
  if e then
    local t = e.depth and e.depth[1]
    if t then t[2] = t[2] - 1; if t[2] <= 0 then table.remove(e.depth, 1) end end
    e.qty = math.max(0, (e.qty or 1) - 1)
    if e.depth and e.depth[1] then e.min = e.depth[1][1] elseif e.depth then GL:Market().items[d.key] = nil end
    GL.Flips:Touch(d.key)
  end
  if PlaySound and SOUNDKIT and GL.settings.sound ~= false then pcall(PlaySound, SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120) end
  after()
end
function Q:Missed(why)
  local n = self.now
  if n then
    self.late = n
    self.bought[n.r.id] = true -- (gone: a list that still names it is behind)
    local lot = self.lots[n.d.key]
    if lot and lot.rows[1] == n.r then table.remove(lot.rows, 1) end
    self.missed = (self.missed or 0) + 1
  end
  self.note = "|cfffab84d" .. why .. "|r"
  after()
end
function Q:Skip() local d = self:Next(); if d then self.skip[d.key] = true; self.armed = GetTime() + Q.ARM; changed(); self:Pump() end end

GL:On("AUCTION_HOUSE_PURCHASE_COMPLETED", function(id)
  if Q.state == "buying" and Q.now.r.id == id then return Q:Done() end
  local n = Q.late
  if n and n.r.id == id and Q.state == "idle" then -- the answer to one given up on: it was bought after all
    Q.late, Q.now, Q.state, Q.missed = nil, n, "buying", math.max(0, (Q.missed or 1) - 1)
    Q:Done()
    Q.note = nil
  end
end)
GL:On("PLAYER_MONEY", function()
  if Q.state == "buying" and Q:Paid() then Q:Done() elseif Q.Active() then changed() end
end)
GL:On("AUCTION_HOUSE_SHOW_ERROR", function(code)
  if Q.state ~= "buying" or not GL.AHQ.Final(code) then return end
  if Q:Paid() then return Q:Done() end
  Q:Missed("Somebody was faster. No gold spent.")
end)
local function blocked(addon)
  if addon == ADDON and Q.state == "buying" then Q:Missed("The game didn't let that click buy. Click the button itself.") end
end
GL:On("ADDON_ACTION_BLOCKED", blocked)
GL:On("ADDON_ACTION_FORBIDDEN", blocked)

-- ------------------------------------------------------------------ the quick gear scan
-- One browse for weapons and armor of green to purple quality, cheapest first. What costs more than any gear can give is never
-- asked for, so it ends early: a few requests where the whole auction house takes dozens and a search for every deal.
function DE:Top()
  local top = 0
  local cut = 1 - GL.Cut() / 100
  for quality = 2, 4 do
    for _, ilvl in ipairs(quality == 4 and { 45, 50, 55, 60 } or { 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65 }) do
      for w = 0, 1 do local v = self:Value(self:Outcomes(quality, ilvl, w == 1)); if v then top = math.max(top, v * cut) end end
    end
  end
  return math.floor(top)
end
local function filters()
  local F, out = Enum and Enum.AuctionHouseFilter, {}
  for _, n in ipairs({ "UncommonQuality", "RareQuality", "EpicQuality" }) do if F and F[n] then out[#out + 1] = F[n] end end
  return out
end
function Q:Scan()
  if not GL.ahOpen then GL:Print("Open the auction house first.") return end
  if self.scan then return end
  if GL.Scanner.state ~= "idle" or GL.FullScan.state ~= "idle" then GL:Print("A scan is already running.") return end
  -- the materials' prices first: they say what's a deal, and how dear gear may be before looking further is pointless
  if not self.wanted and Q.Active() and self:OldMaterial() then
    self.wanted, self.note = true, nil
    changed(); return self:Pump()
  end
  self.wanted = nil
  local s = { at = GetTime(), rows = 0, seen = {}, deals = {}, known = {}, zero = 0, stats = { checked = 0, loading = 0, unpriced = 0 }, top = DE:Top() }
  if s.top <= 0 then GL:Print("No enchanting material is for sale here right now, so there's nothing to compare the gear with.") return end
  self.scan, self.note = s, nil
  GL.AHQ:Cancel("quick"); self.asking = nil
  self:Browse(function()
    AH().SendBrowseQuery({ searchString = "", filters = filters(), itemClassFilters = { { classID = 2 }, { classID = 4 } },
      sorts = { { sortOrder = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0, reverseSort = false } } })
  end)
  GL:Fire("QUICK_CHANGED")
end
function Q:Browse(send)
  local s = self.scan
  s.waiting = true
  GL.AHQ:Send({ owner = "gear", timeout = 10, retries = 1, send = send,
    done = function(event) return event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" or event == "AUCTION_HOUSE_BROWSE_FAILURE" end,
    fail = function() if self.scan == s then self:EndScan("The auction house didn't answer. Try again in a moment.") end end })
end
function Q:EndScan(note)
  -- (ended early: what was read so far is in the market, so the deals are worked out from there. They were thrown away.)
  if self.scan and note then DE.known, DE.dirty, DE.itemsOnly = nil, true, false; DE:Refresh() end
  self.scan, self.note, self.scannedAt = nil, note, GetTime()
  GL.AHQ:Cancel("gear")
  changed()
  C_Timer.After(0, function() Q:Pump() end)
end
local function page()
  local s = Q.scan
  if not s or not s.waiting then return end
  if GL.AHQ.foreignUntil > GetTime() then return Q:EndScan("Another search got in the way. Press Quick scan again.") end
  s.waiting = false
  GL.Run("gearscan", function()
    local A, m, now = AH(), GL:Market(), time()
    local rows = A.GetBrowseResults() or {}
    if s.rows == 0 and GL.AHQ.AllZeroBrowse(rows) and s.zero < 3 then
      s.zero, s.waiting = s.zero + 1, true
      C_Timer.After(0.5, page)
      return
    end
    -- (the same page told twice: the new one is still on its way)
    if s.rows > 0 and #rows <= s.rows and not A.HasFullBrowseResults() then
      s.waiting = true
      local n = s.rows
      C_Timer.After(5, function() if Q.scan == s and s.rows == n and s.waiting and not GL.AHQ:Busy("gear") then Q:Browse(function() A.RequestMoreBrowseResults() end) end end)
      return
    end
    local last = s.last or 0
    for i = s.rows + 1, #rows do
      GL.Yield()
      if Q.scan ~= s then return end
      local r = rows[i]
      local k = r.itemKey
      local key = GL.Key(k)
      if (r.minPrice or 0) > 0 and (r.totalQuantity or 0) > 0 and not s.seen[key] then
        last = math.max(last, r.minPrice)
        local e = m.items[key]
        if not (e and e.min == r.minPrice and e.qty == r.totalQuantity) then
          e = { itemID = k.itemID, min = r.minPrice, qty = r.totalQuantity, link = e and e.link, linkPrice = e and e.linkPrice }
          if (k.itemLevel or 0) ~= 0 then e.itemLevel = k.itemLevel end
          if (k.itemSuffix or 0) ~= 0 then e.itemSuffix = k.itemSuffix end
          if e.qty <= 1 then e.depth = { { e.min, 1 } } end
          m.items[key] = e
          Q.lots[key] = nil
          GL.AddHistory(m.history, key, e.min, e.qty)
        end
        e.t = now
        s.seen[key] = true
        if not e.quality and A.GetItemKeyInfo then
          local ok, info = pcall(A.GetItemKeyInfo, k)
          if ok and info and info.quality then e.quality = info.quality end
        end
        local deal, why = DE:One(key, e, s.known)
        if deal then s.deals[#s.deals + 1] = deal; if deal.close then s.stats.close = (s.stats.close or 0) + 1 end end
        if why == "loading" then s.stats.loading = s.stats.loading + 1 elseif why ~= "no" then s.stats.checked = s.stats.checked + 1 end
        if why == "unpriced" then s.stats.unpriced = s.stats.unpriced + 1 end
      end
    end
    s.rows, s.last = #rows, last
    GL:Fire("QUICK_CHANGED")
    local full = A.HasFullBrowseResults()
    if not full and last <= s.top then
      return Q:Browse(function() A.RequestMoreBrowseResults() end)
    end
    -- what was a deal and isn't listed any more
    for _, d in ipairs(DE.cache) do
      local e = m.items[d.key]
      if e and not s.seen[d.key] and (full or e.min <= last) then m.items[d.key] = nil; Q.lots[d.key] = nil end
    end
    m.gearAt = now
    DE.cache, DE.stats, DE.dirty, DE.known, DE.running = s.deals, s.stats, false, nil, false
    GL.jobs.disenchant = nil
    GL.idIndex = nil
    Q:EndScan()
    GL.Flips:Dirty()
    GL:Fire("DISENCHANT_READY")
  end)
end
GL:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", page)
GL:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", page)
GL:On("AUCTION_HOUSE_BROWSE_FAILURE", function() if Q.scan then Q:EndScan("The auction house refused the search. Try again in a moment.") end end)

-- ------------------------------------------------------------------ keeping going
Q.AGAIN = 30 -- with "Keep looking": a new quick scan this long after the last one, when nothing is left to buy
function Q:Beat()
  if not Q.Active() then return end
  if GL.settings.deWatch and not self.scan and not self.wanted and self.state == "idle" and GL.Scanner.state == "idle" and GL.FullScan.state == "idle"
    and not self:Next() and GetTime() - (self.scannedAt or -99) > Q.AGAIN and room() then return self:Scan() end
  self:Pump()
end
local ticker
GL:On("AUCTION_HOUSE_SHOW", function()
  Q.session, Q.lots, Q.bought, Q.skip, Q.asked, Q.note, Q.missed = nil, {}, {}, {}, {}, nil, nil
  Q.stale = true
  if ticker then ticker:Cancel() end
  ticker = C_Timer.NewTicker(0.4, function() Q:Beat() end)
end)
GL:On("AUCTION_HOUSE_CLOSED", function()
  if ticker then ticker:Cancel(); ticker = nil end
  if Q.state == "buying" then GL:Print("Auction house closed. Check your mailbox to see if the last purchase went through.") end
  Q.state, Q.now, Q.asking, Q.scan, Q.wanted = "idle", nil, nil, nil, nil
  local s = Q.session
  if s and s.n > 0 then
    GL:Print(("Bought %d to disenchant for %s. They should give about %s in materials."):format(s.n, GL.Money(s.spent, true), GL.Money(s.worth, true)))
  end
end)
GL:On("DISENCHANT_READY", changed)
GL:On("DISENCHANT_CHANGED", changed)

-- the key binding (Key Bindings > AddOns)
_G["BINDING_NAME_CLICK GildedLedgerBuyNextButton:LeftButton"] = "Buy the next item to disenchant"
local key = CreateFrame("Button", "GildedLedgerBuyNextButton", UIParent)
key:RegisterForClicks("LeftButtonDown")
key:SetScript("OnClick", function() if Q.Active() then Q:Click() end end)
