-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gold on its way: auction sales whose money hasn't reached your mailbox yet (the auction house sends it about
-- an hour after the sale), and gold sitting in your mailbox since you last looked. Per character.
local _, GL = ...
local M = { DELAY = 3600, CUT = 0.05 }
GL.MailGold = M

function M:DB()
  GL.db.mailGold = GL.db.mailGold or {}
  local who = GL.CharName()
  local d = GL.db.mailGold[who]
  if not d then d = { pending = {}, box = 0, boxAt = 0 }; GL.db.mailGold[who] = d end
  return d
end

-- A sale: its money (after the cut) arrives about an hour after `at`. id keeps the same sale from counting twice.
function M:Sold(id, amount, name, at)
  local d = self:DB()
  if d.pending[id] then return false end
  d.pending[id] = { amount = math.floor(amount or 0), name = name, at = at or time() }
  GL:Fire("MAIL_GOLD")
  return true
end

-- What's coming and what's waiting. Sales delivered since you last opened the mailbox count as waiting there.
function M:Totals()
  local d, now = self:DB(), time()
  local t = { coming = 0, comingN = 0, unknownN = 0, waiting = d.box or 0, boxKnown = (d.boxAt or 0) > 0, boxAt = d.boxAt }
  for _, p in pairs(d.pending) do
    local due = p.at + self.DELAY
    if due > now then
      t.comingN = t.comingN + 1
      if p.amount > 0 then t.coming = t.coming + p.amount else t.unknownN = t.unknownN + 1 end
      t.nextIn = math.min(t.nextIn or math.huge, due - now)
    elseif due > (d.boxAt or 0) then
      t.waiting = t.waiting + p.amount -- arrived after your last look at the mailbox
    end
  end
  return t
end

-- one line for the home page and tooltips ("" when there's nothing to say)
function M:Line(short)
  local t = self:Totals()
  local parts = {}
  if t.comingN > 0 then
    local mins = t.nextIn and math.max(1, math.ceil(t.nextIn / 60))
    local amount = t.coming > 0 and GL.Money(t.coming, true) or "gold"
    if short then parts[#parts + 1] = amount .. " on its way"
    else
      parts[#parts + 1] = ("%s coming from %d sale%s%s"):format(amount, t.comingN, t.comingN == 1 and "" or "s",
        mins and (" (next in ~%d min)"):format(mins) or "")
    end
  end
  if t.waiting > 0 then parts[#parts + 1] = ("%s %s"):format(GL.Money(t.waiting, true), short and "in mailbox" or "waiting in your mailbox") end
  return table.concat(parts, ", ")
end

-- ---------------------------------------------------------------- reading the mailbox
function M:ReadBox()
  if not (GetInboxNumItems and GetInboxHeaderInfo) then return end
  local d, total = self:DB(), 0
  for i = 1, GetInboxNumItems() or 0 do
    local money = select(5, GetInboxHeaderInfo(i))
    if type(money) == "number" then total = total + money end
  end
  local now = time()
  d.box, d.boxAt = total, now
  -- sales already delivered are in that count now
  for id, p in pairs(d.pending) do if p.at + self.DELAY <= now then d.pending[id] = nil end end
  GL:Fire("MAIL_GOLD")
end
GL:On("MAIL_INBOX_UPDATE", function() M:ReadBox() end)
GL:On("MAIL_SHOW", function() M:ReadBox() end)

-- ---------------------------------------------------------------- noticing sales
-- At the auction house: your sold auctions (their money is still on the way). When a sold one leaves the list,
-- its mail has gone out.
function M:ReadOwned(rows)
  local d, now, here = self:DB(), time(), {}
  for _, a in ipairs(rows or {}) do
    if a.auctionID then here["a" .. a.auctionID] = true end
    if a.sold and a.auctionID then
      local total = (a.unit or 0) * (a.qty or 1)
      self:Sold("a" .. a.auctionID, total * (1 - self.CUT), a.name, now)
    end
  end
  local changed
  for id, p in pairs(d.pending) do
    if id:sub(1, 1) == "a" and not here[id] and p.at + self.DELAY > now then p.at = now - self.DELAY; changed = true end
  end
  if changed then GL:Fire("MAIL_GOLD") end
end

-- Away from the auction house: "A buyer has been found for your auction of X." Its price comes from your
-- auctions as last seen, when known.
local soldPattern
function M:SystemMessage(msg)
  if type(msg) ~= "string" then return end
  if not soldPattern then
    local fmt = ERR_AUCTION_SOLD_S or "A buyer has been found for your auction of %s."
    local escaped = fmt:gsub("([%(%)%.%-%+%*%?%[%]%^%$])", "%%%1")
    soldPattern = "^" .. escaped:gsub("%%s", "(.+)") .. "$"
  end
  local ok, name = pcall(string.match, msg, soldPattern)
  if not ok or not name then return end
  local d = self:DB()
  for _, a in ipairs(GL.Sell and GL.Sell.owned or {}) do
    if not a.sold and a.auctionID and a.name == name and not d.pending["a" .. a.auctionID] then
      a.sold = true
      return self:Sold("a" .. a.auctionID, (a.unit or 0) * (a.qty or 1) * (1 - self.CUT), name, time())
    end
  end
  -- an auction we never saw (posted elsewhere): counted, amount unknown until the mailbox shows it
  self.n = (self.n or 0) + 1
  return self:Sold("m" .. time() .. ":" .. self.n, 0, name, time())
end
GL.Register("CHAT_MSG_SYSTEM")
-- inside instances chat arrives as a secret: skipped (never handed on as it is)
GL:On("CHAT_MSG_SYSTEM", function(msg)
  local plain = GL.QoL and GL.QoL.Plain
  if not plain then return end
  M:SystemMessage(plain(msg))
end)
GL:On("SELL_BAGS", function() if GL.Sell and GL.Sell.owned and GL.ahOpen then M:ReadOwned(GL.Sell.owned) end end)

-- a minute-by-minute nudge so "next in ~N min" counts down on an open page
local ticking
GL:On("READY", function()
  if ticking or not C_Timer.NewTicker then return end
  ticking = C_Timer.NewTicker(60, function()
    local t = M:Totals()
    if t.comingN > 0 then GL:Fire("MAIL_GOLD") end
  end)
end)
