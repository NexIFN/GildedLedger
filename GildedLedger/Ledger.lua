-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The ledger: what you actually paid and earned, so profit is real instead of estimated.
-- Purchases made through Gilded Ledger are recorded at once. Auction house sales and purchases made any
-- other way are read from the auction house's mail invoices when you open your mailbox.
local _, GL = ...
local Ledger = {}
GL.Ledger = Ledger
local KEEP = 1500 -- entries kept

function Ledger:DB()
  GL.db.ledger = GL.db.ledger or { entries = {}, seen = {} }
  return GL.db.ledger
end

local function charName() return GL.CharName() end

-- kind: "buy" (auction purchase), "vendor" (bought from a vendor), "sell" (auction sale, after the cut)
function Ledger:Add(kind, id, name, qty, amount, note, when)
  local db = self:DB()
  local e = { t = when or time(), kind = kind, id = id, name = name or (id and GL.ItemName(id)) or "?", qty = qty or 1,
              amount = math.floor(amount or 0), note = note, who = charName() }
  table.insert(db.entries, e)
  while #db.entries > KEEP do table.remove(db.entries, 1) end
  GL:Fire("LEDGER_CHANGED")
  return e
end

function Ledger:Bought(id, name, qty, total, why)
  local e = self:Add("buy", id, name, qty, total, why)
  e.ours, e.unmatched = true, total -- invoices for this purchase (one per seller filled) are subtracted from it
end

-- ---------------------------------------------------------------- mail invoices
-- Mail has no ID, so identical invoices are counted: what is in the mailbox now, against what was there when
-- it was last closed. Within one visit the count only goes up, so a half-loaded inbox can't double-count.
local function invoiceKey(kind, name, count, bid)
  return table.concat({ kind, name or "?", count or 1, bid or 0 }, ":")
end

-- a purchase this addon already recorded: same item, within 2 days of when the invoice was sent
function Ledger:Claim(name, bid, sent)
  local entries = self:DB().entries
  for j = #entries, 1, -1 do
    local e = entries[j]
    if e.t < sent - 35 * 86400 then break end
    if e.ours and e.kind == "buy" and e.name == name and (e.unmatched or 0) >= bid - 1
       and math.abs(e.t - sent) <= 2 * 86400 then
      e.unmatched = e.unmatched - bid
      return true
    end
  end
  return false
end

