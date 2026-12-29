-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- One queue for every auction house request Gilded Ledger makes (scanning, the buy and sell panels, checking your
-- auctions, diagnostics). Requests go out one at a time, most urgent first, only when the auction house's throttle
-- allows it. A request that gets no answer is retried with growing pauses; one the server drops is sent again.
-- Searches pause while a purchase or post is going through, and leave a gap when another addon or Blizzard's
-- own window has just sent one. Purchases and posts themselves are never queued: they must run from your click.
local _, GL = ...
local Q = { list = {}, holdUntil = 0, foreignUntil = 0, stats = { sent = 0, retried = 0, dropped = 0, failed = 0 } }
GL.AHQ = Q
local AH = function() return C_AuctionHouse end
Q.PRIORITY = { buy = 3, sell = 3, owned = 2, diag = 2, scanner = 1, fullscan = 1, watch = 0, quick = 2, gear = 2 }
local BACKOFF = { 1, 3, 6 }

local function ready()
  local A = AH()
  return not (A and A.IsThrottledMessageSystemReady) or A.IsThrottledMessageSystemReady()
end

-- req: { owner, send = function, done = function(event, ...) -> true when this is the answer (nil: no answer
-- expected), timeout = seconds, retries = n, fail = function(reason) }. A newer request from the same owner
-- replaces its older, still waiting one.
Q.last, Q.zero = {}, {}
function Q:Send(req)
  self.last[req.owner] = req
  req.priority = req.priority or self.PRIORITY[req.owner] or 1
  req.timeout, req.retries, req.tries = req.timeout or 10, req.retries or 2, 0
  for i = #self.list, 1, -1 do if self.list[i].owner == req.owner then table.remove(self.list, i) end end
  table.insert(self.list, req)
  self:Pump()
  return req
end

-- Forever quirk (tested by addon authors): the first answer to a search can list every row with quantity 0.
-- Such an answer says nothing about the price, so it is asked again, up to 3 times per item, before being believed.
function Q.AllZeroCommodity(itemID)
  local A = AH()
  local n = A and A.GetNumCommoditySearchResults and A.GetNumCommoditySearchResults(itemID) or 0
  if n == 0 then return false end
  for i = 1, n do
    local r = A.GetCommoditySearchResultInfo(itemID, i)
    if r and (r.quantity or 0) > 0 then return false end
  end
  return true
end
function Q.AllZeroBrowse(results)
  if type(results) ~= "table" or #results == 0 then return false end
  for _, r in ipairs(results) do if r.totalQuantity ~= 0 then return false end end
  return true
end
-- ask the owner's last request again; false once it has been asked 3 times for this key
function Q:ZeroRetry(owner, key)
  local z = self.zero[owner]
  if not z or z.key ~= key then z = { key = key, n = 0 }; self.zero[owner] = z end
  local req = self.last[owner]
  if not req or z.n >= 3 then return false end
  z.n = z.n + 1
  self.stats.zero = (self.stats.zero or 0) + 1
  C_Timer.After(0.4, function() if self.last[owner] == req and GL.ahOpen then self:Send(req) end end)
  return true
end

-- forget an owner's requests (waiting and in flight)
function Q:Cancel(owner)
  for i = #self.list, 1, -1 do if self.list[i].owner == owner then table.remove(self.list, i) end end
  if self.current and self.current.owner == owner then self.current = nil; self:Later() end
end

-- send an owner's request again soon (something else pushed it aside); not counted as a failed try
function Q:Requeue(owner)
  local c = self.current
  if not c or c.owner ~= owner then return end
  self.current = nil
  c.notBefore, c.tries = GetTime() + 0.5, math.max(c.tries - 1, 0)
  table.insert(self.list, 1, c)
  self:Later()
end

-- keep searches back while a purchase or post is under way
function Q:Hold(seconds) self.holdUntil = math.max(self.holdUntil, GetTime() + (seconds or 5)) end
function Q:Release() self.holdUntil = 0; self:Pump() end

function Q:Later()
  if self.later then return end
  self.later = true
  C_Timer.After(0, function() self.later = false; self:Pump() end)
end

function Q:Busy(owner)
  if self.current and (not owner or self.current.owner == owner) then return true end
  for _, r in ipairs(self.list) do if not owner or r.owner == owner then return true end end
  return false
end

