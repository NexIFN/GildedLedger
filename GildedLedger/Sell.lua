-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Selling: what's in your bags and the best way to turn each thing into gold (auction, vendor or disenchant),
-- a live price check and two-click posting, and your own auctions with undercut warnings.
local _, GL = ...
local Sell = { state = "idle", owned = {} }
GL.Sell = Sell
local AH = function() return C_AuctionHouse end
-- Forever's auction lengths are 2, 8 and 24 hours (its own Sell tab lists them so); before 2.43.0 these were
-- labelled 12 / 24 / 48 h, so the "24 h" default really listed for 8.
Sell.DURATIONS = { { 1, "2 h", 2 }, { 2, "8 h", 8 }, { 3, "24 h", 24 } }
GL.defaults.sellDuration = 3
-- The game's own words for its three lengths ("2 Hours", ...) win when it has them (2.44.0), so a patch that changes
-- them changes the buttons too.
function Sell.ReadDurations()
  for i, g in ipairs({ AUCTION_DURATION_ONE, AUCTION_DURATION_TWO, AUCTION_DURATION_THREE }) do
    local h = type(g) == "string" and tonumber(g:match("(%d+)"))
    if h and Sell.DURATIONS[i] then Sell.DURATIONS[i][2], Sell.DURATIONS[i][3] = h .. " h", h end
  end
end
Sell.ReadDurations()
function Sell.Hours(i) for _, d in ipairs(Sell.DURATIONS) do if d[1] == i then return d[3] end end return 24 end

local function itemInfo(x)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if fn then return fn(x) end
end

