-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Where to post: "just under the wall" instead of "1c under whatever is cheapest".
--
-- The wall is the cheapest price at which other sellers' listings add up to about WALL_HOURS of sales (from the
-- sales rate your scans measured), or WALL_SHARE of everything listed when there's no rate yet. Listings under the
-- wall are a short queue that buyers clear first, so undercutting one stray cheap listing only throws gold away.
-- A falling market (the cheapest listing dropping again and again) is an undercut war: the price says so, and
-- waiting is usually cheaper. The idea of pricing against the wall comes from Broke Goblin; no code of it is used.
local _, GL = ...
local P = {}
GL.Pricing = P

P.WALL_HOURS = 3     -- a queue that sells within this long is "small"
P.WALL_SHARE = 0.2   -- without a sales rate: the wall holds this share of the units listed
P.WAR_WINDOW = 2 * 3600
P.WAR_DROPS = 3      -- this many drops of the cheapest other listing in WAR_WINDOW is a war
GL.defaults.sellPrice = "wall"

-- other sellers' { price, qty } listings -> sorted copy, the wall ({ price, units } or nil), units needed for one
function P.Wall(levels, perDay)
  local sorted, total = {}, 0
  for _, l in ipairs(levels or {}) do
    local price, qty = l.price or l[1], l.qty or l[2]
    if price and price > 0 and (qty or 0) > 0 then sorted[#sorted + 1] = { price = price, qty = qty }; total = total + qty end
  end
  table.sort(sorted, function(a, b) return a.price < b.price end)
  local need = (perDay and perDay > 0) and (perDay / 24 * P.WALL_HOURS) or (total * P.WALL_SHARE)
  need = math.max(1, need)
  local cum = 0
  for _, l in ipairs(sorted) do
    cum = cum + l.qty
    if cum >= need then return sorted, { price = l.price, units = cum }, need end
  end
  return sorted, nil, need
end

-- The price to post at, and why. o: { perDay, vendor (copper a merchant pays), cut (0..1), mode ("wall" or "cheapest") }
-- Returns price (nil when nobody else lists it), reason text, wall.
function P.Post(levels, o)
  o = o or {}
  local sorted, wall = P.Wall(levels, o.perDay)
  local cheapest = sorted[1] and sorted[1].price
  if not cheapest then return nil, nil, nil end
  local price, why
  if (o.mode or GL.settings.sellPrice) ~= "cheapest" and wall and wall.price > cheapest then
    price = wall.price - 1
    local ahead = 0
    for _, l in ipairs(sorted) do if l.price < wall.price then ahead = ahead + l.qty end end
    why = ("1c under the wall at %s: the %d listed cheaper sell first"):format(GL.Money(wall.price, true), ahead)
  else
    price = math.max(1, cheapest - 1)
    why = ("1c under the cheapest at %s"):format(GL.Money(cheapest, true))
  end
  -- never under what a merchant pays once the cut is taken
  local cut = o.cut or (GL.Cut() / 100)
  if o.vendor and o.vendor > 0 then
    local floor = math.ceil(o.vendor / (1 - cut))
    if price < floor then price, why = floor, ("held at %s: any lower and a vendor pays more"):format(GL.Money(floor, true)) end
  end
  return price, why, wall
end

-- Remember the cheapest other listing each time an item is checked, to spot an undercut war.
-- GL.db.lowSeen[market][key] = { { t, price } ... } for the last WAR_WINDOW
function P.NoteLowest(key, price)
  if not (key and price) then return 0 end
  GL.db.lowSeen = GL.db.lowSeen or {}
  local market = GL.MarketKey()
  local m = GL.db.lowSeen[market] or {}
  GL.db.lowSeen[market] = m
  local list, now, keep = m[key] or {}, time(), {}
  for _, e in ipairs(list) do if now - e[1] <= P.WAR_WINDOW then keep[#keep + 1] = e end end
  if not keep[#keep] or keep[#keep][2] ~= price then keep[#keep + 1] = { now, price } end
  while #keep > 20 do table.remove(keep, 1) end
  m[key] = keep
  return P.Drops(keep)
end
-- how many times the cheapest listing dropped (a rise is the bottom selling through, not a war)
function P.Drops(list)
  local n = 0
  for i = 2, #(list or {}) do if list[i][2] < list[i - 1][2] then n = n + 1 end end
  return n
end
function P.War(drops) return (drops or 0) >= P.WAR_DROPS end

-- Auction house or merchant: what the AH pays after its cut and the deposit you risk, against a vendor.
-- Returns "ah", "vendor" or "close", the AH's pay after the cut, the gain over a vendor.
function P.VendorCall(price, vendor, deposit, cut)
  if not price or price <= 0 then return nil end
  cut = cut or (GL.Cut() / 100)
  local pays = math.floor(price * (1 - cut) + 0.5)
  vendor = vendor or 0
  local gain = pays - vendor
  if gain <= 0 then return "vendor", pays, gain end
  -- a small edge that one expired listing's deposit would wipe out
  if deposit and deposit > 0 and gain < deposit then return "close", pays, gain end
  return "ah", pays, gain
end

-- One of your own auctions against the market: what to do with it. Cancelling loses the deposit (and any fee), and
-- the relist goes in at a lower price, so it only pays when that costs less than CANCEL_MAX of the listing.
-- a: { unit, qty, left (seconds), auctionID, commodity, id }; e: our market entry (depth = { {price, qty} }).
-- Returns state ("cheapest", "sells", "wait", "relist"), relist price or nil, the reason.
P.CANCEL_MAX = 0.2
function P.Relist(a, e, perDay)
  if not (a and a.unit and e and e.min) then return "cheapest", nil, nil end
  local levels = e.depth or { { e.min, e.qty or 1 } }
  local ahead = 0
  -- strictly cheaper: a tie shares the front of the queue with you
  for _, l in ipairs(levels) do if (l[1] or l.price) < a.unit then ahead = ahead + (l[2] or l.qty or 0) end end
  if ahead == 0 then return "cheapest", nil, "nobody else is cheaper" end
  local target, why = P.Post(levels, { perDay = perDay, vendor = a.id and GL.SellPrice and GL.SellPrice(a.id) or nil })
  if target and a.unit <= target then return "sells", nil, ("%d cheaper, but only a short queue that sells first"):format(ahead) end
  if perDay and perDay > 0 and a.left and a.left > 0 then
    local hours = ahead / (perDay / 24)
    if hours * 3600 < a.left then
      return "sells", nil, ("%d cheaper; they should sell in about %s, before yours runs out"):format(ahead, P.Hours(hours))
    end
  end
  if not target then return "cheapest", nil, nil end
  local A = C_AuctionHouse
  local fee = 0
  if A and A.GetCancelCost and a.auctionID then
    local ok, c = pcall(A.GetCancelCost, a.auctionID)
    fee = ok and tonumber(c) or 0
  end
  local deposit = 0
  if a.commodity and A and A.CalculateCommodityDeposit and a.id then
    local ok, d = pcall(A.CalculateCommodityDeposit, a.id, GL.settings.sellDuration or 3, a.qty or 1)
    deposit = ok and tonumber(d) or 0
  end
  local qty = math.max(1, a.qty or 1)
  local cost = fee + deposit + math.max(0, a.unit - target) * qty
  if cost >= P.CANCEL_MAX * a.unit * qty then
    return "wait", target, ("undercut, but cancelling and relisting would cost about %s: let it run"):format(GL.Money(cost, true))
  end
  local extra = (fee + deposit) > 0 and (" (losing about %s in deposit and fees)"):format(GL.Money(fee + deposit, true)) or ""
  return "relist", target, ("cancel and relist at %s%s - %s"):format(GL.Money(target, true), extra, why or "")
end
function P.Hours(h)
  if h < 1 then return "under an hour" end
  if h < 36 then return ("%d h"):format(math.floor(h + 0.5)) end
  return ("%d days"):format(math.floor(h / 24 + 0.5))
end
