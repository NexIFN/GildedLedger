-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Buying a flip: fresh live listings, then Buy, then Confirm. Nothing is ever bought without both clicks.
local ADDON, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local Buy = { state = "closed", gen = 0 }
GL.Buy = Buy
local UI = GL.UI
local kit = UI.kit
local C, box, text, icon, button, input = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.input
local AH = function() return C_AuctionHouse end
local ROWS = 7

local function gold() return (GetMoney and GetMoney()) or math.huge end
local function revenue(deal, n)
  if deal.kind == "Materials" then return 0 end
  local keep = deal.kind == "Resale" and (1 - GL.Cut() / 100) or 1
  return math.floor(deal.sellAt * n * keep)
end
-- price of the cheapest n units
local function costOf(tiers, n)
  local total = 0
  for _, t in ipairs(tiers) do
    local q = math.min(n, t[2])
    total, n = total + q * t[1], n - q
    if n <= 0 then break end
  end
  return total
end

function Buy:Quantity()
  local d = self.live
  if not d then return 0 end
  if not self.commodity then return (self:NextAuction() or {}).qty or 1 end
  return math.max(1, math.min(self.qty or d.units, d.units))
end

-- the cheapest single auction still inside the plan
function Buy:NextAuction()
  local d = self.live
  for _, a in ipairs(self.auctions or {}) do
    if d and a.unit <= d.maxUnit then return a end
  end
end

-- ---------------------------------------------------------------- panel
local function build()
  local main = UI.frame
  local shade = CreateFrame("Frame", nil, main)
  shade:SetPoint("TOPLEFT", 1, -55); shade:SetSize(main:GetWidth() - 2, main:GetHeight() - 56)
  shade:SetFrameLevel(main:GetFrameLevel() + 30); shade:EnableMouse(true); shade:EnableMouseWheel(true)
  shade:SetScript("OnMouseWheel", function() end)
  local dim = shade:CreateTexture(nil, "BACKGROUND"); dim:SetAllPoints(); dim:SetColorTexture(0, 0, 0, 0.72)
  local p = box(shade, 580, 456, "window"); p:SetPoint("CENTER")
  p.shade = shade

  p.icon = icon(p, 40); p.icon:SetPoint("TOPLEFT", 18, -18)
  p.name = text(p, 18, C.text); p.name:SetPoint("TOPLEFT", 70, -18); p.name:SetWidth(490)
  p.detail = text(p, 12, C.muted); p.detail:SetPoint("TOPLEFT", 70, -44); p.detail:SetWidth(380)
  p.graph = button(p, "Price history", 100, 22, function() if Buy.sel then UI.PriceWindow(Buy.sel.itemID) end end); p.graph:SetPoint("TOPRIGHT", -18, -42)
  local hover = CreateFrame("Frame", nil, p); hover:SetSize(320, 44); hover:SetPoint("TOPLEFT", 16, -16); hover:EnableMouse(true)
  hover:SetScript("OnEnter", function(self)
    local s = Buy.sel
    if not s then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if s.link then GameTooltip:SetHyperlink(s.link) else GameTooltip:SetItemByID(s.itemID) end
    GameTooltip:Show()
  end)
  hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
  p.plan = text(p, 13, C.gold); p.plan:SetPoint("TOPLEFT", 18, -74); p.plan:SetWidth(544); p.plan:SetWordWrap(true)

  local function column(label, x, w, y, size, color, align)
    local fs = text(p, size or 12, color or C.text, align or "RIGHT"); fs:SetPoint("TOPLEFT", x, y); fs:SetWidth(w)
    if label then fs:SetText(label) end
    return fs
  end
  column("Price each", 18, 160, -114, 11, C.muted); column("Listed", 188, 90, -114, 11, C.muted); column("", 300, 200, -114)
  p.rows = {}
  for i = 1, ROWS do
    local y = -114 - i * 20
    p.rows[i] = { price = column(nil, 18, 160, y), qty = column(nil, 188, 90, y), mark = column(nil, 300, 250, y, 11, C.muted, "LEFT") }
  end

  p.qtyLabel = column("Quantity", 18, 60, -296, 12, C.muted, "LEFT")
  p.qty = input(p, 70, "", function(v) Buy.qty = tonumber(v); Buy:Drop(); Buy:Render(true) end, true)
  p.qty:SetPoint("TOPLEFT", 82, -289)
  p.max = button(p, "Max", 46, 26, function() Buy.qty = nil; Buy:Drop(); Buy:Render() end); p.max:SetPoint("TOPLEFT", 158, -289)
  p.of = column(nil, 212, 350, -296, 11, C.muted, "LEFT")
  p.pay = column(nil, 18, 270, -328, 14, C.text, "LEFT")
  p.gain = column(nil, 292, 270, -328, 14, C.green, "RIGHT")
  p.status = column(nil, 18, 544, -354, 12, C.muted, "LEFT"); p.status:SetWordWrap(true)

  p.buy = button(p, "Buy", 220, 32, function() Buy:Click() end); p.buy:SetPoint("BOTTOMLEFT", 18, 16)
  local refresh = button(p, "Refresh prices", 110, 32, function() Buy.notice = nil; Buy:Search() end); refresh:SetPoint("BOTTOMLEFT", 248, 16)
  local find = button(p, "Show in AH", 96, 32, function() local s = Buy.sel; if s then kit.findInAH(s.name, s.link) end end); find:SetPoint("BOTTOMLEFT", 368, 16)
  p.find = find
  p.skip = button(p, "Skip", 96, 32, function() Buy:QueueNext() end); p.skip:SetPoint("BOTTOMLEFT", 368, 16)
  p.queue = text(p, 12, C.gold, "RIGHT"); p.queue:SetPoint("TOPRIGHT", -18, -20); p.queue:SetWidth(160)
  local close = button(p, "Close", 88, 32, function() Buy:Close() end); close:SetPoint("BOTTOMRIGHT", -18, 16)

  shade:SetScript("OnHide", function() Buy:Abandon() end)
  -- Enter presses the big button (a key press counts as a click for buying); Escape closes
  shade:EnableKeyboard(true)
  if shade.SetPropagateKeyboardInput then shade:SetPropagateKeyboardInput(true) end -- every other key still reaches the game
  shade:SetScript("OnShow", function(self)
    if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(true) end
  end)
  shade:SetScript("OnKeyUp", function(self)
    if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(true) end
  end)
  shade:SetScript("OnKeyDown", function(self, key)
    local mine = key == "ENTER" or key == "NUMPADENTER" or key == "ESCAPE"
    if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(not mine) end
    if key == "ENTER" or key == "NUMPADENTER" then Buy:Click() elseif key == "ESCAPE" then Buy:Close() end
  end)
  Buy.panel = p
  return p
