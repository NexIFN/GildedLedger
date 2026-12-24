-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Disenchanting: gear on the auction house that is worth more as enchanting materials than it costs.
local _, GL = ...
local UI = GL.UI
local kit = UI.kit
local C, box, text, icon, button, input, list = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.input, kit.list
local DE = GL.Disenchant

local state = { sort = "profit", desc = true, quality = "All", search = "" }
local QNAME = { [2] = "|cff1eff00Green|r", [3] = "|cff0070ddBlue|r", [4] = "|cffa335eePurple|r" }
local COLS = { -- field, title, x, width, align
  { "name", "Item", 40, 214, "LEFT" }, { "cost", "Price", 256, 84, "RIGHT" },
  { "sellAt", "Disenchants for", 344, 96, "RIGHT" }, { "profit", "Profit", 444, 82, "RIGHT" },
}
local function money(c) return c and GL.Money(c, true) or "|cffb39e7d?|r" end
local function range(o) return o[4] == o[5] and tostring(o[4]) or (o[4] .. "-" .. o[5]) end

local function buildSide(page)
  local d = box(page, 300, 418); d:SetPoint("TOPRIGHT", 0, -62)
  page.side = d
  d.title = text(d, 15, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); d.title:SetPoint("TOPLEFT", 12, -12); d.title:SetWidth(276)
  d.sub = text(d, 11, C.muted); d.sub:SetPoint("TOPLEFT", 12, -32); d.sub:SetWidth(276)
  d.lines = {}
  for i = 1, 3 do
    local y = -50 - (i - 1) * 18
    d.lines[i] = { what = text(d, 11, C.text), worth = text(d, 11, C.text, "RIGHT") }
    d.lines[i].what:SetPoint("TOPLEFT", 12, y); d.lines[i].what:SetWidth(200)
    d.lines[i].worth:SetPoint("TOPRIGHT", -12, y); d.lines[i].worth:SetWidth(76)
  end
  d.total = text(d, 12, C.text); d.total:SetPoint("TOPLEFT", 12, -110); d.total:SetWidth(276)
  d.net = text(d, 12, C.text); d.net:SetPoint("TOPLEFT", 12, -128); d.net:SetWidth(276)
  d.note = text(d, 10, C.muted); d.note:SetPoint("TOPLEFT", 12, -148); d.note:SetWidth(276); d.note:SetWordWrap(true)

  local rule = GL.Art.image(d, "divider", "ARTWORK"); rule:SetPoint("TOPLEFT", 8, -176); rule:SetSize(284, 8)
  local head = text(d, 13, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); head:SetPoint("TOPLEFT", 12, -188); head:SetText("Material prices (cheapest 15% avg)")
  d.mats = list(d, 282, 20, 10, function(r)
    r.icon = icon(r, 14); r.icon:SetPoint("LEFT", 4, 0)
    r.name = text(r, 11, C.text); r.name:SetPoint("LEFT", 24, 0); r.name:SetWidth(170)
    r.price = text(r, 11, C.text, "RIGHT"); r.price:SetPoint("RIGHT", -6, 0); r.price:SetWidth(80)
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetItemByID(self.d)
      local p, low, rough = DE:Price(self.d)
      if p then
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("Value used (cheapest 15%)", GL.Money(p, true), 1, .82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine("Lowest listing", GL.Money(low, true), 1, .82, 0, 1, 1, 1)
        if rough then GameTooltip:AddLine("* Only the lowest listing is known. Scan again for full price levels.", 1, .6, .3, true) end
      end
      GameTooltip:Show()
    end
  end, function(r, id)
    r.d = id
    r.icon:SetTexture(GL.ItemIcon(id))
    r.name:SetText(DE.MATS[id])
    local p, _, rough = DE:Price(id)
    r.price:SetText(p and (GL.Money(p, true) .. (rough and "|cfffab84d*|r" or "")) or "|cffb39e7dnot listed|r")
  end)
  d.mats:SetPoint("TOPLEFT", 9, -208)
end

local function showSide(page)
  local d, row = page.side, state.row
  for _, l in ipairs(d.lines) do l.what:SetText(""); l.worth:SetText("") end
  if not row then
    d.title:SetText("Pick an item"); d.sub:SetText("Click a row to see what it breaks down into.")
    d.total:SetText(""); d.net:SetText(""); d.note:SetText("")
  else
    d.title:SetText(row.name or "")
    d.sub:SetText(("%s, item level %d, %s"):format(QNAME[row.quality] or "", row.ilvl, row.weapon and "weapon" or "armor"))
    for i, o in ipairs(row.outcomes) do
      local l = d.lines[i]
      if l then
        local p = DE:Price(o[1])
        l.what:SetText(("%d%%  %s x %s"):format(math.floor(o[2] * 1000 + 0.5) / 10, range(o), DE.MATS[o[1]] or GL.ItemName(o[1])))
        l.worth:SetText(p and GL.Money(math.floor(p * o[3]), true) or "|cffb39e7dno price|r")
      end
    end
    local lo, hi = DE:Range(row.outcomes)
    d.total:SetText("Average value: " .. money(row.gross) .. (lo and lo ~= hi and ("   (one gives %s to %s)"):format(money(lo), money(hi)) or ""))
    d.net:SetText(("After the %d%% AH cut: %s each"):format(GL.Cut(), money(row.sellAt)))
    d.note:SetText(row.unconfirmed and "|cfffab84dOnly this item's cheapest listing is known. Buy checks live prices.|r"
      or row.partial and "|cfffab84dA rare result has no price yet and counts as nothing.|r"
      or "One disenchant is random; buying several evens it out.")
  end
  d.mats:Set(DE.ORDER, true)
end

function UI.BuildDisenchant(page)
  local scan = button(page, "Scan auctions", 120, 26, function()
    if GL.Scanner.state == "idle" then GL.Scanner:Start(IsShiftKeyDown()) else GL.Scanner:Stop("Stopped.") end
  end)
  scan:SetPoint("TOPLEFT", 0, 0); page.scan = scan
  local search = input(page, 150, "Search items...", function(v) state.search = v; UI:RefreshDisenchant(true) end)
  search:SetPoint("LEFT", scan, "RIGHT", 8, 0)
  page.chips, page.quick = {}, {}
  local prev = search
  for _, q in ipairs({ "All", "Green", "Blue", "Purple" }) do
    local chip = button(page, q, 58, 26, function() state.quality = q; UI:RefreshDisenchant() end)
    chip:SetPoint("LEFT", prev, "RIGHT", prev == search and 10 or 4, 0); page.chips[q], prev = chip, chip
  end
  local function sorter(field)
    if state.sort == field then state.desc = not state.desc else state.sort, state.desc = field, field ~= "name" end
    UI:RefreshDisenchant()
  end
  local price = button(page, "Price: high to low", 130, 26, function() sorter("cost") end)
  price:SetPoint("TOPRIGHT", -138, 0); page.quick.cost = price
  local all = button(page, "Buy all", 80, 26, function() GL.Buy:Queue(page.list.data) end)
  all:SetPoint("TOPRIGHT", -276, 0)
  local mine = button(page, "Disenchant my bags", 150, 22, function() GL.Actions.Disenchant:Show() end)
  mine:SetPoint("TOPRIGHT", 0, -34)
  local profit = button(page, "Profit: high to low", 130, 26, function() sorter("profit") end)
  profit:SetPoint("TOPRIGHT", 0, 0); page.quick.profit = profit

  page.hint = text(page, 11, C.muted); page.hint:SetPoint("TOPLEFT", 0, -38); page.hint:SetWidth(600)
  page.hint:SetText("Gear listed for less than the enchanting materials it breaks down into. Any Enchanting skill can disenchant it.")

  local head = box(page, 596, 22); head:SetPoint("TOPLEFT", 0, -62)
  page.heads = {}
  for _, col in ipairs(COLS) do
    local field, title, x, w, align = unpack(col)
    local h = CreateFrame("Button", nil, head); h:SetSize(w, 20); h:SetPoint("LEFT", x, 0)
    h.fs = text(h, 11, C.muted, align); h.fs:SetAllPoints(); h.title = title
    h:SetScript("OnClick", function() sorter(field) end)
    page.heads[field] = h
  end

  page.list = list(page, 596, 36, 11, function(r)
    r.mark = GL.Art.image(r, "rowhi", "BORDER", 1); r.mark:SetAllPoints(); r.mark:SetBlendMode("ADD")
    r.icon = icon(r, 24); r.icon:SetPoint("LEFT", 9, 0)
    r.cells = {}
    for _, col in ipairs(COLS) do
      local field, _, x, w, align = unpack(col)
      local fs = text(r, 12, C.text, align); fs:SetPoint("LEFT", x, field == "name" and 7 or 0); fs:SetWidth(w)
      r.cells[field] = fs
    end
    r.tag = text(r, 10, C.muted); r.tag:SetPoint("LEFT", 40, -8); r.tag:SetWidth(214)
    r.buy = button(r, "Buy", 44, 22, function() if r.d then GL.Buy:Open(r.d) end end)
    r.buy:SetPoint("RIGHT", -6, 0)
    r:SetScript("OnClick", function(self)
      if IsShiftKeyDown() and self.d.link and ChatEdit_InsertLink then ChatEdit_InsertLink(self.d.link); return end
      state.row = self.d; page.list:Render(); showSide(page)
    end)
    r.tip = function(self)
      if not self.d then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if self.d.link then GameTooltip:SetHyperlink(self.d.link) else GameTooltip:SetItemByID(self.d.itemID) end
      GameTooltip:Show()
    end
  end, function(r, d)
    r.d = d
    r.mark:SetShown(state.row == d)
    r.icon:SetTexture(d.icon or GL.ItemIcon(d.itemID))
    local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.quality]
    r.cells.name:SetText((q and q.hex or "") .. (d.name or "") .. (q and "|r" or ""))
    r.tag:SetText(("Item level %d %s%s%s"):format(d.ilvl, d.weapon and "weapon" or "armor",
      d.units > 1 and ("  |cffeda55fbuy %d|r"):format(d.units) or "",
      d.unconfirmed and "  |cfffab84dprice not confirmed|r" or ""))
    r.cells.cost:SetText(money(d.cost))
    r.cells.sellAt:SetText(money(d.sellAt))
    r.cells.profit:SetText("+" .. money(d.profit))
    r.cells.profit:SetTextColor(unpack(C.green))
  end)
  page.list:SetPoint("TOPLEFT", 0, -86)

  buildSide(page)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", 40, -220); page.empty:SetWidth(516); page.empty:SetWordWrap(true)
  page.foot = text(page, 11, C.muted); page.foot:SetPoint("BOTTOMLEFT", 0, 2); page.foot:SetWidth(600)
