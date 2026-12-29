-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Sell page: your bags with the best way to sell each thing, and your auctions.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local C, box, text, icon, button, input, list = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.input, kit.list
local Sell = GL.Sell

local view = { mode = "bags" }
local HOW = { Auction = "|cff73e68cPost on the AH|r", Vendor = "|cffeda55fSell to a vendor|r", Disenchant = "|cffb98cffDisenchant|r",
              Keep = "|cff8cc8ffKeep: your shopping list needs it|r", ["Check price"] = "|cffb39e7dCheck its price|r", ["No value"] = "|cff8a7a62No value|r" }
local function money(c) return c and c > 0 and GL.Money(c, true) or "|cff8a7a62-|r" end
local function split(c)
  c = c or 0
  return math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
end

local function buildSide(page)
  local d = box(page, 330, 418); d:SetPoint("TOPRIGHT", 0, -40)
  page.side = d
  d.icon = icon(d, 32); d.icon:SetPoint("TOPLEFT", 12, -12)
  UI.ItemHover(d, d.icon, function()
    local s = view.mode == "bags" and Sell.sel or view.mode ~= "bags" and view.auction
    if s then return s.id, s.link end
  end, "ANCHOR_LEFT")
  d.name = text(d, 15, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); d.name:SetPoint("TOPLEFT", 52, -12); d.name:SetWidth(268)
  d.sub = text(d, 11, C.muted); d.sub:SetPoint("TOPLEFT", 52, -32); d.sub:SetWidth(268)
  d.rows = {}
  for i, label in ipairs({ "Vendor pays", "Auction (after cut)", "Disenchant (after cut)", "Demand" }) do
    local y = -54 - (i - 1) * 18
    local l = text(d, 11, C.muted); l:SetPoint("TOPLEFT", 12, y); l:SetWidth(170); l:SetText(label)
    d.rows[i] = text(d, 11, C.text, "RIGHT"); d.rows[i]:SetPoint("TOPRIGHT", -12, y); d.rows[i]:SetWidth(150)
  end
  local rule = GL.Art.image(d, "divider", "ARTWORK"); rule:SetPoint("TOPLEFT", 8, -130); rule:SetSize(314, 8)
  d.levels = {}
  for i = 1, 5 do
    local fs = text(d, 11, C.text); fs:SetPoint("TOPLEFT", 12, -146 - (i - 1) * 15); fs:SetWidth(306); d.levels[i] = fs
  end
  local y = -232
  local pl = text(d, 11, C.muted); pl:SetPoint("TOPLEFT", 12, y - 6); pl:SetText("Price each")
  local function coinBox(x, suffix, max)
    local e = input(d, 46, "0", function() Sell.price = UI:ReadPrice(); Sell.armed = nil; UI:RefreshSellSide(true) end, true)
    e:SetPoint("TOPLEFT", x, y); e:SetMaxLetters(max)
    local s = text(d, 11, C.muted); s:SetPoint("LEFT", e, "RIGHT", 3, 0); s:SetText(suffix)
    return e
  end
  d.g, d.s, d.c = coinBox(90, "g", 6), coinBox(158, "s", 2), coinBox(226, "c", 2)
  local ql = text(d, 11, C.muted); ql:SetPoint("TOPLEFT", 12, y - 38); ql:SetText("Quantity")
  d.qty = input(d, 56, "", function(v) Sell.qty = tonumber(v); Sell.armed = nil; UI:RefreshSellSide(true) end, true)
  d.qty:SetPoint("TOPLEFT", 90, y - 32)
  d.durs = {}
  for i, def in ipairs(Sell.DURATIONS) do
    local b = button(d, def[2], 52, 24, function() Sell.duration = def[1]; GL.settings.sellDuration = def[1]; Sell.armed = nil; UI:RefreshSellSide() end)
    b:SetPoint("TOPLEFT", 156 + (i - 1) * 56, y - 32); d.durs[def[1]] = b
  end
  d.deposit = text(d, 11, C.muted); d.deposit:SetPoint("TOPLEFT", 12, y - 66); d.deposit:SetWidth(306)
  d.note = text(d, 11, C.text); d.note:SetPoint("TOPLEFT", 12, y - 84); d.note:SetWidth(306); d.note:SetWordWrap(true)
  d.check = button(d, "Check price", 110, 30, function() Sell:Check() end); d.check:SetPoint("BOTTOMLEFT", 12, 12)
  d.post = button(d, "Post", 184, 30, function() Sell:Post() end); d.post:SetPoint("BOTTOMRIGHT", -12, 12)
  d.cancel = button(d, "Cancel auction", 306, 30, function() if view.auction then Sell:Cancel(view.auction) end end)
  d.cancel:SetPoint("BOTTOMLEFT", 12, 12)
  d.hint = text(d, 13, C.muted, "CENTER"); d.hint:SetPoint("CENTER"); d.hint:SetWidth(290); d.hint:SetWordWrap(true)
