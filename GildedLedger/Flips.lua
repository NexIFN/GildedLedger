-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
local _, GL = ...
local Flips = {}
GL.Flips = Flips
local MAX_UNITS = 200 -- never suggest buying more than this of one item
-- Resale deals (rewritten in 2.81.0). It used to take every listing under a price gap and count on selling the whole pile
-- just under the next one: "buy 73 gauntlets". Now a deal has to be one you can really finish:
--   it sells for its usual price in your earlier scans (or TSM's), never for a price only the next seller hopes for
--   people buy it: your scans have seen it sell
--   no more than about two days of sales, when you get half of them
--   what's left on the auction house afterwards isn't cheaper than you: buying 9 out of a wall of 73 is no deal
--   and it still makes 15% after the cut
local SHARE, DAYS, MARGIN = 0.5, 2, 0.15

-- Units listed under what a vendor pays: no auction cut and no waiting for a buyer.
local function vendorFlip(tiers, sell)
  local units, cost, maxUnit = 0, 0, 0
  for _, t in ipairs(tiers) do
    if t[1] >= sell or units >= MAX_UNITS then break end
    local q = math.min(t[2], MAX_UNITS - units)
    units, cost, maxUnit = units + q, cost + t[1] * q, t[1]
  end
  if units > 0 then
    return { kind = "Vendor", units = units, cost = cost, maxUnit = maxUnit, sellAt = sell, profit = sell * units - cost, conf = "Sure" }
  end
end

-- What it can be sold for again (2.99.0). The middle of earlier scans alone lost gold on two kinds of item: one whose price
-- has been falling (the middle is from better days), and one somebody pushed up for a day (half the scans saw that price).
--   the lower part of earlier scans (Flips.LOW of the way up), not the middle: simulated markets with known buyers
--   made money on 57 of 100 deals with the middle, 81 with this
--   a price that keeps falling: carried on for the days until yours would sell
--   today's sellers (in resaleFlip): when half of what's listed is cheaper than that, nobody will pay more
-- h: { time, lowest, listed, ... } oldest first, today's scan last. Returns the price, how many earlier scans, falling or not.
Flips.LOW, Flips.AHEAD, Flips.FALL, Flips.LESS, Flips.CROWD = 0.25, 2, 0.02, 0.25, 4
function Flips.Usual(h)
  local n = math.floor(#h / 3) - 1
  if n < 1 then return nil, 0 end
  local list = {}
  for i = 1, n do list[i] = h[i * 3 - 1] end
  table.sort(list)
  local ref = list[math.max(1, math.ceil(n * Flips.LOW))]
  local falling = false
  if n >= 4 then
    -- the middle of all the slopes between scans up to five days back: one odd scan doesn't bend it
    local slopes, last = {}, h[n * 3 - 2]
    for i = 1, n do
      for j = i + 1, n do
        local days = (h[j * 3 - 2] - h[i * 3 - 2]) / 86400
        if days >= 0.5 and last - h[i * 3 - 2] <= 5 * 86400 then slopes[#slopes + 1] = math.log(h[j * 3 - 1] / h[i * 3 - 1]) / days end
      end
    end
    if #slopes >= 3 then
      table.sort(slopes)
      local slope = slopes[math.ceil(#slopes / 2)]
      if slope < -Flips.FALL then
        falling = true
        local recent = { h[n * 3 - 1], h[n * 3 - 4], h[n * 3 - 7] }
        table.sort(recent)
        ref = math.min(ref, recent[2] * math.exp(math.max(slope, -0.5) * Flips.AHEAD))
      end
    end
  end
  return math.max(1, math.floor(ref)), n, falling
end

-- Buy the few that are too cheap, sell them for the usual price.
-- perDay: how many sell a day; nil when only TSM knows the item (then just a few)
local function resaleFlip(tiers, ref, samples, cut, perDay, falling, had)
  if not ref or samples < 3 or perDay and perDay <= 0 then return nil end
  local most = perDay and math.min(MAX_UNITS, math.max(1, math.floor(perDay * SHARE * DAYS * (falling and Flips.LESS or 1) + 0.5))) or 3 -- (fewer of something that keeps getting cheaper)
  most = most - (had or 0) -- (what you bought to resell is still to be sold)
  if most <= 0 then return nil end
  if #tiers > 1 then
    local total, sum = 0, 0
    for _, t in ipairs(tiers) do total = total + t[2] end
    for _, t in ipairs(tiers) do
      sum = sum + t[2]
      if sum * 2 >= total then if total >= Flips.CROWD then ref = math.min(ref, t[1]) end break end
    end
  end
  local best, units, cost = nil, 0, 0
  for k, t in ipairs(tiers) do
    units, cost = units + t[2], cost + t[1] * t[2]
    if units > most or t[1] >= ref then break end
    local nxt = tiers[k + 1]
    local target = nxt and math.min(ref, nxt[1] - 1) or ref
    local profit = math.floor(target * units * (1 - cut)) - cost
    if profit >= cost * MARGIN and (not best or profit > best.profit) then
      best = { kind = "Resale", units = units, cost = cost, maxUnit = t[1], sellAt = target, profit = profit }
    end
  end
  if best then
    best.days = perDay and best.units / (perDay * SHARE) or nil
    best.conf = (not best.days or best.days > 3) and "Low" or (best.days <= 1 and samples >= 5 and not falling) and "High" or "Medium"
  end
  return best
end
-- "Sells in", in words
function Flips.When(deal)
  if deal.kind == "Vendor" then return "Now" end
  local d = deal.days
  if not d then return "?" end
  if d <= 0.5 then return "Hours" elseif d <= 1.25 then return "1 day" elseif d <= 7.5 then return ("%d days"):format(math.floor(d + 0.5)) end
  return "Weeks"
end

-- What you bought of an item to resell in the last two days: a deal is for about two days of sales, and right after buying
-- one the next listings up used to be offered as another, again and again.
local HOLD = DAYS * 86400
function Flips.Holding(key)
  local all = key and GL.db and GL.db.flipHeld and GL.db.flipHeld[GL.MarketKey()]
  local h = all and all[key]
  if not h then return 0 end
  if time() - h[1] > HOLD then all[key] = nil return 0 end
  return h[2]
end
function Flips.Hold(key, n)
  if not key or (n or 0) <= 0 then return end
  GL.db.flipHeld = GL.db.flipHeld or {}
  local mk = GL.MarketKey()
  local all = GL.db.flipHeld[mk] or {}
  GL.db.flipHeld[mk] = all
  for k, h in pairs(all) do if time() - h[1] > HOLD then all[k] = nil end end
  all[key] = { time(), Flips.Holding(key) + n }
end

function Flips:Evaluate(kind, tiers, sell, ref, samples, perDay, falling, key)
  if kind == "Disenchant" then return ref and GL.Disenchant.Flip(tiers, ref) or nil end
  if kind == "Vendor" then return sell and sell > 0 and vendorFlip(tiers, sell) or nil end
  return resaleFlip(tiers, ref, samples or 0, GL.Cut() / 100, perDay, falling, Flips.Holding(key))
end

local function keyInfo(itemKey)
  local fn = C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo
  if not fn then return end
  local ok, info = pcall(fn, itemKey) -- also asks the server for it if not loaded
  return ok and info or nil
end

-- Which one exactly: full name with suffix, item level, level needed and type.
local function describe(deal, e)
  local itemKey = GL.ItemKey(e)
  local info = keyInfo(itemKey)
  if info and info.itemName and info.itemName ~= "" then e.exact, e.quality, e.iconID = info.itemName, info.quality, info.iconFileID end
  local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local name, link, quality, level, minLevel, kind, subKind
  if getInfo then name, link, quality, level, minLevel, kind, subKind = getInfo(e.link or e.itemID) end
  local parts = {}
  local ilvl = (e.itemLevel or 0) > 0 and e.itemLevel or level
  if kind == "Armor" or kind == "Weapon" then
    if ilvl and ilvl > 0 then parts[#parts + 1] = "Item level " .. ilvl end
    if minLevel and minLevel > 0 then parts[#parts + 1] = "needs level " .. minLevel end
  end
  if subKind and subKind ~= "" then parts[#parts + 1] = subKind elseif kind and kind ~= "" then parts[#parts + 1] = kind end
  deal.itemKey, deal.link = itemKey, e.link or link
  deal.needsKey, deal.full, deal.itemLevel = e.needsKey and not e.resolvedKey, e.full, e.itemLevel
  deal.name = e.exact or name or GL.ItemName(e.itemID)
  deal.quality = e.quality or quality or 1
  deal.icon = e.iconID or GL.ItemIcon(e.itemID)
  deal.detail = table.concat(parts, ", ")
  if deal.kind == "Resale" and GL.Watch then deal.trust = GL.Watch.TrustText(e.itemID, deal.key) end
end

Flips.Describe = describe

-- The deals of one item (none, one or two), or nil. Cheap for the thousands that aren't a deal: the price history and TSM
-- are only looked at when the price could be one.
function Flips:Deals(key, e)
  if not (e and e.min) then return nil end
  local sell, sure = GL.SellOf(e.itemID)
  if e.link then sell = select(5, GL.ItemInfo(e.link)) or sell end -- variants can vendor for more or less
  if not sure and not e.link then
    if not sell or sell * 1.5 > e.min then GL.Load(e.itemID, false, true) end -- (only a guess: ask, and look again then)
    sell = nil
  end
  local history = GL:Market().history
  local h = history[key]
  local far = not e.depth and h and GL.FarBelowUsual(h, e.min)
  if not (e.depth or far or (sell and sell > e.min)) then return nil end
  if h then h = GL.FlatHistory(h) end
  local cut = GL.Cut() / 100
  local tiers = e.depth or { { e.min, 1 } }
  -- compare against earlier scans only, not the one we are looking at
  local ref, samples, refFrom, falling
  if h and (e.depth or far) then
    ref, samples, falling = Flips.Usual(h)
  end
  if e.depth and (samples or 0) < 3 then
    local tsm = GL.MarketValue(e.itemID)
    if tsm then ref, samples, refFrom = tsm, 5, "TSM" end
  end
  local v = sell and sell > 0 and vendorFlip(tiers, sell)
  local stats, r
  if ref and samples >= 3 and e.min * (1 + MARGIN) < ref * (1 - cut) then
    stats = GL.MarketInfo:Stats(key)
    local perDay = stats and stats.perDay
    if refFrom ~= "TSM" then perDay = perDay or 0 elseif perDay == 0 then perDay = nil end -- (too few scans to tell)
    if e.depth then r = resaleFlip(tiers, ref, samples, cut, perDay, falling, Flips.Holding(key))
    elseif (perDay or 0) <= 0 then far = nil end
  end
  -- far under its usual price, but its listings haven't been looked at yet: shown as a maybe, for the cheapest one
  if far and stats then
    local profit = math.floor(ref * (1 - cut)) - e.min
    if profit > 0 then r = { kind = "Resale", units = 1, cost = e.min, maxUnit = e.min, sellAt = ref, profit = profit, conf = "Unchecked", unchecked = true,
      days = 1 / (stats.perDay * SHARE) } end
  end
  -- a sure vendor deal stays listed even when a riskier resale would earn more
  if r and v and r.profit <= v.profit then r = nil end
  if not (r or v) then return nil end
  stats = stats or GL.MarketInfo:Stats(key)
  local out
  for _, deal in ipairs({ v or false, r or false }) do
    if deal and deal.profit >= GL.settings.minProfit then
      deal.rate, deal.perDay = GL.MarketInfo.RateText(stats), stats and stats.perDay
      if refFrom == "TSM" and deal.perDay == 0 then deal.perDay = nil end
      deal.key, deal.itemID, deal.sell, deal.ref, deal.samples, deal.refFrom, deal.falling = key, e.itemID, sell, ref, samples or 0, refFrom, falling
      deal.roi = deal.cost > 0 and deal.profit / deal.cost or 0
      -- the rest (exact name, item level, quality) when the row is shown: Flips.Detail. Asking the game for every deal's
      -- name brought thousands of answers, and each batch redrew the list
      deal.name, deal.quality, deal.icon, deal.detail = e.exact or GL.ItemName(e.itemID), e.quality or 1, e.iconID or GL.ItemIcon(e.itemID), ""
      deal.itemKey, deal.link, deal.itemLevel = GL.ItemKey(e), e.link, e.itemLevel
      deal.needsKey, deal.full, deal.entry = e.needsKey and not e.resolvedKey, e.full, e
      out = out or {}
      out[#out + 1] = deal
    end
  end
  return out
end
function Flips.Detail(deal)
  if deal and deal.entry then
    local e = deal.entry
    deal.entry = nil
    describe(deal, e)
  end
  return deal
end

-- every item, in the background; answers the list and the same by item
function Flips:Compute()
  local market, out, by, ids = GL:Market(), {}, {}, {}
  for _, key in ipairs(GL.ListOf(market.items)) do
    GL.Yield()
    local e = market.items[key]
    if e then
      local had = ids[e.itemID]
      if not had then ids[e.itemID] = key elseif type(had) == "table" then had[#had + 1] = key else ids[e.itemID] = { had, key } end
      local d = self:Deals(key, e)
      if d then by[key] = d; for _, x in ipairs(d) do out[#out + 1] = x end end
    end
  end
  return out, by, ids
end

Flips.cache, Flips.by, Flips.ids, Flips.dirty = {}, {}, {}, true

local function byProfit(a, b)
  if a.profit ~= b.profit then return a.profit > b.profit end
  if a.key ~= b.key then return a.key < b.key end
  return a.kind < b.kind
end
-- One item's price changed: only its own deals are worked out again (2.78.0: it used to be all 30,000 items, every 20
-- seconds of a scan and after every purchase). The list is put together again at most every two seconds.
local function source(key)
  local S = GL.Scanner
  return S.state == "browse" and S.seen and S.seen[key] or GL:Market().items[key]
end
function Flips:Touch(key, e)
  if not key then return end
  if GL.Disenchant and GL.Scanner.state ~= "browse" then GL.Disenchant:Touch(key) end
  local d = self:Deals(key, e or source(key))
  if self.running then self.touched = self.touched or {}; self.touched[key] = true end
  if not d and not self.by[key] then return nil end
  self.by[key] = d
  self:Soon()
  return d
end
function Flips:Soon()
  if self.soon then return end
  self.soon = true
  C_Timer.After(GL.Scanner.state ~= "idle" and 2 or 0.1, function()
    self.soon = false
    if self.running and GL.Scanner.state == "idle" then return end -- (the whole list is about to be ready)
    self:Gather()
    GL:Fire("FLIPS_READY", true)
  end)
end
function Flips:Gather()
  local out = {}
  for _, d in pairs(self.by) do for _, x in ipairs(d) do out[#out + 1] = x end end
  GL.Sort(out, byProfit)
  self.cache, self.sorted = out, true
end
-- a scan's pages: a new price for this item
function Flips:Seen(key, e)
  local had = self.ids[e.itemID]
  if not had then self.ids[e.itemID] = key
  elseif had ~= key and type(had) ~= "table" then self.ids[e.itemID] = { had, key }
  elseif type(had) == "table" then
    local new = true
    for _, k in ipairs(had) do if k == key then new = false break end end
    if new then had[#had + 1] = key end
  end
  self:Touch(key, e)
end
-- an item's details arrived: its vendor price may make a deal
function Flips:Loaded(id)
  local keys = id and self.ids[id]
  if not keys then return end
  local sell = GL.SellOf(id)
  local function look(key)
    local e = source(key)
    if e and (self.by[key] or (sell and sell > e.min)) then
      local d = self:Touch(key, e)
      if d and not e.depth and (e.qty or 1) > 1 then GL.Scanner:Want(key, d[1].profit * math.min(e.qty, 50)) end
    end
  end
  if type(keys) == "table" then for _, k in ipairs(keys) do look(k) end else look(keys) end
end

function Flips:Refresh()
  -- a run that started before the newest prices would finish with old deals and then run again: start over now
  -- (during a scan prices change every few seconds, so there a run is left to finish)
  if self.running and GL.jobs.flips and (not self.dirty or GL.Scanner.state ~= "idle") then return end
  -- during a scan the whole list is worked out at most every 20 seconds (single items are kept up by Touch)
  local now = GetTime and GetTime() or 0
  local gap = GL.Scanner.state ~= "idle" and 20 or 0
  if self.lastStart and now - self.lastStart < gap then
    if not self.later then
      self.later = true
      C_Timer.After(gap - (now - self.lastStart) + 0.1, function() self.later = false; if self.dirty then self:Refresh() end end)
    end
    return
  end
  if GL.Scanner.state == "browse" then return end -- (the pages bring the new prices one by one)
  self.lastStart = now
  self.running, self.dirty, self.touched = true, false, nil
  GL.Run("flips", function()
    local result, by, ids = self:Compute()
    self.by, self.ids = by or {}, ids or self.ids
    local touched = self.touched
    self.running, self.touched = false, nil
    if by then
      for key in pairs(touched or {}) do self.by[key] = self:Deals(key, source(key)) end
      self:Gather()
    else self.cache = result end
    GL:Fire("FLIPS_READY")
  end, true)
end

-- every item was just looked at as its page came in: only the deals on things no longer listed have to go. (Working all
-- 30,000 out again here, and once more at the end of the scan, was half of what the deal list cost.)
function Flips:Sweep()
  if self.running or self.dirty or not next(self.by) then self.dirty = true; return self:Refresh() end
  local items = GL:Market().items
  for key in pairs(self.by) do if not items[key] then self.by[key] = nil end end
  self:Soon()
end
function Flips:Dirty() self.dirty = true end
-- the first deal list gets the bigger share of each frame while you wait for it (Auctions, Home)
GL.Focus("flips", function()
  local UI = GL.UI
  if #Flips.cache > 0 then return false end -- (there's a list to look at already: the new one can take its time)
  return UI and UI.frame and UI.frame:IsShown() and (UI.current == "flips" or UI.current == "home") or false
end)
-- ("scan", "one": single items, already looked at by Touch)
GL:On("DATA_CHANGED", function(what) if what ~= "scan" and what ~= "one" then Flips:Dirty() end end)
GL:On("ITEM_LOADED", function(id) Flips:Loaded(id) end)

function Flips:Query(opts)
  local out, needle = {}, (opts.search or ""):lower()
  if self.dirty then self:Refresh() end
  for _, f in ipairs(self.cache) do
    if (opts.kind == nil or opts.kind == "All" or f.kind == opts.kind)
       and (needle == "" or f.name:lower():find(needle, 1, true)) then
      out[#out + 1] = f
    end
  end
  local field, desc = opts.sort or "profit", opts.desc ~= false
  if field == "profit" and desc and self.sorted then return out end -- (already in that order)
  table.sort(out, function(a, b)
    local x, y = a[field], b[field]
    if field == "name" then x, y = x:lower(), y:lower() end
    if x == y then
      if a.key == b.key then return a.kind < b.kind end
      return a.key < b.key
    end
    if desc then return x > y end
    return x < y
  end)
  return out
end
-- the scan is done: work out the final list at once (the alerts read it too)
GL:On("SCAN_DONE", function() Flips.dirty = true; Flips:Refresh() end)
