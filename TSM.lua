-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- TSM prices (TradeSkillMaster), read through TSM's public API when TSM is installed.
-- TSM keeps its price data up to date by itself (its desktop app and its own scans), so when your own scan of
-- an item is old, its price comes from TSM instead. Settings > Prices decides how:
--   auto (default): your scan when it is under 30 minutes old, TSM otherwise, your old scan when TSM has nothing
--   tsm: TSM whenever it has a price
--   scan: never TSM
local _, GL = ...
local TSM = {}
GL.TSM = TSM

TSM.FRESH = 30 * 60
TSM.SOURCES = { lowest = "DBMinBuyout", market = "DBMarket", vendorBuy = "VendorBuy", vendorSell = "VendorSell" }

function TSM:Available()
  local api = rawget(_G, "TSM_API")
  return type(api) == "table" and type(api.GetCustomPriceValue) == "function"
end

-- prices are kept for a minute, so big lists don't ask TSM thousands of times; after that they are read again
local cache, cachedAt = {}, 0
function TSM:Forget() cache, cachedAt = {}, GetTime() end

-- one TSM price in copper, or nil
function TSM:Get(kind, id)
  if not id or GL.settings.prices == "scan" or not self:Available() then return nil end
  if GetTime() - cachedAt > 60 then self:Forget() end
  local source = self.SOURCES[kind] or kind
  local key = source .. ":" .. id
  local v = cache[key]
  if v == nil then
    local ok, got = pcall(TSM_API.GetCustomPriceValue, source, "i:" .. id)
    v = (ok and type(got) == "number" and got > 0) and math.floor(got) or false
    cache[key] = v
  end
  return v or nil
end

-- Auctionator's price database, read through its public API (Auctionator.API.v1) when it's installed:
-- the price it saw last, whether from its own scans or yours. Used like TSM's when your scan is old or missing.
local ATR = {}
GL.Auctionator = ATR
local CALLER = "Gilded Ledger"
local function atrAPI()
  local a = rawget(_G, "Auctionator")
  a = type(a) == "table" and a.API and a.API.v1
  return type(a) == "table" and type(a.GetAuctionPriceByItemID) == "function" and a or nil
end
function ATR:Available() return atrAPI() ~= nil end
function ATR:Get(id)
  local a = atrAPI()
  if not (a and id) or GL.settings.prices == "scan" then return nil end
  if GetTime() - cachedAt > 60 then TSM:Forget() end
  local key = "atr:" .. id
  local v = cache[key]
  if v == nil then
    local ok, got = pcall(a.GetAuctionPriceByItemID, CALLER, id)
    v = (ok and type(got) == "number" and got > 0) and math.floor(got) or false
    cache[key] = v
  end
  return v or nil
end
-- days since Auctionator saw it (0 = today), or nil
function ATR:Age(id)
  local a = atrAPI()
  if not (a and type(a.GetAuctionAgeByItemID) == "function") then return nil end
  local ok, d = pcall(a.GetAuctionAgeByItemID, CALLER, id)
  return ok and type(d) == "number" and d or nil
end

-- A price from another addon: TSM's lowest (or market value), else Auctionator's. Returns price, "TSM" / "Auctionator".
function GL.OutsidePrice(id)
  local v = TSM:Get("lowest", id) or TSM:Get("market", id)
  if v then return v, "TSM" end
  v = ATR:Get(id)
  if v then return v, "Auctionator" end
end
function GL.OutsideAvailable() return TSM:Available() or ATR:Available() end

-- should this item's auction price come from TSM rather than our own scan?
-- e: our market entry (may be nil)
function TSM:Prefer(e)
  local mode = GL.settings.prices or "auto"
  if mode == "scan" or not GL.OutsideAvailable() then return false end
  if mode == "tsm" or not e or not e.min then return true end
  local when = e.t or GL:Market().scanned or 0
  return time() - when > self.FRESH
end

-- The lowest auction price for an item: from our scan or from TSM, whichever fits the setting.
-- Returns price, where from ("scan" or "TSM"), and our entry (for its price levels) when ours is used.
function GL.AuctionPrice(id)
  local e = GL.Lowest(id)
  if TSM:Prefer(e) then
    local v, from = GL.OutsidePrice(id)
    if v then return v, from end
  end
  if e and e.min then return e.min, "scan", e end
end

-- What an item usually sells for (TSM market value), for comparing against today's listings
function GL.MarketValue(id) return TSM:Get("market", id) end

-- the open page shows TSM's newest prices: refresh it every minute while TSM is in use
local ticker
GL:On("READY", function()
  if ticker then return end
  ticker = C_Timer.NewTicker(60, function()
    if not GL.OutsideAvailable() or GL.settings.prices == "scan" then return end
    TSM:Forget()
    if GL.Flips then GL.Flips:Dirty() end
    if GL.Disenchant then GL.Disenchant.dirty = true end
    if GL.UI and GL.UI.frame and GL.UI.frame:IsShown() and GL.UI.RefreshCurrent then GL.UI:RefreshCurrent(true) end
  end)
end)