-- ---------------------------------------------------------------- bags
function Sell:Bags()
  local C = C_Container
  if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return {} end
  local groups, order = {}, {}
  for bag = 0, GL.QoL.LastBag() do
    for slot = 1, C.GetContainerNumSlots(bag) or 0 do
      local info = C.GetContainerItemInfo(bag, slot)
      if info and info.itemID and not info.isBound then
        local id, link = info.itemID, info.hyperlink
        local key = tostring(id)
        local equip = (C_Item and C_Item.IsEquippableItem and C_Item.IsEquippableItem(id))
        if equip and link and GL.FullScan then key = GL.FullScan.Variant(link, id) or key end
        local g = groups[key]
        if not g then
          g = { key = key, id = id, link = link, icon = info.iconFileID, quality = info.quality, count = 0, slots = {}, equip = equip }
          groups[key] = g; order[#order + 1] = g
        end
        g.count = g.count + (info.stackCount or 1)
        g.slots[#g.slots + 1] = { bag = bag, slot = slot, count = info.stackCount or 1 }
      end
    end
  end
  return order
end

-- Compare the ways to sell a bag item. Values are for the whole stack, after the auction cut.
function Sell:Advise(g, needs)
  local name, _, quality, _, _, _, _, _, _, icon, sell = itemInfo(g.link or g.id)
  g.name, g.quality, g.icon = name or GL.ItemName(g.id), g.quality or quality, g.icon or icon
  local cut = 1 - GL.Cut() / 100
  local m = GL:Market()
  local e = m.items[g.key] or GL.Lowest(g.id)
  g.entry = e
  g.vendor = (sell or 0) * g.count
  local price = GL.TSM:Prefer(e, g.id) and GL.OutsidePrice(g.id) or (e and (GL.Worth(e)))
  g.ah = price and math.floor(price * cut) * g.count or nil
  g.stats = e and GL.MarketInfo:Stats(GL.KeyOf(e))
  g.de = nil
  if g.equip and GL.Disenchant then
    local info = GL.Disenchant:Info({ itemID = g.id, link = g.link })
    if info then
      local v = GL.Disenchant:Value(GL.Disenchant:Outcomes(info.quality, info.ilvl, info.weapon))
      if v then g.de = math.floor(v * cut) * g.count end
    end
  end
  g.need = needs and needs[g.id] or 0
  local best, how = g.vendor, "Vendor"
  if g.ah and g.ah > best * 1.1 then best, how = g.ah, "Auction" end -- posting has to beat the vendor by enough to bother
  if g.de and g.de > best then best, how = g.de, "Disenchant" end
  if g.need > 0 then how = "Keep" end
  if best == 0 and not g.ah then how = g.equip and "Check price" or "No value" end
  g.best, g.how = best, how
  return g
end

function Sell:List()
  local needs = {}
  if GL.Lists then
    local ok, plan = pcall(GL.Lists.Plan, GL.Lists)
    if ok and plan then for _, r in ipairs(plan.buy) do needs[r.id] = (needs[r.id] or 0) + r.need end end
  end
  local out = {}
  for _, g in ipairs(self:Bags()) do out[#out + 1] = self:Advise(g, needs) end
  table.sort(out, function(a, b) if a.best == b.best then return (a.name or "") < (b.name or "") end return a.best > b.best end)
  return out
end

-- ---------------------------------------------------------------- live price check and posting
local function location(s)
  return ItemLocation and ItemLocation.CreateFromBagAndSlot and ItemLocation:CreateFromBagAndSlot(s.bag, s.slot)
end

function Sell:Select(g)
  self.sel, self.state, self.price, self.notice, self.armed = g, "idle", nil, nil, nil
  self.commodity, self.levels, self.lowest, self.itemKey, self.warned, self.token = nil, nil, nil, nil, nil, nil
  self.qty = g and g.count or 0
  self.duration = self.duration or GL.settings.sellDuration or 3
  GL:Fire("SELL_CHANGED")
end

function Sell:Check()
  local g = self.sel
  if not g then return end
  if not GL.ahOpen then self.notice = "Open the auction house to check prices and post."; return GL:Fire("SELL_CHANGED") end
  if GL.Scanner.state ~= "idle" then self.notice = "A scan is running. Stop it or wait for it to finish."; return GL:Fire("SELL_CHANGED") end
  local A = AH()
  local loc = location(g.slots[1])
  local key = (loc and A.GetItemKeyFromItem and A.GetItemKeyFromItem(loc)) or GL.ItemKey(g.entry or { itemID = g.id })
  local info = A.GetItemKeyInfo and A.GetItemKeyInfo(key)
  local stack = select(8, itemInfo(g.id)) or 1
  -- the auction house's own answer when it has one; otherwise stackable things are commodities
  if info and info.isCommodity ~= nil then self.commodity = info.isCommodity else self.commodity = not g.equip and stack > 1 end
  self.itemKey = key
  self.state, self.price, self.lowest, self.armed = "checking", nil, nil, nil
  local order = Enum and Enum.AuctionHouseSortOrder
  local sort = self.commodity and ((order and order.Price) or 0) or ((order and order.Buyout) or 4)
  local id = g.id
  GL.AHQ.zero.sell = nil
  GL.AHQ:Send({ owner = "sell", timeout = 10, retries = 2,
    send = function() A.SendSearchQuery(key, { { sortOrder = sort, reverseSort = false } }, true) end,
    done = function(event, a)
      return (event == "COMMODITY_SEARCH_RESULTS_UPDATED" and a == id)
        or (event == "ITEM_SEARCH_RESULTS_UPDATED" and type(a) == "table" and a.itemID == id)
    end,
    fail = function()
      if self.sel == g and self.state == "checking" then
        self.state, self.notice = "idle", "The auction house did not answer. Try again."; GL:Fire("SELL_CHANGED")
      end
    end })
  GL:Fire("SELL_CHANGED")
end

-- live listings: undercut the cheapest one that isn't yours by 1 copper, never below what a vendor pays
-- others: every other seller's { price, qty }, for the wall (Pricing.lua)
function Sell:Priced(lowestOther, mineIsLowest, levels, others)
  local g = self.sel
  local _, _, _, _, _, _, _, _, _, _, vendor = itemInfo(g.link or g.id)
  vendor = vendor or 0
  self.levels, self.lowest = levels, lowestOther
  local perDay = g.stats and g.stats.perDay
  local price, why = GL.Pricing.Post(others or {}, { perDay = perDay, vendor = vendor })
  if lowestOther then self.price = price or math.max(1, lowestOther - 1)
  else self.price = g.entry and g.entry.min or nil end
  -- a recipe takes whole silver only ("Internal auction error" otherwise, in the game's own window too)
  -- anything sold one by one needs at least 1 silver: a cheaper post is dropped without a word
  if self.price and not self.commodity and self.price < 100 then self.price, why = 100, "at 1 silver, the least the auction house takes for this" end
  if self.price and not self.commodity and GL.ItemClass(g.id) == 9 then self.price = math.max(100, math.floor(self.price / 100) * 100) end
  self.notice, self.why = nil, why
  local drops = lowestOther and GL.Pricing.NoteLowest(tostring(g.id), lowestOther) or 0
  self.war = GL.Pricing.War(drops)
  if not lowestOther then self.notice = "No one else is selling this. Set your own price."
  elseif mineIsLowest then self.notice = "Your auction is already the cheapest."
  elseif self.war then
    self.notice = ("|cfffab84dUndercut war: the cheapest dropped %d times in 2 hours. Waiting is usually cheaper than chasing it.|r"):format(drops)
  elseif why then self.notice = "Priced " .. why .. "." end
  local usual = g.stats and (g.stats.samples or 0) >= 4 and g.stats.usual
  if usual and self.price and self.price < usual * 0.6 and not self.war and not mineIsLowest then
    self.notice = ("|cfffab84dIt usually goes for %s. Someone dumped theirs: waiting a day or two may pay more.|r"):format(GL.Money(math.floor(usual), true))
  end
  if self.price and vendor > 0 and self.price * (1 - GL.Cut() / 100) < vendor then
    self.notice = ("|cfffab84dAfter the cut this pays less than a vendor (%s each). Selling to a vendor is better.|r"):format(GL.Money(vendor, true))
  end
  self.state = "priced"
  GL:Fire("SELL_CHANGED")
end

GL:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID)
  local g = Sell.sel
  if Sell.state ~= "checking" or not g or g.id ~= itemID then return end
  if GL.AHQ.AllZeroCommodity(itemID) and GL.AHQ:ZeroRetry("sell", itemID) then return end
  local A, lowest, mine, levels, all = AH(), nil, false, {}, {}
  for i = 1, A.GetNumCommoditySearchResults(itemID) do
    local r = A.GetCommoditySearchResultInfo(itemID, i)
    if r then
      local others = r.quantity - (r.numOwnerItems or 0)
      if others > 0 then all[#all + 1] = { price = r.unitPrice, qty = others } end
      if #levels < 5 then levels[#levels + 1] = { r.unitPrice, r.quantity, (r.numOwnerItems or 0) > 0 and r.numOwnerItems or nil } end
      if others > 0 and not lowest then lowest = r.unitPrice end
      if (r.numOwnerItems or 0) > 0 and not lowest then mine = true end
    end
  end
  Sell:Priced(lowest, mine, levels, all)
end)
GL:On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey)
  local g = Sell.sel
  if Sell.state ~= "checking" or not g or itemKey.itemID ~= g.id then return end
  local A, lowest, mine, levels = AH(), nil, false, {}
  local rows = {}
  for i = 1, A.GetNumItemSearchResults(itemKey) do
    local r = A.GetItemSearchResultInfo(itemKey, i)
    -- per unit either way (see GL.ItemRow in Scanner.lua)
    if r and r.buyoutAmount then
      local unit, q = GL.ItemRow(r, itemKey.itemID)
      rows[#rows + 1] = { unit, q, r.containsOwnerItem }
    end
  end
  table.sort(rows, function(a, b) return a[1] < b[1] end)
  local all = {}
  for _, r in ipairs(rows) do
    if not r[3] then all[#all + 1] = { price = r[1], qty = r[2] } end
    if #levels < 5 then levels[#levels + 1] = r end
    if not r[3] and not lowest then lowest = r[1] end
    if r[3] and not lowest then mine = true end
  end
  Sell:Priced(lowest, mine, levels, all)
end)

function Sell:Deposit()
  local g, A = self.sel, AH()
  if not (g and self.price) then return end
  local loc = location(g.slots[1])
  if self.commodity and A.CalculateCommodityDeposit then return A.CalculateCommodityDeposit(g.id, self.duration, self:Quantity())
  elseif loc and A.CalculateItemDeposit then return A.CalculateItemDeposit(loc, self.duration, 1) end
end
function Sell:Quantity()
  local g = self.sel
  if not g then return 0 end
  if not self.commodity then return 1 end
  return math.max(1, math.min(self.qty or g.count, g.count))
end

-- the item must still be where it was picked from
local function stillThere(g)
  local s = g.slots[1]
  local info = s and C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(s.bag, s.slot)
  return info and info.itemID == g.id
end

-- First click arms, second click (half a second later or more) posts. Prices come from a live check first.
-- If the game warns about the price (far below market), nothing is posted until you click Post once more.
function Sell:Post()
  local g, A = self.sel, AH()
  if not g or self.state == "posting" then return end
  if not GL.ahOpen then self.notice = "Open the auction house first."; return GL:Fire("SELL_CHANGED") end
  if self.state ~= "priced" and self.state ~= "warned" then self.notice = "Press Check price first."; return GL:Fire("SELL_CHANGED") end
  if not (self.price and self.price > 0) then self.notice = "Set a price first."; return GL:Fire("SELL_CHANGED") end
  if not self.armed or GetTime() < self.armed then
    if not self.armed then self.armed = GetTime() + 0.5 end
    return GL:Fire("SELL_CHANGED")
  end
  self.armed = nil
  if not stillThere(g) then
    self:Select(nil); self.notice = "That item moved in your bags. Pick it again."
    return GL:Fire("SELL_BAGS")
  end
  local loc = location(g.slots[1])
  if not loc then self.notice = "This client can't point at bag slots; post from the normal window."; return GL:Fire("SELL_CHANGED") end
  local n, confirm = self:Quantity(), self.state == "warned"
  self.state, self.posted = "posting", { n = n, price = self.price }
  local token = {}
  self.token = token
  C_Timer.After(10, function()
    if self.token == token and self.state == "posting" then self.state = "priced"; self.notice = "No reply. Check My auctions before posting again."; GL:Fire("SELL_CHANGED") end
  end)
  GL.AHQ:Hold(8)
  local ok, needs = pcall(function()
    if self.commodity then
      if confirm then return A.ConfirmPostCommodity(loc, self.duration, n, self.price) end
      return A.PostCommodity(loc, self.duration, n, self.price)
    end
    if confirm then return A.ConfirmPostItem(loc, self.duration, 1, nil, self.price) end
    return A.PostItem(loc, self.duration, 1, nil, self.price)
  end)
  if not ok then
    self.state, self.notice = "priced", "|cfff26b6bThe game refused: " .. tostring(needs) .. "|r"
    if GL.LogError then GL.LogError("post: " .. tostring(needs)) end
  elseif needs == true and not confirm then
    self.state = "warned"
    self.notice = "|cfffab84dThe game warns this price is far below the usual market. Click Post twice more to post anyway.|r"
  end
  GL:Fire("SELL_CHANGED")
end
GL:On("AUCTION_HOUSE_AUCTION_CREATED", function()
  GL.AHQ:Release()
  if Sell.state ~= "posting" then return end
  local p = Sell.posted
  Sell.state, Sell.notice = "idle", ("|cff61db8fPosted %d at %s each.|r"):format(p.n, GL.Money(p.price, true))
  GL:Print(("Posted %d x %s at %s each."):format(p.n, Sell.sel.name, GL.Money(p.price, true)))
  GL:Fire("SELL_CHANGED")
  C_Timer.After(0.5, function() GL:Fire("SELL_BAGS") end)
end)
GL:On("AUCTION_HOUSE_SHOW_ERROR", function()
  GL.AHQ:Release()
  if Sell.state == "posting" then Sell.state, Sell.notice = "priced", "|cfff26b6bThe auction house refused the auction.|r"; GL:Fire("SELL_CHANGED") end
end)

-- ---------------------------------------------------------------- your auctions
function Sell:QueryOwned()
  local A = AH()
  if not (GL.ahOpen and A and A.QueryOwnedAuctions) then return false end
  GL.AHQ:Send({ owner = "owned", timeout = 8, retries = 1,
    send = function() A.QueryOwnedAuctions({}) end,
    done = function(event) return event == "OWNED_AUCTIONS_UPDATED" end })
  return true
end

function Sell:ReadOwned()
  local A, out = AH(), {}
  if not (A.GetNumOwnedAuctions and A.GetOwnedAuctionInfo) then return end
  if not GL.ahOpen then return end -- (as the auction house closes, the game hands out an empty list)
  local m = GL:Market()
  for i = 1, A.GetNumOwnedAuctions() do
    local a = A.GetOwnedAuctionInfo(i)
    if a and a.itemKey then
      local info = A.GetItemKeyInfo and A.GetItemKeyInfo(a.itemKey)
      local commodity
      if info and info.isCommodity ~= nil then commodity = info.isCommodity
      else commodity = not (C_Item and C_Item.IsEquippableItem and C_Item.IsEquippableItem(a.itemKey.itemID)) and (a.itemKey.itemLevel or 0) == 0 end
      local qty = math.max(a.quantity or 1, 1)
      local unit = a.buyoutAmount and (commodity and a.status ~= 1 and a.buyoutAmount or math.floor(a.buyoutAmount / qty)) or nil -- (a sold stack: the whole sale)
      local key = GL.Key(a.itemKey)
      local e = m.items[key] or GL.Lowest(a.itemKey.itemID)
      local row = { auctionID = a.auctionID, id = a.itemKey.itemID, key = key, link = a.itemLink, qty = qty, unit = unit,
                    name = (info and info.itemName) or GL.ItemName(a.itemKey.itemID), sold = a.status == 1,
                    left = a.timeLeftSeconds, market = e and e.min }
      row.commodity = commodity
      if row.sold then row.status, row.rank = "|cff61db8fSold - collect from your mail|r", 0
      elseif unit and e and e.min then
        -- what to do about it: the Pricing rule weighs the queue ahead and the cost of cancelling (2.43.0)
        local st = GL.MarketInfo and GL.MarketInfo.Stats and GL.MarketInfo:Stats(key)
        local state, at, why = GL.Pricing.Relist(row, e, st and st.perDay)
        row.verdict, row.relistAt, row.why = state, at, why
        if state == "relist" then row.status, row.rank = ("|cfff26b6bCancel & relist at %s|r"):format(GL.Money(at, true)), 3
        elseif state == "wait" then row.status, row.rank = "|cfffab84dUndercut - wait, cancelling costs more|r", 2
        elseif state == "sells" then row.status, row.rank = "|cff73e68cSells first|r", 1
        else row.status, row.rank = "|cff73e68cCheapest listed|r", 1 end
      elseif unit then row.status, row.rank = "|cff73e68cCheapest listed|r", 1
      else row.status, row.rank = "Bid only", 1 end
      out[#out + 1] = row
    end
  end
  table.sort(out, function(a, b) if a.rank ~= b.rank then return a.rank > b.rank end return (a.name or "") < (b.name or "") end)
  self.owned = out
  GL:Fire("SELL_BAGS")
end
GL:On("OWNED_AUCTIONS_UPDATED", function() Sell:ReadOwned() end)
GL:On("ITEM_KEY_ITEM_INFO_RECEIVED", function()
  if Sell.owned and #Sell.owned > 0 and not Sell.rereading then
    Sell.rereading = true
    C_Timer.After(1, function() Sell.rereading = false; Sell:ReadOwned() end)
  end
end)

-- cancelling keeps the deposit, so it takes two clicks
function Sell:Cancel(row)
  local A = AH()
  if not (row and A.CancelAuction) or row.sold then return end
  if self.cancelArmed ~= row.auctionID or GetTime() < (self.cancelAt or 0) then
    self.cancelArmed, self.cancelAt = row.auctionID, GetTime() + 0.5
    return GL:Fire("SELL_CHANGED")
  end
  self.cancelArmed = nil
  GL.AHQ:Hold(3)
  A.CancelAuction(row.auctionID)
  GL:Print("Cancelled. The item comes back by mail; the deposit is kept by the auction house.")
  C_Timer.After(1, function() Sell:QueryOwned() end)
end
GL:On("AUCTION_CANCELED", function() C_Timer.After(0.5, function() Sell:QueryOwned() end) end)
