-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- TSM prices (TradeSkillMaster), read through TSM's public API when TSM is installed.
-- TSM keeps its price data up to date by itself (its desktop app and its own scans), so when your own scan of
-- an item is old, its price comes from TSM instead. Settings > Prices decides how:
-- which one is used when several have a price is decided in Prices.lua.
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
function TSM:Forget() cache, cachedAt = {}, GetTime(); if GL.Prices then GL.Prices.Forget() end end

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

-- how many sell a day in the whole region (TSM rounds to whole numbers, so it's asked for a thousand times as much)
function TSM:PerDay(id)
  local v = self:Get("1000 * DBRegionSoldPerDay", id)
  return v and v / 1000 or nil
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
