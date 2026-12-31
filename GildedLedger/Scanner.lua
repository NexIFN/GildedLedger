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
  self.rows, self.rowSeen, self.gotAdded, self.pages, self.reading = 0, {}, false, nil, nil
  self.zeroWait, GL.AHQ.zero.scanner = false, nil
  self.at, self.hot, self.queued, self.filling, self.extra = 0, nil, nil, false, 0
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
  -- stopped halfway through the pages: the prices read so far are good, keep them
  if self.state == "browse" and not self.foreign and self.seen and (self.count or 0) > 0 then
    local items = GL:Market().items
    for key, e in pairs(self.seen) do items[key] = e end
  end
  self.state, self.pending, self.waiting, self.queue, self.current = "idle", nil, false, nil, nil
  self.hot, self.queued, self.filling = nil, nil, false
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
  self.at, self.hot, self.queued, self.filling, self.extra = 0, nil, nil, false, 0
  self:Watch()
  self:Next()
  GL:Fire("DATA_CHANGED")
end

-- Watchdog: retry a silent request twice, then move on.
-- (retries and timeouts now live in the shared request queue)
function Scanner:Watch() end

-- An item's price history: { time, price, amount, time, price, amount, ... }, newest last. It is kept as one short text
-- per item (2.94.0: minutes, price, amount, then minutes since the last one ...) and turned into the list when it's read. As
-- lists, two auction houses came to 19 MB of saved data, and the game can refuse to read a file with too many numbers in it.
local function flat(h)
  if type(h) == "string" then
    local out, n, t = {}, 0, 0
    for dt, p, q in h:gmatch("(%d+),(%d+),(%d+)") do
      t = t + dt
      out[n + 1], out[n + 2], out[n + 3] = t * 60, tonumber(p), tonumber(q)
      n = n + 3
    end
    return out
  end
  if type(h[1]) ~= "table" then return h end
  local out = {} -- (saves from before 2.78.0)
  for _, p in ipairs(h) do local n = #out; out[n + 1], out[n + 2], out[n + 3] = p.t or 0, p.p or 0, p.q or 0 end
  return out
