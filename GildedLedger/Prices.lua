-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- One price for an item, the same everywhere (2.94.0): tooltips, crafting, leveling, flips, the loot feed. Before, each part
-- picked its own way, and the same herb could be 40, 92 and 95 copper on three pages.
--
-- Where a price can come from: your own scans, other Gilded Ledger players (Share.lua), and addons that have prices (TSM,
-- ForeverPrices, Forever Flip, Auctionator). Settings > Prices > "Auction prices from":
--   auto (default)  your own scan while it's under 30 minutes old, then whichever price is the newest
--   tsm             another addon's whenever it has one
--   scan            only your own scans
local _, GL = ...
local PR = {}
GL.Prices = PR
PR.FRESH = 30 * 60
PR.WORDS = { scan = "your scan", shared = "players" }

-- ---------------------------------------------------------------- what other addons say
-- each: { name, function(id) -> price, age in seconds, usual price, sold a day }
-- (TSM and Auctionator don't tell how old a price is to the minute: TSM's app brings a new one every hour or two, Auctionator
-- counts in days)
PR.sources = {
  { "TSM", function(id)
    local T = GL.TSM
    local v = T:Get("lowest", id) or T:Get("market", id)
    if v then return v, 90 * 60, T:Get("market", id), T:PerDay(id) end
  end },
  { "ForeverPrices", function(id)
    local F = rawget(_G, "ForeverPrices")
    if not (type(F) == "table" and F.GetPriceInfo and F.IsReady and F.IsReady()) then return end
    local i = F.GetPriceInfo(id)
    if type(i) ~= "table" then return end
    local v = i.lowest or i.market or i.average
    if v then return v, i.updated and math.max(0, time() - i.updated) or 2 * 3600, i.average or i.market end
  end },
  { "Forever Flip", function(id)
    local F = rawget(_G, "ForeverFlipAPI")
    if not (type(F) == "table" and F.GetPrice and F.IsReady and F.IsReady()) then return end
    local usual, low, _, perDay, age = F.GetPrice(id)
    if usual or low then return low or usual, age or 24 * 3600, usual, perDay end
  end },
  { "Auctionator", function(id)
    local v = GL.Auctionator:Get(id)
    if v then return v, 12 * 3600 + (GL.Auctionator:Age(id) or 1) * 86400 end
  end },
}
-- the newest price another addon has: { price, from, age, usual, perDay } or nil (kept for a minute)
local outside, outsideAt = {}, 0
function PR.Forget() outside, outsideAt = {}, GetTime() end
function PR.Outside(id)
  if not id or GL.settings.prices == "scan" then return nil end
  if GetTime() - outsideAt > 60 then PR.Forget() end
  local o = outside[id]
  if o == nil then
    o = false
    for _, s in ipairs(PR.sources) do
      local ok, price, age, usual, perDay = pcall(s[2], id)
      price = ok and tonumber(price)
      if price and price > 0 and (not o or age < o.age) then
        o = { price = math.floor(price), from = s[1], age = age, usual = tonumber(usual), perDay = tonumber(perDay) }
      end
    end
    outside[id] = o
  end
  return o or nil
end
function GL.OutsidePrice(id)
  local o = PR.Best(id, nil)
  if o then return o.price, o.from end
end
function GL.OutsideAvailable()
  return GL.TSM:Available() or GL.Auctionator:Available() or rawget(_G, "ForeverPrices") ~= nil or rawget(_G, "ForeverFlipAPI") ~= nil
    or GL.Share and GL.Share.Has() or false
end

-- ---------------------------------------------------------------- which one counts
-- the price to use: { price, from, age, usual, perDay, e = your own entry when it's yours }
function PR.Best(id, e)
  local mode = GL.settings.prices or "auto"
  local now = time()
  local own
  if e and e.min then own = { price = e.min, from = "scan", age = now - (e.t or GL:Market().scanned or 0), e = e } end
  if mode == "scan" then return own end
  if own and mode ~= "tsm" and own.age <= PR.FRESH then return own end
  local best = PR.Outside(id)
  local s = GL.Share and GL.Share.Get(id)
  if s and (not best or (now - s.t) < best.age) then best = { price = s.min, from = "shared", age = now - s.t, usual = s.mid } end
  if not best then return own end
  if own and mode ~= "tsm" and own.age <= best.age then return own end
  return best
end
function GL.TSM:Prefer(e, id)
  if GL.settings.prices == "scan" then return false end
  id = id or e and e.itemID
  local b = id and PR.Best(id, e)
  return b ~= nil and b.from ~= "scan"
end

-- The lowest auction price for an item. Returns price, where from ("scan", "shared", "TSM" ...), and our entry (for its price
-- levels) when ours is used.
function GL.AuctionPrice(id)
  local b = PR.Best(id, GL.Lowest(id))
  if b then return b.price, b.from, b.e end
end

-- ---------------------------------------------------------------- everything about one item, or one link
-- { price, from, age, usual, worth, perDay, n (listed), kind = its random ending has its own price, any = lowest of any ending }
function PR.Info(id, link)
  local ending = link and GL.FullScan.Ending(link)
  local e
  local any = GL.Lowest(id)
  if ending then
    -- "of the Bear": its own listings, from the pages or the last full scan
    local want = GL.FullScan.SuffixOf(ending)
    for _, v in ipairs(GL.Kinds(id)) do
      if v.itemSuffix == want and (not e or v.min < e.min) then e = v end
    end
    local low, mid, n, at = GL.FullScan.Price(id, ending)
    if low and (not e or at > (e.t or 0)) then
      return { price = low, from = "scan", age = time() - at, usual = mid, worth = mid, n = n, kind = true, any = any and any.min }
    end
    if not e then
      if not any then return PR.Plain(id, nil) end
      local r = PR.Plain(id, any)
      if r then r.otherKinds = true end
      return r
    end
    local r = PR.Plain(id, e, true)
    if r then r.kind, r.any = true, any and any.min end
    return r
  end
  return PR.Plain(id, any)
end
function PR.Plain(id, e, mine)
  local b = mine and { price = e.min, from = "scan", age = time() - (e.t or GL:Market().scanned or 0), e = e } or PR.Best(id, e)
  if not b then return nil end
  local r = { price = b.price, from = b.from, age = b.age, usual = b.usual, perDay = b.perDay }
  if e then
    local key = GL.KeyOf(e)
    local st = key and GL.MarketInfo:Stats(key)
    if st then
      if st.samples >= 3 then r.usual = st.usual end
      r.perDay = st.perDay or r.perDay
      r.sure = st.sure
    end
    if b.e then r.n, r.worth = e.qty, (GL.Worth(e)) end
  end
  if not r.perDay then r.perDay = GL.TSM:PerDay(id); r.region = r.perDay and true or nil end
  return r
end
GL:On("DATA_CHANGED", function() if GetTime() - outsideAt > 5 then PR.Forget() end end)
