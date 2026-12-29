-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Disenchanting: gear on the auction house that is worth more as enchanting materials than it costs.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local C, box, text, icon, button, input, list = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.input, kit.list
local DE = GL.Disenchant

local state = { sort = "each", desc = true, quality = "All", search = "" }
local QNAME = { [2] = "|cff1eff00Green|r", [3] = "|cff0070ddBlue|r", [4] = "|cffa335eePurple|r" }
local COLS = { -- field, title, x, width, align
  { "name", "Item", 40, 200, "LEFT" }, { "price", "Price", 232, 72, "RIGHT" },
  { "sellAt", "Gives about", 306, 80, "RIGHT" }, { "each", "Profit", 388, 76, "RIGHT" }, { "back", "Return", 466, 50, "RIGHT" },
}
local Q = GL.QuickBuy
local function money(c) return c and GL.Money(c, true) or "|cffb39e7d?|r" end
local function range(o) return o[4] == o[5] and tostring(o[4]) or (o[4] .. "-" .. o[5]) end

local function buildSide(page)
  -- the buy box: always the best deal that's ready
  local b = box(page, 300, 246, "card"); b:SetPoint("TOPRIGHT", 0, -62); page.next = b
  b.icon = icon(b, 36); b.icon:SetPoint("TOPLEFT", 12, -12)
  b.name = text(b, 14, C.text); b.name:SetPoint("TOPLEFT", 58, -13); b.name:SetWidth(232)
  b.sub = text(b, 11, C.muted); b.sub:SetPoint("TOPLEFT", 58, -33); b.sub:SetWidth(232)
  b.gain = text(b, 13, C.green); b.gain:SetPoint("TOPLEFT", 12, -58); b.gain:SetWidth(276)
  b.odds = text(b, 11, C.muted); b.odds:SetPoint("TOPLEFT", 12, -76); b.odds:SetWidth(276)
  b.go = button(b, "", 214, 44, function() Q:Click() end); b.go:SetPoint("TOPLEFT", 12, -96)
  b.go.label:SetWidth(204); b.go.sounds = false
  b.go:EnableMouseWheel(true); b.go:SetScript("OnMouseWheel", function() Q:Click() end)
  b.skip = button(b, "Skip", 58, 44, function() Q:Skip() end); b.skip:SetPoint("TOPLEFT", 230, -96)
  b.note = text(b, 11, C.muted); b.note:SetPoint("TOPLEFT", 12, -146); b.note:SetWidth(276)
  b.done = text(b, 12, C.text); b.done:SetPoint("TOPLEFT", 12, -166); b.done:SetWidth(276)
  b.mats = text(b, 11, C.muted); b.mats:SetPoint("TOPLEFT", 12, -184); b.mats:SetWidth(276); b.mats:SetWordWrap(true)
  b.limitLabel = text(b, 11, C.muted); b.limitLabel:SetPoint("BOTTOMLEFT", 12, 14); b.limitLabel:SetText("Stop after spending")
  b.limit = input(b, 60, "no limit", function(v) GL.settings.deLimit = math.max(0, tonumber(v) or 0); Q.stale = true; UI:RefreshQuick() end, true); b.limit:SetPoint("BOTTOMLEFT", 124, 7)
  local g = text(b, 11, C.muted); g:SetPoint("LEFT", b.limit, "RIGHT", 6, 0); g:SetText("gold")
  local hover = CreateFrame("Frame", nil, b); hover:SetSize(290, 44); hover:SetPoint("TOPLEFT", 8, -8); hover:EnableMouse(true)
  hover:SetScript("OnEnter", function(self)
    local d = b.d
    if not d then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    if d.link then GameTooltip:SetHyperlink(d.link) else GameTooltip:SetItemByID(d.itemID) end
    GameTooltip:Show()
  end)
  hover:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- what the picked one breaks down into, or the prices behind it
  local d = box(page, 300, 220); d:SetPoint("TOPRIGHT", 0, -314)
  page.side = d
  d.title = text(d, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); d.title:SetPoint("TOPLEFT", 12, -12); d.title:SetWidth(180)
  d.swap = button(d, "", 92, 20, function() state.mats = not state.mats; UI:RefreshDisenchant(true) end); d.swap:SetPoint("TOPRIGHT", -8, -8)
  d.sub = text(d, 11, C.muted); d.sub:SetPoint("TOPLEFT", 12, -34); d.sub:SetWidth(276)
  d.lines = {}
  for i = 1, 3 do
    local y = -56 - (i - 1) * 18
    d.lines[i] = { what = text(d, 11, C.text), worth = text(d, 11, C.text, "RIGHT") }
    d.lines[i].what:SetPoint("TOPLEFT", 12, y); d.lines[i].what:SetWidth(200)
    d.lines[i].worth:SetPoint("TOPRIGHT", -12, y); d.lines[i].worth:SetWidth(76)
  end
  d.total = text(d, 12, C.text); d.total:SetPoint("TOPLEFT", 12, -116); d.total:SetWidth(276)
  d.net = text(d, 12, C.text); d.net:SetPoint("TOPLEFT", 12, -134); d.net:SetWidth(276)
  d.odds = text(d, 12, C.text); d.odds:SetPoint("TOPLEFT", 12, -152); d.odds:SetWidth(276)
  d.note = text(d, 10, C.muted); d.note:SetPoint("TOPLEFT", 12, -174); d.note:SetWidth(276); d.note:SetWordWrap(true)
  d.mats = list(d, 282, 20, 9, function(r)
    r.icon = icon(r, 14); r.icon:SetPoint("LEFT", 4, 0)
    r.name = text(r, 11, C.text); r.name:SetPoint("LEFT", 24, 0); r.name:SetWidth(170)
    r.price = text(r, 11, C.text, "RIGHT"); r.price:SetPoint("RIGHT", -6, 0); r.price:SetWidth(80)
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetItemByID(self.d)
      local p, low, rough = DE:Price(self.d)
      if p then
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("Value used", GL.Money(p, true), 1, .82, 0, 1, 1, 1)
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
  d.mats:SetPoint("TOPLEFT", 9, -34)
end
local function percent(p) return ("%d%%"):format(math.floor(p * 100 + 0.5)) end

local function showSide(page)
  local d, row = page.side, state.row
  for _, l in ipairs(d.lines) do l.what:SetText(""); l.worth:SetText("") end
  d.swap.label:SetText(state.mats and "This item" or "Material prices")
  d.mats:SetShown(state.mats == true); d.odds:SetText("")
  if state.mats then
    d.title:SetText("Material prices"); d.sub:SetText(""); d.total:SetText(""); d.net:SetText(""); d.note:SetText("")
    d.mats:Set(DE.ORDER, true)
    return
  end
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
    d.note:SetText(row.unconfirmed and "|cfffab84dFrom the scan's list; its listings are looked up before you can buy.|r"
      or row.asGear and ("|cfffab84dAs gear it usually sells for %s after the cut: better resold. Not in the buy box.|r"):format(GL.Money(row.asGear, true))
      or row.partial and "|cfffab84dA rare result has no price yet and counts as nothing.|r"
      or row.own and ("With your own %d disenchant%s of this kind mixed in."):format(row.own, row.own == 1 and "" or "s")
      or "One disenchant is random; buying several evens it out.")
    d.odds:SetText(("Worth its price or more: %s of the time"):format(percent(DE:Chance(row.outcomes, row.sellAt - row.first))))
  end
end

function UI.BuildDisenchant(page)
  local quick = button(page, "Quick scan", 96, 26, function() if Q.wanted then Q.wanted = nil; UI:RefreshQuick() elseif Q.scan then Q:EndScan("Stopped.") else Q:Scan() end end)
  quick:SetPoint("TOPLEFT", 0, 0); page.quickScan = quick
  quick:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT"); GameTooltip:AddLine("Quick scan", 1, 0.82, 0)
    GameTooltip:AddLine("Asks only for green, blue and purple weapons and armor, cheapest first, and stops where nothing can pay off any more. The materials' prices are looked up first when they're older than half an hour.", 1, 1, 1, true); GameTooltip:Show()
  end)
  quick:HookScript("OnLeave", function() GameTooltip:Hide() end)
  local scan = button(page, "Full scan", 84, 26, function()
    if GL.Scanner.state == "idle" then if Q.scan then Q:EndScan() end GL.Scanner:Start(IsShiftKeyDown()) else GL.Scanner:Stop("Stopped.") end
  end)
  scan:SetPoint("LEFT", quick, "RIGHT", 6, 0); page.scan = scan
  local search = input(page, 140, "Search items...", function(v) state.search = v; UI:RefreshDisenchant(true) end)
  search:SetPoint("LEFT", scan, "RIGHT", 8, 0)
  page.chips, page.margins = {}, {}
  local prev = search
  for _, q in ipairs({ "All", "Green", "Blue", "Purple" }) do
    local chip = button(page, q, 54, 26, function() state.quality = q; Q.quality = DE.QUALITY[q]; Q.stale = true; UI:RefreshDisenchant(); Q:Pump() end)
    chip:SetPoint("LEFT", prev, "RIGHT", prev == search and 10 or 4, 0); page.chips[q], prev = chip, chip
  end
  local function sorter(field)
    if state.sort == field then state.desc = not state.desc else state.sort, state.desc = field, field ~= "name" end
    UI:RefreshDisenchant()
  end
  local mine = button(page, "Disenchant my bags", 150, 26, function() GL.Actions.Disenchant:Show() end)
  mine:SetPoint("TOPRIGHT", 0, 0)
  page.watch = kit.check(page, "Keep looking", "deWatch", function() Q:Beat() end); page.watch:SetWidth(120); page.watch:SetPoint("TOPRIGHT", -170, -4)
  -- how much it has to bring
  local ml = text(page, 11, C.muted); ml:SetPoint("TOPRIGHT", -218, -40); ml:SetWidth(110); ml:SetJustifyH("RIGHT"); ml:SetText("Has to bring")
  for i, p in ipairs({ 0, 10, 25, 50 }) do
    local chip = button(page, p == 0 and "Any" or "+" .. p .. "%", 48, 22, function()
      GL.settings.deMargin = p; DE.known, DE.dirty, DE.itemsOnly = nil, true, false; DE:Refresh(); UI:RefreshDisenchant()
    end)
    chip:SetPoint("TOPRIGHT", -(4 - i) * 52, -34); page.margins[p] = chip
  end

  page.hint = text(page, 11, C.muted); page.hint:SetPoint("TOPLEFT", 0, -38); page.hint:SetWidth(600)
  page.hint:SetText("Gear listed for less than the materials it breaks down into. Any Enchanting skill can disenchant it.")

  local head = box(page, 596, 22); head:SetPoint("TOPLEFT", 0, -62)
  page.heads = {}
  for _, col in ipairs(COLS) do
    local field, title, x, w, align = unpack(col)
    local h = CreateFrame("Button", nil, head); h:SetSize(w, 20); h:SetPoint("LEFT", x, 0)
    h.fs = text(h, 11, C.muted, align); h.fs:SetAllPoints(); h.title = title
    h:SetScript("OnClick", function() sorter(field) end)
    page.heads[field] = h
  end

  page.list = list(page, 596, 36, 12, function(r)
    r.mark = GL.Art.image(r, "rowhi", "BORDER", 1); r.mark:SetAllPoints(); r.mark:SetBlendMode("ADD")
    r.icon = icon(r, 24); r.icon:SetPoint("LEFT", 9, 0)
    r.cells = {}
    for _, col in ipairs(COLS) do
      local field, _, x, w, align = unpack(col)
      local fs = text(r, 12, C.text, align); fs:SetPoint("LEFT", x, field == "name" and 7 or 0); fs:SetWidth(w)
      r.cells[field] = fs
    end
    r.tag = text(r, 10, C.muted); r.tag:SetPoint("LEFT", 40, -8); r.tag:SetWidth(210)
    r.buy = button(r, "Buy", 50, 22, function()
      if not r.d then return end
      if r.d.needsKey then GL.Buy:Open(r.d) else Q:Click(r.d.key) end
    end)
    r.buy:SetPoint("RIGHT", -6, 0)
    r:SetScript("OnClick", function(self)
      if IsShiftKeyDown() and self.d.link then GL.InsertLink(self.d.link); return end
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
    local st, lot = Q:State(d)
    r.tag:SetText(("Level %d %s%s%s"):format(d.ilvl, d.weapon and "weapon" or "armor",
      d.units > 1 and ("  |cffeda55f%d at this price or near|r"):format(d.units) or "",
      Q.skip[d.key] and "  |cff8a7a62skipped|r" or d.asGear and "  |cfffab84dbetter resold|r" or d.close and "  |cffb39e7dunder your limit|r" or st == "ready" and "  |cff73e68cready|r" or st == "silent" and "  |cff8a7a62sold?|r" or st == "dear" and "  |cff8a7a62price went up|r" or ""))
    r.cells.price:SetText(money(d.price))
    r.cells.sellAt:SetText(money(d.sellAt))
    r.cells.each:SetText("+" .. money(d.each))
    r.cells.each:SetTextColor(unpack(d.close and C.muted or C.green))
    r.cells.back:SetText(percent(d.back)); r.cells.back:SetTextColor(unpack(C.muted))
    r.buy.label:SetText(st == "asking" and "..." or st == "ready" and "Buy" or "Check")
    r.buy:SetActive(st == "ready")
  end)
  page.list:SetPoint("TOPLEFT", 0, -86)

  buildSide(page)
  if not (GL.settings.deLimit == 0) then page.next.limit:SetText(tostring(GL.settings.deLimit)) end
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", 40, -220); page.empty:SetWidth(516); page.empty:SetWordWrap(true)
  page.foot = text(page, 11, C.muted); page.foot:SetPoint("BOTTOMLEFT", 0, 2); page.foot:SetWidth(600)
end

function UI:RefreshDisenchant(keep)
  local page = self.pages and self.pages.dis
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  for q, b in pairs(page.chips) do b:SetActive(q == state.quality) end
  for p, b in pairs(page.margins) do b:SetActive(p == (GL.settings.deMargin or 10)) end
  page.watch:Refresh()
  for field, h in pairs(page.heads) do
    local on = field == state.sort
    h.fs:SetText(h.title .. (on and (state.desc and "  v" or "  ^") or ""))
    h.fs:SetTextColor(unpack(on and C.gold or C.muted))
  end
  page.scan.label:SetText(GL.Scanner.state == "idle" and "Full scan" or "Stop")
  local rows = DE:Query(state)
  page.list:Set(rows, keep)
  local found
  for _, r in ipairs(rows) do if state.row and r.key == state.row.key then found = r end end
  state.row = found or rows[1]
  page.list:Render(); showSide(page)
  local market, s = GL:Market(), DE.stats
  page.empty:SetShown(#rows == 0)
  page.empty:SetText(market.scanned == 0 and not market.gearAt and not (Q.wanted or Q.scan) and "Open an auction house and press Quick scan: it looks up what the materials sell for, then goes through the gear."
    or Q.wanted and "Checking what the materials sell for..." or Q.scan and "Looking through the gear..." or DE.running and "Working out disenchant values..."
    or s and s.checked > 0 and ("All %d pieces of gear cost more than the materials they give right now.\nGood ones go fast: tick Keep looking to catch new ones."):format(s.checked)
    or "No gear is listed below its disenchant value right now.")
  local profit, good = 0, 0
  for _, r in ipairs(rows) do if not r.close then profit, good = profit + r.profit, good + 1 end end
  UI:RefreshQuick()
  page.foot:SetText(market.scanned == 0 and not market.gearAt and "" or DE.running and "Working out disenchant values..."
    or ("%d deals worth %s%s  |  %d pieces of gear checked%s%s"):format(good, GL.Money(profit, true),
      #rows > good and (", %d under your limit"):format(#rows - good) or "", s and s.checked or 0,
      s and s.unpriced > 0 and (", %d need material prices"):format(s.unpriced) or "",
      s and s.loading > 0 and (", %d still loading"):format(s.loading) or ""))
end

-- the buy box alone: after every answer and purchase
function UI:RefreshQuick()
  local page = self.pages and self.pages.dis
  local b = page and page.next
  if not b or not page:IsShown() then return end
  page.quickScan.label:SetText(Q.wanted and ("Prices (%d)"):format(Q.matsLeft or 0) or Q.scan and ("Stop (%d)"):format(Q.scan.rows) or "Quick scan")
  local d, r = Q:Next()
  local why = not d and r
  local now = Q.state == "buying" and Q.now
  if now then d, r = now.d, now.r end
  b.d = d
  b.icon:SetShown(d ~= nil)
  local order = Q:Order()
  if d then
    local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.quality]
    b.icon:SetTexture(d.icon or GL.ItemIcon(d.itemID))
    b.name:SetText((q and q.hex or "") .. (d.name or "") .. (q and "|r" or ""))
    b.sub:SetText(("Level %d %s, gives about %s"):format(d.ilvl, d.weapon and "weapon" or "armor", GL.Money(d.sellAt, true)))
    b.gain:SetText(("+%s on average  (%s)"):format(GL.Money(d.sellAt - r.price, true), percent((d.sellAt - r.price) / math.max(1, r.price))))
    b.odds:SetText(("Worth its price or more %s of the time"):format(percent(DE:Chance(d.outcomes, r.price))))
  else
    b.name:SetText(why == "gold" and "Not enough gold" or Q.wanted and "Checking materials..." or Q.scan and "Looking..." or #order > 0 and "Getting listings..." or "Nothing to buy")
    b.sub:SetText(why == "gold" and "or past your limit" or Q.scan and ("%d pieces of gear read"):format(Q.scan.rows) or #order > 0 and "" or "Press Quick scan")
    b.gain:SetText(""); b.odds:SetText("")
  end
  local on = d ~= nil and not now and GL.ahOpen
  b.go.label:SetText(now and "Buying..." or not GL.ahOpen and "Open the auction house" or d and ("Buy for " .. GL.Money(r.price, true):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) or "Buy")
  b.go:SetActive(on and true or false); b.go:SetAlpha((on or now) and 1 or 0.45)
  b.note:SetText(Q.note or d and ("Click, or roll the wheel over it. %d deals in all."):format(#order) or "You can set a key: Key Bindings > AddOns.")
  local s = Q:Session()
  b.done:SetText(s.n > 0 and ("Bought %d for %s: |cff73e68c+%s|r"):format(s.n, GL.Money(s.spent, true), GL.Money(math.max(0, s.worth - s.spent), true)) or "|cff8a7a62Nothing bought yet|r")
  -- the materials to expect, and how long they take to sell
  local m = {}
  for id, n in pairs(s.mats) do if n >= 0.5 then m[#m + 1] = { id, n } end end
  table.sort(m, function(x, y) return x[2] * (DE:Price(x[1]) or 0) > y[2] * (DE:Price(y[1]) or 0) end)
  local parts = {}
  for i = 1, math.min(2, #m) do
    local st = GL.MarketInfo:Stats(tostring(m[i][1]))
    local days = st and (st.perDay or 0) > 0 and m[i][2] / st.perDay
    parts[i] = ("%d %s%s"):format(m[i][2] + 0.5, DE.MATS[m[i][1]] or "?", days and days >= 1 and (" |cfffab84d(%d days of sales)|r"):format(days + 0.5) or "")
  end
  b.mats:SetText(#parts > 0 and ("Expect about " .. table.concat(parts, ", ")) or "")
  page.list:Render()
end
local quickWait
GL:On("QUICK_CHANGED", function()
  if quickWait or not (UI.frame and UI.frame:IsShown() and UI.current == "dis") then return end
  quickWait = true
  -- (once a frame, however many things happened in it)
  C_Timer.After(0, function() quickWait = nil; if UI.current == "dis" then UI:RefreshQuick() end end)
end)
-- a deal came or went: the rows follow, half a second apart at most
local rowsWait
GL:On("DISENCHANT_CHANGED", function()
  if rowsWait or not (UI.frame and UI.frame:IsShown() and UI.current == "dis") then return end
  rowsWait = true
  C_Timer.After(0.5, function() rowsWait = nil; if UI.current == "dis" then UI:RefreshDisenchant(true) end end)
end)

GL:On("DISENCHANT_READY", function()
  if UI.frame and UI.current == "dis" then UI:RefreshDisenchant(true) end
end)