end

function Buy:Render(typing)
  local p, s = self.panel, self.sel
  if not p or not s then return end
  local d, n = self.live, self:Quantity()
  local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[s.quality]
  p.icon:SetTexture(s.icon)
  p.name:SetText((q and q.hex or "") .. s.name .. (q and "|r" or ""))
  p.detail:SetText(s.detail or "")
  local show = d or s
  p.plan:SetText(s.cap and ("You wanted to pay up to %s each. The listings at that price are marked."):format(GL.Money(s.cap))
    or show.kind == "Materials" and ("Your shopping list needs %d. The cheapest listings are marked."):format(s.need)
    or show.kind == "Disenchant"
    and ("Pay up to %s each. Disenchanting gives about %s in materials each, on average."):format(GL.Money(show.maxUnit), GL.Money(show.sellAt))
    or show.kind == "Vendor"
    and ("Pay up to %s each, then sell to any vendor for %s each."):format(GL.Money(show.maxUnit), GL.Money(show.sellAt))
    or ("Pay up to %s each, then list them at %s each, their usual price. Should sell in: %s."):format(GL.Money(show.maxUnit), GL.Money(show.sellAt), GL.Flips.When(show):lower()))
  for i, row in ipairs(p.rows) do
    local t = self.tiers and self.tiers[i]
    row.price:SetText(t and GL.Money(t[1]) or "")
    row.qty:SetText(t and tostring(t[2]) or "")
    local good = t and d and t[1] <= d.maxUnit
    row.mark:SetText(not t and "" or good and "|cff61db8fbuy these|r" or "leave these")
  end
  local many = d ~= nil and self.commodity == true
  p.qtyLabel:SetShown(many); p.qty:SetShown(many); p.max:SetShown(many)
  if many and not typing then p.qty:SetText(tostring(n)) end
  p.of:ClearAllPoints(); p.of:SetPoint("TOPLEFT", many and 212 or 18, -296)
  if many then p.of:SetText(("of %d worth buying"):format(d.units))
  elseif d then p.of:SetText(("%d worth buying. Bought one auction at a time."):format(d.units))
  else p.of:SetText("") end

  local pay, gain
  if self.state == "confirm" or self.state == "buying" then pay, gain = self.total, revenue(d or s, n) - self.total
  elseif d then
    pay = self.commodity and costOf(self.tiers, n) or (self:NextAuction() or {}).price
    gain = pay and revenue(d, n) - pay
  end
  if s.kind == "Materials" then gain = nil end
  p.pay:SetText(pay and ("You pay: " .. GL.Money(pay)) or "")
  p.gain:SetText(gain and ((gain > 0 and "Expected profit: +" or "Expected LOSS: ") .. GL.Money(math.abs(gain))) or "")
  p.gain:SetTextColor(unpack((gain or 0) > 0 and C.green or C.red))

  -- paying well over what it usually goes for?
  local info = d and s.kind == "Materials" and GL.Prices.Info(s.itemID)
  local usual = info and info.usual
  local over = usual and usual > 0 and pay and (pay / n) / usual - 1 or nil
  if over and over < 0.4 then over = nil end
  local label, enabled, status = "Buy", false, ""
  local st = self.state
  if st == "scanning" then label, enabled, status = "Stop scan and check price", true, "A scan is reading the item list. Stop it to look this item up now."
  elseif st == "noah" then status = "Open the auction house to buy."
  elseif st == "searching" then status = "Getting live listings..."
  elseif st == "failed" then label, enabled, status = "Try again", true, "The auction house did not answer (it was asked 4 times)."
  elseif st == "blocked" then status = "The game would not let an addon buy this. Use Show in AH to buy it from the normal window."
  elseif st == "ready" then
    if not d then status = s.cap and "Nothing is listed at your price right now." or s.kind == "Materials" and "Nothing is listed right now." or s.kind == "Resale" and GL.Flips.Holding(s.key) > 0 and ("You bought %d of these to resell: sell them first, more would sit around."):format(GL.Flips.Holding(s.key)) or "This deal is gone: nothing listed is cheap enough any more."
    elseif pay and pay > gold() then status = "You don't have enough gold. Lower the quantity."
    else
      label, enabled = ("Buy %d for %s"):format(n, GL.Money(pay)), true
      if d.kind == "Resale" and n < d.units then status = "Buying fewer leaves cheaper listings below your relist price."
      elseif self.stale then status = "Prices from your last scan (checking live...). The server quotes the final price before you pay."
      elseif over then status = ("|cfffab84dThat's %d%% over its usual price (%s each). It may be cheaper later.|r"):format(over * 100, GL.Money(usual, true))
      else status = "Live prices. You will be asked to confirm. Enter works as a click." end
    end
  elseif st == "quoting" then label, status = "Waiting for price...", "Asking the auction house for the final price."
  elseif st == "confirm" then
    label, enabled = "Confirm: pay " .. GL.Money(self.total), true
    if self.total > gold() then enabled, status = false, "You don't have enough gold."
    elseif gain and gain <= 0 then status = "|cfff26b6bThe price rose and this would now lose money.|r"
    elseif self.total > self.expected then status = "|cfffab84dThe price went up since you pressed Buy. Check before confirming.|r"
    else status = "Press Confirm to spend the gold." end
  elseif st == "buying" then label, status = "Buying...", "Waiting for the auction house." end
  p.buy.label:SetText(label)
  p.buy.enabled = enabled
  p.buy:SetActive(enabled)
  p.buy:SetAlpha(enabled and 1 or 0.45)
  p.status:SetText((self.notice and (self.notice .. "\n") or "") .. status)
  local queued = self.queue ~= nil
  p.skip:SetShown(queued); p.find:SetShown(not queued)
  p.queue:SetText(queued and ("Deal %d of %d"):format(self.qi, #self.queue) or "")
end

-- forget a half-finished purchase
function Buy:Drop()
  if (self.state == "quoting" or self.state == "confirm") then
    if self.commodity and AH().CancelCommoditiesPurchase then AH().CancelCommoditiesPurchase() end
    self.state, self.gen = "ready", self.gen + 1
    GL.AHQ:Release()
  end
end

function Buy:Abandon()
  if self.state == "closed" or self.state == "buying" then return end -- a sent purchase still reports back
  GL.AHQ:Cancel("buy")
  self:Drop()
  self.state, self.gen = "closed", self.gen + 1
end

-- Step through a list of deals: each opens with live prices; buy it or skip it, and the next one follows.
function Buy:Queue(deals)
  local list = {}
  for i = 1, math.min(#deals, 50) do list[i] = deals[i] end
  if #list == 0 then return end
  self.queue, self.qi, self.qBought, self.qSpent = list, 0, 0, 0
  self:QueueNext()
end

function Buy:QueueNext()
  if not self.queue or self.state == "buying" then return end
  self.qi = self.qi + 1
  local d = self.queue[self.qi]
  if not d then
    GL:Print(("Buy list done: %d bought for %s."):format(self.qBought, GL.Money(self.qSpent, true)))
    return self:Close()
  end
  self.queueOpening = true
  self:Open(d)
  self.queueOpening = false
end

function Buy:Close()
  self.queue = nil
  self:Abandon()
  if self.panel then self.panel.shade:Hide() end
end

-- give up on a silent server after a while
local function timeout(self, state, seconds, fn)
  self.gen = self.gen + 1
  local gen = self.gen
  C_Timer.After(seconds, function() if self.gen == gen and self.state == state then fn(); self:Render() end end)
end

-- did our gold drop by about the price? (a purchase can go through without its event reaching us)
function Buy:Paid()
  if not (self.moneyBefore and self.total and GetMoney) then return false end
  return self.moneyBefore - GetMoney() >= math.floor(self.total * 0.98)
end

function Buy:Open(deal)
  if self.state == "buying" then
    if self.panel then self.panel.shade:Show(); self:Render() end
    return
  end
  self:Abandon()
  GL.Flips.Detail(deal)
  if not self.queueOpening then self.queue = nil end
  self.resolving = false
  local p = self.panel or build()
  self.sel, self.live, self.tiers, self.auctions, self.qty, self.notice, self.commodity = deal, nil, nil, nil, nil, nil, nil
  p.shade:Show()
  self:Search()
end

-- Find the auction house's own key for an item the full list could not key exactly, by searching its name.
function Buy:Resolve()
  local s = self.sel
  self.state, self.resolving = "searching", true
  local A = AH()
  GL.AHQ:Send({ owner = "buy", timeout = 10, retries = 2,
    send = function()
      A.SendBrowseQuery({ searchString = GL.ItemName(s.itemID) or "",
        sorts = { { sortOrder = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0, reverseSort = false } },
        filters = {}, itemClassFilters = {} })
    end,
    done = function(event) return event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_FAILURE" end,
    fail = function() if self.sel == s and self.state == "searching" then self.resolving = false; self.state = "failed"; self:Render() end end })
  self:Render()
end

function Buy:Resolved(results)
  local s = self.sel
  self.resolving = false
  local want = s.link and GL.ItemInfo(s.link)
  local best
  for _, r in ipairs(results or {}) do
    local k = r.itemKey
    if k and k.itemID == s.itemID then
      local info = AH().GetItemKeyInfo and AH().GetItemKeyInfo(k)
      local score = ((s.itemLevel or 0) > 0 and k.itemLevel == s.itemLevel and 2 or 0)
                  + (want and info and info.itemName == want and 4 or 0)
      if not best or score > best.score then best = { key = k, score = score } end
    end
  end
  s.resolved = true
  local market = GL:Market()
  local e = market.items[s.key]
  if not best then
    if e then market.items[s.key] = nil; GL.Flips:Touch(s.key); GL:Fire("DATA_CHANGED", "one") end
    self.state, self.notice = "ready", "Not listed any more."
    self.tiers, self.live = {}, nil
    return self:Render()
  end
  local k = best.key
  s.itemKey = { itemID = k.itemID, itemLevel = k.itemLevel or 0, itemSuffix = k.itemSuffix or 0, battlePetSpeciesID = k.battlePetSpeciesID or 0 }
  s.needsKey = false
  if e then e.resolvedKey, e.needsKey = s.itemKey, nil end
  self.state = "idle"
  self:Search()
end

-- the last scan's listings for a commodity: enough to press Buy at once, because the server quotes the
-- real total before anything is paid
function Buy:Cached()
  local s = self.sel
  local A = AH()
  local info = s.itemKey and A.GetItemKeyInfo and A.GetItemKeyInfo(s.itemKey)
  if not (info and info.isCommodity) then return nil end
  local e = GL:Market().items[s.key]
  if e and e.depth and e.depth[1] then return e.depth end
end

function Buy:Search(background)
  local s = self.sel
  if not s or self.state == "buying" then return end
  if not background then self:Drop(); self.live = nil end
  if not GL.ahOpen then self.state = "noah"
  elseif s.needsKey and not s.resolved then
    -- finding the right listing needs a name search, which would upset a scan's own name search
    if GL.Scanner.state == "browse" then self.state = "scanning" else return self:Resolve() end
  else
    -- scans no longer get in the way: the request queue puts this search ahead of the scan's next one
    local cached = not background and self:Cached()
    if cached then
      self.commodity = true
      self:Results(cached, nil, true)
    elseif not background then
      self.state = "searching"
    end
    self.refreshing = true
    local id = s.itemKey.itemID
    GL.AHQ.zero.buy = nil
    GL.AHQ:Send({ owner = "buy", timeout = 6, retries = 3,
      send = function()
        local info = AH().GetItemKeyInfo and AH().GetItemKeyInfo(s.itemKey)
        local order = Enum and Enum.AuctionHouseSortOrder
        local sort = (info and not info.isCommodity) and ((order and order.Buyout) or 4) or ((order and order.Price) or 0)
        AH().SendSearchQuery(s.itemKey, { { sortOrder = sort, reverseSort = false } }, false)
      end,
      done = function(event, a)
        return (event == "COMMODITY_SEARCH_RESULTS_UPDATED" and a == id)
          or (event == "ITEM_SEARCH_RESULTS_UPDATED" and type(a) == "table" and a.itemID == id)
      end,
      fail = function()
        if self.sel ~= s then return end
        self.refreshing = false
        if self.state == "searching" then self.state = "failed"
        else self.notice = "Live prices didn't come back; Buy still asks the server for the final price." end
        self:Render()
      end })
  end
  self:Render()
end

-- live listings arrived: work the deal out again from scratch
function Buy:Results(tiers, link, stale)
  local s = self.sel
  if not stale then self.refreshing = false end
  if not tiers[1] and s.full and not s.resolved then return self:Resolve() end
  if self.state == "quoting" or self.state == "confirm" or self.state == "buying" then
    -- you are mid-purchase: keep going (the server's quote is what counts), just show the fresh listings
    self.tiers, self.stale = tiers, stale
    return self:Render()
  end
  self.tiers, self.state, self.gen, self.stale = tiers, "ready", self.gen + 1, stale
  local sell = s.sell
  if link then s.link = link; sell = select(5, GL.ItemInfo(link)) or sell end
  if s.kind == "Materials" then
    local units, price = 0, 0
    for _, t in ipairs(tiers) do
      if units >= s.need or s.cap and t[1] > s.cap then break end
      units, price = math.min(s.need, units + t[2]), t[1]
    end
    self.live = units > 0 and { kind = "Materials", units = units, maxUnit = price } or nil
  else
    self.live = GL.Flips:Evaluate(s.kind, tiers, sell, s.ref, s.samples, s.perDay, s.falling, s.key)
  end
  local market = GL:Market()
  local e = market.items[s.key]
  if not stale then
    if e and not tiers[1] then market.items[s.key] = nil -- nothing listed any more
    elseif e then
      e.depth, e.link, e.min = tiers, link or e.link, tiers[1][1]
    end
    GL.Flips:Touch(s.key)
    GL:Fire("DATA_CHANGED", "one")
  end
  self:Render()
end

function Buy:Click()
  local p, s = self.panel, self.sel
  if not p.buy.enabled then return end
  if self.state == "scanning" then
    GL.Scanner:Stop("Scan stopped to buy.")
    return self:Search()
  end
  if self.state == "failed" then return self:Search() end
  if self.state == "ready" then
    self.notice, self.count = nil, self:Quantity()
    if self.commodity then
      self.expected = costOf(self.tiers, self.count)
      self.state = "quoting"
      timeout(self, "quoting", 8, function()
        if AH().CancelCommoditiesPurchase then AH().CancelCommoditiesPurchase() end
        self.state, self.notice = "ready", "No price came back. Try again."
        GL.AHQ:Release()
      end)
      self:Render()
      GL.AHQ:Hold(10)
      AH().StartCommoditiesPurchase(s.itemID, self.count)
    else
      local a = self:NextAuction()
      if not a then return end
      self.auction, self.total, self.expected, self.count = a, a.price, a.price, a.qty
      self.state, self.armed = "confirm", GetTime() + 0.3
      self:Render()
    end
  elseif self.state == "confirm" and GetTime() >= self.armed then -- the short delay stops a double-click from spending
    self.state = "buying"
    self.moneyBefore = GetMoney and GetMoney()
    timeout(self, "buying", 10, function()
      -- no event came back, but did the gold go? then it was bought
      if self:Paid() then return self:Success() end
      self.state = "ready"
      self:Finished("No reply from the auction house. Check your mailbox before trying again.")
    end)
    self:Render()
    GL.AHQ:Hold(10)
    if self.commodity then AH().ConfirmCommoditiesPurchase(s.itemID, self.count)
    elseif not GL.AHQ:Lists(s.itemID) or not GL.AHQ:Bid(self.auction.id, self.auction.price) then
      -- another item was searched since, and the game sells only from the last one: no gold went, look again
      self.state = "ready"
      self:Finished("The list had moved on, so nothing was bought. Checking the price again.")
    end
  end
end

function Buy:Finished(message)
  GL.AHQ:Release()
  self.state, self.gen, self.notice = "ready", self.gen + 1, message
  if self.panel and self.panel.shade:IsShown() then self:Search()
  else self.state = "closed"; GL:Print(message) end
end

function Buy:Success()
  if self.state ~= "buying" then return end
  self.state = "done"
  GL.AHQ:Release()
  if self.commodity and self.tiers then
    local left, n = {}, self.count or 0
    for _, t in ipairs(self.tiers) do
      local take = math.min(n, t[2]); n = n - take
      if t[2] - take > 0 then left[#left + 1] = { t[1], t[2] - take } end
    end
    local e = GL:Market().items[self.sel.key]
    if e then e.depth, e.min = left, left[1] and left[1][1] or e.min end
  end
  if self.sel.kind == "Resale" then GL.Flips.Hold(self.sel.key, self.count) end
  if self.sel.kind == "Materials" then self.sel.need = math.max(self.sel.need - self.count, 0) end
  if GL.Lists then GL.Lists:Bought(self.sel.itemID, self.count) end
  if GL.Ledger then GL.Ledger:Bought(self.sel.itemID, self.sel.name, self.count, self.total, self.sel.kind) end
  if self.queue then
    self.qBought, self.qSpent = self.qBought + self.count, self.qSpent + (self.total or 0)
    GL:Print(("Bought %d x %s for %s."):format(self.count, self.sel.name, GL.Money(self.total)))
    self.state, self.gen = "ready", self.gen + 1
    local q = self.queue
    return C_Timer.After(0.3, function() if self.queue == q then self:QueueNext() end end)
  end
  self:Finished(("|cff61db8fBought %d x %s for %s. Check your mailbox.|r"):format(self.count, self.sel.name, GL.Money(self.total)))
end

-- ---------------------------------------------------------------- events
local function wanted() return Buy.sel and (Buy.state == "searching" or Buy.refreshing) end
local function commodityResults(itemID)
  if not wanted() or Buy.sel.itemID ~= itemID then return end
  if GL.AHQ.AllZeroCommodity(itemID) and GL.AHQ:ZeroRetry("buy", itemID) then return end
  local tiers = {}
  for i = 1, AH().GetNumCommoditySearchResults(itemID) do
    local r = AH().GetCommoditySearchResultInfo(itemID, i)
    if r then GL.Scanner.AddTier(tiers, r.unitPrice, r.quantity - (r.numOwnerItems or 0)) end
  end
  table.sort(tiers, function(a, b) return a[1] < b[1] end)
  Buy.commodity = true
  Buy:Results(tiers)
end
GL:On("COMMODITY_SEARCH_RESULTS_UPDATED", commodityResults)
GL:On("COMMODITY_SEARCH_RESULTS_ADDED", commodityResults)

local function itemResults(itemKey)
  if not wanted() or Buy.resolving then return end
  local want = Buy.sel.itemKey and GL.Key(Buy.sel.itemKey) or Buy.sel.key
  if GL.Key(itemKey) ~= want then return end
  local auctions, tiers, link = {}, {}, nil
  for i = 1, AH().GetNumItemSearchResults(itemKey) do
    local r = AH().GetItemSearchResultInfo(itemKey, i)
    if r and r.buyoutAmount and r.buyoutAmount > 0 and not r.containsOwnerItem and not r.containsAccountItem then
      -- see GL.ItemRow: a stack bought whole, or one of several identical listings
      local unit, q, stack = GL.ItemRow(r, itemKey.itemID)
      auctions[#auctions + 1] = { id = r.auctionID, price = r.buyoutAmount, unit = unit, qty = stack and q or 1,
        listings = q, link = r.itemLink }
    end
  end
  table.sort(auctions, function(a, b) return a.unit < b.unit end)
  -- an empty first answer can just mean the rest is still on its way
  local full = not AH().HasFullItemSearchResults or AH().HasFullItemSearchResults(itemKey)
  if #auctions == 0 and not full then
    if AH().RequestMoreItemSearchResults then pcall(AH().RequestMoreItemSearchResults, itemKey) end
    return
  end
  for _, a in ipairs(auctions) do GL.Scanner.AddTier(tiers, a.unit, a.listings or a.qty); link = link or a.link end
  Buy.commodity, Buy.auctions = false, auctions
  Buy:Results(tiers, link)
end
GL:On("ITEM_SEARCH_RESULTS_UPDATED", itemResults)
GL:On("ITEM_SEARCH_RESULTS_ADDED", itemResults)

GL:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function()
  if Buy.resolving and Buy.state == "searching" then Buy:Resolved(AH().GetBrowseResults()) end
end)

GL:On("COMMODITY_PRICE_UPDATED", function(_, total)
  if Buy.state ~= "quoting" and Buy.state ~= "confirm" then return end
  if not Buy.commodity then return end
  Buy.state, Buy.total, Buy.armed, Buy.gen = "confirm", total, GetTime() + 0.5, Buy.gen + 1
  Buy:Render()
end)
GL:On("COMMODITY_PRICE_UNAVAILABLE", function()
  if Buy.commodity and (Buy.state == "quoting" or Buy.state == "confirm") then
    if AH().CancelCommoditiesPurchase then AH().CancelCommoditiesPurchase() end
    Buy.state = "ready"
    Buy:Finished("That price is no longer available.")
  end
end)
GL:On("COMMODITY_PURCHASE_SUCCEEDED", function() if Buy.state == "buying" and Buy.commodity then Buy:Success() end end)
GL:On("COMMODITY_PURCHASE_FAILED", function()
  if Buy.state == "buying" and Buy.commodity then Buy:Finished("|cfff26b6bSomeone bought those first. No gold was spent; the prices are being checked again.|r") end
end)
GL:On("AUCTION_HOUSE_PURCHASE_COMPLETED", function(auctionID)
  if Buy.state == "buying" and not Buy.commodity and Buy.auction.id == auctionID then Buy:Success() end
end)
GL:On("AUCTION_HOUSE_SHOW_ERROR", function(code)
  if Buy.state == "buying" and not Buy.commodity and (GL.AHQ.Final(code) or Buy:Paid()) then
    if Buy:Paid() then return Buy:Success() end
    Buy:Finished("|cfff26b6bSomeone else bought it first, or it expired. Here is the next cheapest.|r")
  end
end)
-- gold went down by the price while buying: it went through, even if its own event is late
GL:On("PLAYER_MONEY", function() if Buy.state == "buying" and Buy:Paid() then Buy:Success() end end)
local function blocked(addon)
  if addon ~= ADDON then return end
  if Buy.state == "quoting" or Buy.state == "confirm" or Buy.state == "buying" then
    if Buy.commodity and Buy.state ~= "buying" and AH().CancelCommoditiesPurchase then AH().CancelCommoditiesPurchase() end
    Buy.state, Buy.gen = "blocked", Buy.gen + 1
    GL.AHQ:Release()
    Buy:Render()
  end
end
GL:On("ADDON_ACTION_BLOCKED", blocked)
GL:On("ADDON_ACTION_FORBIDDEN", blocked)
GL:On("AUCTION_HOUSE_CLOSED", function()
  if Buy.state == "buying" then Buy.state = "closed"; GL:Print("Auction house closed. Check your mailbox to see if the purchase went through.") end
  Buy:Close()
end)

-- a purchase finished one way or the other: queued searches may go again
for _, event in ipairs({ "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED", "AUCTION_HOUSE_PURCHASE_COMPLETED", "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE" }) do
  GL:On(event, function() if Buy.state ~= "buying" then GL.AHQ:Release() end end)
end
