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
  for k = 1, #tiers - 1 do
    units, cost = units + tiers[k][2], cost + tiers[k][1] * tiers[k][2]
    if units > MAX_UNITS then break end
    local target = tiers[k + 1][1] - 1
    if ref and samples >= 3 then target = math.min(target, ref) end
    local profit = math.floor(target * units * (1 - cut)) - cost
    if profit > 0 and (not best or profit > best.profit) then
      local conf
      if ref and samples >= 3 then conf = "High"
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

function Flips:Compute()
  local market, out = GL:Market(), {}
  local cut = GL.Cut() / 100
  local keys = GL.ListOf(market.items)
  for _, key in ipairs(keys) do
    GL.Yield()
    local e = market.items[key]
    if e then
    local sell = select(5, GL.ItemInfo(e.itemID))
    if e.link then sell = select(5, GL.ItemInfo(e.link)) or sell end -- variants can vendor for more or less
    -- without its full listings an item can only be a vendor deal: most of a scan's thousands of items are
    -- neither, and skip the price history and TSM lookups (that was most of the time the list took)
    if e.depth or (sell and e.min and sell > e.min) then
    local tiers = e.depth or { { e.min, 1 } }
    local h = market.history[key]
    -- compare against earlier scans only, not the one we are looking at
    local ref, samples
    if h then ref, samples = GL.Median(h, true) end
    local refFrom
    if (samples or 0) < 3 then
      local tsm = GL.MarketValue(e.itemID)
      if tsm then ref, samples, refFrom = tsm, 5, "TSM" end
    end
    local v = sell and sell > 0 and vendorFlip(tiers, sell)
    local r = e.depth and resaleFlip(tiers, ref, samples or 0, cut)
    -- a sure vendor deal stays listed even when a riskier resale would earn more
    if r and v and r.profit <= v.profit then r = nil end
    -- slow sellers: a resale you can't sell within days is risky
    local stats = GL.MarketInfo and GL.MarketInfo:Stats(key)
    if r and stats and stats.perDay then
      local days = r.units / math.max(stats.perDay, 0.01)
      if days > 7 then r.conf = "Low" elseif days > 2 and r.conf == "High" then r.conf = "Medium" end
      r.days = days
    end
    for _, deal in ipairs({ v or false, r or false }) do
      if deal and deal.profit >= GL.settings.minProfit then
        deal.rate = GL.MarketInfo and GL.MarketInfo.RateText(stats)
        deal.key, deal.itemID, deal.sell, deal.ref, deal.samples, deal.refFrom = key, e.itemID, sell, ref, samples or 0, refFrom
        describe(deal, e)
        deal.roi = deal.cost > 0 and deal.profit / deal.cost or 0
        out[#out + 1] = deal
      end
    end
    end
    end
  end
  return out
end

Flips.cache, Flips.dirty = {}, true

function Flips:Refresh()
  -- a run that started before the newest prices would finish with old deals and then run again: start over now
  -- (during a scan prices change every few seconds, so there a run is left to finish)
  -- (only for new prices: items finishing loading don't restart it, or a stream of them would never let it end)
  if self.running and GL.jobs.flips and (not self.dirty or self.itemsOnly or GL.Scanner.state ~= "idle") then return end
  -- Working the list out over 30,000 items takes a while, and during a scan new prices (and thousands of items
  -- finishing loading) kept it running nonstop - 3.7 s of a 2-minute scan. Now at most every 20 seconds during
  -- a scan, every 8 when only items arrived, and at once when the scan ends.
  local now = GetTime and GetTime() or 0
  local gap = (GL.Scanner.state ~= "idle" and 20) or (self.itemsOnly and 8) or 0
  if self.lastStart and now - self.lastStart < gap then
    if not self.later then
      self.later = true
      C_Timer.After(gap - (now - self.lastStart) + 0.1, function() self.later = false; if self.dirty then self:Refresh() end end)
    end
    return
  end
  self.lastStart = now
  self.running, self.dirty, self.itemsOnly = true, false, false
  GL.Run("flips", function()
    local result = self:Compute()
    self.cache, self.running = result, false
    GL:Fire("FLIPS_READY")
  end)
end

function Flips:Dirty(itemsOnly)
  self.itemsOnly = (itemsOnly and (not self.dirty or self.itemsOnly)) and true or false
  self.dirty = true
end
-- the deal list gets the bigger share of each frame while you look at it (Auctions, Home)
GL.Focus("flips", function()
  local UI = GL.UI
  return UI and UI.frame and UI.frame:IsShown() and (UI.current == "flips" or UI.current == "home") or false
end)
GL:On("DATA_CHANGED", function() Flips:Dirty() end)
GL:On("ITEM_LOADED", function() Flips:Dirty(true) end)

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
GL:On("SCAN_DONE", function() Flips.dirty, Flips.itemsOnly = true, false; Flips:Refresh() end)
