-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The vendor window (2.65.0): Gilded Ledger's own shop window in place of the game's, with 1x / 5x / any amount.
--   * Every item in one scrolling list with a search box: icon, name, price, stock, how many you have.
--   * Buy 1x, 5x, or type an amount. "x" counts what the vendor sells at once (arrows come 200 at a time: 1x is 200).
--     Big amounts are bought one stack at a time, a moment apart, and stop if you run out of money or room.
--   * Buyback tab, Repair (with the cost) and Sell junk buttons.
--   * The game's window stays open behind it (invisible and out of the way), so selling by right-clicking bags,
--     sell prices in tooltips and other addons keep working. Hold Shift while talking to the vendor, or click
--     "Game window", for the game's own. Off in Tools ("Vendor window").
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local Art = GL.Art
local C, box, text, button, icon, input = kit.C, kit.box, kit.text, kit.button, kit.icon, kit.input
local V = { tab = "buy", offset = 0, queue = {} }
GL.VendorUI = V
GL.defaults.vendorUI = true
V.ROWS, V.ROWH, V.W = 9, 42, 560
V.GAP = 0.25            -- seconds between purchases of a big amount
V.MAX = 999             -- the most "x" one click buys

local function on() return GL.settings and GL.settings.vendorUI ~= false end
local function money(c) return GL.Money(c or 0, true) end
local function shift() return IsShiftKeyDown and IsShiftKeyDown() end
local function quality(link)
  local f = rawget(_G, "GetItemInfo") or (C_Item and C_Item.GetItemInfo)
  if not (f and link) then return nil end
  local ok, _, _, q = pcall(f, link)
  return ok and q or nil
end
local function qualityHex(q)
  local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
  return c and c.hex or "|cffffffff"
end