end
GL.FlatHistory = flat
local function pack(h)
  local out, last = {}, 0
  for i = 1, #h, 3 do
    local t = math.max(last, math.floor((h[i] or 0) / 60))
    out[#out + 1] = ("%.0f,%.0f,%.0f"):format(t - last, h[i + 1] or 0, h[i + 2] or 0)
    last = t
  end
  return table.concat(out, ",")
end
GL.PackHistory = pack
local KEEP = 14
local GAPS, FROM, REST = {}, {}, {} -- (kept between calls: this runs for every item listed, 30,000 a scan)
-- the same as below, straight on the text: no list made of it and no text put together again
local function addText(h, now, price, qty)
  local n, sum, before = 0, 0, 0
  for a, dt, b in h:gmatch("()(%d+)(),%d+,%d+") do
    n = n + 1
    GAPS[n], FROM[n], REST[n] = tonumber(dt), a, b
    before = sum; sum = sum + GAPS[n]
  end
  if n == 0 then return nil end
  if now - sum * 60 < 3600 then return h:sub(1, FROM[n] - 1) .. ("%.0f,%.0f,%.0f"):format(math.max(0, sum - before), price, qty) end
  h = ("%s,%.0f,%.0f,%.0f"):format(h, math.max(0, math.floor(now / 60) - sum), price, qty)
  if n < KEEP then return h end
  local drop, least = 1, nil
  for k = 2, n - 5 do
    local gap = GAPS[k] + GAPS[k + 1]
    if not least or gap < least then drop, least = k, gap end
  end
  if now - GAPS[1] * 60 > 30 * 86400 then drop = 1 end
  return h:sub(1, FROM[drop] - 1) .. ("%d"):format(GAPS[drop] + GAPS[drop + 1]) .. h:sub(REST[drop + 1])
end
local function addHistory(history, key, price, qty, at)
  local h, now = history[key], at or time()
  if not h then history[key] = pack({ now, price, qty }); return end
  if type(h) == "string" then
    local new = addText(h, now, price, qty)
    if new then history[key] = new return end
  end
  h = flat(h)
  local n = #h
  if n >= 3 and now - h[n - 2] < 3600 then h[n - 1], h[n] = price, qty; history[key] = pack(h) return end
  h[n + 1], h[n + 2], h[n + 3] = now, price, qty
  if n + 3 > KEEP * 3 then
    -- full: the point that says least goes, the one with its neighbours closest in time (2.81.0: dropping the oldest meant
    -- a few scans in one evening pushed out last week, and "usual" was only today). The newest six always stay.
    local drop, least = 1, nil
    for k = 4, n + 1 - 18, 3 do
      local gap = h[k + 3] - h[k - 3]
      if not least or gap < least then drop, least = k, gap end
    end
    if now - h[1] > 30 * 86400 then drop = 1 end
    for k = drop, n do h[k] = h[k + 3] end
    h[n + 1], h[n + 2], h[n + 3] = nil, nil, nil
  end
  history[key] = pack(h)
end
GL.AddHistory = addHistory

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
  -- (2.96.1) a page is 500 items: read over a few frames instead of holding one up for 12 to 18 ms
  self.pages = self.pages or {}
  self.pages[#self.pages + 1] = { results, from or 1 }
  if not self.reading then self:Read() end
end
Scanner.SLICE = 3 -- ms of a frame
function Scanner:Read()
  self.reading = nil
  if self.state ~= "browse" or self.foreign then self.pages = nil return end
  local clock = debugprofilestop
  local t0 = clock and clock()
  local page = self.pages and self.pages[1]
  while page do
    local at = self:ReadRows(page[1], page[2], t0)
    if t0 and at then GL.Spent(clock() - t0); if not GL.firing then GL.CpuCharge(GL.cpu.events, "auction pages", clock() - t0) end end
    if at then
      page[2] = at
      local token = {}
      self.reading = token
      C_Timer.After(0, function() if self.reading == token then self:Read() end end)
      return
    end
    table.remove(self.pages, 1)
    page = self.pages[1]
  end
  if t0 and not GL.firing then GL.Spent(clock() - t0); GL.CpuCharge(GL.cpu.events, "auction pages", clock() - t0) end
  self:Status(("Reading the auction house... %d items"):format(self.count), nil)
  -- the client may report one page more than once; decide what to do once per frame
  if not self.advancing then
    self.advancing = true
    C_Timer.After(0, function() self.advancing = false; self:Advance() end)
  end
end
-- the rows of one page; returns where to go on when this frame's time is up
function Scanner:ReadRows(results, from, t0)
  local rowSeen = self.rowSeen or {}
  self.rowSeen = rowSeen
  local now = time()
  for i = from, #results do
    if t0 and i > from and i % 10 == 0 and debugprofilestop() - t0 > Scanner.SLICE then return i end
    local r = results[i]
    local key = GL.Key(r.itemKey)
    if not rowSeen[key] then rowSeen[key] = true; self.rows = (self.rows or 0) + 1 end
    if not self.seen[key] and r.minPrice and r.minPrice > 0 then
      local k = r.itemKey
      local e = { itemID = k.itemID, min = r.minPrice, qty = r.totalQuantity or 1, t = now }
      -- (only what isn't 0: 30,000 of these are kept)
      if (k.itemLevel or 0) ~= 0 then e.itemLevel = k.itemLevel end
      if (k.itemSuffix or 0) ~= 0 then e.itemSuffix = k.itemSuffix; GL.FullScan.LearnEnding(k) end
      if (k.battlePetSpeciesID or 0) ~= 0 then e.battlePetSpeciesID = k.battlePetSpeciesID end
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
      -- Ask the game only about items that could be a vendor deal (and gear, for disenchanting, after those). Asking about
      -- every item kept the game busy for minutes after each scan, and the deals waited in the same line (2.78.0).
      local sell, sure = GL.SellOf(k.itemID)
      if not sure then
        if not sell or sell * 1.5 > e.min then GL.Load(k.itemID, false, true)
        else
          local class = GL.ItemClass(k.itemID)
          if class == 2 or class == 4 then GL.Load(k.itemID) end
        end
      end
      GL.Flips:Seen(key, e) -- deals show up while the pages are still coming in
    end
  end
end

function Scanner:Advance()
  if self.state ~= "browse" or self.foreign or self.pages and self.pages[1] then return end -- (still reading: it asks again after)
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
    self.state = "ranking" -- (no waiting for item details: a deal they turn up goes to the front of the line, see Want)
    self:Status("Sorting out the best deals...", nil)
    GL.Run("scanqueue", function() self:BuildQueue() end)
    GL.Flips:Sweep() -- (what isn't listed any more goes)
  else
    self.rowsAsked = rows
    self:Send(function() AH().RequestMoreBrowseResults() end)
  end
end

-- The usual price: the middle one of a price history, each price counting for the time it lasted (up to a day), so six
-- scans in one evening don't outvote the week before. Returns it, how many prices, and the hours they span.
local function median(h, skipLast)
  local t, total = {}, 0
  if type(h) == "string" or type(h[1]) == "table" then h = flat(h) end
  local last = #h - (skipLast and 3 or 0)
  for i = 2, last, 3 do
    local to = h[i + 2] or (i > 3 and h[i - 1] + (h[i - 1] - h[i - 4])) or h[i - 1] + 86400
    local w = math.min(24, math.max(0.5, (to - h[i - 1]) / 3600))
    t[#t + 1], total = { h[i], w }, total + w
  end
  if #t == 0 then return end
  table.sort(t, function(a, b) return a[1] < b[1] end)
  local sum = 0
  for _, x in ipairs(t) do
    sum = sum + x[2]
    if sum >= total / 2 - 0.001 then return x[1], #t, (h[last - 2] - h[1]) / 3600 end
  end
  return t[#t][1], #t, 0
end
-- quick test, without sorting anything: is this price a quarter or more under the usual one?
function GL.FarBelowUsual(h, price)
  if type(h) == "string" then -- (asked for every item listed: no list is made of it)
    local n, above, floor, prev = 0, 0, price / 0.75, nil
    for p in h:gmatch("%d+,(%d+),%d+") do
      if prev then n = n + 1; if prev > floor then above = above + 1 end end
      prev = tonumber(p)
    end
    return n >= 3 and above > n / 2
  end
  if type(h) == "string" or type(h[1]) == "table" then h = flat(h) end
  local n, above, floor = 0, 0, price / 0.75
  for i = 2, #h - 3, 3 do n = n + 1; if h[i] > floor then above = above + 1 end end
  return n >= 3 and above > n / 2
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
    GL.Yield()
    local f = flat(h)
    if type(h) ~= "string" then market.history[key] = pack(f) end -- (an older save)
    local last = f[#f - 2]
    if not market.items[key] and (not last or last < cutoff) then old[#old + 1] = key end
  end
  for i, key in ipairs(old) do market.history[key] = nil; if i % 200 == 0 then GL.Yield() end end
end

-- one history point per item, then tidy up
function Scanner:Record(market)
  for key, e in pairs(market.items) do GL.Yield(); addHistory(market.history, key, e.min, e.qty) end
  self:Prune(market)
end

-- What to look at in detail, in this order: possible deals, most profit first; then your materials (leveling routes,
-- profitable crafts) in turn with the busiest items. "Items checked in detail" in Settings is the limit for the deals and
-- the busiest items together; shift-click Scan checks everything.
function Scanner:BuildQueue()
  local market, rest, deals, mats = GL:Market(), {}, {}, {}
  local routeMats, craftMats = GL.MaterialSet(true), nil
  local keep = 1 - GL.Cut() / 100
  -- the pages already listed every key as they came in; otherwise list them now
  local keys = self.keyList
  if not keys then keys = GL.ListOf(market.items) end
  local later = {}
  for _, key in ipairs(keys) do
    GL.Yield()
    if self.state ~= "ranking" then return end -- stopped while we were working
    local e = market.items[key]
    if e then
      local h = market.history[key]
      if e.depth then self.reused = (self.reused or 0) + 1 -- already known (see Absorb): no search needed
      else
        local sell, sure = GL.SellOf(e.itemID)
        local many = math.min(e.qty or 1, 50)
        local gain = sure and sell > e.min and (sell - e.min) * many or 0
        if h and GL.FarBelowUsual(h, e.min) then
          local st = GL.MarketInfo:Stats(key) -- (as many as a day sells, not the whole pile)
          if st and (st.perDay or 0) > 0 then gain = math.max(gain, (median(h, true) * keep - e.min) * math.min(many, math.max(1, st.perDay))) end
        end
        if gain > 0 then deals[#deals + 1] = { key = key, rank = gain }
        else later[#later + 1] = key end
      end
      addHistory(market.history, key, e.min, e.qty)
    end
  end
  self.keyList = nil
  local function byRank(a, b) return a.rank > b.rank end
  GL.Sort(deals, byRank)
  local room = self.deepAll and math.huge or math.max(GL.settings.maxDeep or 200, 20)
  local queue, queued = {}, {}
  for i = 1, math.min(#deals, room) do queue[i] = deals[i]; queued[deals[i].key] = true end
  local left, small = 0, {}
  for i = #queue + 1, #deals do small[deals[i].key] = true; later[#later + 1] = deals[i].key end -- (a material can be a small deal too)
  room = room - #queue
  -- start on the deals now; the rest of the list is worked out while they're being checked
  self.queue, self.queued, self.hot, self.total, self.index, self.state = queue, queued, {}, #queue, 0, "depth"
  self.dealCount, self.filling, self.at, self.extra = #queue, true, 0, 0
  GL:Fire("DATA_CHANGED", "scan")
  if #queue > 0 then self:Next() end
  craftMats = GL.Profit:ReagentsWorthChecking()
  for _, key in ipairs(later) do
    GL.Yield()
    if self.state ~= "depth" or self.queue ~= queue then return end
    local e = market.items[key]
    if e and not e.depth and not queued[key] then
      local id = e.itemID
      local plain = key == tostring(id) or not market.items[tostring(id)]
      local class = GL.ItemClass(id)
      local worth = (class == 2 or class == 4) and GL.Disenchant and GL.Disenchant:NetValue(e)
      if worth and e.min < worth then rest[#rest + 1] = { key = key, rank = 1e12 + worth - e.min }
      elseif plain and (routeMats[id] or GL.Disenchant and GL.Disenchant.MATS[id] or craftMats[id] and not GL:VendorPrice(id)) then mats[#mats + 1] = { key = key }
      elseif (e.qty or 1) > 1 then rest[#rest + 1] = { key = key, rank = e.min * math.min(e.qty, 100) }
      elseif small[key] then left = left + 1 end
    end
  end
  GL.Sort(rest, byRank)
  local a, b, n = 1, 1, 0
  while mats[a] or (rest[b] and n < room) do
    if mats[a] then queue[#queue + 1] = mats[a]; queued[mats[a].key] = true; a = a + 1 end
    if rest[b] and n < room then queue[#queue + 1] = rest[b]; queued[rest[b].key] = true; b, n = b + 1, n + 1 end
  end
  self.skipped = left + #rest - n
  self.total, self.filling = #queue + (self.extra or 0), false
  self:Prune(market)
  if self.state == "depth" and not self.current then self:Next() end
end

-- a deal turned up while the scan is on (an item's vendor price arrived): look at it next
function Scanner:Want(key, gain)
  if self.targeted or not self.hot or (self.state ~= "depth") or self.queued[key] then return end
  if #self.hot >= 100 then return end
  self.queued[key] = true
  self.hot[#self.hot + 1] = { key = key, rank = gain or 0 }
  self.total, self.extra = self.total + 1, (self.extra or 0) + 1
  if not self.current then self:Next() end
end

function Scanner:Next()
  if self.state ~= "depth" then return end
  local job
  if self.hot and #self.hot > 0 then
    local at = 1
    for i, h in ipairs(self.hot) do if h.rank > self.hot[at].rank then at = i end end
    job = table.remove(self.hot, at)
  else
    self.at = (self.at or 0) + 1
    job = self.queue[self.at]
    if not job and self.filling then self.at = self.at - 1; self.current = nil return end -- (BuildQueue goes on when it has the rest)
  end
  self.index = self.index + 1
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
    -- how many scans apart by an hour or more this auction house has had (resale deals need a few)
    local m = GL:Market()
    if m.scans and time() - (m.countedAt or 0) >= 3600 then m.scans, m.countedAt = m.scans + 1, time() end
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
  local deals = not self.targeted and (self.at or 0) <= (self.dealCount or 0)
  self:Status((self.targeted and "Checking prices %d / %d%s" or deals and "Checking the best deals %d / %d%s" or "Deals checked. Now materials and busy items: %d / %d%s"):format(
    self.index, self.total, left), math.min(1, self.index / math.max(self.total, 1)))
  if self.index % 25 == 0 then GL:Fire("DATA_CHANGED", "scan") end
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
  GL.Flips:Touch(self.current)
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
  Scanner.foreign, Scanner.pages, Scanner.reading = true, nil, nil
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
    GL.Flips:Touch(Scanner.current)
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

-- ------------------------------------------------------------------ the saved file's limit
-- The game loads nothing at all of a saved file that holds more than 262,143 different numbers and texts, and says nothing
-- about it: the ledger, lists and settings would be gone too (tested in the game by another author, December 2026). Two or
-- three full auction houses can get there. So they are counted as you log out, and old prices go first when it gets close:
-- those of the market you looked at longest ago, its live listings before its price history. Never anything else.
local Guard = { MOST = 210000 }
GL.SaveGuard = Guard
function Guard.Count(db)
  local seen, n = {}, 0
  local function add(v)
    if v ~= nil and not seen[v] then
      local t = type(v)
      if t == "string" or t == "number" then seen[v] = true; n = n + 1 end
    end
  end
  local function walk(t)
    for k, v in pairs(t) do add(k); if type(v) == "table" then walk(v) else add(v) end end
  end
  walk(db)
  return n
end
function Guard.Run(db, now)
  local n = Guard.Count(db)
  if n <= Guard.MOST or type(db.markets) ~= "table" then return n, 0 end
  local list = {}
  for key, m in pairs(db.markets) do if type(m) == "table" then list[#list + 1] = { key = key, m = m, at = key == now and math.huge or m.scanned or 0 } end end
  table.sort(list, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.key < b.key end)
  local cut = 0
  -- 1: listings and lots of the other markets, 2: their history, 3: this market's older histories
  for _, parts in ipairs({ { "items", "lots", "variants" }, { "history", "sold" } }) do
    for _, x in ipairs(list) do
      if x.key ~= now then
        for _, p in ipairs(parts) do if x.m[p] and next(x.m[p]) then x.m[p] = {}; cut = cut + 1 end end
        n = Guard.Count(db)
        if n <= Guard.MOST then return n, cut end
      end
    end
  end
  local mine = db.markets[now]
  if mine and mine.history then
    for key in pairs(mine.history) do if not (mine.items and mine.items[key]) then mine.history[key] = nil end end
    cut = cut + 1
  end
  return Guard.Count(db), cut
end
GL:On("PLAYER_LOGOUT", function() if GL.db then pcall(Guard.Run, GL.db, GL.MarketKey()) end end)