end

function UI:ReadPrice()
  local d = self.pages.sell.side
  local g, s, c = tonumber(d.g:GetText()) or 0, tonumber(d.s:GetText()) or 0, tonumber(d.c:GetText()) or 0
  local v = g * 10000 + s * 100 + c
  return v > 0 and v or nil
end

function UI:RefreshSellSide(typing)
  local page = self.pages and self.pages.sell
  if not page then return end
  local d, g = page.side, Sell.sel
  local bags = view.mode == "bags"
  local show = bags and g ~= nil
  for _, w in ipairs({ d.icon, d.name, d.sub, d.deposit, d.note, d.check, d.post, d.qty, d.g, d.s, d.c }) do w:SetShown(show) end
  for _, r in ipairs(d.rows) do r:SetShown(show) end
  for _, b in pairs(d.durs) do b:SetShown(show) end
  d.cancel:SetShown(not bags and view.auction ~= nil)
  d.hint:SetShown(not show and not (not bags and view.auction))
  if not bags then
    local a = view.auction
    d.icon:SetShown(a ~= nil); d.name:SetShown(a ~= nil); d.sub:SetShown(a ~= nil); d.note:SetShown(a ~= nil)
    for _, fs in ipairs(d.levels) do fs:SetText("") end
    if not a then d.hint:SetText("Open the auction house, then pick one of your auctions."); return end
    d.icon:SetTexture(GL.ItemIcon(a.id)); d.name:SetText(a.name)
    d.sub:SetText(("%d listed at %s each"):format(a.qty, a.unit and GL.Money(a.unit, true) or "bid only"))
    d.note:SetText(a.status .. (a.why and ("\n|cffb39e7d" .. a.why .. "|r") or "")
      .. (a.sold and "" or "\n\nCancelling returns the item by mail. The deposit is not refunded."))
    local armed = Sell.cancelArmed == a.auctionID
    d.cancel.label:SetText(armed and "Confirm: cancel this auction" or "Cancel auction"); d.cancel:SetActive(armed)
    d.cancel:SetShown(not a.sold)
    return
  end
  if not g then d.hint:SetText("Pick something from your bags to see the best way to sell it."); for _, fs in ipairs(d.levels) do fs:SetText("") end; return end
  d.icon:SetTexture(g.icon or GL.ItemIcon(g.id))
  local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[g.quality]
  d.name:SetText((q and q.hex or "") .. (g.name or "") .. (q and "|r" or ""))
  d.sub:SetText(("%d in your bags  -  best: %s"):format(g.count, HOW[g.how] or g.how))
  d.rows[1]:SetText(money(g.vendor))
  d.rows[2]:SetText(g.ah and money(g.ah) or "|cffb39e7dnot listed|r")
  d.rows[3]:SetText(g.de and money(g.de) or "|cff8a7a62-|r")
  d.rows[4]:SetText(GL.MarketInfo.RateText(g.stats) or "|cff8a7a62not enough scans yet|r")
  for i, fs in ipairs(d.levels) do
    local l = Sell.levels and Sell.levels[i]
    local mine = l and l[3] and (type(l[3]) == "number" and (l[3] < l[2] and ("  |cff8cc8ff(%d yours)|r"):format(l[3]) or "  |cff8cc8ff(yours)|r") or "  |cff8cc8ff(yours)|r") or ""
    fs:SetText(l and ("%s  x%d%s"):format(GL.Money(l[1], true), l[2], mine) or (i == 1 and
      (Sell.state == "checking" and "Checking live listings..." or "Press Check price for live listings.") or ""))
  end
  if not typing then
    local gg, ss, cc = split(Sell.price)
    d.g:SetText(Sell.price and gg > 0 and tostring(gg) or ""); d.s:SetText(Sell.price and tostring(ss) or ""); d.c:SetText(Sell.price and tostring(cc) or "")
    d.qty:SetText(tostring(Sell:Quantity()))
  end
  d.qty:SetShown(Sell.commodity ~= false)
  for k, b in pairs(d.durs) do b:SetActive(k == Sell.duration) end
  local dep = Sell.price and Sell:Deposit()
  local n = Sell:Quantity()
  d.deposit:SetText(Sell.price and ("You get %s after the cut%s"):format(GL.Money(math.floor(Sell.price * n * (1 - GL.Cut() / 100)), true),
    dep and ("; deposit " .. GL.Money(dep, true)) or "") or "")
  d.note:SetText(Sell.notice or (dep and "The deposit comes back when it sells." or ""))
  local armed = Sell.armed ~= nil
  d.post.label:SetText(Sell.state == "posting" and "Posting..." or armed and ("Confirm: post %d"):format(n)
    or Sell.state == "warned" and "Post anyway" or "Post")
  d.post:SetActive(armed)
  d.check.label:SetText(Sell.state == "checking" and "Checking..." or "Check price")
