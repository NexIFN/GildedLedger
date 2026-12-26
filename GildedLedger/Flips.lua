-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
local _, GL = ...
local Flips = {}
GL.Flips = Flips
local MAX_UNITS = 200 -- never suggest buying more than this of one item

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

-- Buy every listing below a price gap, then relist just under the next price.
local function resaleFlip(tiers, ref, samples, cut)
  local best, units, cost = nil, 0, 0
  local usual = ref and samples >= 3 and ref or nil
  -- (the last listing too, when the usual price is known: a lone cheap one was never listed before 2.78.0)
  for k = 1, (usual and #tiers < 30) and #tiers or #tiers - 1 do
    units, cost = units + tiers[k][2], cost + tiers[k][1] * tiers[k][2]
    if units > MAX_UNITS then break end
    local last = not tiers[k + 1]
    local target = last and usual or tiers[k + 1][1] - 1
    if usual then target = math.min(target, usual) end
    local profit = math.floor(target * units * (1 - cut)) - cost
    if profit > 0 and (not best or profit > best.profit) then
      local conf
      if usual then conf = last and "Medium" or "High"
      elseif #tiers >= 3 and target <= (cost / units) * 2.5 then conf = "Medium"
      else conf = "Low" end
      best = { kind = "Resale", units = units, cost = cost, maxUnit = tiers[k][1], sellAt = target, profit = profit, conf = conf }
    end
  end
  return best
end

function Flips:Evaluate(kind, tiers, sell, ref, samples)
  if kind == "Disenchant" then return ref and GL.Disenchant.Flip(tiers, ref) or nil end
  if kind == "Vendor" then return sell and sell > 0 and vendorFlip(tiers, sell) or nil end
  return resaleFlip(tiers, ref, samples or 0, GL.Cut() / 100)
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
  if h and type(h[1]) == "table" then h = GL.FlatHistory(h); history[key] = h end
  local far = not e.depth and h and GL.FarBelowUsual(h, e.min)
  if not (e.depth or far or (sell and sell > e.min)) then return nil end
  local cut = GL.Cut() / 100
  local tiers = e.depth or { { e.min, 1 } }
  -- compare against earlier scans only, not the one we are looking at
  local ref, samples, refFrom
  if h and (e.depth or far) then ref, samples = GL.Median(h, true) end
  if e.depth and (samples or 0) < 3 then
    local tsm = GL.MarketValue(e.itemID)
    if tsm then ref, samples, refFrom = tsm, 5, "TSM" end
  end
  local v = sell and sell > 0 and vendorFlip(tiers, sell)
  local r = e.depth and resaleFlip(tiers, ref, samples or 0, cut)
  -- far under its usual price, but its listings haven't been looked at yet: shown as a maybe, for the cheapest one
  if far and ref then
    local profit = math.floor(ref * (1 - cut)) - e.min
    if profit > 0 then r = { kind = "Resale", units = 1, cost = e.min, maxUnit = e.min, sellAt = ref, profit = profit, conf = "Unchecked", unchecked = true } end
  end
  -- a sure vendor deal stays listed even when a riskier resale would earn more
  if r and v and r.profit <= v.profit then r = nil end
  if not (r or v) then return nil end
  -- slow sellers: a resale you can't sell within days is risky
  local stats = GL.MarketInfo and GL.MarketInfo:Stats(key)
  if r and stats and stats.perDay and not r.unchecked then
    local days = r.units / math.max(stats.perDay, 0.01)
    if days > 7 then r.conf = "Low" elseif days > 2 and r.conf == "High" then r.conf = "Medium" end
    r.days = days
  end
  local out
  for _, deal in ipairs({ v or false, r or false }) do
    if deal and deal.profit >= GL.settings.minProfit then
      deal.rate = GL.MarketInfo and GL.MarketInfo.RateText(stats)
      deal.key, deal.itemID, deal.sell, deal.ref, deal.samples, deal.refFrom = key, e.itemID, sell, ref, samples or 0, refFrom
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