end

function UI:RefreshDisenchant(keep)
  local page = self.pages and self.pages.dis
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  for q, b in pairs(page.chips) do b:SetActive(q == state.quality) end
  for field, b in pairs(page.quick) do
    local on = field == state.sort
    b.label:SetText((field == "cost" and "Price" or "Profit") .. ((on and not state.desc) and ": low to high" or ": high to low"))
    b:SetActive(on)
  end
  for field, h in pairs(page.heads) do
    local on = field == state.sort
    h.fs:SetText(h.title .. (on and (state.desc and "  v" or "  ^") or ""))
    h.fs:SetTextColor(unpack(on and C.gold or C.muted))
  end
  page.scan.label:SetText(GL.Scanner.state == "idle" and "Scan auctions" or "Stop scan")
  local rows = DE:Query(state)
  page.list:Set(rows, keep)
  local found
  for _, r in ipairs(rows) do if state.row and r.key == state.row.key then found = r end end
  state.row = found or rows[1]
  page.list:Render(); showSide(page)
  local market, s = GL:Market(), DE.stats
  page.empty:SetShown(#rows == 0)
  page.empty:SetText(market.scanned == 0 and "Open an auction house and press Scan auctions.\nDisenchant deals will appear here."
    or DE.running and "Working out disenchant values..."
    or "No gear is listed below its disenchant value right now.")
  local profit = 0
  for _, r in ipairs(rows) do profit = profit + r.profit end
  page.foot:SetText(market.scanned == 0 and "" or DE.running and "Working out disenchant values..."
    or ("%d deals worth %s  |  %d pieces of gear checked%s%s"):format(#rows, GL.Money(profit, true), s and s.checked or 0,
      s and s.unpriced > 0 and (", %d need material prices"):format(s.unpriced) or "",
      s and s.loading > 0 and (", %d still loading"):format(s.loading) or ""))
end

GL:On("DISENCHANT_READY", function()
  if UI.frame and UI.current == "dis" then UI:RefreshDisenchant(true) end
end)