end

-- a shift-clicked item from your bags: picks it here. false when it isn't in the list (bound, or not yours)
function UI.PickSell(id, link)
  local page = UI.pages and UI.pages.sell
  if not page then return false end
  local best
  for _, g in ipairs(Sell:Bags()) do
    if g.id == id and (not best or link and g.link == link) then best = g end
  end
  if not best then return false end
  view.mode = "bags"
  UI:RefreshSell()
  for i, d in ipairs(page.list.data) do
    if d.key == best.key then
      page.list.offset = math.max(0, i - 6)
      Sell:Select(d); page.list:Render()
      return true
    end
  end
  return false
end
function UI.BuildSell(page)
  page.modes = {}
  for i, def in ipairs({ { "bags", "My bags" }, { "auctions", "My auctions" } }) do
    local b = button(page, def[2], 110, 26, function()
      view.mode = def[1]
      if def[1] == "auctions" and not Sell:QueryOwned() then GL:Print("Open the auction house to see your auctions.") end
      UI:RefreshSell()
    end)
    b:SetPoint("TOPLEFT", (i - 1) * 116, 0); page.modes[def[1]] = b
  end
  page.refresh = button(page, "Refresh", 80, 26, function()
    if view.mode == "auctions" then Sell:QueryOwned() end
    UI:RefreshSell()
  end)
  page.refresh:SetPoint("TOPLEFT", 240, 0)
  page.hint = text(page, 11, C.muted); page.hint:SetPoint("TOPLEFT", 330, -7); page.hint:SetWidth(240)

  local head = box(page, 560, 22); head:SetPoint("TOPLEFT", 0, -40)
  page.h1 = text(head, 11, C.muted); page.h1:SetPoint("LEFT", 40, 0)
  page.h2 = text(head, 11, C.muted, "RIGHT"); page.h2:SetPoint("RIGHT", -16, 0); page.h2:SetWidth(120)

  page.list = list(page, 560, 34, 12, function(r)
    r.mark = GL.Art.image(r, "rowhi", "BORDER", 1); r.mark:SetAllPoints(); r.mark:SetBlendMode("ADD")
    r.icon = icon(r, 22); r.icon:SetPoint("LEFT", 9, 0)
    r.name = text(r, 12, C.text); r.name:SetPoint("LEFT", 40, 7); r.name:SetWidth(330)
    r.tag = text(r, 10, C.muted); r.tag:SetPoint("LEFT", 40, -8); r.tag:SetWidth(380)
    r.value = text(r, 12, C.text, "RIGHT"); r.value:SetPoint("RIGHT", -12, 0); r.value:SetWidth(130)
    r:SetScript("OnClick", function(self)
      if UI.ItemClick(self.d.id, self.d.link) then return end
      if view.mode == "bags" then Sell:Select(self.d) else view.auction = self.d; UI:RefreshSellSide() end
      page.list:Render()
    end)
    r.tip = function(self)
      if not self.d then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if self.d.link then GameTooltip:SetHyperlink(self.d.link) else GameTooltip:SetItemByID(self.d.id) end
      GameTooltip:Show()
    end
  end, function(r, d)
    r.d = d
    if view.mode == "bags" then
      r.mark:SetShown(Sell.sel ~= nil and Sell.sel.key == d.key)
      r.icon:SetTexture(d.icon or GL.ItemIcon(d.id))
      local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.quality]
      r.name:SetText((q and q.hex or "") .. (d.name or "") .. (q and "|r" or "") .. (d.count > 1 and ("  x" .. d.count) or ""))
      r.tag:SetText((HOW[d.how] or d.how) .. (GL.MarketInfo.RateText(d.stats) and ("  -  " .. GL.MarketInfo.RateText(d.stats)) or ""))
      r.value:SetText(money(d.best))
    else
      r.mark:SetShown(view.auction ~= nil and view.auction.auctionID == d.auctionID)
      r.icon:SetTexture(GL.ItemIcon(d.id))
      r.name:SetText(d.name .. (d.qty > 1 and ("  x" .. d.qty) or ""))
      r.tag:SetText(d.status)
      r.value:SetText(d.unit and GL.Money(d.unit, true) or "-")
    end
  end)
  page.list:SetPoint("TOPLEFT", 0, -64)
  buildSide(page)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", 30, -200); page.empty:SetWidth(500); page.empty:SetWordWrap(true)
  page.foot = text(page, 11, C.muted); page.foot:SetPoint("BOTTOMLEFT", 0, 2); page.foot:SetWidth(560)