-- ------------------------------------------------------------------ buying (shared: restock and lists use it too)
-- How Forever counts (2.66.0, from the game's own MerchantFrame): BuyMerchantItem's quantity is single ITEMS, also
-- for things sold several at a time, and one call never buys more than one stack. (2.65.0 passed the number of
-- lots, so "1x" of 200 arrows asked for 1 arrow.) Returns the list of calls, each { index, items }.
function V.Calls(index, lots)
  local info = GL.MerchantInfo(index)
  if not info or lots < 1 then return {} end
  local per = math.max(info.stackCount or 1, 1)
  local most = math.max((GetMerchantItemMaxStack and GetMerchantItemMaxStack(index)) or 20, 1)
  most = math.max(math.floor(most / per) * per, per) -- whole lots only
  local calls, left = {}, lots * per
  while left > 0 do local n = math.min(left, most); calls[#calls + 1] = { index, n }; left = left - n end
  return calls
end
-- (2.101.1) what a slot costs besides gold: { { icon, amount, name, have } ... }: Merchant's Favor, Reals, marks and such
function V.Costs(index)
  local out = {}
  if not (GetMerchantItemCostInfo and GetMerchantItemCostItem) then return out end
  if (GetMerchantItemCostInfo(index) or 0) < 1 then return out end
  for k = 1, rawget(_G, "MAX_ITEM_COST") or 3 do
    local tex, amount, link, name = GetMerchantItemCostItem(index, k)
    if tex and (amount or 0) > 0 then
      local have
      local cur = tonumber(tostring(link or ""):match("currency:(%d+)"))
      if cur and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local ci = C_CurrencyInfo.GetCurrencyInfo(cur)
        have = ci and ci.quantity; name = name or ci and ci.name
      elseif name and GL.Collect and name == GL.Collect.FAVOR then have = GL.Collect.FavorBalance()
      elseif link and not name then
        have = C_Item and C_Item.GetItemCount and C_Item.GetItemCount(link, false, false, true)
        name = tostring(link):match("%[(.-)%]")
      end
      out[#out + 1] = { icon = tex, amount = amount, name = name or "tokens", have = type(have) == "number" and have or nil }
    end
  end
  return out
end
local function costText(costs, lots, plain)
  local t = {}
  for _, c in ipairs(costs) do
    local short = c.have and c.have < c.amount * lots
    t[#t + 1] = plain and ("%d %s"):format(c.amount * lots, c.name) or ("|T%s:12:12|t %s%d|r %s"):format(tostring(c.icon), short and "|cfff26d5c" or "|cffffd36a", c.amount * lots, c.name)
  end
  return table.concat(t, plain and " and " or "  ")
end
V.CostText = costText
-- how many lots can be bought now: money, stock, tokens
function V.Affordable(index, lots)
  local info = GL.MerchantInfo(index)
  if not info then return 0 end
  if (info.numAvailable or -1) >= 0 then lots = math.min(lots, info.numAvailable) end
  if (info.price or 0) > 0 then lots = math.min(lots, math.floor((GetMoney and GetMoney() or 0) / info.price)) end
  if info.hasExtendedCost then
    for _, c in ipairs(V.Costs(index)) do if c.have then lots = math.min(lots, math.floor(c.have / c.amount)) end end
  end
  return math.max(lots, 0)
end
-- buy `lots` of merchant slot `index`, paced; note says why (the ledger shows it)
function V.Buy(index, lots, note)
  lots = math.min(math.floor(tonumber(lots) or 0), V.MAX)
  local info = GL.MerchantInfo(index)
  if not info or lots < 1 then return 0 end
  local can = V.Affordable(index, lots)
  if can < lots then
    GL:Print(can == 0 and ("Can't buy that: %s."):format((info.numAvailable or -1) == 0 and "sold out" or info.hasExtendedCost and "you're short of what it costs" or "not enough money")
      or ("Buying %d (all you can %s)."):format(can, (info.numAvailable or -1) >= 0 and can == info.numAvailable and "- that's the vendor's stock" or "afford"))
    lots = can
  end
  if lots < 1 then return 0 end
  local id = GetMerchantItemID and GetMerchantItemID(index)
  local per = math.max(info.stackCount or 1, 1)
  local calls = V.Calls(index, lots)
  -- for tokens: one at a time and without a number, just as the game's own window does it
  if info.hasExtendedCost then calls = {}; for i = 1, lots do calls[i] = { index } end end
  for _, c in ipairs(calls) do V.queue[#V.queue + 1] = c end
  if GL.Ledger and id then GL.Ledger:Add("vendor", id, nil, lots * per, lots * (info.price or 0), note or "vendor") end
  V.Pump()
  return lots
end
-- one call now, the rest a moment apart (the server turns away a burst)
function V.Pump()
  if V.pumping then return end
  local c = table.remove(V.queue, 1)
  if not c then return end
  if BuyMerchantItem then BuyMerchantItem(c[1], c[2]) end
  if #V.queue == 0 then return end
  V.pumping = true
  local function step()
    V.pumping = false
    if not V.merchant then wipe(V.queue); return end -- (the vendor, not our window: lists buy with it off too)
    V.Pump()
  end
  if V.GAP > 0 and C_Timer and C_Timer.After then C_Timer.After(V.GAP, step) else step() end
end
-- the game says no (bags full, can't carry more): stop the rest
GL.Register("UI_ERROR_MESSAGE")
GL:On("UI_ERROR_MESSAGE", function(_, msg)
  if #V.queue == 0 then return end
  local s = tostring(msg or "")
  local full = (ERR_INV_FULL and s == ERR_INV_FULL) or (ERR_ITEM_MAX_COUNT and s == ERR_ITEM_MAX_COUNT)
    or (ERR_NOT_ENOUGH_MONEY and s == ERR_NOT_ENOUGH_MONEY) or s:lower():find("inventory is full")
  if full then wipe(V.queue); GL:Print("Stopped buying: " .. s) end
end)

-- ------------------------------------------------------------------ the game's window: kept open, out of sight
-- (2.102.1) See-through and off the screen, at its own size. It used to be made tiny, but the game measures its words while
-- it fills its shop: measured that small they came out enormous, which left no prices and a "Merchant" tab across the screen.
-- The game puts its windows back in a row whenever another one opens, so while ours is up it's kept off the screen.
local function away(m)
  if m.IsClampedToScreen and m:IsClampedToScreen() then V.nativeHidden.clamped = true; m:SetClampedToScreen(false) end
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", UIParent, "TOPRIGHT", 2000, 0)
end
local keeper = CreateFrame("Frame"); keeper:Hide()
keeper:SetScript("OnUpdate", function()
  local was = V.nativeHidden
  if not was then keeper:Hide(); return end
  local left = was.frame:GetLeft()
  if left and left * was.frame:GetEffectiveScale() < (UIParent:GetWidth() or 0) * UIParent:GetEffectiveScale() then away(was.frame) end
  if was.frame:GetAlpha() > 0 then was.frame:SetAlpha(0) end
end)
V.keeper = keeper
local function nativeHide()
  local m = rawget(_G, "MerchantFrame")
  if not m or (V.nativeHidden and V.nativeHidden.frame == m) then return end
  V.nativeHidden = { frame = m, alpha = m:GetAlpha() }
  m:SetAlpha(0); away(m); keeper:Show()
end
local function nativeShow()
  local m = rawget(_G, "MerchantFrame")
  local was = V.nativeHidden
  V.nativeHidden = nil; keeper:Hide()
  if not (m and was and was.frame == m) then return end
  -- (never back to "invisible": something else may have been fading it when we came)
  m:SetAlpha((was.alpha or 0) > 0.1 and was.alpha or 1)
  if was.clamped then m:SetClampedToScreen(true) end
end
-- Back on the screen: where our window was, unless you've dragged it to a place of its own.
local function nativePlace(left, top)
  local m = rawget(_G, "MerchantFrame")
  if not m then return end
  if not m:IsShown() and V.merchant and rawget(_G, "ShowUIPanel") then pcall(ShowUIPanel, m) end
  local own = GL.settings.qMoveWindows and GL.db.windows and GL.db.windows.MerchantFrame
  if own and own.left then left, top = own.left, own.top
  elseif left and top and V.frame then -- (our window's own size against the game's)
    local k = (V.frame:GetEffectiveScale() or 1) / math.max(m:GetEffectiveScale() or 1, 0.1)
    left, top = left * k, top * k
  end
  if type(left) ~= "number" or type(top) ~= "number" then left, top = 16, (UIParent:GetHeight() or 768) - 116 end
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end
V.NativeHide, V.NativeShow = nativeHide, nativeShow

-- ------------------------------------------------------------------ what's for sale
function V.Items()
  local out = {}
  local n = GetMerchantNumItems and GetMerchantNumItems() or 0
  local q = (V.search or ""):lower()
  for i = 1, n do
    local info = GL.MerchantInfo(i)
    local name = info and info.name or (GetMerchantItemInfo and GetMerchantItemInfo(i))
    if info and (q == "" or (name or ""):lower():find(q, 1, true)) then
      local id = GetMerchantItemID and GetMerchantItemID(i)
      local link = GetMerchantItemLink and GetMerchantItemLink(i)
      local q2 = quality(link)
      out[#out + 1] = { index = i, id = id, link = link, name = name or "?", texture = info.texture, price = info.price or 0,
        per = math.max(info.stackCount or 1, 1), stock = info.numAvailable or -1, usable = info.isUsable ~= false,
        extended = info.hasExtendedCost, costs = info.hasExtendedCost and V.Costs(i) or nil, quality = q2, have = id and GL.Owned(id) or 0 }
    end
  end
  return out
end
function V.Buyback()
  local out = {}
  local n = GetNumBuybackItems and GetNumBuybackItems() or 0
  for i = 1, n do
    local name, texture, price, qty = GetBuybackItemInfo(i)
    if name then
      local link = GetBuybackItemLink and GetBuybackItemLink(i)
      out[#out + 1] = { index = i, name = name, texture = texture, price = price or 0, per = qty or 1, link = link,
        quality = quality(link), buyback = true }
    end
  end
  return out
end

-- ------------------------------------------------------------------ the window
local function amountOf(r) return math.max(math.floor(tonumber(r.amount:GetText()) or 0), 0) end
local function rowButtons(r)
  r.b1 = button(r, "1x", 34, 24, function() if r.d then V.Click(r.d, 1) end end)
  r.b5 = button(r, "5x", 34, 24, function() if r.d then V.Click(r.d, 5) end end)
  r.amount = input(r, 46, "x", function() V.PaintRow(r) end, true); r.amount:SetHeight(24); r.amount:SetMaxLetters(3)
  r.amount:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if r.d and amountOf(r) > 0 then V.Click(r.d, amountOf(r)) end end)
  r.go = button(r, "Buy", 44, 24, function() if r.d and amountOf(r) > 0 then V.Click(r.d, amountOf(r)) end end)
  r.back = button(r, "Buy back", 90, 24, function() if r.d and BuybackItem then BuybackItem(r.d.index) end end)
  r.go:SetPoint("RIGHT", -8, 0)
  r.amount:SetPoint("RIGHT", r.go, "LEFT", -4, 0)
  r.b5:SetPoint("RIGHT", r.amount, "LEFT", -6, 0)
  r.b1:SetPoint("RIGHT", r.b5, "LEFT", -4, 0)
  r.back:SetPoint("RIGHT", -8, 0)
  for _, b in ipairs({ r.b1, r.b5, r.go }) do
    local old = b:GetScript("OnEnter")
    b:SetScript("OnEnter", function(self)
      if old then old(self) end
      if not r.d then return end
      local lots = self == r.b1 and 1 or self == r.b5 and 5 or amountOf(r)
      if lots < 1 then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(("Buy %d (%s)"):format(lots * r.d.per, r.d.extended and costText(r.d.costs or {}, lots, true) or money(lots * r.d.price)), 1, 1, 1)
      if r.d.per > 1 then GameTooltip:AddLine(("%d x %d at a time"):format(lots, r.d.per), 0.7, 0.62, 0.49) end
      GameTooltip:Show()
    end)
    local oldL = b:GetScript("OnLeave")
    b:SetScript("OnLeave", function(self) if oldL then oldL(self) end; GameTooltip:Hide() end)
  end
end

function V.Click(d, lots)
  if d.buyback then if BuybackItem then BuybackItem(d.index) end; return end
  -- Favor, Reals, marks and such: a second click, like the game's own question before it spends them
  if d.extended then
    local can = V.Affordable(d.index, lots)
    if can < 1 then V.sure = nil; GL:Print(("You can't buy %s now: it costs %s."):format(d.name, costText(d.costs or {}, 1, true))); return end
    lots = math.min(lots, can)
    local sure = V.sure
    if not (sure and sure.index == d.index and sure.id == d.id and sure.lots == lots and GetTime() - sure.at < 6) then
      V.sure = { index = d.index, id = d.id, lots = lots, at = GetTime() }
      GL:Print(("%s%s costs %s%s. Click again to buy."):format(lots > 1 and (lots .. "x ") or "", d.name, costText(d.costs or {}, lots, true), (d.price or 0) > 0 and (" and " .. money(d.price * lots)) or ""))
      V.Refresh(); C_Timer.After(6.1, function() V.Refresh() end)
      return
    end
    V.sure = nil
    V.Buy(d.index, lots)
    V.Refresh(); C_Timer.After(0.6, function() V.Refresh() end)
    return
  end
  -- a very expensive purchase asks for a second click (the game's own limit: 150g)
  local cost = lots * (d.price or 0)
  if cost >= (rawget(_G, "MERCHANT_HIGH_PRICE_COST") or 1500000) then
    local sure = V.sure
    if not (sure and sure.index == d.index and sure.lots == lots and GetTime() - sure.at < 5) then
      V.sure = { index = d.index, lots = lots, at = GetTime() }
      GL:Print(("That's %s. Click again to buy it."):format(money(cost))); return
    end
    V.sure = nil
  end
  V.Buy(d.index, lots)
  C_Timer.After(0.4, function() V.Refresh() end)
end

function V.PaintRow(r)
  local d = r.d
  if not d then r:Hide(); return end
  r:Show()
  r.icon:SetTexture(d.texture or "Interface\\Icons\\INV_Misc_QuestionMark")
  if r.icon.SetDesaturated then r.icon:SetDesaturated(d.usable == false) end
  r.count:SetText(d.per > 1 and tostring(d.per) or "")
  local col = d.usable == false and "|cfff26d5c" or qualityHex(d.quality)
  r.name:SetText(col .. d.name .. "|r")
  local bits = {}
  if d.buyback then bits[#bits + 1] = money(d.price) .. (d.per > 1 and (" for " .. d.per) or "")
  else
    bits[#bits + 1] = d.extended and (costText(d.costs or {}, 1) .. (d.price > 0 and ("  " .. money(d.price)) or "") .. (d.per > 1 and (" for " .. d.per) or "")) or ((d.price > 0 and money(d.price) or "free") .. (d.per > 1 and (" for " .. d.per) or " each"))
    if d.stock >= 0 then bits[#bits + 1] = ("|cffffba47%d left|r"):format(d.stock) end
    if (d.have or 0) > 0 then bits[#bits + 1] = ("you have %d"):format(d.have) end
    if d.usable == false then bits[#bits + 1] = "|cfff26d5ccan't use|r" end
  end
  r.sub:SetText(table.concat(bits, "  ·  "))
  local wallet = GetMoney and GetMoney() or 0
  local buy = not d.buyback
  for _, b in ipairs({ r.b1, r.b5, r.amount, r.go }) do b:SetShown(buy) end
  r.back:SetShown(not buy)
  if buy then
    local sure = V.sure
    local asking = sure and d.extended and sure.index == d.index and sure.id == d.id and GetTime() - sure.at < 6
    if asking then r.sub:SetText("|cffffd36aClick again to spend " .. costText(d.costs or {}, sure.lots, true) .. "|r") end
    local function ok(lots) if d.extended then return d.stock ~= 0 and V.Affordable(d.index, lots) >= lots end; return d.stock ~= 0 and (d.price == 0 or wallet >= d.price * math.min(lots, d.stock >= 0 and d.stock or lots)) end
    local function dim(b, yes) b:SetAlpha(yes and 1 or 0.4) end
    dim(r.b1, ok(1)); dim(r.b5, ok(5)); dim(r.go, amountOf(r) > 0 and ok(amountOf(r)))
  else
    r.back:SetAlpha(wallet >= d.price and 1 or 0.4)
  end
end

local function makeRow(p, i)
  local r = CreateFrame("Button", nil, p); r:SetSize(V.W - 28, V.ROWH - 2)
  r:SetPoint("TOPLEFT", 14, -112 - (i - 1) * V.ROWH)
  r:RegisterForClicks("AnyUp")
  r.bg = Art.image(r, "row", "BACKGROUND"); r.bg:SetAllPoints(); Art.tint(r.bg, i % 2 == 0 and C.rowAlt or C.row)
  r.icon = icon(r, 30); r.icon:SetPoint("LEFT", 7, 0)
  r.count = text(r, 10, C.text, "RIGHT"); r.count:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 1, 1)
  r.name = text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 46, -5); r.name:SetWidth(250)
  r.sub = text(r, 10, C.muted); r.sub:SetPoint("TOPLEFT", 46, -22); r.sub:SetWidth(270)
  rowButtons(r)
  -- the row itself: the item's tooltip; Shift-click links it, right-click buys 1x (as on the game's window)
  r:SetScript("OnEnter", function(self)
    if not self.d then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.d.buyback and GameTooltip.SetBuybackItem then GameTooltip:SetBuybackItem(self.d.index)
    elseif GameTooltip.SetMerchantItem then GameTooltip:SetMerchantItem(self.d.index)
    elseif self.d.link then GameTooltip:SetHyperlink(self.d.link) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self, btn)
    local d = self.d
    if not d then return end
    if shift() and d.link then GL.InsertLink(d.link); return end
    if btn == "RightButton" then V.Click(d, 1) end
  end)
  return r
end

function V.Build()
  if V.frame then return V.frame end
  local p = box(UIParent, V.W, 112 + V.ROWS * V.ROWH + 44, "window")
  p:SetFrameStrata("HIGH"); p:SetClampedToScreen(true); p:SetToplevel(true)
  p:EnableMouse(true); p:SetMovable(true); p:RegisterForDrag("LeftButton")
  p:SetScript("OnDragStart", p.StartMoving)
  p:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    GL.settings.vendorPos = { point, rel, x, y }
  end)
  local pos = GL.settings.vendorPos
  if pos then p:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else p:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -110) end
  p.portrait = icon(p, 30); p.portrait:SetPoint("TOPLEFT", 14, -14); p.portrait:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
  p.title = text(p, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); p.title:SetPoint("TOPLEFT", 54, -13); p.title:SetWidth(300)
  p.sub = text(p, 10, C.muted); p.sub:SetPoint("TOPLEFT", 54, -33); p.sub:SetWidth(300)
  p.close = button(p, "X", 22, 22, function() V.Close() end); p.close:SetPoint("TOPRIGHT", -12, -12)
  p.game = button(p, "Game window", 104, 22, function() V.UseGame() end); p.game:SetPoint("RIGHT", p.close, "LEFT", -6, 0)
  -- tabs, search, repair, junk
  p.tabBuy = button(p, "Buy", 70, 24, function() V.tab = "buy"; V.offset = 0; V.Refresh() end); p.tabBuy:SetPoint("TOPLEFT", 14, -54)
  p.tabBack = button(p, "Buyback", 80, 24, function() V.tab = "back"; V.offset = 0; V.Refresh() end); p.tabBack:SetPoint("LEFT", p.tabBuy, "RIGHT", 4, 0)
  p.search = input(p, 150, "Search", function(t) V.search = t; V.offset = 0; V.Refresh() end); p.search:SetHeight(24)
  p.search:SetPoint("LEFT", p.tabBack, "RIGHT", 10, 0)
  p.repair = button(p, "Repair", 110, 24, function() if RepairAllItems then RepairAllItems(); C_Timer.After(0.4, V.Refresh) end end)
  p.repair:SetPoint("TOPRIGHT", -14, -54)
  p.junk = button(p, "Sell junk", 80, 24, function()
    if GL.QoL and GL.QoL.SellJunk then GL.QoL.SellJunk(function() V.Refresh() end, true) end
  end)
  p.junk:SetPoint("RIGHT", p.repair, "LEFT", -6, 0)
  p.hint = text(p, 10, C.muted); p.hint:SetPoint("TOPLEFT", 16, -88); p.hint:SetWidth(V.W - 32)
  p.rows = {}
  for i = 1, V.ROWS do p.rows[i] = makeRow(p, i) end
  p.empty = text(p, 12, C.muted, "CENTER"); p.empty:SetPoint("TOP", 0, -150); p.empty:SetWidth(V.W - 60)
  p.page = text(p, 10, C.muted); p.page:SetPoint("BOTTOMLEFT", 16, 18)
  p.wallet = text(p, 12, C.gold, "RIGHT"); p.wallet:SetPoint("BOTTOMRIGHT", -16, 16)
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta)
    V.offset = math.max(0, math.min(V.offset - delta * 3, math.max((V.count or 0) - V.ROWS, 0)))
    V.Refresh()
  end)
  p:SetScript("OnHide", function()
    -- closed by its x, Escape on the game's window or walking away: the visit is over
    if V.switching then return end
    wipe(V.queue)
    if V.open and not V.closing then V.closing = true; if CloseMerchant then CloseMerchant() end; V.closing = false end
  end)
  p:Hide()
  V.frame = p
  return p
end

function V.Refresh()
  local p = V.frame
  if not (p and p:IsShown()) then return end
  local npc = UnitName and UnitName("npc")
  p.title:SetText(npc or "Vendor")
  local list = V.tab == "back" and V.Buyback() or V.Items()
  V.count = #list
  V.offset = math.max(0, math.min(V.offset, math.max(#list - V.ROWS, 0)))
  p.sub:SetText(V.tab == "back" and "Things you sold here, to buy back" or (GetMerchantNumItems and (GetMerchantNumItems() .. " for sale") or ""))
  p.tabBuy.label:SetTextColor(unpack(V.tab == "buy" and C.gold or C.muted))
  p.tabBack.label:SetTextColor(unpack(V.tab == "back" and C.gold or C.muted))
  p.search:SetShown(V.tab == "buy")
  p.hint:SetText(V.tab == "buy" and "1x / 5x / type an amount. x = what the vendor sells at once. Right-click a row: 1x. Shift-click: link."
    or "Click Buy back to get it back for what you sold it for.")
  for i, r in ipairs(p.rows) do r.d = list[V.offset + i]; V.PaintRow(r) end
  p.empty:SetText(#list == 0 and (V.tab == "back" and "Nothing to buy back." or (V.search and V.search ~= "" and "Nothing matches." or "Nothing for sale.")) or "")
  p.page:SetText(#list > V.ROWS and ("%d-%d of %d  (scroll)"):format(V.offset + 1, math.min(V.offset + V.ROWS, #list), #list) or "")
  -- your gold, and what you have of anything else this vendor takes
  local purse, seen = {}, {}
  for _, d in ipairs(V.tab == "buy" and list or {}) do
    for _, c in ipairs(d.costs or {}) do
      if c.have and not seen[c.name] and #purse < 2 then seen[c.name] = true; purse[#purse + 1] = ("|T%s:12:12|t %d %s"):format(tostring(c.icon), c.have, c.name) end
    end
  end
  purse[#purse + 1] = money(GetMoney and GetMoney() or 0)
  p.wallet:SetText(table.concat(purse, "    "))
  local cost = CanMerchantRepair and CanMerchantRepair() and GetRepairAllCost and GetRepairAllCost() or 0
  p.repair:SetShown((cost or 0) > 0)
  p.repair.label:SetText("Repair " .. money(cost))
  local junk = GL.QoL and GL.QoL.JunkCount and GL.QoL.JunkCount()
  p.junk:SetShown(GL.QoL and GL.QoL.SellJunk ~= nil and (junk == nil or junk > 0))
end

-- ------------------------------------------------------------------ opening and closing
function V.Open()
  if not on() or shift() then return false end
  local p = V.Build()
  V.open = true; V.offset = 0; V.tab = "buy"; V.search = nil
  p.search:SetText("")
  V.sure = nil
  nativeHide()
  if V.again then V.again:Hide() end
  p:Show(); V.Refresh()
  return true
end
function V.Close()
  if CloseMerchant then CloseMerchant() end
  if V.frame then V.frame:Hide() end
end
-- this visit only: the game's own window
function V.UseGame()
  local left, top
  if V.frame then left, top = V.frame:GetLeft(), V.frame:GetTop() end
  V.switching = true
  if V.frame then V.frame:Hide() end
  V.switching = false
  nativeShow(); nativePlace(left, top)
  -- and a way back
  local m = rawget(_G, "MerchantFrame")
  if not m then return end
  if not V.again then
    V.again = button(UIParent, "Gilded Ledger window", 150, 22, function() if V.merchant then V.Open() end end)
    V.again:SetFrameStrata("HIGH"); V.again:SetClampedToScreen(true)
  end
  V.again:ClearAllPoints(); V.again:SetPoint("BOTTOMLEFT", m, "TOPLEFT", 60, 4); V.again:Show()
end
function V.Closed()
  V.open = false
  wipe(V.queue)
  if V.again then V.again:Hide() end
  nativeShow()
  if V.frame and V.frame:IsShown() then V.closing = true; V.frame:Hide(); V.closing = false end
end

GL.Register("CURRENCY_DISPLAY_UPDATE", "MERCHANT_UPDATE", "PLAYER_MONEY", "BAG_UPDATE_DELAYED", "UPDATE_INVENTORY_DURABILITY")
GL:On("MERCHANT_SHOW", function() V.merchant = true; V.Open() end)
GL:On("MERCHANT_CLOSED", function() V.merchant = false; V.Closed() end)
for _, e in ipairs({ "CURRENCY_DISPLAY_UPDATE", "MERCHANT_UPDATE", "PLAYER_MONEY", "BAG_UPDATE_DELAYED", "UPDATE_INVENTORY_DURABILITY" }) do
  GL:On(e, function() if V.open then V.Refresh() end end)
end
