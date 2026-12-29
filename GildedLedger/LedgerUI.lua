-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Ledger page: real money in and out, by period and by item.
local _, GL = ...
local UI = GL.UI
-- (a sale's mail names the item without its number)
local ids = {}
local function idOf(name)
  if type(name) ~= "string" or not (GL.Collect and GL.Collect.ItemIdByName) then return end
  if not ids[name] then ids[name] = GL.Collect.ItemIdByName(name) end
  return ids[name]
end
local kit = UI.kit
local C, box, text, icon, button, list = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.list
local Ledger = GL.Ledger

local view = { filter = "all" }
local KIND = { buy = "|cfff2a05fBought|r", vendor = "|cfff2a05fVendor|r", sell = "|cff73e68cSold|r" }
local function signed(v)
  if v == 0 then return GL.Money(0, true) end
  return (v > 0 and "|cff73e68c+|r" or "|cfff26b6b-|r") .. GL.Money(math.abs(v), true)
end

function UI.BuildLedger(page)
  page.cards = {}
  for i, def in ipairs({ { "Today", 86400 }, { "Last 7 days", 7 * 86400 }, { "Last 30 days", 30 * 86400 }, { "All time", nil } }) do
    local c = box(page, 218, 70); c:SetPoint("TOPLEFT", (i - 1) * 230, 0)
    c.title = text(c, 12, C.muted); c.title:SetPoint("TOPLEFT", 12, -10); c.title:SetText(def[1])
    c.profit = text(c, 18, C.text, "LEFT", "Fonts\\MORPHEUS.TTF"); c.profit:SetPoint("TOPLEFT", 12, -28); c.profit:SetWidth(196)
    c.detail = text(c, 10, C.muted); c.detail:SetPoint("TOPLEFT", 12, -52); c.detail:SetWidth(200)
    c.span = def[2]
    page.cards[i] = c
  end
  page.chips = {}
  for i, def in ipairs({ { "all", "All" }, { "buy", "Bought" }, { "sell", "Sold" } }) do
    local b = button(page, def[2], 70, 24, function() view.filter = def[1]; UI:RefreshLedger() end)
    b:SetPoint("TOPLEFT", (i - 1) * 76, -82); page.chips[def[1]] = b
  end
  page.list = list(page, 560, 30, 11, function(r)
    r.icon = icon(r, 20); r.icon:SetPoint("LEFT", 8, 0)
    r.date = text(r, 10, C.muted); r.date:SetPoint("LEFT", 34, 0); r.date:SetWidth(72)
    r.kind = text(r, 11, C.text); r.kind:SetPoint("LEFT", 108, 0); r.kind:SetWidth(54)
    r.name = text(r, 12, C.text); r.name:SetPoint("LEFT", 164, 0); r.name:SetWidth(250)
    r.amount = text(r, 12, C.text, "RIGHT"); r.amount:SetPoint("RIGHT", -12, 0); r.amount:SetWidth(120)
  end, function(r, e)
    r.itemID = e.id or idOf(e.name)
    r.icon:SetTexture(e.id and GL.ItemIcon(e.id) or "Interface\\Icons\\INV_Misc_Coin_01")
    r.date:SetText(date and date("%b %d %H:%M", e.t) or "")
    r.kind:SetText(KIND[e.kind] or e.kind)
    r.name:SetText((e.name or "?") .. (e.qty > 1 and ("  x" .. e.qty) or ""))
    r.amount:SetText(signed(e.kind == "sell" and e.amount or -e.amount))
  end)
  page.list:SetPoint("TOPLEFT", 0, -114)

  local side = box(page, 330, 330); side:SetPoint("TOPRIGHT", 0, -82)
  local t = text(side, 15, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); t:SetPoint("TOPLEFT", 12, -10); t:SetText("Results by item")
  local h = text(side, 10, C.muted); h:SetPoint("TOPLEFT", 12, -30); h:SetWidth(306)
  h:SetText("Profit on what has sold, at your average buying price")
  page.items = list(side, 312, 28, 10, function(r)
    r.name = text(r, 11, C.text); r.name:SetPoint("LEFT", 6, 5); r.name:SetWidth(190)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("LEFT", 6, -7); r.sub:SetWidth(200)
    r.profit = text(r, 12, C.text, "RIGHT"); r.profit:SetPoint("RIGHT", -6, 0); r.profit:SetWidth(100)
  end, function(r, it)
    r.itemID = it.id or idOf(it.name)
    r.name:SetText(it.name or "?")
    r.sub:SetText(("bought %d, sold %d%s"):format(it.bought, it.sold, it.holding > 0 and (", %d left"):format(it.holding) or ""))
    r.profit:SetText(it.realized and signed(it.realized) or "|cff8a7a62not sold yet|r")
  end)
  page.items:SetPoint("TOPLEFT", 9, -46)

  page.clear = button(page, "Clear ledger", 110, 24, function()
    if page.clearArmed and GetTime() >= page.clearArmed then page.clearArmed = nil; Ledger:Clear()
    else page.clearArmed = GetTime() + 0.5; page.clear.label:SetText("Confirm clear"); page.clear:SetActive(true) end
  end)
  page.clear:SetPoint("TOPRIGHT", -0, -420)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", 20, -230); page.empty:SetWidth(520); page.empty:SetWordWrap(true)
  page.empty:SetText("Nothing recorded yet.\nPurchases through Gilded Ledger appear at once; auction sales appear when you open your mailbox.")
  page.foot = text(page, 11, C.muted); page.foot:SetPoint("BOTTOMLEFT", 0, 2); page.foot:SetWidth(560)
  page.foot:SetText("Sales are read from auction house mail. Vendor sales and listing deposits are not counted.")
end

function UI:RefreshLedger()
  local page = self.pages and self.pages.ledger
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  local now = time()
  for _, c in ipairs(page.cards) do
    local s = Ledger:Totals(c.span and (now - c.span) or 0)
    c.profit:SetText(signed(s.profit))
    c.detail:SetText(("spent %s, earned %s"):format(GL.Money(s.spent, true), GL.Money(s.earned, true)))
  end
  for k, b in pairs(page.chips) do b:SetActive(k == view.filter) end
  local rows, entries = {}, Ledger:DB().entries
  for i = #entries, 1, -1 do
    local e = entries[i]
    if view.filter == "all" or (view.filter == "sell") == (e.kind == "sell") then rows[#rows + 1] = e end
  end
  page.list:Set(rows, true)
  page.items:Set(Ledger:ByItem(), true)
  page.empty:SetShown(#entries == 0)
  if not page.clearArmed then page.clear.label:SetText("Clear ledger"); page.clear:SetActive(false) end
end
GL:On("LEDGER_CHANGED", function() if UI.current == "ledger" and UI.frame and UI.frame:IsShown() then UI:RefreshLedger() end end)