function Q:Pump()
  if self.current or #self.list == 0 or not GL.ahOpen then return end
  local now = GetTime()
  if now < self.holdUntil then return end
  -- After a message the server never answered the game can say "not ready" for good. After 5 seconds of it without a break
  -- one request goes through: at worst it is dropped too, and asked again.
  if ready() then self.busySince = nil
  else
    self.busySince = self.busySince or now
    if now - self.busySince < 5 then return end
    self.busySince = now
  end
  -- a search sent while a material's price is waiting for your confirming click spoils it (up to a minute)
  local B = GL.Buy
  if B and B.commodity and B.state == "confirm" and now - (B.armed or 0) < 60 then return end
  local best
  for i, r in ipairs(self.list) do
    if (not r.notBefore or r.notBefore <= now) and (not best or r.priority > self.list[best].priority) then best = i end
  end
  if not best then return end
  -- after someone else's search: buying and selling wait a moment, everything else a second
  local gap = self.list[best].priority >= 3 and 0.7 or 0
  if now < self.foreignUntil - gap then return end
  local req = table.remove(self.list, best)
  req.tries, req.sentAt = req.tries + 1, now
  self.current = req
  self.stats.sent = self.stats.sent + 1
  self.sending = true
  local ok, err = pcall(req.send)
  self.sending = false
  if not ok then
    self.current = nil
    if GL.LogError then GL.LogError("request from " .. req.owner .. ": " .. tostring(err)) end
    if req.fail then req.fail("error") end
    return self:Later()
  end
  if not req.done then self.current = nil; self:Later() end
end

-- no answer in time: try again after a pause, or give up
function Q:Check()
  local c = self.current
  if c and GetTime() - c.sentAt > c.timeout then
    self.current = nil
    if c.tries <= c.retries then
      self.stats.retried = self.stats.retried + 1
      c.notBefore = GetTime() + (BACKOFF[c.tries] or 6)
      table.insert(self.list, 1, c)
    else
      self.stats.failed = self.stats.failed + 1
      if c.fail then c.fail("timeout") end
    end
  end
  self:Pump()
end

-- answers: whichever event the request in flight was waiting for finishes it
local ANSWERS = { "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_FAILURE",
                  "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "OWNED_AUCTIONS_UPDATED" }
for _, event in ipairs(ANSWERS) do
  GL:On(event, function(...)
    local c = Q.current
    if c and c.done then
      local ok, match = pcall(c.done, event, ...)
      if ok and match then Q.current = nil; Q:Later() end
    end
  end)
end
GL:On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function() Q:Pump() end)
-- the server threw a message away: if it was ours, send it again (not counted as a failed try)
GL:On("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function()
  local c = Q.current
  if not c then return end
  Q.stats.dropped = Q.stats.dropped + 1
  Q.current = nil
  c.tries, c.notBefore = math.max(c.tries - 1, 0), GetTime() + 0.3
  table.insert(Q.list, 1, c)
end)
GL:On("AUCTION_HOUSE_SHOW", function()
  if Q.ticker then Q.ticker:Cancel() end
  Q.ticker = C_Timer.NewTicker(0.25, function() Q:Check() end)
end)
GL:On("AUCTION_HOUSE_CLOSED", function()
  if Q.ticker then Q.ticker:Cancel(); Q.ticker = nil end
  Q.list, Q.current, Q.holdUntil, Q.foreignUntil = {}, nil, 0, 0
end)

-- someone else (Blizzard's window, another addon) sent a search: give it room before ours goes out
-- Which item was searched last, by anyone. The game takes a purchase only for an auction of that item: after a search of any
-- other the click does nothing at all, without an error (measured by two addon authors in December 2026).
local function listed(k)
  if type(k) ~= "table" then return end
  Q.listID, Q.searches = k.itemID, (Q.searches or 0) + 1
end
function Q:Lists(itemID) return not self.listID or self.listID == itemID end
-- Bid(id, price): the purchase itself, straight from the click. false: the game never took it.
local heard, works = false, false
local function taken() heard, works = true, true end
GL:On("AUCTION_HOUSE_THROTTLED_MESSAGE_SENT", taken)
GL:On("AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED", taken)
function Q:Bid(id, price)
  heard = false
  AH().PlaceBid(id, price)
  return heard or not works -- (a client that never tells: believe it)
end
-- An error names no request. These can only be a purchase's; any other, "Internal auction error" above all, also comes for
-- purchases that then go through (each with copper in its price), so it decides nothing.
local FINAL = { "NotEnoughMoney", "HigherBid", "BidIncrement", "BidOwn", "ItemNotFound", "MinBid", "DoubleBid", "ItemNotAvailable" }
function Q.Final(code)
  local E = Enum and Enum.AuctionHouseError
  if not E or type(code) ~= "number" then return ({ [0] = 1, 1, 1, 1, 1, [11] = 1, [23] = 1, [25] = 1 })[code] ~= nil end
  for _, n in ipairs(FINAL) do if E[n] == code then return true end end
  return false
end

local function foreign() if not Q.sending then Q.foreignUntil = GetTime() + 1 end end
GL:On("READY", function()
  local A = AH()
  if not (hooksecurefunc and A) then return end
  for _, name in ipairs({ "SendBrowseQuery", "SearchForFavorites", "SendSearchQuery", "SendSellSearchQuery", "QueryOwnedAuctions",
                          "RequestMoreBrowseResults", "ReplicateItems" }) do
    if A[name] then hooksecurefunc(A, name, foreign) end
  end
  for _, name in ipairs({ "SendSearchQuery", "SendSellSearchQuery", "RefreshItemSearchResults", "RefreshCommoditySearchResults" }) do
    if A[name] then hooksecurefunc(A, name, function(k) listed(type(k) == "number" and { itemID = k } or k) end) end
  end
end)