function Ledger:ReadMail()
  if not (GetInboxNumItems and GetInboxInvoiceInfo) then return end
  local db, now, added = self:DB(), time(), 0
  db.mailCounts = db.mailCounts or {}
  self.session = self.session or {}
  local counts, invoices = {}, {}
  local complete, prefix = true, Ledger.SoldPrefix()
  -- The mailbox shows 50 mails at most. One you took makes room for an equal one that comes in after it, so it no longer
  -- counts as already there (2.98.0: before, the 51st equal sale and on were missed).
  local shown, all = GetInboxNumItems()
  all = all or shown
  local takes = self.takes or {}
  for _ = 1, (self.boxTotal or all) - all do
    local key = table.remove(takes, 1)
    if key and (self.session[key] or 0) > 0 then self.session[key] = self.session[key] - 1 end
  end
  self.boxTotal = all
  for i = 1, GetInboxNumItems() do
    local ok, invoiceType, itemName, _, bid, _, _, consignment, _, _, _, count = pcall(GetInboxInvoiceInfo, i)
    if not ok then invoiceType = nil end
    -- an auction mail whose invoice hasn't reached the client yet: read again shortly (see Ledger.RetryMail)
    if not invoiceType and prefix then
      local subject = GetInboxHeaderInfo and select(4, GetInboxHeaderInfo(i))
      if type(subject) == "string" and subject:sub(1, #prefix) == prefix then complete = false end
    end
    -- the game can hand a sale back for a moment with no item name; booked then it would be a second copy
    if (invoiceType == "seller" or invoiceType == "buyer") and (itemName == nil or itemName == "") then
      complete, invoiceType = false, nil
    end
    if invoiceType == "seller" or invoiceType == "buyer" then
      local key = invoiceKey(invoiceType, itemName, count, bid)
      counts[key] = (counts[key] or 0) + 1
      local daysLeft = GetInboxHeaderInfo and select(7, GetInboxHeaderInfo(i)) or 30
      invoices[key] = invoices[key] or {}
      table.insert(invoices[key], { kind = invoiceType, name = itemName, count = count or 1, bid = bid or 0, cut = consignment or 0,
        sent = now - math.max(0, 30 - (daysLeft or 30)) * 86400 })
    end
  end
  for key, n in pairs(counts) do
    local already = self.session[key] or db.mailCounts[key] or 0
    for k = already + 1, n do
      local inv = invoices[key][k]
      local id = C_Item and C_Item.GetItemInfoInstant and inv.name and C_Item.GetItemInfoInstant(inv.name)
      if inv.kind == "seller" then
        self:Add("sell", id, inv.name, inv.count, inv.bid - inv.cut, nil, inv.sent); added = added + 1
      elseif not self:Claim(inv.name, inv.bid, inv.sent) then
        self:Add("buy", id, inv.name, inv.count, inv.bid, "outside Gilded Ledger", inv.sent); added = added + 1
      end
    end
    self.session[key] = math.max(already, n)
  end
  self.lastCounts = counts
  self.complete = complete
  return added, complete
end
-- "Auction successful: " - the start of a sale mail's subject, to spot one whose invoice isn't loaded
function Ledger.SoldPrefix()
  local f = type(AUCTION_SOLD_MAIL_SUBJECT) == "string" and AUCTION_SOLD_MAIL_SUBJECT or nil
  local pre = f and f:match("^(.-)%%")
  return pre and pre ~= "" and pre or nil
end
-- An invoice can arrive after the mailbox's own update, with no event of its own: while the mailbox is open,
-- read again every half second, up to 10 times, until every auction mail has its invoice.
Ledger.RETRY_SECS, Ledger.RETRY_TRIES = 0.5, 10
function Ledger.RetryMail()
  if not Ledger.mailOpen then return end
  local _, complete = Ledger:ReadMail()
  if complete ~= false then Ledger.tries = 0 return end
  if Ledger.retryPending or (Ledger.tries or 0) >= Ledger.RETRY_TRIES then return end
  Ledger.retryPending, Ledger.tries = true, (Ledger.tries or 0) + 1
  C_Timer.After(Ledger.RETRY_SECS, function() Ledger.retryPending = false; Ledger.RetryMail() end)
end
-- Taking a mail's gold or items deletes the mail once the server answers, so read the inbox the moment it is taken,
-- while the mail is still there. hooksecurefunc runs after the game's own function and changes nothing in it. Other
-- mail addons may replace these functions, so they're hooked at login and checked again at each mailbox.
Ledger.TAKES, Ledger.hooked = { "TakeInboxMoney", "TakeInboxItem", "AutoLootMailItem" }, {}
function Ledger.HookTakes()
  if not hooksecurefunc then return end
  for _, name in ipairs(Ledger.TAKES) do
    local f = _G[name]
    if type(f) == "function" and Ledger.hooked[name] ~= f then
      hooksecurefunc(name, function(index) if Ledger.mailOpen then pcall(Ledger.ReadMail, Ledger); pcall(Ledger.Took, index) end end)
      Ledger.hooked[name] = _G[name]
    end
  end
end
-- the mails being taken, oldest first (one the game refuses, with full bags for example, doesn't count)
function Ledger.Took(index)
  if type(index) ~= "number" or not GetInboxInvoiceInfo then return end
  local kind, name, _, bid, _, _, _, _, _, _, count = GetInboxInvoiceInfo(index)
  Ledger.takes = Ledger.takes or {}
  table.insert(Ledger.takes, (kind == "seller" or kind == "buyer") and invoiceKey(kind, name, count, bid) or false)
end
GL:On("MAIL_FAILED", function() Ledger.takes = {} end)
GL:On("READY", function() Ledger.HookTakes() end)
GL:On("MAIL_SHOW", function() Ledger.takes, Ledger.boxTotal = {}, nil; Ledger.session, Ledger.mailOpen, Ledger.tries = {}, true, 0; Ledger.HookTakes() end)
GL:On("MAIL_CLOSED", function()
  Ledger.mailOpen = false
  if Ledger.lastCounts then Ledger:DB().mailCounts = Ledger.lastCounts end
  Ledger.session, Ledger.lastCounts = nil, nil
end)
GL:On("MAIL_INBOX_UPDATE", function() if Ledger.mailOpen then Ledger.RetryMail() else Ledger:ReadMail() end end)

-- ---------------------------------------------------------------- summaries
-- Totals since a time: spent (auction and vendor), earned (sales after the cut), and profit.
function Ledger:Totals(since)
  local spent, earned, n = 0, 0, 0
  for _, e in ipairs(self:DB().entries) do
    if e.t >= since then
      n = n + 1
      if e.kind == "sell" then earned = earned + e.amount else spent = spent + e.amount end
    end
  end
  return { spent = spent, earned = earned, profit = earned - spent, count = n }
end

-- Per item: units bought and sold, and the profit on what has actually sold (at the average buying price).
function Ledger:ByItem()
  local items = {}
  for _, e in ipairs(self:DB().entries) do
    local k = e.name
    local it = items[k] or { name = e.name, id = e.id, bought = 0, cost = 0, sold = 0, earned = 0 }
    items[k] = it
    if e.kind == "sell" then it.sold, it.earned = it.sold + e.qty, it.earned + e.amount
    else it.bought, it.cost = it.bought + e.qty, it.cost + e.amount end
    it.id = it.id or e.id
  end
  local out = {}
  for _, it in pairs(items) do
    it.avgCost = it.bought > 0 and it.cost / it.bought or nil
    -- only sales of units bought through the ledger count, at their average cost
    local matched = math.min(it.sold, it.bought)
    it.realized = it.sold > 0 and it.avgCost and math.floor(it.earned * matched / it.sold - it.avgCost * matched) or nil
    it.holding = math.max(0, it.bought - it.sold)
    out[#out + 1] = it
  end
  table.sort(out, function(a, b) return (a.realized or -1e18) > (b.realized or -1e18) end)
  return out
end

function Ledger:Clear()
  local db = self:DB()
  db.entries = {}
  GL:Fire("LEDGER_CHANGED")
end
