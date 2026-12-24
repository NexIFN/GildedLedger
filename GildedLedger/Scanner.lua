-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Two passes: (1) page through a blank browse search for every item's lowest price,
-- (2) pull full listings for likely flips and crafting materials.
local _, GL = ...
local Scanner = { state = "idle" }
GL.Scanner = Scanner
local AH = function() return C_AuctionHouse end

function Scanner:Status(text, progress)
  self.text, self.progress = text, progress
  GL:Fire("SCAN_STATUS", text, progress)
end

-- Every server request goes through here so we respect Blizzard's throttle.
-- Our own calls are marked, so the hooks below can tell them from Blizzard's or the player's.
local function own(fn)
  return function()
    Scanner.own = true
    local ok, err = pcall(fn)
    Scanner.own = false
    if not ok then
      if GL.LogError then GL.LogError("scanner: " .. tostring(err)) end
      (geterrorhandler and geterrorhandler() or print)(err)
    end
  end
end

-- a browse page arrived (or the browse failed)
local function browseAnswer(event)
  return event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED"
    or event == "AUCTION_HOUSE_BROWSE_FAILURE"
end

-- Requests go through the shared queue, which waits for the throttle, retries and resends dropped messages.
function Scanner:Send(fn, done)
  fn = own(fn)
  self.last, self.waiting, self.sentAt = fn, true, GetTime()
  GL.AHQ:Send({ owner = "scanner", send = fn, done = done or browseAnswer, timeout = 12, retries = 2,
    fail = function()
      if self.state == "depth" then self.retries = 0; self:Next()
      elseif self.state ~= "idle" then self:Stop("The auction house stopped responding. Try again in a minute.") end
    end })
end

function Scanner:Start(deepAll)
  if not GL.ahOpen then GL:Print("Open the auction house first."); return end
  if self.state ~= "idle" then return end
  -- page by page only: the auction house's "full list" (ReplicateItems) froze the game for seconds as it arrived
  self.state, self.deepAll, self.seen, self.count, self.retries = "browse", deepAll, {}, 0, 0
  self.seenList, self.reused = {}, 0
  -- the last scan's items, to keep listings that haven't changed (shift-click: check everything again)
  self.oldItems = not deepAll and GL:Market().items or nil
  self.restarts, self.foreign, self.rowsAsked = 0, false, -1
  self.rows, self.rowSeen, self.gotAdded = 0, {}, false
  self.zeroWait, GL.AHQ.zero.scanner = false, nil
  self:Status("Reading the auction house...", 0)
  self.first = function()
    AH().SendBrowseQuery({
      searchString = "",
      sorts = { { sortOrder = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Name) or 1, reverseSort = false } },
      filters = {}, itemClassFilters = {},
    })
  end
  self:Send(self.first)
  self:Watch()
end

function Scanner:Stop(why)
  if GL.AHQ then GL.AHQ:Cancel("scanner") end
  if self.state == "idle" then return end
  self.state, self.pending, self.waiting, self.queue, self.current = "idle", nil, false, nil, nil
  self.targeted, self.job, self.foreign, self.first, self.oldItems = nil, nil, false, nil, nil
  if GL.jobs then GL.jobs.scanqueue = nil end
  if self.ticker then self.ticker:Cancel(); self.ticker = nil end
  self:Status(why or "Stopped.", nil)
  GL:Fire("DATA_CHANGED")
end