end

function UI:RefreshSell()
  local page = self.pages and self.pages.sell
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  for k, b in pairs(page.modes) do b:SetActive(k == view.mode) end
  local rows
  if view.mode == "bags" then
    rows = Sell:List()
    page.h1:SetText("In your bags"); page.h2:SetText("Best value")
    page.hint:SetText("Values are for the whole stack, after the 5% cut.")
    local total, ah = 0, 0
    for _, g in ipairs(rows) do total = total + g.best; if g.how == "Auction" then ah = ah + 1 end end
    page.foot:SetText(("%d things you could sell, worth about %s together. %d sell best on the auction house."):format(#rows, GL.Money(total, true), ah))
    if Sell.sel then
      local found
      for _, g in ipairs(rows) do if g.key == Sell.sel.key then found = g end end
      if found then Sell.sel.count, Sell.sel.slots = found.count, found.slots
      elseif Sell.state ~= "posting" then local note = Sell.notice; Sell:Select(nil); Sell.notice = note end
    end
  else
    rows = Sell.owned or {}
    local picked = view.auction
    view.auction = nil
    for _, a in ipairs(rows) do if picked and a.auctionID == picked.auctionID then view.auction = a end end
    page.h1:SetText("Your auctions"); page.h2:SetText("Price each")
    page.hint:SetText("Undercut checks use your latest scan.")
    local under, sold = 0, 0
    for _, a in ipairs(rows) do if a.rank == 2 then under = under + 1 elseif a.sold then sold = sold + 1 end end
    local mail = GL.MailGold and GL.MailGold:Line() or ""
    page.foot:SetText((GL.ahOpen and ("%d auctions: %d undercut, %d sold"):format(#rows, under, sold) or "Open the auction house to load your auctions.")
      .. (mail ~= "" and ("   |cffffd36aMail: " .. mail .. "|r") or ""))
  end
  page.list:Set(rows, true)
  page.empty:SetShown(#rows == 0)
  page.empty:SetText(view.mode == "bags" and "Nothing in your bags can be sold." or
    (GL.ahOpen and "You have no auctions right now." or "Open the auction house to see your auctions."))
  self:RefreshSellSide()
end

GL:On("SELL_CHANGED", function() if UI.current == "sell" and UI.frame and UI.frame:IsShown() then UI:RefreshSellSide(); UI.pages.sell.list:Render() end end)
GL:On("SELL_BAGS", function() if UI.current == "sell" and UI.frame and UI.frame:IsShown() then UI:RefreshSell() end end)
GL:On("BAG_UPDATE_DELAYED", function() if UI.current == "sell" and UI.frame and UI.frame:IsShown() and Sell.state ~= "posting" then UI:RefreshSell() end end)