-- Quick price update for one profession's materials, without reading the whole auction house.
function Scanner:StartMaterials(prof)
  if not GL.ahOpen then GL:Print("Open the auction house first."); return end
  if self.state ~= "idle" then return end
  local queue = {}
  for _, id in ipairs(GL.Planner:Materials(prof)) do queue[#queue + 1] = { key = tostring(id), itemID = id } end
  self.targeted, self.listed, self.checked = prof, 0, 0
  GL.AHQ.zero.scanner = nil
  self.queue, self.total, self.index, self.state, self.retries = queue, #queue, 0, "depth", 0
  self:Watch()
  self:Next()
  GL:Fire("DATA_CHANGED")
end

-- Watchdog: retry a silent request twice, then move on.
-- (retries and timeouts now live in the shared request queue)
function Scanner:Watch() end

local function addHistory(history, key, price, qty)
  local h = history[key] or {}
  history[key] = h
  local now = time()
  if h[#h] and now - h[#h].t < 3600 then h[#h] = { t = h[#h].t, p = price, q = qty }
  else h[#h + 1] = { t = now, p = price, q = qty } end
  while #h > 14 do table.remove(h, 1) end
end

-- Rows are counted by their item key, so a page the client reports twice (as ADDED and as UPDATED) counts once.
-- from: skip the rows before it (the whole list comes back on UPDATED; only the new end is read)
function Scanner:Absorb(results, from)
  results = results or {}
  -- a first page with every amount at 0 is the quirky first answer: ask for it again (see AHQueue.lua)
  if (self.rows or 0) == 0 and GL.AHQ.AllZeroBrowse(results) then
    if self.zeroWait then return end
    if GL.AHQ:ZeroRetry("scanner", "browse") then
      self.zeroWait = true
      C_Timer.After(0.5, function() self.zeroWait = false end)
      return
    end
  end
  local rowSeen = self.rowSeen or {}
  self.rowSeen = rowSeen
  for i = from or 1, #results do
    local r = results[i]
    local key = GL.Key(r.itemKey)
    if not rowSeen[key] then rowSeen[key] = true; self.rows = (self.rows or 0) + 1 end
    if not self.seen[key] and r.minPrice and r.minPrice > 0 then
      local k = r.itemKey
      local e = { itemID = k.itemID, itemLevel = k.itemLevel, itemSuffix = k.itemSuffix, battlePetSpeciesID = k.battlePetSpeciesID,
                  min = r.minPrice, qty = r.totalQuantity or 1, t = time() }
      self.seen[key] = e
      -- Every detailed check is one search, about a second each. Skip the ones that can't tell us anything new:
      --  a single listing (its price and amount are already here), and an item whose lowest price and amount are
      --  the same as at its last check within 3 hours (keep that check's listings).
      local old = self.oldItems and self.oldItems[key]
      -- a commodity the browse list files under an item level was moved to its plain ID by its last check
      local plain = tostring(k.itemID)
      local oldPlain = not old and plain ~= key and self.oldItems and self.oldItems[plain]
      if oldPlain and oldPlain.depth and not self.seen[plain] and oldPlain.min == e.min and oldPlain.qty == e.qty
         and (oldPlain.depthAt or 0) > time() - 3 * 3600 then
        self.seen[key], self.seen[plain], key = nil, e, plain
        e.itemLevel, e.itemSuffix, old = nil, nil, oldPlain
      end
      if e.qty <= 1 then
        e.depth = { { e.min, math.max(e.qty, 1) } }
        if old and old.link and old.min == e.min then e.link, e.linkPrice = old.link, old.linkPrice end
      elseif old and old.depth and old.min == e.min and old.qty == e.qty and (old.depthAt or 0) > time() - 3 * 3600 then
        e.depth, e.depthAt, e.link, e.linkPrice = old.depth, old.depthAt, old.link, old.linkPrice
      end
      self.count = self.count + 1
      if self.seenList then self.seenList[#self.seenList + 1] = key end
      GL.Load(k.itemID) -- vendor values need the item data
    end
  end
  self:Status(("Reading the auction house... %d items"):format(self.count), nil)
  -- the client may report one page more than once; decide what to do once per frame
  if not self.advancing then
    self.advancing = true
    C_Timer.After(0, function() self.advancing = false; self:Advance() end)
  end
end

function Scanner:Advance()
  if self.state ~= "browse" or self.foreign then return end
  local market = GL:Market()
  -- counted as the pages came in: asking for the whole list again every page made each page slower than the last
  local rows = self.rows or 0
  local full = AH().HasFullBrowseResults()
  if not full and rows <= self.rowsAsked then return end -- nothing new: a repeat of a page we already have
  self.retries, self.waiting = 0, false
  if full then
    market.items, market.scanned = self.seen, time()
    self.oldItems = nil
    self.keyList = self.seenList
    self.state = "loading"
    self:Status("Loading item details...", nil)
    local tries, last, still = 0, -1, 0
    local function ready()
      if self.state ~= "loading" then return end
      tries = tries + 1
      local open = GL.waitingCount or 0 -- (a running count: no need to walk every item each second)
      if open == last then still = still + 1 else last, still = open, 0 end
      self:Status(("Loading item details... %d to go"):format(open), nil)
      -- stop waiting once nothing has arrived for 5 seconds (some items never answer), or after 20 seconds:
      -- the rest keeps loading quietly and the lists catch up as it arrives
      if open > 0 and still < 5 and tries < 20 then C_Timer.After(1, ready)
      else
        self.state = "ranking"
        GL.Run("scanqueue", function() self:BuildQueue() end)
      end
    end
    C_Timer.After(3, ready)
  else
    self.rowsAsked = rows
    self:Send(function() AH().RequestMoreBrowseResults() end)
  end
end

local function median(h, skipLast)
  local t = {}
  for i = 1, #h - (skipLast and 1 or 0) do t[#t + 1] = h[i].p end
  if #t == 0 then return end
  table.sort(t)
  return t[math.ceil(#t / 2)], #t
end
GL.Median = median

-- forget price history for things not seen for 30 days, so saved data stays small
function Scanner:Prune(market)
  -- once a day is plenty: walking 30,000+ histories every scan cost a stall each time
  if (GL.db.lastPrune or 0) > time() - 86400 then return end
  GL.db.lastPrune = time()
  local cutoff = time() - 30 * 86400
  local old = {}
  for key, h in pairs(market.history) do
    if not market.items[key] and (not h[#h] or h[#h].t < cutoff) then old[#old + 1] = key end
  end
  for i, key in ipairs(old) do market.history[key] = nil; if i % 200 == 0 then GL.Yield() end end
end

-- one history point per item, then tidy up
function Scanner:Record(market)
  for key, e in pairs(market.items) do GL.Yield(); addHistory(market.history, key, e.min, e.qty) end
  self:Prune(market)
end

function Scanner:BuildQueue()
  local market, queue, rest, deals, mats = GL:Market(), {}, {}, {}, GL.MaterialSet(true)
  local craftMats, extra = GL.Profit:ReagentsWorthChecking(), 0
  -- the pages already listed every key as they came in; otherwise list them now
  local keys = self.keyList
  if not keys then keys = GL.ListOf(market.items) end
  for _, key in ipairs(keys) do
    GL.Yield()
    if self.state ~= "ranking" then return end -- stopped while we were working
    local e = market.items[key]
    if e then
    local _, _, _, _, sell = GL.ItemInfo(e.itemID)
    local med = market.history[key] and median(market.history[key])
    local deMat = GL.Disenchant and GL.Disenchant.MATS[e.itemID]
    if e.depth then
      self.reused = (self.reused or 0) + 1 -- already known (see Absorb): no search needed
    elseif (mats[e.itemID] or deMat) and (key == tostring(e.itemID) or not market.items[tostring(e.itemID)]) then
      queue[#queue + 1] = { key = key, rank = 3e15 }
    elseif craftMats[e.itemID] and (key == tostring(e.itemID) or not market.items[tostring(e.itemID)]) and not GL:VendorPrice(e.itemID) then
      queue[#queue + 1] = { key = key, rank = 3e15 }
      extra = extra + 1
    -- possible deals compete for the detailed checks, biggest profit first (they used to all be checked:
    -- on a 30,000-item auction house that was over 5,000 searches, about an hour and a half)
    elseif sell and e.min < sell then
      deals[#deals + 1] = { key = key, rank = sell - e.min }
    elseif GL.Disenchant and (function() local v = GL.Disenchant:NetValue(e); return v and e.min < v end)() then
      deals[#deals + 1] = { key = key, rank = (GL.Disenchant:NetValue(e) or 0) - e.min }
    elseif med and e.min < med * 0.75 then
      deals[#deals + 1] = { key = key, rank = med - e.min }
    elseif e.qty > 1 then
      rest[#rest + 1] = { key = key, rank = e.min * math.min(e.qty, 100) }
    end
    addHistory(market.history, key, e.min, e.qty)
    end
  end
  self.keyList = nil
  self:Prune(market)
  local function byRank(a, b) return a.rank > b.rank end
  -- your materials first (leveling routes, profitable crafts), then the best deals, then the busiest items,
  -- up to "Items checked in detail" in Settings; shift-click Scan checks everything
  local room = self.deepAll and math.huge or math.max(GL.settings.maxDeep or 200, 20)
  GL.Sort(deals, byRank)
  local n = 0
  for i = 1, #deals do
    if n >= room then break end
    n = n + 1; queue[#queue + 1] = deals[i]
  end
  if n < room then
    GL.Sort(rest, byRank)
    for i = 1, #rest do
      if n >= room then break end
      n = n + 1; queue[#queue + 1] = rest[i]
    end
  end
  self.skipped = (#deals + #rest) - n
  self.queue, self.total, self.index, self.state = queue, #queue, 0, "depth"
  GL:Fire("DATA_CHANGED")
  self:Next()
end

function Scanner:Next()
  if self.state ~= "depth" then return end
  self.index = self.index + 1
  local job = self.queue[self.index]
  local e = job and GL:Market().items[job.key]
  if not job then
    if self.targeted then
      local market, silent = GL:Market(), self.total - self.checked
      market.matScan = market.matScan or {}
      market.matScan[self.targeted] = time()
      return self:Stop(("%s prices updated: %d of %d materials listed%s."):format(self.targeted, self.listed, self.total,
        silent > 0 and (", %d did not answer"):format(silent) or ""))
    end
    self:Stop(("Scan complete: %d items, %d checked in detail."):format(self.count, self.total))
    -- (the ones already known - single listings, unchanged since their last check - needed no search)
    return GL:Fire("SCAN_DONE")
  end
  if not e and not self.targeted then return self:Next() end
  self.current, self.job, self.retries = job.key, job, 0
  -- how long the rest will take, from the pace so far
  local now = GetTime and GetTime() or 0
  if self.index == 1 then self.depthStart = now end
  local left = ""
  if self.index > 5 and self.depthStart then
    local each = (now - self.depthStart) / (self.index - 1)
    local secs = each * (self.total - self.index + 1)
    left = secs >= 90 and ("  - about %d min left"):format(math.floor(secs / 60 + 0.5)) or ("  - about %d s left"):format(math.max(5, math.floor(secs / 5 + 0.5) * 5))
  end
  self:Status(("Checking prices %d / %d%s"):format(self.index, self.total, left), self.index / self.total)
  if self.index % 10 == 0 then GL:Fire("DATA_CHANGED") end
  local itemKey = GL.ItemKey(e or job)
  local order = Enum and Enum.AuctionHouseSortOrder
  local id = itemKey.itemID
  self:Send(function()
    local info = AH().GetItemKeyInfo and AH().GetItemKeyInfo(itemKey)
    local sort = (info and not info.isCommodity) and ((order and order.Buyout) or 4) or ((order and order.Price) or 0)
    AH().SendSearchQuery(itemKey, { { sortOrder = sort, reverseSort = false } }, false)
  end, function(event, a)
    return (event == "COMMODITY_SEARCH_RESULTS_UPDATED" and a == id)
      or (event == "ITEM_SEARCH_RESULTS_UPDATED" and type(a) == "table" and a.itemID == id)
  end)
end

local function addTier(tiers, price, qty)
  if qty <= 0 or not price or price <= 0 then return end
  for _, t in ipairs(tiers) do if t[1] == price then t[2] = t[2] + qty; return end end
  local last = tiers[#tiers]
  if last and last[1] == price then last[2] = last[2] + qty
  elseif #tiers < 30 then tiers[#tiers + 1] = { price, qty } end
end

Scanner.AddTier = addTier

function Scanner:StoreDepth(tiers)
  local market = GL:Market()
  local e = market.items[self.current]
  table.sort(tiers, function(a, b) return a[1] < b[1] end)
  if self.targeted then
    self.checked = self.checked + 1
    if #tiers == 0 then
      market.items[self.current], e = nil, nil -- nothing for sale any more, so drop the old price
    else
      e = e or { itemID = self.job.itemID }
      market.items[self.current] = e
      local qty = 0
      for _, t in ipairs(tiers) do qty = qty + t[2] end
      e.min, e.qty, e.t = tiers[1][1], qty, time()
      addHistory(market.history, self.current, e.min, e.qty)
      self.listed = self.listed + 1
    end
  end
  if e then e.depth, e.depthAt = tiers, time() end
  self.waiting, self.current = false, nil
  self:Next()
end

GL:On("AUCTION_HOUSE_SHOW", function()
  GL.ahOpen = true
  local town = GL.AtBlackwaterTown()
  if (town ~= nil) ~= (GL.blackwater ~= nil) then GL.idIndex = nil end
  GL.blackwater = town
  if town then GL:Print(("Blackwater auction house (%s): its own prices, and a %d%% cut."):format(town, GL.BLACKWATER_CUT)) end
end) -- scans only start when you press Scan auctions
GL:On("AUCTION_HOUSE_CLOSED", function() GL.ahOpen = false; if GL.blackwater then GL.blackwater, GL.idIndex = nil, nil end; Scanner:Stop("Auction house closed. Scan stopped.") end)
-- The client says UPDATED for the first page and, on most versions, again after every extra page (with the
-- whole list so far), next to ADDED (with just the new rows). Once ADDED has been seen, UPDATED only nudges;
-- on a client without ADDED, only the rows past the ones already read are looked at.
GL:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function()
  if Scanner.state ~= "browse" or Scanner.foreign then return end
  if Scanner.gotAdded and (Scanner.rows or 0) > 0 then
    if not Scanner.advancing then Scanner.advancing = true; C_Timer.After(0, function() Scanner.advancing = false; Scanner:Advance() end) end
    return
  end
  Scanner:Absorb(AH().GetBrowseResults(), (Scanner.rows or 0) + 1)
end)
GL:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(added)
  if Scanner.state == "browse" and not Scanner.foreign then Scanner.gotAdded = true; Scanner:Absorb(added) end
end)

-- Another browse search (the player's, or Blizzard's favorites list) replaces the list we are paging through.
-- Its results must not be saved as the whole auction house, so ignore them and start our list again.
local function foreignBrowse()
  if Scanner.own or Scanner.state ~= "browse" then return end
  Scanner.restarts = (Scanner.restarts or 0) + 1
  if Scanner.restarts > 3 then
    return Scanner:Stop("Scan stopped: another auction house search kept replacing it. Nothing was saved.")
  end
  Scanner.foreign = true
  Scanner:Status("Another search interrupted the scan. Starting the list again...", nil)
  local first = Scanner.first
  GL.AHQ:Cancel("scanner")
  Scanner:Send(function() Scanner.foreign, Scanner.rowsAsked, Scanner.rows, Scanner.rowSeen = false, -1, 0, {}; first() end)
end
-- A search for one item during the detail pass can push ours aside; ask again once the server is free.
local function foreignSearch()
  if Scanner.own or GL.AHQ.sending or Scanner.state ~= "depth" or not Scanner.waiting then return end
  GL.AHQ:Requeue("scanner")
end
Scanner.ForeignBrowse, Scanner.ForeignSearch = foreignBrowse, foreignSearch
GL:On("READY", function()
  if not (hooksecurefunc and C_AuctionHouse) then return end
  for _, name in ipairs({ "SendBrowseQuery", "SearchForFavorites" }) do
    if C_AuctionHouse[name] then hooksecurefunc(C_AuctionHouse, name, foreignBrowse) end
  end
  for _, name in ipairs({ "SendSearchQuery", "SendSellSearchQuery" }) do
    if C_AuctionHouse[name] then hooksecurefunc(C_AuctionHouse, name, foreignSearch) end
  end
end)
GL:On("AUCTION_HOUSE_BROWSE_FAILURE", function()
  if Scanner.state == "browse" then Scanner:Stop("The auction house rejected the search. Try again shortly.") end
end)

GL:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID)
  if Scanner.state ~= "depth" or not Scanner.current then return end
  local market = GL:Market()
  local e = market.items[Scanner.current]
  local id = (e and e.itemID) or (Scanner.job and Scanner.job.itemID)
  if id ~= itemID then return end
  local plain = tostring(itemID)
  if Scanner.current ~= plain then
    -- the browse list filed this commodity under an item level; one price per commodity is enough
    if e then market.items[plain], market.items[Scanner.current] = e, nil; e.itemLevel, e.itemSuffix = nil, nil end
    market.history[plain] = market.history[plain] or market.history[Scanner.current]
    market.history[Scanner.current] = nil
    Scanner.current = plain
  end
  if GL.AHQ.AllZeroCommodity(itemID) then
    if GL.AHQ:ZeroRetry("scanner", plain) then return end
    Scanner.waiting, Scanner.current = false, nil -- still nothing: keep the old price rather than wipe it
    return Scanner:Next()
  end
  local tiers = {}
  for i = 1, AH().GetNumCommoditySearchResults(itemID) do
    local r = AH().GetCommoditySearchResultInfo(itemID, i)
    if r then addTier(tiers, r.unitPrice, r.quantity - (r.numOwnerItems or 0)) end
  end
  Scanner:StoreDepth(tiers)
end)

-- For item (non-commodity) results of things that don't stack (gear, bags), buyoutAmount is what one purchase of the
-- row pays and quantity counts identical listings grouped together: dividing by it made a 1g 71s bag read as 3s (seen
-- in game by another addon's author, 18 November). For a stackable item, quantity is the stack in that auction and the
-- buyout covers all of it. GL.ItemRow tells the two apart by the item's stack size (2.43.0).
function GL.ItemRow(r, itemID)
  local q = math.max(r.quantity or 1, 1)
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local stack = info and select(8, info(itemID or (r.itemKey and r.itemKey.itemID) or 0))
  if type(stack) == "number" and stack > 1 then
    return math.floor(r.buyoutAmount / q), q, true -- one auction of q units, bought whole
  end
  return r.buyoutAmount, q, false -- q identical listings, one unit each
end
GL:On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey)
  if Scanner.state ~= "depth" or not Scanner.current or type(itemKey) ~= "table" then return end
  -- the queue counts any answer for this item as the answer, so take it even if the server filed it under
  -- another item level or suffix (insisting on the exact key left the scan waiting for good)
  local cur = GL:Market().items[Scanner.current]
  local want = (cur and cur.itemID) or (Scanner.job and Scanner.job.itemID)
  if Scanner.current ~= GL.Key(itemKey) and itemKey.itemID ~= want then return end
  local tiers = {}
  local item = GL:Market().items[Scanner.current]
  for i = 1, AH().GetNumItemSearchResults(itemKey) do
    local r = AH().GetItemSearchResultInfo(itemKey, i)
    if r and r.buyoutAmount and not r.containsOwnerItem then
      local unit, q = GL.ItemRow(r, itemKey.itemID)
      addTier(tiers, unit, q)
      if item and r.itemLink and (not item.linkPrice or unit < item.linkPrice) then
        item.link, item.linkPrice = r.itemLink, unit -- the exact variant, stats and all
      end
    end
  end
  Scanner:StoreDepth(tiers)
end)
