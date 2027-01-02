-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = {}
GL.UI = UI

local Art = GL.Art
local C = {
  bg = { 0.07, 0.048, 0.034, 1 }, panel = { 0.095, 0.068, 0.05, 1 }, row = { 0.17, 0.12, 0.082, 0.62 },
  rowAlt = { 0.12, 0.085, 0.062, 0.62 }, edge = { 0.36, 0.29, 0.19, 1 },
  gold = { 0.98, 0.8, 0.4, 1 }, goldDim = { 0.62, 0.48, 0.25, 1 }, text = { 0.95, 0.91, 0.8, 1 },
  muted = { 0.7, 0.62, 0.49, 1 }, green = { 0.45, 0.9, 0.52, 1 }, red = { 0.97, 0.43, 0.36, 1 }, amber = { 1, 0.73, 0.28, 1 },
}
local ICONS = {
  Alchemy = "Trade_Alchemy", Blacksmithing = "Trade_BlackSmithing", Enchanting = "Trade_Engraving",
  Engineering = "Trade_Engineering", Leatherworking = "INV_Misc_ArmorKit_17", Tailoring = "Trade_Tailoring",
  Cooking = "INV_Misc_Food_15", ["First Aid"] = "Spell_Holy_SealOfSacrifice",
}
local WIDTH, HEIGHT = 940, 740
-- 2.74.0: a painted banner over the tabs, and each tab's pages in a menu down the left (they were a row of sub-tabs)
local MENU = 200 -- the menu's width
local SIDE = 20 + MENU -- (the spine and the menu; the page area starts just right of them)
local BANNER = 92
local HEAD = 134 -- banner and tabs above the page
Art.palette = C
for k, v in pairs(Art.Derived(C)) do C[k] = v end -- (the card look's shades; Art.Apply keeps them in step with the theme)

-- ---------------------------------------------------------------- widgets
local function box(parent, w, h, style, kind)
  local f = CreateFrame(kind or "Frame", nil, parent)
  f:SetSize(w, h); f.glOwn = true -- (so the click check can tell whose it is)
  f.art = Art.round(f, style or "panel")
  return f
end
local function text(parent, size, color, justify, font)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFont(font or STANDARD_TEXT_FONT, size or 12, "")
  fs:SetTextColor(unpack(color or C.text))
  Art.font(fs, color or C.text)
  fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, 0.95)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end
-- a flat shape; palette colours are applied as a tint so a new theme recolours it
local function tex(parent, color, layer)
  local t = parent:CreateTexture(nil, layer or "ARTWORK")
  local themed = false
  for _, v in pairs(C) do if v == color then themed = true end end
  if themed then t:SetColorTexture(1, 1, 1, 1); Art.tint(t, color) else t:SetColorTexture(unpack(color)) end
  return t
end
-- item and profession icons sit in a bevelled gold setting
local function icon(parent, size)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetSize(size, size); t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local ring = Art.image(parent, "iconframe", "ARTWORK", 2)
  ring:SetPoint("CENTER", t, "CENTER"); ring:SetSize(size * 1.2, size * 1.2)
  t.ring = ring
  return t
end

local function button(parent, label, w, h, onClick)
  local b = box(parent, w, h or 26, "button", "Button")
  b.glow = Art.nine(b, "glow", 0.3, 12, "BORDER")
  b.glow:Blend("ADD"); b.glow:SetShown(false)
  b.label = text(b, 12, C.text, "CENTER"); b.label:SetPoint("CENTER"); b.label:SetText(label)
  b:SetScript("OnEnter", function(self) self.glow:SetShown(true) end)
  b:SetScript("OnLeave", function(self) self.glow:SetShown(false) end)
  b:SetScript("OnClick", onClick)
  b:HookScript("OnClick", function() Art.sound("click") end)
  function b:SetActive(on)
    self.active = on
    self.art:Set(on and "button_on" or "button")
    self.label:SetTextColor(unpack(on and C.ink or C.text)) -- (an open pill is filled with the accent: dark letters on it)
  end
  return b
end

-- A two-way switch: both choices always shown, a gold knob slides onto the one in use. onPick("left" / "right").
-- Click a side to pick it. s.label holds the text of the side in use.
function UI.Switch(parent, w, leftText, rightText, onPick)
  local s = box(parent, w, 26, "field", "Button")
  local half = w / 2
  s.knob = box(s, half - 4, 20, "button_on"); s.knob:SetPoint("LEFT", 2, 0)
  -- the labels sit on a layer that's a child of the knob (so always drawn above it) but spans the whole switch
  local top = CreateFrame("Frame", nil, s.knob); top:SetPoint("TOPLEFT", s, "TOPLEFT"); top:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT")
  s.label = text(top, 1, C.text); s.label:Hide() -- (older callers read the choice here)
  s.sides = {}
  for i, t in ipairs({ leftText, rightText }) do
    local side = i == 1 and "left" or "right"
    local b = CreateFrame("Button", nil, top); b:SetSize(half, 26); b:SetPoint(i == 1 and "LEFT" or "RIGHT", s, i == 1 and "LEFT" or "RIGHT", 0, 0)
    b.text = text(b, 11, C.muted, "CENTER"); b.text:SetPoint("CENTER"); b.text:SetWidth(half - 6); b.text:SetText(t)
    b:SetScript("OnClick", function() Art.sound("click"); onPick(side) end)
    b:SetScript("OnEnter", function() if s.tip then s:tip() end end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    s.sides[side] = b
  end
  s.x = 2
  function s:Set(side)
    self.value = side
    self.label:SetText(side == "left" and leftText or rightText)
    for k, b in pairs(self.sides) do b.text:SetTextColor(unpack(k == side and C.text or C.muted)) end
    local target = side == "left" and 2 or half + 2
    if math.abs(target - self.x) < 0.5 then return end
    if not self:IsVisible() then -- (not on screen yet: straight there)
      self.x = target; self.knob:ClearAllPoints(); self.knob:SetPoint("LEFT", target, 0); return
    end
    -- slide over a few frames
    self:SetScript("OnUpdate", function(me, dt)
      local step = (target - me.x) * math.min(1, dt * 14)
      me.x = math.abs(target - me.x) < 1 and target or me.x + step
      me.knob:ClearAllPoints(); me.knob:SetPoint("LEFT", me.x, 0)
      if me.x == target then me:SetScript("OnUpdate", nil) end
    end)
  end
  function s:SetActive() end -- (older callers)
  return s
end

local function input(parent, w, placeholder, onChange, numeric)
  local e = box(parent, w, 26, "field", "EditBox")
  e:SetAutoFocus(false); e:SetFont(STANDARD_TEXT_FONT, 12, ""); e:SetTextColor(unpack(C.text)); Art.font(e, C.text)
  e:SetTextInsets(8, 8, 0, 0)
  if numeric then e:SetNumeric(true); e:SetMaxLetters(7) end
  e.hint = text(e, 12, C.muted); e.hint:SetPoint("LEFT", 8, 0); e.hint:SetText(placeholder or "")
  -- a shift-clicked item's name goes into these (ItemClick.lua): any search box you're in, and the page's own item search
  local p = placeholder or ""
  if p:find("^Search") or p:find("^Add an item") then
    e.onChange, e.page = onChange, parent
    e.items = p:find("^Search items") or p:find("^Search crafts") or p:find("^Add an item")
    UI.searches = UI.searches or {}; UI.searches[#UI.searches + 1] = e
  end
  e:SetScript("OnTextChanged", function(self, user) self.hint:SetShown(self:GetText() == ""); if user then onChange(self:GetText()) end end)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  e:SetScript("OnEnterPressed", e.ClearFocus)
  return e
end

local function check(parent, label, key, onChange)
  local b = CreateFrame("Button", nil, parent); b:SetSize(190, 18)
  local sq = box(b, 15, 15, "field"); sq:SetPoint("LEFT")
  local fill = tex(sq, C.gold, "OVERLAY"); fill:SetPoint("CENTER"); fill:SetSize(8, 8)
  local fs = text(b, 11, C.muted); fs:SetPoint("LEFT", sq, "RIGHT", 6, 0); fs:SetText(label)
  function b:Refresh() fill:SetShown(GL.settings[key]) end
  b:SetScript("OnClick", function() GL.settings[key] = not GL.settings[key]; b:Refresh(); if onChange then onChange() end end)
  -- the click area ends where the label does: a wide one reached over the next column, so a click on one
  -- setting changed the one beside it. A width given is only the most it may take.
  local setWidth = b.SetWidth
  b.label, b.isCheck = fs, true
  function b:Fit()
    local tw = fs.GetStringWidth and fs:GetStringWidth()
    if type(tw) ~= "number" or tw <= 0 then return nil end
    return math.ceil(15 + 6 + tw + 4)
  end
  function b:SetWidth(w) local fit = self:Fit(); setWidth(self, fit and math.min(w, fit) or w) end
  b:SetWidth(190)
  return b
end

-- A recycled-row list with mouse wheel and a draggable-looking scroll thumb.
local function list(parent, w, rowH, count, build, fill)
  local f = CreateFrame("Frame", nil, parent); f:SetSize(w, rowH * count)
  f.rows, f.data, f.offset = {}, {}, 0
  for i = 1, count do
    local r = CreateFrame("Button", nil, f); r:SetSize(w - 10, rowH - 2); r:SetPoint("TOPLEFT", 0, -(i - 1) * rowH)
    r.bg = Art.image(r, "row", "BACKGROUND"); r.bg:SetAllPoints()
    Art.tint(r.bg, i % 2 == 0 and C.rowAlt or C.row)
    r.hi = Art.image(r, "rowhi", "BORDER"); r.hi:SetAllPoints(); r.hi:SetBlendMode("ADD"); r.hi:Hide()
    build(r)
    r:SetScript("OnEnter", function(self)
      self.hi:Show()
      if self.tip then self:tip() elseif self.itemID then UI.ItemTip(self, self.itemID, self.itemLink) end
    end)
    r:SetScript("OnLeave", function(self) self.hi:Hide(); GameTooltip:Hide() end)
    f.rows[i] = r
  end
  local track = tex(f, { 0, 0, 0, 0.55 }); track:SetPoint("TOPRIGHT"); track:SetSize(6, rowH * count - 2)
  local thumb = tex(f, C.gold, "OVERLAY"); thumb:SetWidth(6)
  function f:Render()
    local n = #self.data
    self.offset = math.max(0, math.min(self.offset, n - count))
    for i, r in ipairs(self.rows) do
      local d = self.data[i + self.offset]
      r:SetShown(d ~= nil)
      if d then fill(r, d) end
    end
    local full = rowH * count - 2
    thumb:SetShown(n > count)
    if n > count then
      local h = math.max(24, full * count / n)
      thumb:SetHeight(h); thumb:ClearAllPoints()
      thumb:SetPoint("TOPRIGHT", 0, -(full - h) * self.offset / (n - count))
    end
  end
  function f:Set(data, keep) self.data = data; if not keep then self.offset = 0 end; self:Render() end
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, d) self.offset = self.offset - d * 3; self:Render() end)
  return f
end

local function itemTip(row, id, link, anchor)
  GameTooltip:SetOwner(row, anchor or "ANCHOR_RIGHT")
  if type(link) == "string" and link:find("item:", 1, true) then GameTooltip:SetHyperlink(link:match("|H(.-)|h") or link)
  else GameTooltip:SetItemByID(id) end
end
-- the item's description, and nothing else to add
function UI.ItemTip(row, id, link, anchor)
  if not id then return end
  itemTip(row, id, link, anchor); GameTooltip:Show()
end
-- shift-click links an item (or searches it on the auction house), ctrl-click tries it on; true when it was one of those
function UI.ItemClick(id, link)
  if not id then return false end
  if IsShiftKeyDown and IsShiftKeyDown() then GL.InsertLink(link or select(2, GL.ItemInfo(id)) or GL.ItemName(id)); return true end
  if IsControlKeyDown and IsControlKeyDown() and DressUpItemLink then DressUpItemLink(link or select(2, GL.ItemInfo(id))); return true end
  return false
end
-- An item's picture (or any region) that shows its description. what(): item id, link. Every other click goes to what's
-- under it: the row, the pop-up.
function UI.ItemHover(parent, region, what, anchor)
  local h = CreateFrame("Button", nil, parent)
  h:SetAllPoints(region)
  if h.SetFrameLevel and parent.GetFrameLevel then h:SetFrameLevel(parent:GetFrameLevel() + 3) end
  h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  h:SetScript("OnEnter", function(self) local id, link = what(); if id then UI.ItemTip(self, id, link, anchor) end end)
  h:SetScript("OnLeave", function() GameTooltip:Hide() end)
  h:SetScript("OnClick", function(_, mouse)
    if UI.ItemClick(what()) then return end
    local click = parent:GetScript("OnClick") or parent:GetScript("OnMouseUp")
    if click then click(parent, mouse) end
  end)
  h.what = what
  return h
end

-- Put the name in Blizzard's search box; the player presses Enter. Nothing is bought automatically.
local function findInAH(name, link)
  if IsShiftKeyDown() and link then GL.InsertLink(link); return end
  local bar = AuctionHouseFrame and AuctionHouseFrame:IsShown() and AuctionHouseFrame.SearchBar
  if bar and bar.SearchBox then
    if UI.SearchAH and UI.SearchAH(name) then return end
    bar.SearchBox:SetText(name); bar.SearchBox:SetFocus()
    GL:Print("Press Enter in the auction house search box to see " .. name .. ".")
  else GL:Print("Open the auction house's Buy tab first.") end
end

UI.kit = { C = C, box = box, text = text, tex = tex, icon = icon, button = button, input = input, list = list, check = check, findInAH = findInAH }

-- ---------------------------------------------------------------- flips tab
local flipState = { sort = "profit", desc = true, kind = "All", search = "" }
local COLS = { -- field, title, x, width, align
  { "name", "Item", 40, 252, "LEFT" }, { "units", "Qty", 296, 34, "RIGHT" }, { "cost", "Buy price (total)", 340, 112, "RIGHT" },
  { "sellAt", "Sell at (each)", 462, 112, "RIGHT" }, { "profit", "Profit", 584, 112, "RIGHT" }, { "roi", "Return", 704, 56, "RIGHT" },
}

local function buildFlips(page)
  local scan = button(page, "Scan auctions", 120, 26, function()
    if GL.Scanner.state == "idle" then GL.Scanner:Start(IsShiftKeyDown()) else GL.Scanner:Stop("Stopped.") end
  end)
  scan:SetPoint("TOPLEFT", 0, 0); page.scan = scan

  local search = input(page, 180, "Search items...", function(v) flipState.search = v; UI:RefreshFlips() end)
  search:SetPoint("LEFT", scan, "RIGHT", 8, 0)
  local chips, prev = {}, search
  for _, kind in ipairs({ "All", "Resale", "Vendor" }) do
    local chip = button(page, kind, 62, 26, function()
      flipState.kind = kind
      for k, c in pairs(chips) do c:SetActive(k == kind) end
      UI:RefreshFlips()
    end)
    chip:SetPoint("LEFT", prev, "RIGHT", prev == search and 12 or 4, 0); chips[kind], prev = chip, chip
  end
  chips.All:SetActive(true)

  local function sorter(field)
    if flipState.sort == field then flipState.desc = not flipState.desc
    else flipState.sort, flipState.desc = field, field ~= "name" end
    UI:RefreshFlips()
  end
  page.quick = {}
  local price = button(page, "Price: high to low", 130, 26, function() sorter("cost") end)
  price:SetPoint("TOPRIGHT", -138, 0); page.quick.cost = price
  local all = button(page, "Buy all", 80, 26, function() GL.Buy:Queue(page.list.data) end)
  all:SetPoint("TOPRIGHT", -276, 0)
  all:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Step through every deal shown, best first (up to 50).", 1, 1, 1, true)
    GameTooltip:AddLine("Each one checks live prices; buy it with two clicks or press Skip.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  all:HookScript("OnLeave", function() GameTooltip:Hide() end)
  local profit = button(page, "Profit: high to low", 130, 26, function() sorter("profit") end)
  profit:SetPoint("TOPRIGHT", 0, 0); page.quick.profit = profit

  local head = box(page, WIDTH - 32, 24); head:SetPoint("TOPLEFT", 0, -34)
  page.heads = {}
  for _, col in ipairs(COLS) do
    local field, title, x, w, align = unpack(col)
    local h = CreateFrame("Button", nil, head); h:SetSize(w, 22); h:SetPoint("LEFT", x, 0)
    h.fs = text(h, 11, C.muted, align); h.fs:SetAllPoints()
    h.title = title
    h:SetScript("OnClick", function() sorter(field) end)
    page.heads[field] = h
  end
  local conf = text(head, 11, C.muted, "RIGHT"); conf:SetPoint("RIGHT", -68, 0); conf:SetText("Sells in")

  page.list = list(page, WIDTH - 32, 34, 12, function(r)
    r.icon = icon(r, 24); r.icon:SetPoint("LEFT", 8, 0)
    r.cells = {}
    for _, col in ipairs(COLS) do
      local field, _, x, w, align = unpack(col)
      local fs = text(r, 12, C.text, align); fs:SetPoint("LEFT", x, field == "name" and 6 or 0); fs:SetWidth(w)
      r.cells[field] = fs
    end
    r.tag = text(r, 10, C.muted); r.tag:SetPoint("LEFT", 40, -8); r.tag:SetWidth(290)
    r.conf = text(r, 11, C.muted, "RIGHT"); r.conf:SetPoint("RIGHT", -58, 0); r.conf:SetWidth(58)
    local function open(self)
      local d = (self.d and self or r).d
      if IsShiftKeyDown() and d.link then GL.InsertLink(d.link) else GL.Buy:Open(d) end
    end
    r.buy = button(r, "Buy", 46, 22, function() open(r) end); r.buy:SetPoint("RIGHT", -5, 0); r.buy.label:SetWidth(44)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, b) if b == "RightButton" then UI.PriceWindow(self.d.itemID) else open(self) end end)
  end, function(r, f)
    GL.Flips.Detail(f)
    r.d = f
    r.icon:SetTexture(f.icon)
    local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[f.quality]
    r.cells.name:SetText((q and q.hex or "") .. f.name .. (q and "|r" or ""))
    r.tag:SetText((f.detail ~= "" and (f.detail .. "  -  ") or "") .. "pay up to " .. GL.Money(f.maxUnit, true) .. " each"
      .. (f.rate and ("  -  " .. f.rate) or "") .. (f.trust and ("  -  price " .. f.trust) or ""))
    r.cells.units:SetText(f.units)
    r.cells.cost:SetText(GL.Money(f.cost, true))
    r.cells.sellAt:SetText(GL.Money(f.sellAt, true))
    r.cells.profit:SetText("+" .. GL.Money(f.profit, true))
    r.cells.roi:SetText(("%d%%"):format(math.min(f.roi * 100, 9999)))
    r.cells.roi:SetTextColor(unpack(C.green))
    r.conf:SetText(GL.Flips.When(f))
    r.conf:SetTextColor(unpack((f.conf == "Sure" or f.conf == "High") and C.green or (f.conf == "Medium" or f.unchecked) and C.amber or C.red))
    r.tip = function(self) itemTip(self, f.itemID, f.link)
      if f.unchecked then GameTooltip:AddLine("Far below its usual price in your earlier scans. Its other listings haven't been checked yet: click to look.", 1, 0.82, 0.4, true) end
      local l, why = GL.Watch.Trust(f.itemID, f.key)
      if l and f.kind == "Resale" then
        local t = {}
        for _, x in ipairs(why) do t[#t + 1] = x[2] end
        GameTooltip:AddLine(("How sure is its price: %s%s|r (%s)"):format(GL.Watch.TRUST_COLOR[l], GL.Watch.TRUST[l], table.concat(t, ", ")), 0.8, 0.75, 0.6, true)
      end
      GameTooltip:AddLine("Click to buy. Shift-click to link. Right-click for its price over time.", 0.93, 0.74, 0.36); GameTooltip:Show() end
  end)
  page.list:SetPoint("TOPLEFT", 0, -60)

  page.empty = text(page, 14, C.muted, "CENTER"); page.empty:SetPoint("TOP", 0, -220); page.empty:SetWidth(600); page.empty:SetWordWrap(true)

  local foot = text(page, 11, C.muted); foot:SetPoint("BOTTOMLEFT", 0, 4); page.foot = foot
  page.full = button(page, "Full scan", 92, 22, function() if GL.FullScan.state == "idle" then GL.FullScan.Start() else GL.FullScan.Stop() end end)
  page.full:SetPoint("BOTTOMRIGHT", 0, 0)
  page.full:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT"); GameTooltip:AddLine("Full scan", 1, 1, 1)
    GameTooltip:AddLine("Every single auction, about a minute. It tells the kinds of gear apart (\"of the Bear\") and, from the second one on, counts what really sells. The game allows one in 15 minutes.", 1, 0.82, 0.4, true)
    GameTooltip:AddLine("Shift-click Scan auctions instead to check every item in detail.", 0.7, 0.7, 0.7, true); GameTooltip:Show()
  end)
  page.full:HookScript("OnLeave", function() GameTooltip:Hide() end)
  page.note = text(page, 11, C.muted, "RIGHT"); page.note:SetPoint("RIGHT", page.full, "LEFT", -8, 0); page.note:SetWidth(230)

  local minLabel = text(page, 11, C.muted); minLabel:SetPoint("BOTTOMLEFT", 300, 6); minLabel:SetText("Min profit (silver)")
  local min = input(page, 56, "0", function(v) GL.settings.minProfit = (tonumber(v) or 0) * 100; GL.Flips:Dirty(); UI:RefreshFlips() end, true)
  min:SetPoint("LEFT", minLabel, "RIGHT", 6, 0); page.min = min
  local cut = button(page, "", 110, 22, function()
    -- the cut follows where you stand (2.43.0): nothing to switch
    GL:Print("The auction cut is 5% at your faction's auction house and 15% at Blackwater (Gadgetzan, Booty Bay, Everlook); Gilded Ledger uses the right one by itself.")
  end)
  cut:SetPoint("LEFT", min, "RIGHT", 10, 0); page.cut = cut
end

-- the full scan's line and button on the Flip Finder
function UI:RefreshFullScan()
  local page = self.pages and self.pages.flips
  if not (page and page.full) then return end
  local FS = GL.FullScan
  local left = math.ceil(FS.Left() / 60)
  page.full.label:SetText(FS.state == "idle" and "Full scan" or "Stop")
  page.note:SetText(FS.state ~= "idle" and FS.text or left > 0 and ("next full scan in %d min"):format(left) or "")
end
GL:On("FULL_SCAN", function() UI:RefreshFullScan() end)

function UI:RefreshFlips(keep)
  local page = self.pages and self.pages.flips
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  local rows = GL.Flips:Query(flipState)
  page.list:Set(rows, keep)
  self:RefreshFullScan()
  if GL.Flips.running and #GL.Flips.cache == 0 then page.foot:SetText("Working...") end
  for field, h in pairs(page.heads) do
    local on = field == flipState.sort
    h.fs:SetText(h.title .. (on and (flipState.desc and "  v" or "  ^") or ""))
    h.fs:SetTextColor(unpack(on and C.gold or C.muted))
  end
  for field, b in pairs(page.quick) do
    local on = field == flipState.sort
    local title = field == "cost" and "Price" or "Profit"
    b.label:SetText(title .. ((on and not flipState.desc) and ": low to high" or ": high to low"))
    b:SetActive(on)
  end
  local market = GL:Market()
  local age = market.scanned > 0 and ("scanned %d min ago"):format((time() - market.scanned) / 60) or "never scanned"
  local more = market.scans and market.scanned > 0 and 4 - market.scans or 0
  page.foot:SetText(("%d deals, %s%s"):format(#rows, age, more > 0 and (".  |cffffd36aResale deals start after %d more scan%s, an hour or more apart.|r"):format(more, more == 1 and "" or "s") or ""))
  page.foot:SetWidth(290); page.foot:SetWordWrap(true)
  page.cut.label:SetText("AH cut: " .. GL.Cut() .. "%" .. (GL.blackwater and " (Blackwater)" or ""))
  page.min:SetText(GL.settings.minProfit > 0 and tostring(math.floor(GL.settings.minProfit / 100)) or "")
  page.scan.label:SetText(GL.Scanner.state == "idle" and "Scan auctions" or "Stop scan")
  page.empty:SetShown(#rows == 0)
  page.empty:SetText(market.scanned == 0 and "Open an auction house and press Scan auctions.\nDeals will appear here as prices are checked."
    or flipState.kind ~= "Vendor" and flipState.search == "" and "No real deals right now.\n\nResale deals need three earlier scans of an item and signs that people buy it, so they show up as you scan more. Two or three scans a day is plenty."
    or "No deals match these filters.")
end

-- ---------------------------------------------------------------- leveling tab
local lvl = { prof = "Alchemy", view = "now", skill = 1, target = 300 }

local function detectSkill(prof)
  if not (GetProfessions and GetProfessionInfo) then return end
  local indices = { GetProfessions() }
  for i = 1, 6 do
    if indices[i] then
      local name, _, level = GetProfessionInfo(indices[i])
      if name == prof then return math.max(level or 1, 1) end
    end
  end
end

local function rankName(skill)
  if skill >= 225 then return "Artisan" elseif skill >= 150 then return "Expert" elseif skill >= 75 then return "Journeyman" end
  return "Apprentice"
end
-- the most this character can reach now (the trainer rank), if the game says
local function skillCap(prof)
  if not (GetProfessions and GetProfessionInfo) then return nil end
  local indices = { GetProfessions() }
  for i = 1, 6 do
    if indices[i] then
      local name, _, _, max = GetProfessionInfo(indices[i])
      if name == prof then return max end
    end
  end
end
-- the recipe behind a route step, for its icon and whether you know it
-- "12" or, when bad luck may need more, "12-15"
function UI.CraftCount(row)
  if (row.safe or 0) > (row.crafts or 0) then return ("%d-%d"):format(row.crafts, row.safe) end
  return tostring(row.crafts or 0)
end

local function recipeFor(prof, name)
  for _, r in ipairs(GL.Profit:Spells()) do if r.prof == prof and r.name == name then return r end end
end

local RW_SOURCE = 400 -- the receipt's recipe line width (set when the page is built)

-- A step whose recipe you don't know yet: where to get it. { kind = trainer / vendor / auction / drop / unknown,
-- where = text, points, item, price }, or nil when you know it (or it isn't in the recipe list)
local function recipeStop(prof, row)
  if not row or row.gap then return nil end
  local r = recipeFor(prof, row.name)
  if not r then return nil end
  local known = GL.Profit:Known()
  if known[r.spell] or (known[prof] and known[prof][r.spell]) then return nil end
  local ok, src = pcall(GL.RecipeFinder.Source, prof, r)
  if not ok or not src then return nil end
  -- the guide's own word for vendor recipes ("Vendor recipe: Magnus Frostwake") when Questie knows no seller
  if src.kind == "unknown" and type(row.source) == "string" and row.source:find("^Vendor recipe") then
    src.kind, src.where = "vendor", (row.source:gsub("^Vendor recipe: ", "Sold by "))
  elseif src.kind == "unknown" and (row.source == nil or row.source == "Trainer" or row.source == "Known" or row.source == "You know it") then
    src.kind = "trainer" -- a trainer recipe (or one every character starts with) the recipe data has no item for
  end
  if src.kind == "trainer" then
    local fee = GL.Planner.Fee and GL.Planner.Fee(prof, r.spell)
    src.where = "Learn it at a trainer" .. (fee and fee[1] and fee[1] > 0 and (" for " .. GL.Money(fee[1], true)) or "")
  end
  return src, r
end
UI.RecipeStop = recipeStop

local function goRecipe(prof, row)
  local src = recipeStop(prof, row)
  if not src then return end
  if src.kind == "trainer" or (src.kind == "unknown" and (row.source == "Trainer" or row.source == nil)) then
    local tier = row.from < 75 and 1 or row.from < 150 and 2 or row.from < 225 and 3 or 4
    GL.Trainers:Route(prof, tier)
    return
  end
  if GL.RecipeFinder.Go(prof, { name = row.name, src = src }) then return end
  if src.item then findInAH(GL.ItemName(src.item)) end
end
UI.GoRecipe = goRecipe

-- what the front view (LevelNow.lua) shares with this page
local LEVEL = { lvl = lvl, recipeFor = recipeFor, recipeStop = recipeStop, goRecipe = goRecipe, skillCap = skillCap }
function UI.LevelView(view) lvl.view = view; lvl.step = nil; if UI.frame then UI:RefreshLevel() end end

local function buildLevel(page)
  local W = WIDTH - 32
  -- (2.105.0) three layers and nothing else: who and where you are with the views beside it, what you do, what you can press.
  -- Everything you set once and forget is behind Options.
  page.title = text(page, 22, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -3)
  page.rank = text(page, 12, C.muted); page.rank:SetPoint("LEFT", page.title, "RIGHT", 28, -2)
  page.skillText = text(page, 13, C.gold); page.skillText:SetPoint("LEFT", page.rank, "RIGHT", 8, 0)
  page.bar = UI.Bar(page, W, 6); page.bar:SetPoint("TOPLEFT", 0, -36)
  page.steps = text(page, 12, C.muted); page.steps:SetPoint("TOPLEFT", 0, -48); page.steps:SetWidth(W - 260)
  page.scanNote = text(page, 11, C.muted, "RIGHT"); page.scanNote:SetPoint("TOPRIGHT", 0, -49); page.scanNote:SetWidth(250)
  -- the options: a small panel under its button
  local op = box(page, 276, 300, "panel"); op:SetPoint("TOPRIGHT", 0, -34); op:SetFrameLevel(page:GetFrameLevel() + 30); op:EnableMouse(true); op:Hide()
  page.options = op
  page.optButton = button(page, "Options", 84, 26, function() op:SetShown(not op:IsShown()); page.optButton:SetActive(op:IsShown()) end)
  page.optButton:SetPoint("TOPRIGHT", 0, -2)
  op:SetScript("OnHide", function() page.optButton:SetActive(false) end)
  page:HookScript("OnHide", function() op:Hide() end)
  local function label(words, y) local l = text(op, 11, C.muted); l:SetPoint("TOPLEFT", 16, y); l:SetText(words); return l end
  label("Route", -14)
  -- the plan's kind: a two-way switch, both choices always in view, a knob sliding onto the one in use
  local function pickMode(m)
    local cur = GL.settings.levelMode == "guide" and "guide" or "cheapest"
    if cur == m then return end
    GL.settings.levelMode = m; lvl.step = nil; UI:RefreshLevel()
  end
  page.mode = UI.Switch(op, 244, "Cheapest now", "Classic guide", function(side) pickMode(side == "left" and "cheapest" or "guide") end)
  page.mode:SetPoint("TOPLEFT", 16, -30)
  page.mode:SetScript("OnClick", function() pickMode(GL.settings.levelMode == "guide" and "cheapest" or "guide") end)
  page.mode.tip = function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Cheapest now", 1, 0.82, 0.3)
    GameTooltip:AddLine("Every skill point priced from today's auction house, vendors and your bags; the recipe that costs least per skill-up wins. Worked out again as prices, your bags and your skill change.", 1, 1, 1, true)
    GameTooltip:AddLine("Classic guide", 1, 0.82, 0.3)
    GameTooltip:AddLine("The fixed, well-known route.", 1, 1, 1, true)
    GameTooltip:Show()
  end
  label("Plan from skill", -70); label("to", -70):SetPoint("TOPLEFT", 176, -70)
  page.from = input(op, 50, "1", function(v) lvl.skill = math.max(1, math.min(tonumber(v) or 1, 299)); lvl.manual = true; lvl.step = nil; UI:RefreshLevel(true) end, true)
  page.from:SetPoint("TOPLEFT", 114, -64)
  page.to = input(op, 50, "300", function(v) lvl.target = math.max(2, math.min(tonumber(v) or 300, 300)); UI:RefreshLevel(true) end, true)
  page.to:SetPoint("TOPLEFT", 200, -64)
  -- recipes left out by right-click: one click brings them all back
  page.unskip = button(op, "", 244, 24, function()
    GL.db.levelSkip = GL.db.levelSkip or {}
    GL.db.levelSkip[lvl.prof] = nil
    GL:Print(("Every %s recipe is back in the plan."):format(lvl.prof))
    UI:RefreshLevel()
  end)
  page.unskip:SetPoint("BOTTOMLEFT", 16, 14)
  page.unskip:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Left out of the plan", 1, 0.82, 0.3)
    for name in pairs(GL.Planner:Skipped(lvl.prof)) do GameTooltip:AddLine(name, 1, 1, 1) end
    GameTooltip:AddLine("Click to use them again.", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  page.unskip:HookScript("OnLeave", function() GameTooltip:Hide() end)
  page.unskip:Hide()

  -- the journey: every step down a line, the trainer ranks as chapter breaks
  local TW = 330
  page.route = list(page, TW, 41, 9, function(r)
    r.line = tex(r, C.goldDim, "BORDER"); r.line:SetPoint("TOP", r, "TOPLEFT", 20, 2); r.line:SetSize(2, 43)
    local function round(file, size, layer) -- a round stop on the line
      local t = r:CreateTexture(nil, layer); t:SetTexture("Interface\\AddOns\\GildedLedger\\Media\\" .. file .. ".png"); t:SetSize(size, size); t:SetPoint("CENTER", r, "LEFT", 20, 0)
      return t
    end
    r.back = round("disc", 16, "ARTWORK"); Art.tint(r.back, C.bg)
    r.node = round("disc_ring", 16, "OVERLAY"); Art.tint(r.node, C.goldDim)
    r.dot = round("disc", 8, "OVERLAY")
    r.name = text(r, 13); r.name:SetPoint("TOPLEFT", 40, -5); r.name:SetWidth(TW - 136)
    r.range = text(r, 11, C.muted); r.range:SetPoint("BOTTOMLEFT", 40, 5); r.range:SetWidth(TW - 60)
    r.cost = text(r, 12, C.muted, "RIGHT"); r.cost:SetPoint("TOPRIGHT", -16, -5); r.cost:SetWidth(84) -- (level with the name: the line under it is free for notes)
    r.chapter = text(r, 13, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); r.chapter:SetPoint("LEFT", 40, 0); r.chapter:SetWidth(TW - 50)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, button)
      local d = self.d
      if not (d and d.i) then return end
      if button == "RightButton" then
        if d.row and not d.row.gap then
          GL.Planner:SetSkipped(lvl.prof, d.row.name, true)
          GL:Print(("Leaving %s out of the %s plan. Options brings it back."):format(d.row.name, lvl.prof))
          lvl.step = nil; UI:RefreshLevel()
        end
        return
      end
      lvl.step = d.i; UI:RefreshLevel(true)
    end)
  end, function(r, d)
    r.d = d
    local chapter = d.kind == "rank"
    r.chapter:SetShown(chapter)
    for _, w in ipairs({ r.node, r.back, r.dot, r.range, r.name, r.cost }) do w:SetShown(not chapter) end
    if chapter then
      local info = GL.Planner.RankInfo and GL.Planner.RankInfo(lvl.prof, d.name)
      local how = info and (info.item and (",  book: " .. (GL.ItemName(info.item) or "a book")) or info.quest and ",  from a quest"
        or (info.copper or 0) > 0 and (",  " .. GL.Money(info.copper, true)) or "") or ""
      r.chapter:SetText(("%s at %d|cffb39e7d%s%s|r"):format(d.name, d.at, how, info and (info.level or 0) > 0 and (", level " .. info.level) or ""))
      r.tip = nil; r.hi:Hide()
      return
    end
    local row = d.row
    local words = { ("Skill %d - %d"):format(row.from, row.to) }
    if row.gap then r.name:SetText("|cfffab84dNo recipe known yet|r")
    else
      local tool, has = GL.Planner.Tool(row.spell or (row.recipe and row.recipe.spell))
      r.name:SetText(("%s  |cffb39e7dx%s|r"):format(row.name, UI.CraftCount(row)))
      if d.learn then words[#words + 1] = "|cfffab84d" .. (d.learn.kind == "trainer" and "learn it first" or "get the recipe first") .. "|r" end
      if tool and not has then words[#words + 1] = ("|cfffab84dneeds %s|r"):format(tool) end
    end
    r.range:SetText(table.concat(words, ",  "))
    r.cost:SetText(row.rank == 2 and "|cffb39e7d?|r" or row.cost < 0 and ("|cff73e68c+" .. GL.Money(-row.cost, true) .. "|r") or GL.Money(row.cost, true))
    r.dot:SetShown(d.done or d.now)
    Art.tint(r.dot, d.now and C.gold or C.goldDim)
    r.name:SetTextColor(unpack(d.selected and C.gold or d.done and C.muted or C.text))
    r.hi:SetShown(d.selected)
    r.tip = not row.gap and function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      local rec = recipeFor(lvl.prof, row.name)
      if rec and rec.item then GameTooltip:SetItemByID(rec.item); GameTooltip:AddLine(" ") end
      GameTooltip:AddLine(row.name, 1, 0.82, 0.3)
      if (row.safe or 0) > row.crafts then
        GameTooltip:AddLine(("About %d crafts; %d covers bad luck 9 times in 10."):format(row.crafts, row.safe), 1, 1, 1, true)
      end
      local tool, has = GL.Planner.Tool(row.spell or (row.recipe and row.recipe.spell))
      if d.learn then GameTooltip:AddLine(d.learn.where or "You don't know this recipe yet.", 1, 0.72, 0.3, true) end
      if tool then GameTooltip:AddLine(("Needs %s%s"):format(tool, has and " (you have one)" or ""), has and 0.45 or 1, has and 0.9 or 0.6, has and 0.55 or 0.3) end
      GameTooltip:AddLine("Right-click: leave this recipe out", 0.7, 0.7, 0.7)
      GameTooltip:Show()
    end or nil
  end)
  page.route:SetPoint("TOPLEFT", 0, -72)

  -- the receipt for one step
  local RW = W - TW - 12
  local rc = box(page, RW, 374, "card"); rc:SetPoint("TOPLEFT", TW + 12, -72)
  page.receipt = rc
  page.stepIcon = icon(rc, 40); page.stepIcon:SetPoint("TOPLEFT", 16, -16)
  UI.ItemHover(rc, page.stepIcon, function()
    local r = page.current and recipeFor(lvl.prof, page.current.name)
    return r and r.item
  end)
  page.stepTitle = text(rc, 20, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.stepTitle:SetPoint("TOPLEFT", 66, -14); page.stepTitle:SetWidth(RW - 160)
  page.stepSub = text(rc, 12, C.muted); page.stepSub:SetPoint("TOPLEFT", 66, -40); page.stepSub:SetWidth(RW - 210)
  page.prev = button(rc, "<", 30, 24, function() lvl.step = math.max(1, (lvl.step or lvl.auto or 1) - 1); UI:RefreshLevel(true) end)
  page.prev:SetPoint("TOPRIGHT", -50, -14)
  page.next = button(rc, ">", 30, 24, function() lvl.step = (lvl.step or lvl.auto or 1) + 1; UI:RefreshLevel(true) end)
  page.next:SetPoint("TOPRIGHT", -14, -14)
  page.now = button(rc, "Back to my step", 118, 22, function() lvl.step = nil; UI:RefreshLevel(true) end)
  page.now:SetPoint("TOPRIGHT", -14, -42)
  page.source = text(rc, 12, C.text); page.source:SetPoint("TOPLEFT", 16, -70); page.source:SetWidth(RW - 32)
  page.facts = text(rc, 11, C.muted); page.facts:SetPoint("TOPLEFT", 16, -87); page.facts:SetWidth(RW - 32)
  RW_SOURCE = RW - 32
  -- the materials, ruled
  local hy = -114
  local heads = { { "Material", 16, 230, "LEFT" }, { "Need", 250, 60, "RIGHT" }, { "Have", 316, 60, "RIGHT" }, { "Cost", RW - 136, 120, "RIGHT" } }
  for _, h in ipairs(heads) do
    local fs = text(rc, 11, C.muted, h[4]); fs:SetPoint("TOPLEFT", h[2], hy); fs:SetWidth(h[3]); fs:SetText(h[1])
  end
  local hr = tex(rc, C.goldDim, "ARTWORK"); hr:SetPoint("TOPLEFT", 16, hy - 17); hr:SetSize(RW - 32, 1); hr:SetAlpha(0.45)
  page.needs = {}
  for i = 1, 5 do
    local y = hy - 24 - (i - 1) * 26
    local w = {}
    w.icon = icon(rc, 18); w.icon:SetPoint("TOPLEFT", 16, y)
    w.name = text(rc, 12); w.name:SetPoint("TOPLEFT", 42, y - 2); w.name:SetWidth(200)
    w.need = text(rc, 12, C.text, "RIGHT"); w.need:SetPoint("TOPLEFT", 250, y - 2); w.need:SetWidth(60)
    w.have = text(rc, 12, C.text, "RIGHT"); w.have:SetPoint("TOPLEFT", 316, y - 2); w.have:SetWidth(60)
    w.cost = text(rc, 12, C.text, "RIGHT"); w.cost:SetPoint("TOPLEFT", RW - 136, y - 2); w.cost:SetWidth(120)
    page.needs[i] = w
  end
  page.total = UI.LedgerLine(rc, 16, -276, RW - 32, "This step")
  page.rest = UI.LedgerLine(rc, 16, -297, RW - 32, "From here to your target")
  page.warn = text(rc, 10, C.muted); page.warn:SetPoint("TOPLEFT", 16, -317); page.warn:SetWidth(RW - 32)
  -- a stamped note when your trainer rank will stop you on the way
  local stamp = box(rc, RW - 180, 40, "field"); stamp:SetPoint("BOTTOMLEFT", 14, 8)
  page.stamp = stamp
  page.stampText = text(stamp, 11, C.red); page.stampText:SetPoint("LEFT", 10, 0); page.stampText:SetWidth(RW - 330); page.stampText:SetWordWrap(true)
  page.stampGo = button(stamp, "Route to trainer", 124, 24, function()
    GL.Trainers:Route(lvl.prof, GL.Trainers.NextTier(skillCap(lvl.prof)) or 4)
  end)
  page.stampGo:SetPoint("RIGHT", -8, 0)
  function page.AddStep()
    local row = page.current
    local r = row and recipeFor(lvl.prof, row.name)
    if r then GL.Lists:Add(r.spell, row.buy or row.crafts); GL.ShopWindow.Open(r.spell); GL:Print(("Added %d x %s to the shopping list."):format(row.buy or row.crafts, row.name))
    else GL:Print("That recipe isn't in the recipe list yet; open your profession window once.") end
  end
  page.addStep = button(rc, "Shop for this", 120, 26, page.AddStep)
  page.addStep:SetPoint("BOTTOMRIGHT", -14, 14)
  page.getRecipe = button(rc, "Get recipe", 136, 22, function() if page.current then goRecipe(lvl.prof, page.current) end end)
  page.getRecipe:SetPoint("TOPRIGHT", -14, -66); page.getRecipe:Hide()
  -- each material: hover for where it comes from, click for the arrow to the nearest vendor or farming spot
  for _, w in ipairs(page.needs) do
    local hit = CreateFrame("Button", nil, rc)
    hit:SetPoint("TOPLEFT", w.icon, "TOPLEFT", -2, 2); hit:SetSize(RW - 32, 22)
    hit:SetScript("OnEnter", function(self)
      if not self.id then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.id) else GameTooltip:AddLine(GL.ItemName(self.id)) end
      local node, prof = GL.Reagents.Gatherable(self.id)
      if node then GameTooltip:AddLine(("You can gather it: %s (%s)"):format(node, prof), 0.45, 0.9, 0.55, true) end
      local _, what = GL.Reagents.FarmPoints(self.id)
      if GL.Reagents.NearestVendor(self.id) or what then GameTooltip:AddLine("Click: arrow to the nearest place to get it", 0.6, 0.6, 0.6) end
      GameTooltip:Show()
    end)
    hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hit:SetScript("OnClick", function(self) if self.id then GL.Reagents.Go(self.id) end end)
    w.hit = hit
  end
  page.choice = page.warn -- (older callers)
  page.known = page.source

  -- the views, top right; what you can press, along the bottom
  page.tabs = {}
  local route = button(page, "All steps", 84, 26, function() lvl.view = "route"; UI:RefreshLevel() end)
  route:SetPoint("TOPRIGHT", -346, -2); page.tabs.route = route; page.tabs.step = route
  page.tabs.now = button(page, "This step", 84, 26, function() lvl.view = "now"; lvl.step = nil; UI:RefreshLevel() end)
  page.tabs.now:SetPoint("RIGHT", route, "LEFT", -6, 0)
  local shop = button(page, "Shopping list", 110, 26, function() lvl.view = "shop"; UI:RefreshLevel() end)
  shop:SetPoint("LEFT", route, "RIGHT", 6, 0); page.tabs.shop = shop
  local rec = button(page, "Missing recipes", 126, 26, function() lvl.view = "recipes"; UI:RefreshLevel() end)
  rec:SetPoint("LEFT", shop, "RIGHT", 6, 0); page.tabs.recipes = rec
  page.trainer = button(page, "Find a trainer", 116, 26, function() UI:FindTrainer(lvl.prof) end)
  page.trainer:SetPoint("TOPLEFT", 0, -456)
  function page.Update() if GL.Scanner.state == "idle" then GL.Scanner:StartMaterials(lvl.prof) else GL.Scanner:Stop("Stopped.") end end
  page.update = button(page, "Update prices", 118, 26, page.Update)
  page.update:SetPoint("TOPRIGHT", -190, -456)
  page.update:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Check the auction house for " .. lvl.prof .. " materials only.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  page.update:HookScript("OnLeave", function() GameTooltip:Hide() end)
  -- the shopping list to Auctionator or as a TSM search
  page.export = button(page, "Export", 112, 26, function()
    local plan, items = page.plan, {}
    for _, e in ipairs(plan and plan.shop or {}) do if e.how == "Auction" then items[#items + 1] = { id = e.id, n = e.n } end end
    GL.Export.Send(items, "Gilded Ledger " .. lvl.prof)
  end)
  page.export:SetPoint("TOPRIGHT", -312, -456)
  page.export:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(GL.Export.Target() == "auctionator" and "Make an Auctionator shopping list of what to buy at the auction house."
      or "A search to paste into TSM's Browse tab, for what to buy at the auction house.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  page.export:HookScript("OnLeave", function() GameTooltip:Hide() end)
  page.toList = button(page, "Shop for the whole guide", 182, 26, function() UI:RouteToList() end)
  page.toList:SetPoint("TOPRIGHT", 0, -456)
  local function again() UI:RefreshLevel() end
  page.checks = {
    check(op, "Use bags and bank", "useOwned", again),
    check(op, "Craft parts if cheaper", "craftParts", again),
    check(op, "I can smelt", "smelt", again),
    check(op, "Vendor what I make", "levelSellBack", again),
  }
  for i, c in ipairs(page.checks) do c:SetWidth(244); c:SetPoint("TOPLEFT", 16, -104 - (i - 1) * 28) end

  page.shop = list(page, W, 28, 13, function(r)
    r.icon = icon(r, 20); r.icon:SetPoint("LEFT", 8, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 36, 0); r.name:SetWidth(300)
    r.qty = text(r, 12, C.gold, "RIGHT"); r.qty:SetPoint("LEFT", 344, 0); r.qty:SetWidth(60)
    r.how = text(r, 11, C.muted); r.how:SetPoint("LEFT", 424, 0); r.how:SetWidth(150)
    r.cost = text(r, 12, C.text, "RIGHT"); r.cost:SetPoint("RIGHT", -10, 0); r.cost:SetWidth(150)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, mouse)
      if UI.ItemClick(self.d.id) then return end
      -- right-click: the arrow to where it's sold, gathered or dropped
      if mouse == "RightButton" then GL.Reagents.Go(self.d.id); return end
      -- vendor goods: the arrow to the nearest vendor that sells it; the rest: find it on the auction house
      if (self.d.how or ""):find("[Vv]endor") and GL.Reagents.NearestVendor(self.d.id) then GL.Reagents.GoVendor(self.d.id); return end
      findInAH(GL.ItemName(self.d.id), select(2, GL.ItemInfo(self.d.id)))
    end)
  end, function(r, d)
    r.d = d
    r.icon:SetTexture(GL.ItemIcon(d.id))
    r.name:SetText(d.name); r.qty:SetText(d.n)
    local how = d.how
    if d.short then how = how .. " (" .. d.short .. " short)" elseif d.est then how = how .. " (estimate)" end
    if d.how ~= "In bags" and d.how ~= "Craft" and d.how ~= "Convert" and GL.Reagents.Gatherable(d.id) then how = how .. ", or gather" end
    r.how:SetText(how)
    r.how:SetTextColor(unpack((d.short or d.how == "No price") and C.amber or C.muted))
    r.cost:SetText(d.cost and GL.Money(d.cost, true) or "-")
    r.tip = function(self)
      itemTip(self, d.id)
      if (d.how or ""):find("[Vv]endor") and GL.Reagents.NearestVendor(d.id) then GameTooltip:AddLine("Click: arrow to the nearest vendor", 0.7, 0.7, 0.7) end
      local node, prof = GL.Reagents.Gatherable(d.id)
      if node then GameTooltip:AddLine(("You can gather it: %s (%s)"):format(node, prof), 0.45, 0.9, 0.55, true) end
      local _, what = GL.Reagents.FarmPoints(d.id)
      if what then GameTooltip:AddLine(("Farm: %s"):format(what), 0.8, 0.8, 0.8, true) end
      GameTooltip:AddLine("Right-click: arrow to the nearest place to get it", 0.7, 0.7, 0.7)
      GameTooltip:Show()
    end
  end)
  page.shop:SetPoint("TOPLEFT", 0, -72)
  UI.BuildGather(page, W)
  UI.BuildRecipes(page, W)
  UI.BuildLevelNow(page, W, LEVEL); UI.BuildProfPicker(page, LEVEL)
  page.session = text(page, 11, C.muted); page.session:SetPoint("LEFT", page.trainer, "RIGHT", 14, 0); page.session:SetWidth(310)
  -- what only the crafting plan uses (hidden for gathering)
  page.craftOnly = { page.front, page.tabs.now, page.route, page.receipt, page.shop, page.recipes, page.tabs.route, page.tabs.shop, page.tabs.recipes,
    page.update, page.toList, page.scanNote, page.optButton }
end

function UI:RefreshLevel(keepInputs)
  local page = self.pages and self.pages.level
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  -- this session's points, for every profession
  local s = GL.Gather.Session(lvl.prof)
  page.session:SetText(s and s.gained > 0 and ("This session: +%d points in %d min%s"):format(s.gained, s.minutes,
    s.perHour and (", about " .. s.perHour .. " an hour") or "") or "")
  -- gathering professions: the node ladder and where to farm
  local gathering = (GL.Gather.PROFS[lvl.prof] or GL.Gather.GUIDE_ONLY[lvl.prof]) and true or false
  page.gather:SetShown(gathering)
  for _, w in ipairs(page.craftOnly) do if gathering then w:Hide() else w:Show() end end
  page.stamp:SetShown(false); page.trainer:Show(); page.session:Show()
  if gathering then
    page.options:Hide(); page.export:Hide()
    local skill, cap = GL.Gather.Skill(lvl.prof)
    page.title:SetText(lvl.prof)
    page.rank:SetText(rankName(skill or 1))
    page.skillText:SetText(skill and ("%d / %d"):format(skill, cap or 300) or "not learned")
    page.bar:Set((skill or 0) / ((cap and cap > 0) and cap or 300))
    return UI:RefreshGather(page, lvl.prof)
  end
  if lvl.view ~= "shop" and lvl.view ~= "recipes" and lvl.view ~= "route" then lvl.view = "now" end
  local front = lvl.view == "now"
  page.front:SetShown(front); page.tabs.now:SetShown(not front); page.tabs.shop:SetShown(not front); page.tabs.recipes:SetShown(not front)
  page.tabs.route:ClearAllPoints(); page.tabs.route:SetPoint("TOPRIGHT", front and -90 or -338, -2)
  page.tabs.recipes:SetActive(lvl.view == "recipes")
  if lvl.view == "recipes" then
    page.route:Hide(); page.receipt:Hide(); page.shop:Hide(); page.recipes:Show()
    page.tabs.route:SetActive(false); page.tabs.shop:SetActive(false); page.toList:Hide(); page.export:Hide(); page.update:Hide(); page.scanNote:Hide(); page.optButton:Hide(); page.options:Hide()
    page.steps:SetText("")
    local skill, cap = GL.Gather.Skill(lvl.prof)
    page.title:SetText(lvl.prof); page.rank:SetText(rankName(skill or 1))
    page.skillText:SetText(skill and ("%d / %d"):format(skill, cap or 300) or "not learned")
    page.bar:Set((skill or 0) / ((cap and cap > 0) and cap or 300))
    return UI:RefreshRecipes(page, lvl.prof)
  end
  page.recipes:Hide()
  local plan = GL.Planner:Build(lvl.prof, lvl.skill, lvl.target)
  lvl.watched = true
  page.plan = plan
  page.tabs.route:SetActive(lvl.view == "route"); page.tabs.shop:SetActive(lvl.view == "shop")
  for _, c in ipairs(page.checks) do c:Refresh() end
  page.title:SetText(lvl.prof)
  if not keepInputs then page.from:SetText(tostring(lvl.skill)); page.to:SetText(tostring(lvl.target)) end
  local mine = detectSkill(lvl.prof)
  local skill = mine or lvl.skill
  local cap = skillCap(lvl.prof)
  page.rank:SetText(rankName(skill))
  page.skillText:SetText(("%d / %d"):format(skill, cap or 300))
  page.bar:Set(skill / (cap and cap > 0 and cap or 300))
  local skipped = GL.Planner:SkippedCount(lvl.prof)
  page.unskip:SetShown(skipped > 0 and plan.mode == "cheapest"); page.options:SetHeight(page.unskip:IsShown() and 264 or 226)
  page.unskip.label:SetText((skipped == 1 and "Use the recipe I left out again" or "Use the %d recipes I left out again"):format(skipped))

  -- the step you're on, unless you've picked another
  local auto = 1
  for i, row in ipairs(plan.rows) do if row.to > skill then auto = i; break end end
  lvl.auto = auto
  local n = math.max(1, math.min(lvl.step or auto, math.max(#plan.rows, 1)))
  if lvl.step then lvl.step = n end
  local row = plan.rows[n]
  page.current = row

  -- the journey, with the ranks as chapter breaks
  local entries, ranks, r = {}, { { 75, "Journeyman" }, { 150, "Expert" }, { 225, "Artisan" } }, 1
  for i, step in ipairs(plan.rows) do
    while ranks[r] and step.from >= ranks[r][1] do
      if i > 1 then entries[#entries + 1] = { kind = "rank", at = ranks[r][1], name = ranks[r][2] } end
      r = r + 1
    end
    -- a recipe you don't know yet: the step says so (2.105.0: no line of its own)
    local stop = i >= auto and recipeStop(lvl.prof, step)
    entries[#entries + 1] = { kind = "step", learn = stop, i = i, row = step, selected = i == n, now = i == auto, done = i < auto }
  end
  page.route:Set(entries, keepInputs)

  local cheapest = plan.mode == "cheapest"
  page.mode:Set(cheapest and "left" or "right")
  local incomplete = plan.rank == 2
  page.warn:SetText((plan.gaps or 0) > 0 and "|cfffab84dNo known recipe covers part of the way. Open your profession window and visit a trainer.|r"
    or incomplete and "|cfffab84dSome materials have no price yet: scan the auction house or press Update prices.|r"
    or plan.rank == 1 and "|cfffab84dThe auction house is short on some materials.|r"
    or not cheapest and "Materials only; recipe and rank training fees are extra." or "")
  local rest = 0
  for i = n, #plan.rows do rest = rest + plan.rows[i].cost end
  local whole = 0
  for i = auto, #plan.rows do whole = whole + plan.rows[i].cost end
  local left = math.max(0, #plan.rows - auto + 1)
  page.steps:SetText(#plan.rows == 0 and "" or ("%d step%s to %d%s"):format(left, left == 1 and "" or "s", lvl.target,
    whole > 0 and (incomplete and ",  at least " or ",  about ") .. GL.Money(whole, true) or whole < 0 and ",  at a profit" or ""))
  page.rest:SetText(rest > 0 and ((incomplete and "at least " or "~") .. GL.Money(rest, true)) or rest < 0 and ("|cff73e68cprofit ~" .. GL.Money(-rest, true) .. "|r") or "|cffb39e7dneeds prices|r")
  if row then
    local rec = recipeFor(lvl.prof, row.name)
    page.stepIcon:SetTexture(rec and GL.ItemIcon(rec.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
    page.stepTitle:SetText(row.gap and row.name or ("%s  |cffe6c98cx%s|r"):format(row.name, UI.CraftCount(row)))
    local odds = ""
    if row.chanceLo then
      local lo, hi = math.floor(row.chanceLo * 100 + 0.5), math.floor(row.chanceHi * 100 + 0.5)
      odds = lo == hi and (",  %d%% skill-up chance"):format(lo) or (",  %d-%d%% skill-up chance"):format(hi, lo)
    end
    page.stepSub:SetText(("Step %d of %d,  skill %d - %d"):format(n, #plan.rows, row.from, row.to))
    odds = odds:gsub("^,  ", "") .. (row.estimate and (odds ~= "" and " (estimated)" or "count estimated") or "")
    local known = rec and GL.Profit:Known()[rec.spell]
    local extra = row.note or row.choice
    if cheapest and not row.gap then
      local bits = {}
      if row.per then bits[#bits + 1] = (row.per < 0 and "earns " or "") .. GL.Money(math.abs(row.per), true) .. " a craft" end
      if (row.sale or 0) > 0 then bits[#bits + 1] = "vendor pays " .. GL.Money(row.sale, true) .. " back" end
      if row.feeHere then bits[#bits + 1] = "fee " .. GL.Money(row.feeHere, true) end
      if (row.buy or 0) > row.crafts then bits[#bits + 1] = ("materials for %d, in case of bad luck"):format(row.buy) end
      extra = table.concat(bits, ",  ")
    end
    page.facts:SetText(odds .. (extra and extra ~= "" and ((odds ~= "" and ",  " or "") .. extra) or ""))
    page.source:SetText(("Recipe: %s   %s"):format(row.source == "Known" and "Starting recipe" or row.source or "Trainer",
      known and "|cff73e68cyou know it|r" or rec and "|cfffab84dnot learned yet|r" or ""))
    local stop = not known and recipeStop(lvl.prof, row)
    page.getRecipe:SetShown(stop and true or false)
    if stop then
      page.getRecipe.label:SetText(({ trainer = "Go to a trainer", vendor = "Go to the vendor", auction = "Find on auctions", drop = "Where it drops" })[stop.kind] or "Get recipe")
      page.source:SetWidth(RW_SOURCE - 150)
    else page.source:SetWidth(RW_SOURCE) end
    for i, w in ipairs(page.needs) do
      local m = row.mats[i]
      for _, x in ipairs({ w.icon, w.icon.ring, w.name, w.need, w.have, w.cost }) do x:SetShown(m ~= nil) end
      w.hit:SetShown(m ~= nil); w.hit.id = m and m.id
      if m then
        local node = GL.Reagents.Gatherable(m.id)
        w.icon:SetTexture(GL.ItemIcon(m.id)); w.name:SetText(GL.ItemName(m.id) .. (node and "  |cff73e68c(gather)|r" or "")); w.need:SetText(m.n)
        local have = GL.Owned(m.id)
        w.have:SetText(have); w.have:SetTextColor(unpack(have >= m.n and C.green or have > 0 and C.amber or C.muted))
        w.cost:SetText(m.rank == 2 and "|cffb39e7d?|r" or GL.Money(m.cost, true))
      end
    end
    page.total:SetText(row.rank == 2 and "|cffb39e7dneeds prices|r" or row.cost < 0 and ("|cff73e68cprofit " .. GL.Money(-row.cost, true) .. "|r") or GL.Money(row.cost, true))
  else
    page.stepTitle:SetText(#plan.rows == 0 and "Nothing to do here" or "All done")
    page.stepSub:SetText("No steps between these skill levels."); page.source:SetText(""); page.facts:SetText(""); page.getRecipe:Hide()
    for _, w in ipairs(page.needs) do for _, x in ipairs({ w.icon, w.icon.ring, w.name, w.need, w.have, w.cost, w.hit }) do x:Hide() end end
    page.total:SetText("-")
  end
  page.prev:SetShown(n > 1); page.next:SetShown(n < #plan.rows); page.now:SetShown(n ~= auto)
  -- a stamp when the trainer rank will stop you before your target
  local stopAt = cap and cap < lvl.target and cap >= (row and row.from or skill) and cap
  page.stamp:SetShown(stopAt and true or false)
  if stopAt then
    local next = ({ [75] = "Journeyman", [150] = "Expert", [225] = "Artisan" })[stopAt] or "the next rank"
    page.stampText:SetText(("Your %s stops at %d. Learn %s from a trainer before then."):format(lvl.prof, stopAt, next))
    local trip = GL.db.trip
    page.stampGo.label:SetText(trip and trip.prof == lvl.prof and "Arrow is on" or "Route to trainer")
  end

  local market = GL:Market()
  local updated = market.matScan and market.matScan[lvl.prof] or 0
  local when = math.max(market.scanned, updated)
  page.scanNote:SetText(when == 0 and "Press Update prices at an auction house"
    or ("%s from %s ago"):format(updated >= market.scanned and "Material prices" or "Prices", (function(m) return m < 120 and ("%d min"):format(m) or m < 2880 and ("%d hours"):format(m / 60) or ("%d days"):format(m / 1440) end)((time() - when) / 60)))
  page.update.label:SetText(GL.Scanner.state == "idle" and "Update prices" or "Stop scan")
  local journey = lvl.view == "route"
  page.route:SetShown(journey); page.receipt:SetShown(journey); page.shop:SetShown(lvl.view == "shop")
  page.trainer:SetShown(not front); page.session:SetShown(not front); page.toList:SetShown(not front); page.update:SetShown(not front)
  if front then page.export:Hide(); page.stamp:Hide(); UI.RefreshLevelNow(page, plan, entries, n, auto, skill, LEVEL); return end
  local exportTo = GL.Export.Label()
  page.export:SetShown(not journey and exportTo ~= nil)
  if exportTo then page.export.label:SetText(exportTo) end
  if not journey then page.shop:Set(plan.shop, keepInputs) end
end

-- ---------------------------------------------------------------- window
local NAV = { -- key, title, line icon, short tab label
  { "home", "Home", "home", "Home" }, { "flips", "Flip Finder", "flips", "Flips" }, { "profit", "Crafting Profit", "craft", "Crafting" },
  { "dis", "Disenchanting", "dis", "Disenchant" }, { "sell", "Sell", "sell", "Sell" }, { "ledger", "Ledger", "ledger", "Ledger" },
  { "list", "Shopping List", "list", "Shopping" }, { "level", "Leveling", "level", "Leveling" }, { "gear", "Best in Slot", "gear", "Gear" },
  { "alts", "Alts", "alts", "Alts" },
}
UI.NAV = NAV
-- pages that live under the "More" tab: { key, title, icon, build(page), refresh(keep) }
UI.EXTRA = {}
function UI.AddPage(key, title, icon, build, refresh)
  UI.EXTRA[#UI.EXTRA + 1] = { key = key, title = title, icon = icon, build = build, refresh = refresh }
end
function UI.Extra(key) for _, e in ipairs(UI.EXTRA) do if e.key == key then return e end end end
-- The index tabs are sections; each holds its pages, picked from a row of sub-tabs under the tabs.
-- { key, tab label, icon, { page keys } }; pages added with UI.AddPage name their section in UI.PAGE_SECTION.
UI.SECTIONS = {
  { "home", "Home", "home", { "home", "ledger", "goldguide", "alts" } }, -- (2.88.0: the Ledger tab moved in here; 2.90.0: Alts too)
  { "auctions", "Auctions", "flips", { "flips", "sell", "dis", "watch", "trade" } },
  -- (2.87.0: Crafting and Professions are one tab; the fifth entry puts a small heading above that page in the menu)
  { "profs", "Professions", "craft", { "level", "profit", "list", "cooldowns", "favor", "camping", "gathering", "fishing", "lockpicking" },
    { profit = "Crafting", gathering = "Gathering" } },
  { "gearsec", "Gear", "gear", { "gear", "levelgear", "bislists", "wishlist", "talents", "training", "enchants", "pets", "armory" } },
  { "dungeonsec", "Dungeons", "dungeon", { "dungeons", "attune", "groups" } }, -- (2.75.0: a tab of its own; it was under World)
  { "world", "World", "hunt", { "zones", "classquests", "mounts", "library", "reals", "boats" } },
  { "toolsec", "Tools", "tools", { "tools", "macros" } }, -- (2.56.0: its own tab; it was under Home)
}
UI.SUBLABEL = { flips = "Flips", sell = "Sell", dis = "Disenchant", watch = "Price watch", trade = "Trade board", profit = "Crafting profit", list = "Shopping list",
  cooldowns = "Cooldowns", favor = "Merchant's Favor", level = "Leveling", gathering = "Gathering", fishing = "Fishing", camping = "Camping", gear = "Best in slot", talents = "Talents",
  dungeons = "Dungeons", attune = "Attunements", boats = "Boats", training = "Training", enchants = "Enchants", pets = "Hunter pets", armory = "Armory", bislists = "BiS lists", wishlist = "Wish list", library = "Library books", reals = "Undermine Reals", zones = "Zones", goldguide = "Gold guide", tools = "Tools", macros = "Macros", levelgear = "Gear by level", classquests = "Class quests", lockpicking = "Lockpicking", mounts = "Mounts", groups = "Group finder" }
-- each page's picture in the menu, and where a tab with a single page can take you next
UI.PAGE_ICON = { home = "INV_Misc_Rune_01", flips = "INV_Misc_Coin_02", sell = "INV_Misc_Coin_16", dis = "INV_Enchant_Disenchant", watch = "INV_Misc_Spyglass_03", trade = "INV_Misc_GroupLooking",
  profit = "INV_Misc_Gear_01", list = "INV_Misc_Note_02", cooldowns = "INV_Misc_PocketWatch_01", favor = "INV_Crate_01", level = "INV_Misc_Book_08",
  gathering = "INV_Misc_Flower_02", fishing = "Trade_Fishing", camping = "Spell_Fire_Fire", lockpicking = "INV_Misc_Key_03", ledger = "INV_Misc_Book_11",
  goldguide = "INV_Misc_Bag_10_Blue", gear = "INV_Chest_Plate06", talents = "Ability_Marksmanship", training = "INV_Misc_Book_09", enchants = "Trade_Engraving",
  pets = "Ability_Hunter_BeastTaming", bislists = "INV_Crown_01", wishlist = "INV_Misc_Gem_Topaz_01", armory = "INV_Shield_06", dungeons = "INV_Misc_Head_Dragon_01", groups = "INV_Letter_15", classquests = "INV_Scroll_03",
  mounts = "Ability_Mount_RidingHorse", attune = "INV_Misc_Key_10", library = "INV_Misc_Book_05", zones = "INV_Misc_Spyglass_02", reals = "INV_Misc_Coin_01", boats = "INV_Misc_Anchor",
  alts = "INV_Misc_Head_Human_01", tools = "INV_Misc_Wrench_01", macros = "INV_Misc_Note_01", levelgear = "INV_Chest_Plate06" }
UI.NEXT = { dungeonsec = { "gear", "classquests", "list" }, home = { "gear", "level", "flips", "list", "dungeons" }, toolsec = { "gathering", "list", "goldguide" } }
function UI.SectionOf(key)
  for _, s in ipairs(UI.SECTIONS) do for _, k in ipairs(s[4]) do if k == key then return s end end end
end

local function skills()
  local out = {}
  if not (GetProfessions and GetProfessionInfo) then return out end
  local indices = { GetProfessions() }
  for i = 1, 6 do
    if indices[i] then
      local name, _, level = GetProfessionInfo(indices[i])
      if name then out[name] = level end
    end
  end
  return out
end

-- an index tab along the top of the ledger; the open one stands taller and joins the page
-- the card look's section tab: a card with the section's icon, the open one lit from below, a red count when something
-- in that section wants you
local function pillTab(parent, label, onClick, art, w)
  w = w or 107
  local b = CreateFrame("Button", nil, parent); b:SetSize(w, 34)
  b.back = Art.round(b, "panel")
  b.shine = b:CreateTexture(nil, "BORDER"); b.shine:SetTexture("Interface\\AddOns\\GildedLedger\\Media\\fadeup.png"); b.shine:SetPoint("BOTTOMLEFT", 2, 2); b.shine:SetSize(w - 4, 24)
  b.bar = tex(b, C.gold, "ARTWORK"); b.bar:SetPoint("BOTTOMLEFT", 6, 0); b.bar:SetSize(w - 12, 2)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(16, 16)
  b.icon:SetTexture("Interface\\AddOns\\GildedLedger\\Media\\Icons\\" .. (art or "home") .. ".png")
  b.label = text(b, 12, C.text); b.label:SetText(label)
  local tw = b.label.GetStringWidth and b.label:GetStringWidth()
  tw = math.min(w - 32, type(tw) == "number" and tw > 0 and tw or #label * 7)
  local x = math.floor((w - tw - 21) / 2)
  b.icon:SetPoint("LEFT", x, 0); b.label:SetPoint("LEFT", x + 21, 0); b.label:SetWidth(w - x - 22)
  b.extra = text(b, 1, C.gold); b.extra:Hide() -- (older callers write here)
  b.badge = CreateFrame("Frame", nil, b); b.badge:SetSize(18, 16); b.badge:SetPoint("TOPRIGHT", 5, 6)
  b.badge.back = Art.round(b.badge, "badge")
  b.badge.n = text(b.badge, 10, { 1, 1, 1, 1 }, "CENTER"); b.badge.n:SetPoint("CENTER")
  b.badge:Hide()
  b.baseW = w
  b:SetScript("OnEnter", function(self) if not self.active then self.back:Set("sub_on"); self.label:SetTextColor(unpack(C.text)) end end)
  b:SetScript("OnLeave", function(self) if not self.active then self.back:Set("panel"); self.label:SetTextColor(unpack(C.muted)) end end)
  b:SetScript("OnClick", onClick)
  function b:SetActive(on)
    self.active = on
    self.back:Set(on and "open" or "panel")
    self.shine:SetShown(on); self.bar:SetShown(on)
    self.shine:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.30)
    local c = on and C.gold or C.muted
    self.label:SetTextColor(unpack(c)); self.icon:SetVertexColor(c[1], c[2], c[3], 1)
  end
  function b:SetBadge(n)
    n = tonumber(n) or 0
    self.badge:SetShown(n > 0)
    self.badge.n:SetText(n > 9 and "9+" or tostring(n))
  end
  b:SetActive(false)
  return b
end

-- a line of the menu down the left: picture, name, a count; the open one is lit with a bar at its edge
local function menuItem(parent, small, onClick)
  local h = small and 28 or 36
  local b = CreateFrame("Button", nil, parent); b:SetSize(MENU - 14, h)
  b.back = b:CreateTexture(nil, "BACKGROUND"); b.back:SetTexture("Interface\\AddOns\\GildedLedger\\Media\\fade.png"); b.back:SetAllPoints()
  b.bar = tex(b, C.gold, "ARTWORK"); b.bar:SetPoint("LEFT"); b.bar:SetSize(3, h - 4)
  b.icon = icon(b, small and 16 or 22); b.icon:SetPoint("LEFT", 12, 0)
  b.label = text(b, small and 11 or 13, C.text); b.label:SetPoint("LEFT", small and 38 or 44, 0); b.label:SetWidth(MENU - (small and 56 or 84))
  b.extra = text(b, 11, C.gold, "RIGHT"); b.extra:SetPoint("RIGHT", -8, 0); b.extra:SetWidth(26)
  local function paint(self)
    local lit = self.active or self.over
    self.back:SetShown(lit and true or false); self.back:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], self.active and 0.26 or 0.12)
    self.bar:SetShown(self.active and true or false)
    self.label:SetTextColor(unpack(self.active and C.gold or lit and C.text or small and C.muted or C.text))
  end
  b:SetScript("OnEnter", function(self) self.over = true; paint(self) end)
  b:SetScript("OnLeave", function(self) self.over = false; paint(self) end)
  b:SetScript("OnClick", onClick)
  function b:SetActive(on) self.active = on; paint(self) end
  b:SetActive(false)
  return b
end
UI.PillTab = pillTab

-- what wants you in each section: auctions to relist, cooldowns ready, talent points to spend
function UI.Badges()
  local out = {}
  local relist = 0
  for _, a in ipairs(GL.Sell and GL.Sell.owned or {}) do if a.verdict == "relist" then relist = relist + 1 end end
  out.auctions = relist
  out.profs = GL.Cooldowns and GL.Cooldowns.Ready and GL.Cooldowns.Ready() or 0
  local ok, pts = pcall(GL.FreeTalents)
  out.gearsec = ok and tonumber(pts) or 0
  return out
end

-- a profession in the strip above Crafting Profit and Leveling: its icon, skill underneath
local function profButton(parent, prof, art, onClick)
  local b = CreateFrame("Button", nil, parent); b:SetSize(40, 40)
  local ic = icon(b, 30); ic:SetPoint("TOP", 0, -2); ic:SetTexture("Interface\\Icons\\" .. art)
  b.ic, b.art = ic, "Interface\\Icons\\" .. art
  b.ring = Art.image(b, "glow", "OVERLAY"); b.ring:SetPoint("CENTER", ic, "CENTER"); b.ring:SetSize(46, 46); b.ring:SetBlendMode("ADD"); b.ring:Hide()
  b.extra = text(b, 10, C.muted, "CENTER"); b.extra:SetPoint("BOTTOM", 0, -6); b.extra:SetWidth(40)
  b.label = text(b, 1, C.muted); b.label:Hide() -- (kept for older callers)
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(prof == "All" and "All crafts" or prof, 1, 1, 1); GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  function b:SetActive(on) self.active = on; self.ring:SetShown(on); ic:SetDesaturated(not on and self.dim or false) end
  return b
end

function UI:Build()
  Art.Apply()
  local W, H = SIDE + WIDTH, HEIGHT
  local f = CreateFrame("Frame", nil, UIParent); f:SetSize(W, H)
  self.frame = f
  f:SetPoint("CENTER"); f:SetFrameStrata("HIGH"); f:SetToplevel(true); f:SetClampedToScreen(true)
  f:SetScale(GL.settings.scale or 1)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  local screen = UIParent:GetHeight()
  if screen and screen > 0 and screen < H + 60 then f:SetScale(screen / (H + 60)) end
  local wide = UIParent:GetWidth()
  if wide and wide > 0 and wide < W + 50 then f:SetScale(math.min(f:GetScale() or 1, wide / (W + 50))) end
  _G.GildedLedgerFrame = f; tinsert(UISpecialFrames, "GildedLedgerFrame") -- Esc closes

  -- one flat rounded panel in the theme's colours, a hairline under the tabs and above the status line
  local back = box(f, W, H, "window"); back:SetAllPoints(); back:SetFrameLevel(f:GetFrameLevel())
  self.scene = Art.Scene(back, f, W, H, "BORDER", 0, 1) -- a spec theme's painting (2.51.0)
  local sheet = CreateFrame("Frame", nil, f); sheet:SetSize(WIDTH - 16, H - HEAD - 30); sheet:SetPoint("TOPLEFT", SIDE + 6, -HEAD + 4)
  local hair = tex(f, C.line, "ARTWORK"); hair:SetPoint("TOPLEFT", 1, -HEAD + 2); hair:SetSize(W - 2, 1)
  local foot = tex(f, C.line, "ARTWORK"); foot:SetPoint("BOTTOMLEFT", 1, 28); foot:SetSize(W - 2, 1)
  self.sheet = sheet

  -- the banner: a strip of the theme's picture, darker at both ends so the name and the buttons stand out
  local bw, bh = W - 2, BANNER
  self.banner = Art.Banner(f, bw, bh, "BORDER", 3, nil, nil, 1, 0); self.banner:SetPoint("TOPLEFT", 1, -1)
  local MEDIA = "Interface\\AddOns\\GildedLedger\\Media\\"
  for i, side in ipairs({ "LEFT", "RIGHT" }) do
    local t = f:CreateTexture(nil, "BORDER", nil, 4); t:SetTexture(MEDIA .. "fade.png"); t:SetVertexColor(0, 0, 0, i == 1 and 0.82 or 0.7)
    t:SetSize(i == 1 and 420 or 520, bh); t:SetPoint("TOP" .. side, self.banner, "TOP" .. side)
    if i == 2 then t:SetTexCoord(1, 0, 0, 1) end
  end
  local under = f:CreateTexture(nil, "BORDER", nil, 5); under:SetTexture(MEDIA .. "fadeup.png"); under:SetPoint("BOTTOMLEFT", self.banner, "BOTTOMLEFT"); under:SetSize(bw, 34); Art.tint(under, C.bg)
  self.bannerFade = under; under:SetShown(not Art.Theme().scene) -- (a painting runs on under the tabs: no edge to soften)
  local brule = tex(f, C.goldDim, "ARTWORK"); brule:SetPoint("BOTTOMLEFT", self.banner, "BOTTOMLEFT", 0, -1); brule:SetSize(bw, 1)

  -- header: the theme's emblem, the name, where you are, your purse and a few buttons
  local top = CreateFrame("Frame", nil, f); top:SetAllPoints(); top:SetFrameLevel(f:GetFrameLevel() + 22)
  local em = Art.image(top, "emblem", "ARTWORK"); em:SetPoint("TOPLEFT", 18, -16); em:SetSize(60, 60)
  local title = text(f, 28, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); title:SetPoint("TOPLEFT", 92, -22)
  title:SetText("Gilded Ledger")
  self.section = text(f, 13, C.muted, "LEFT"); self.section:SetPoint("TOPLEFT", 94, -54); self.section:SetWidth(300)
  local close = button(f, "X", 26, 26, function() f:Hide() end); close:SetPoint("TOPRIGHT", -24, -20)
  close:SetFrameLevel(f:GetFrameLevel() + 25)
  local themes = button(f, "Themes", 74, 26, function() UI:ToggleThemes() end); themes:SetPoint("RIGHT", close, "LEFT", -6, 0)
  themes:SetFrameLevel(f:GetFrameLevel() + 25); self.themeButton = themes
  local settings = button(f, "Settings", 80, 26, function() UI:ToggleSettings() end); settings:SetPoint("RIGHT", themes, "LEFT", -6, 0)
  settings:SetFrameLevel(f:GetFrameLevel() + 25)
  self.sideScan = button(f, "Scan auctions", 116, 26, function()
    if GL.Scanner.state == "idle" then GL.Scanner:Start(IsShiftKeyDown()) else GL.Scanner:Stop("Stopped.") end
  end)
  self.sideScan:SetPoint("RIGHT", settings, "LEFT", -6, 0); self.sideScan:SetFrameLevel(f:GetFrameLevel() + 25)
  self.who = text(f, 1, C.muted, "RIGHT"); self.who:Hide() -- (the card at the foot of the menu says it since 2.74.0)
  self.whoLine = self.who -- (one line now)
  Art.Effects(f, W, H, HEAD, 8)


  -- index tabs across the top of the page (the sections), sub-tabs under them, and the pages
  self.pages, self.tabs, self.titles, self.secTabs, self.subTabs, self.lastPage = {}, {}, {}, {}, {}, {}
  self.secOrder = {}
  for _, def in ipairs(NAV) do self.titles[def[1]] = def[2] end
  for _, e in ipairs(UI.EXTRA) do self.titles[e.key] = e.title end
  local tabX, tabW = 18, math.floor((W - 36 - (#UI.SECTIONS - 1) * 6) / #UI.SECTIONS) -- the tabs fill the row
  for i, sec in ipairs(UI.SECTIONS) do
    local go = function() UI:Select(sec[1] ~= "home" and UI.lastPage[sec[1]] or sec[4][1]); Art.sound("tab") end
    local tab
    tab = pillTab(f, sec[2], go, sec[3], tabW)
    tab:SetPoint("BOTTOMLEFT", f, "TOPLEFT", tabX, -HEAD + 4); tabX = tabX + tab.baseW + 6
    self.secOrder[#self.secOrder + 1] = tab
    tab:SetFrameLevel(sheet:GetFrameLevel() + 2)
    self.secTabs[sec[1]] = tab
    for _, key in ipairs(sec[4]) do
      self.tabs[key] = tab -- (older callers: the tab a page sits under)
      local page = CreateFrame("Frame", nil, f); page:SetSize(WIDTH - 32, HEIGHT - HEAD - 52); page:SetPoint("TOPLEFT", SIDE + 16, -HEAD - 8)
      page:SetFrameLevel(sheet:GetFrameLevel() + 3)
      self.pages[key] = page
    end
  end
  -- the menu: the open section's pages, somewhere to go next, and you at the foot
  local menu = CreateFrame("Frame", nil, f); menu:SetSize(MENU, H - HEAD - 38); menu:SetPoint("TOPLEFT", 14, -HEAD - 6)
  menu:SetFrameLevel(sheet:GetFrameLevel() + 4)
  self.subRow, self.menu = menu, menu
  local side = tex(f, C.line or C.edge, "ARTWORK"); side:SetPoint("TOPLEFT", SIDE + 4, -HEAD - 6); side:SetSize(1, H - HEAD - 42)
  menu.icon = menu:CreateTexture(nil, "ARTWORK"); menu.icon:SetSize(26, 26); menu.icon:SetPoint("TOPLEFT", 6, -4)
  menu.title = text(menu, 18, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); menu.title:SetPoint("TOPLEFT", 42, -8); menu.title:SetWidth(MENU - 50)
  for i = 1, 9 do
    local b
    b = menuItem(menu, false, function() if b.key then UI:Select(b.key); Art.sound("tab") end end)
    b:SetPoint("TOPLEFT", 0, -78 - (i - 1) * 39)
    self.subTabs[i] = b
  end
  menu.nextLabel = text(menu, 10, C.muted); menu.nextLabel:SetText("GO TO")
  menu.nextLine = tex(menu, C.line or C.edge, "ARTWORK"); menu.nextLine:SetSize(MENU - 20, 1)
  menu.heads = {}
  for i = 1, 2 do menu.heads[i] = text(menu, 10, C.muted); menu.heads[i]:Hide() end
  menu.next = {}
  for i = 1, 5 do
    local b
    b = menuItem(menu, true, function() if b.key then UI:Select(b.key); Art.sound("tab") end end)
    menu.next[i] = b
  end
  -- you: portrait, name, class, purse and how far to the next level
  local me = box(menu, MENU - 8, 74, "panel"); me:SetPoint("BOTTOMLEFT", 0, 0)
  menu.me = me
  me.face = icon(me, 40); me.face:SetPoint("LEFT", 10, 4)
  me.name = text(me, 13, C.text); me.name:SetPoint("TOPLEFT", 60, -9); me.name:SetWidth(MENU - 74)
  me.what = text(me, 11, C.muted); me.what:SetPoint("TOPLEFT", 60, -26); me.what:SetWidth(MENU - 74)
  self.purse = text(me, 12, C.gold); self.purse:SetPoint("TOPLEFT", 60, -42); self.purse:SetWidth(MENU - 74)
  me.track = tex(me, { 0, 0, 0, 0.5 }, "ARTWORK"); me.track:SetPoint("BOTTOMLEFT", 8, 6); me.track:SetSize(MENU - 24, 3)
  me.xp = tex(me, C.gold, "OVERLAY"); me.xp:SetPoint("BOTTOMLEFT", 8, 6); me.xp:SetSize(1, 3)

  -- the search box, under the menu's title; its results drop to the right, over the page
  local search = UI.BuildSearch(f, menu:GetFrameLevel() + 2)
  search:SetPoint("TOPLEFT", menu, "TOPLEFT", 0, -42); search:SetWidth(MENU - 14)
  GL.Search.drop:ClearAllPoints(); GL.Search.drop:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -2)
  self.search = search

  -- one profession strip, shared by Crafting Profit and Leveling, at the top of the page
  local strip = CreateFrame("Frame", nil, f); strip:SetSize(WIDTH - 32, 44); strip:SetPoint("TOPLEFT", SIDE + 16, -HEAD - 6)
  strip:SetFrameLevel(sheet:GetFrameLevel() + 3)
  self.profStrip = strip
  self.profLabel = text(strip, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); self.profLabel:SetPoint("LEFT", 0, 2); self.profLabel:SetWidth(150)
  self.profRule = Art.image(strip, "divider", "ARTWORK"); self.profRule:SetPoint("BOTTOMLEFT", 0, -6); self.profRule:SetSize(WIDTH - 32, 8)
  self.profs = {}
  local names = { "All" }
  self.profOrder = names
  for _, p in ipairs(GL.CraftProfessions) do names[#names + 1] = p end
  names[#names + 1] = "Herbalism"; names[#names + 1] = "Skinning" -- (Fishing has its own tab)
  -- Lockpicking is a rogue's skill: its leveling guide (which lockboxes and doors, where) for rogues only
  if UnitClass and select(2, UnitClass("player")) == "ROGUE" then names[#names + 1] = "Lockpicking" end
  local art = { All = "INV_Misc_Gear_01", Mining = "Trade_Mining", Poisons = "Trade_BrewPoison", Herbalism = "Trade_Herbalism",
                Skinning = "INV_Misc_Pelt_Wolf_01", Fishing = "Trade_Fishing", Lockpicking = "INV_Misc_Key_03" }
  for _, prof in ipairs(names) do
    self.profs[prof] = profButton(strip, prof, art[prof] or ICONS[prof], function() UI:PickProfession(prof) end)
  end

  buildFlips(self.pages.flips)
  UI.BuildProfit(self.pages.profit)
  UI.BuildList(self.pages.list)
  buildLevel(self.pages.level)
  UI.BuildGear(self.pages.gear)
  UI.BuildDisenchant(self.pages.dis)
  UI.BuildSell(self.pages.sell)
  UI.BuildLedger(self.pages.ledger)
  UI.BuildHome(self.pages.home)
  UI.BuildAlts(self.pages.alts)
  for _, e in ipairs(UI.EXTRA) do e.build(self.pages[e.key]) end

  local status = text(f, 11, C.muted); status:SetPoint("BOTTOMLEFT", SIDE + 16, 9); status:SetWidth(600); self.status = status
  -- the card look's status line: the scan, the market you're on, the version
  self.foot = text(f, 11, C.muted, "RIGHT"); self.foot:SetPoint("BOTTOMRIGHT", -22, 9); self.foot:SetWidth(330)
  -- (2.111.0) a click on it: what's new, this update and the ones before
  local news = CreateFrame("Button", nil, f); news:SetPoint("BOTTOMRIGHT", -18, 4); news:SetSize(334, 22); news:SetFrameLevel(f:GetFrameLevel() + 24)
  news:SetScript("OnClick", function() GL.NewsWindow.Show() end)
  news:SetScript("OnEnter", function(b)
    self.foot:SetTextColor(unpack(C.gold)); GameTooltip:SetOwner(b, "ANCHOR_TOPRIGHT"); GameTooltip:AddLine("Click: what's new in Gilded Ledger", 1, 1, 1); GameTooltip:Show()
  end)
  news:SetScript("OnLeave", function() self.foot:SetTextColor(unpack(C.muted)); GameTooltip:Hide() end)
  self.newsLink = news
  local bar = tex(f, C.gold, "OVERLAY"); bar:SetPoint("BOTTOMLEFT", 1, 1); bar:SetHeight(3); bar:Hide(); self.bar = bar
  f:Hide()
  Art.effects:Set(Art.Theme())
  f:SetScript("OnHide", function() Art.sound("close") end)
end

function UI:UpdateNav()
  if not self.profs then return end
  local levels, key = skills(), self.current
  local shown = key == "profit" or key == "level"
  local selected = key == "level" and lvl.prof or (self.prof or "All")
  self.profStrip:SetShown(key == "profit")
  self.profLabel:SetShown(key == "profit"); self.profRule:SetShown(key == "profit")
  self.profLabel:SetText(selected == "All" and "All crafts" or selected)
  -- the two pages that use the strip sit below it
  for _, k in ipairs({ "profit", "level" }) do
    local page = self.pages[k]
    local under = k == "profit" and 50 or 4 -- (2.107.0: leveling picks its profession from the title)
    page:ClearAllPoints(); page:SetPoint("TOPLEFT", SIDE + 16, -HEAD - 8 - under); page:SetHeight(HEIGHT - HEAD - 52 - under)
  end
  local slot = 0
  for _, prof in ipairs(self.profOrder) do
    local b = self.profs[prof]
    -- leveling guides cover the crafting professions only
    local gatherOnly = prof == "Herbalism" or prof == "Skinning"
    local usable = shown and ((key == "profit" and not gatherOnly) or (key == "level" and (GL.Routes[prof] ~= nil or GL.Gather.PROFS[prof])))
    b:SetShown(usable)
    if usable then -- close the gaps left by hidden entries
      b:ClearAllPoints()
      b:SetPoint("LEFT", self.profStrip, "LEFT", (key == "level" and 4 or 160) + slot * 46, 0)
      slot = slot + 1
    end
    b.dim = not levels[prof] and prof ~= "All"
    b:SetActive(prof == selected)
    b.extra:SetText(levels[prof] and tostring(levels[prof]) or "")
  end
  local n = 0
  for _ in pairs(GL.Lists:Queue()) do n = n + 1 end
  self.listCount = n
  for _, b in ipairs(self.subTabs) do b.extra:SetText(b.key == "list" and n > 0 and tostring(n) or "") end
  -- who you are, at the foot of the sidebar
  local name = UnitName and UnitName("player") or "?"
  local class
  if UnitClass then class = select(2, UnitClass("player")) end
  self.who:SetText(("%s, level %d %s"):format(name, UnitLevel and UnitLevel("player") or 0, class and (UnitClass("player")) or ""))
  self.purse:SetText(GetMoney and GL.Money(GetMoney()) or "")
  self:RefreshMe(name, class)
  local badges = UI.Badges()
  for sk, tab in pairs(self.secTabs) do if tab.SetBadge then tab:SetBadge(badges[sk]) end end
  local m = GL.db and GL:Market()
  local age = m and m.scanned and (time() - m.scanned)
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local mkey = tostring(GL.MarketKey and GL.MarketKey() or ""):gsub(":", " ")
  local version = meta and meta("GildedLedger", "Version")
  self.foot:SetText(("%s  |  %s market%s"):format(
    age and ("scanned " .. (age < 3600 and (math.floor(age / 60) .. " min") or (math.floor(age / 3600) .. " h")) .. " ago") or "not scanned yet",
    mkey, version and ("  |  " .. version) or ""))
  self.sideScan.label:SetText(GL.Scanner.state == "idle" and "Scan auctions" or "Stop scan")
end

function UI.LevelProf() return lvl.prof end

function UI:PickProfession(prof)
  self.prof = prof
  if self.current == "level" then
    lvl.prof, lvl.skill, lvl.manual = prof, detectSkill(prof) or 1, false
    self:RefreshLevel()
  else
    self:RefreshProfit()
  end
  self:UpdateNav()
end

-- Every craft in the leveling route goes on the shopping list, so materials can be bought in one go.
function UI:RouteToList()
  local plan = self.pages.level.plan
  if not plan then return end
  local byName = {}
  for _, r in ipairs(GL.Profit:Spells()) do if r.prof == plan.prof then byName[r.name] = byName[r.name] or r.spell end end
  local added, missing, want = 0, {}, {}
  local now = GL.Gather.Skill(plan.prof) or 0
  for _, row in ipairs(plan.rows) do if row.to > now then
    local spell = not row.gap and (row.spell or byName[row.name])
    if spell then want[spell] = (want[spell] or 0) + (row.buy or row.crafts); added = added + (row.buy or row.crafts) elseif not row.gap then missing[#missing + 1] = row.name end
  end end
  GL.Lists:SetGuide(plan.prof, want)
  GL.ShopWindow.Open("guide:" .. plan.prof)
  GL:Print(("Added %d crafts from the %s route to the shopping list.%s"):format(added, plan.prof,
    #missing > 0 and (" Not found in the recipe list: " .. table.concat(missing, ", ") .. ".") or ""))
end

function UI:Select(key)
  if GL.Buy.panel then GL.Buy:Close() end
  self.current = key
  local extra = UI.Extra(key)
  local sec = UI.SectionOf(key)
  for k, page in pairs(self.pages) do page:SetShown(k == key) end
  for sk, tab in pairs(self.secTabs) do tab:SetActive(sec and sec[1] == sk) end
  if sec then self.lastPage[sec[1]] = key end
  self:RefreshMenu(sec, key)
  if self.pages[key] then Art.fade(self.pages[key], 0.15) end
  self.section:SetText(self.titles[key])
  if key == "level" then
    if self.prof and GL.Routes[self.prof] then lvl.prof = self.prof end
    lvl.skill = detectSkill(lvl.prof) or lvl.skill
  end
  self:UpdateNav()
  if key == "flips" then self:RefreshFlips() elseif key == "profit" then self:RefreshProfit() elseif key == "gear" then self:RefreshGear()
  elseif key == "list" then self:RefreshList() elseif key == "dis" then self:RefreshDisenchant()
  elseif key == "sell" then self:RefreshSell() elseif key == "ledger" then self:RefreshLedger()
  elseif key == "home" then self:RefreshHome() elseif key == "alts" then self:RefreshAlts()
  elseif extra then extra.refresh()
  else self:RefreshLevel() end
end
-- the menu for a section: its pages, then (when there are few) somewhere to go next
function UI:RefreshMenu(sec, key)
  local menu = self.menu
  if not (menu and sec) then return end
  menu.icon:SetTexture("Interface\\AddOns\\GildedLedger\\Media\\Icons\\" .. sec[3] .. ".png"); menu.icon:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
  menu.title:SetText(sec[2])
  local function fill(b, k)
    b.key = k or nil
    b:SetShown(k and true or false)
    if not k then return end
    b.icon:SetTexture("Interface\\Icons\\" .. (UI.PAGE_ICON[k] or "INV_Misc_QuestionMark"))
    b.label:SetText(UI.SUBLABEL[k] or self.titles[k] or k); b:SetActive(k == key)
    b.extra:SetText(k == "list" and (self.listCount or 0) > 0 and tostring(self.listCount) or "")
  end
  local subs = sec[4]
  local y, used = -78, 0
  for i, b in ipairs(self.subTabs) do
    local head = subs[i] and sec[5] and sec[5][subs[i]]
    if head then
      used = used + 1
      local h = menu.heads[used]
      h:SetText(head:upper()); h:ClearAllPoints(); h:SetPoint("TOPLEFT", 8, y - 5); y = y - 20
    end
    fill(b, subs[i]); b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, y)
    if subs[i] then y = y - 39 end
  end
  for i, h in ipairs(menu.heads) do h:SetShown(i <= used) end
  local nxt = UI.NEXT[sec[1]] or {}
  y = y - 10
  menu.nextLabel:SetShown(#nxt > 0); menu.nextLine:SetShown(#nxt > 0)
  menu.nextLine:ClearAllPoints(); menu.nextLine:SetPoint("TOPLEFT", 4, y)
  menu.nextLabel:ClearAllPoints(); menu.nextLabel:SetPoint("TOPLEFT", 8, y - 10)
  for i, b in ipairs(menu.next) do fill(b, nxt[i]); b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, y - 28 - (i - 1) * 30) end
end
function UI:RefreshMe(name, class)
  local me = self.menu and self.menu.me
  if not me then return end
  if SetPortraitTexture then pcall(SetPortraitTexture, me.face, "player") end
  local c = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
  me.name:SetText(name or "?")
  if c then me.name:SetTextColor(c.r, c.g, c.b, 1) else me.name:SetTextColor(unpack(C.text)) end
  me.what:SetText(("Level %d %s"):format(UnitLevel and UnitLevel("player") or 0, class and (UnitClass("player")) or ""))
  local xp, most = UnitXP and UnitXP("player"), UnitXPMax and UnitXPMax("player")
  local part = type(xp) == "number" and type(most) == "number" and most > 0 and xp / most or 0
  me.track:SetShown(part > 0); me.xp:SetShown(part > 0)
  me.xp:SetWidth(math.max(1, (MENU - 24) * math.min(1, part)))
end
function UI:Show(key)
  if not self.frame then self:Build() end
  local opening = not self.frame:IsShown()
  self.frame:Show(); self:Select(key or self.current or "home")
  if opening then Art.fade(self.frame, 0.22); Art.sound("open") end
end
function UI:Toggle()
  if self.frame and self.frame:IsShown() then self.frame:Hide() else self:Show() end
end

function UI:RefreshCurrent()
  if self.current == "level" then self:RefreshLevel(true)
  elseif self.current == "profit" then self:RefreshProfit(true)
  elseif self.current == "gear" then self:RefreshGear(true)
  elseif self.current == "list" then self:RefreshList(true)
  elseif self.current == "dis" then self:RefreshDisenchant(true)
  elseif self.current == "sell" then self:RefreshSell()
  elseif self.current == "ledger" then self:RefreshLedger()
  elseif self.current == "home" then self:RefreshHome()
  elseif self.current == "alts" then self:RefreshAlts()
  elseif UI.Extra(self.current) then UI.Extra(self.current).refresh(true)
  else self:RefreshFlips(true) end
end

GL:On("SCAN_STATUS", function(msg, progress)
  if not UI.frame then return end
  UI.status:SetText(msg or "")
  local busy = GL.Scanner.state ~= "idle"
  UI.pages.flips.scan.label:SetText(busy and "Stop scan" or "Scan auctions")
  UI.pages.dis.scan.label:SetText(busy and "Stop scan" or "Scan auctions")
  UI.pages.level.update.label:SetText(busy and "Stop scan" or "Update prices")
  UI.sideScan.label:SetText(busy and "Stop scan" or "Scan auctions")
  UI.bar:SetShown(progress ~= nil)
  if progress then UI.bar:SetWidth(math.max(1, (SIDE + WIDTH - 2) * progress)) end
end)
-- Never redraw more than once every few seconds on our own; during a scan only the flip list updates.
local queued, last = false, -100
local function soon(gap)
  if queued or not (UI.frame and UI.frame:IsShown()) then return end
  local scanning = GL.Scanner.state ~= "idle"
  if scanning and UI.current ~= "flips" and UI.current ~= "dis" then return end
  queued = true
  C_Timer.After(math.max(0.2, last + (scanning and 20 or gap or 1) - GetTime()), function()
    queued, last = false, GetTime()
    if UI.frame:IsShown() then UI:RefreshCurrent() end
  end)
end
GL:On("THEME_CHANGED", function(theme) if UI.bannerFade then UI.bannerFade:SetShown(not (theme and theme.scene)) end end)
GL:On("DATA_CHANGED", function(what)
  if (what == "scan" or what == "one") and UI.current == "flips" then return end -- (the deal list says itself when it changed)
  soon(what == "one" and 3) -- (one price changed: buying one thing after another redrew the whole page each second)
end)
-- New deals don't move the rows under your mouse: with it on the list they wait until you take it off (2.78.0).
local waiting
local function showFlips()
  local page = UI.pages and UI.pages.flips
  if not (UI.frame and UI.frame:IsShown() and UI.current == "flips" and page) then waiting = nil return end
  if page.list.IsMouseOver and page.list:IsMouseOver() and #page.list.data > 0 then
    page.foot:SetText("|cffffd36aNew prices are in. Move the mouse off the list to see them.|r")
    if not waiting then waiting = true; C_Timer.After(0.5, function() waiting = nil; showFlips() end) end
    return
  end
  UI:RefreshFlips(true)
end
GL:On("FLIPS_READY", showFlips)
-- a variant's full name arrived: patch the rows instead of working everything out again
-- Blizzard's window fires this for hundreds of items as the auction house opens, so names are only noted
-- here and patched in one batch half a second later, through an index instead of the whole deal list.
local named, byItem, byItemFor = {}, nil, nil
local function patchNames()
  UI.naming = false
  local cache, fn = GL.Flips.cache, C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo
  if not fn then named = {}; return end
  if byItemFor ~= cache then
    byItem, byItemFor = {}, cache
    for _, d in ipairs(cache) do
      if d.itemID then local l = byItem[d.itemID]; if l then l[#l + 1] = d else byItem[d.itemID] = { d } end end
    end
  end
  local hit = false
  for itemID in pairs(named) do
    for _, d in ipairs(byItem[itemID] or {}) do
      local ok, info = pcall(fn, d.itemKey)
      if ok and info and info.itemName and info.itemName ~= "" then d.name, d.quality, hit = info.itemName, info.quality or d.quality, true end
    end
  end
  named = {}
  if hit and UI.frame and UI.frame:IsShown() and UI.current == "flips" then UI.pages.flips.list:Render() end -- (only the rows shown: nothing moves)
end
GL:On("ITEM_KEY_ITEM_INFO_RECEIVED", function(itemID)
  if not itemID then return end
  named[itemID] = true
  if not UI.naming then UI.naming = true; C_Timer.After(0.5, patchNames) end
end)
for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP" }) do
  GL:On(event, function() if UI.frame and UI.frame:IsShown() and UI.current == "gear" then C_Timer.After(0.5, function() UI:RefreshGear(true) end) end end)
end
GL:On("RECIPES_CHANGED", function() if UI.current == "profit" or UI.current == "gear" or UI.current == "list" then soon() end end)

-- A launcher beside the auction house.
local function launcher(parent, size)
  local b = CreateFrame("Button", nil, parent); b:SetSize(size, size)
  local ic = Art.image(b, "emblem", "ARTWORK"); ic:SetAllPoints()
  local hi = Art.image(b, "emblem", "HIGHLIGHT"); hi:SetAllPoints(); hi:SetBlendMode("ADD"); hi:SetAlpha(0.35)
  b:SetScript("OnClick", function() UI:Toggle() end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine("Gilded Ledger")
    local mail = GL.MailGold and GL.MailGold:Line() or ""
    if mail ~= "" then GameTooltip:AddLine("Mail: " .. mail, 1, 0.82, 0.3, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

-- Round minimap button: left-click flips, right-click leveling, drag to move it around the edge.
local function placeMinimap()
  local b = UI.minimapButton
  local angle = math.rad(GL.settings.minimapAngle)
  local radius = Minimap:GetWidth() / 2 + 8
  b:ClearAllPoints()
  b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function followCursor()
  local mx, my = Minimap:GetCenter()
  local x, y = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  GL.settings.minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
  placeMinimap()
end

local function buildMinimap()
  local b = CreateFrame("Button", "GildedLedgerMinimapButton", Minimap)
  UI.minimapButton = b
  b:SetSize(31, 31); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local back = b:CreateTexture(nil, "BACKGROUND")
  back:SetTexture("Interface\\Minimap\\UI-Minimap-Background"); back:SetSize(20, 20); back:SetPoint("TOPLEFT", 7, -5)
  local coin = b:CreateTexture(nil, "ARTWORK")
  coin:SetTexture("Interface\\Icons\\INV_Misc_Coin_02"); coin:SetSize(17, 17); coin:SetPoint("TOPLEFT", 7, -6)
  coin:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local ring = b:CreateTexture(nil, "OVERLAY")
  ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); ring:SetSize(53, 53); ring:SetPoint("TOPLEFT")

  b:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then UI:Show("level") else UI:Toggle() end
  end)
  b:SetScript("OnDragStart", function(self) GameTooltip:Hide(); self:SetScript("OnUpdate", followCursor) end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Gilded Ledger", 0.93, 0.74, 0.36)
    GameTooltip:AddLine("Left-click: open or close", 1, 1, 1)
    GameTooltip:AddLine("Right-click: profession leveling", 1, 1, 1)
    GameTooltip:AddLine("Drag: move this button", 1, 1, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  placeMinimap()
  b:SetShown(not GL.settings.minimapHide)
end

function UI:ToggleMinimap()
  GL.settings.minimapHide = not GL.settings.minimapHide
  if self.minimapButton then self.minimapButton:SetShown(not GL.settings.minimapHide) end
  GL:Print(GL.settings.minimapHide and "Minimap button hidden. Gilded Ledger still opens from the AddOns menu by the minimap, Options > AddOns, or a key under Key Bindings > AddOns." or "Minimap button shown.")
end

GL:On("READY", function()
  if Minimap then buildMinimap() end
  -- also in the game's AddOns menu by the minimap, and for broker bars (Titan Panel, Bazooka, ChocolateBar...)
  if type(AddonCompartmentFrame) == "table" and type(AddonCompartmentFrame.RegisterAddon) == "function" and not UI.compartment then
    UI.compartment = true
    pcall(AddonCompartmentFrame.RegisterAddon, AddonCompartmentFrame, {
      text = "Gilded Ledger", icon = "Interface\\Icons\\INV_Misc_Coin_02", notCheckable = true,
      func = function() UI:Toggle() end,
    })
  end
  local LDB = type(LibStub) == "table" and LibStub("LibDataBroker-1.1", true)
  if LDB and LDB.NewDataObject and not UI.ldb then
    UI.ldb = LDB:NewDataObject("GildedLedger", {
      type = "launcher", label = "Gilded Ledger", icon = "Interface\\Icons\\INV_Misc_Coin_02",
      OnClick = function(_, mouse) if mouse == "RightButton" then UI:Show("level") else UI:Toggle() end end,
      OnTooltipShow = function(tt)
        tt:AddLine("Gilded Ledger", 1, 0.82, 0.3)
        tt:AddLine("Click: open / close.  Right-click: Leveling.", 1, 1, 1)
        local mail = GL.MailGold and GL.MailGold:Line() or ""
        if mail ~= "" then tt:AddLine("Mail: " .. mail, 1, 0.82, 0.3, true) end
      end,
    })
  end
end)

GL:On("AUCTION_HOUSE_SHOW", function()
  C_Timer.After(0.1, function()
    if not AuctionHouseFrame then return end
    if not UI.ahButton then UI.ahButton = launcher(UIParent, 36); UI.ahButton:SetFrameStrata("HIGH") end
    UI.ahButton:ClearAllPoints(); UI.ahButton:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 4, -4); UI.ahButton:Show()
  end)
end)
GL:On("AUCTION_HOUSE_CLOSED", function() if UI.ahButton then UI.ahButton:Hide() end end)

-- items arrive in bursts: wait for the burst (half a second), then redraw the page once, so names and
-- colours show up right after they load instead of on the next click. During a scan, every 3 seconds at most.
-- (Dungeons and Armory redraw themselves.)
local waiting
GL:On("ITEM_LOADED", function()
  if waiting or not (UI.frame and UI.frame:IsShown()) or UI.current == "dungeons" or UI.current == "armory" then return end
  waiting = true
  -- (the deal lists are worked out again for new items, so they wait longer)
  local deals = UI.current == "flips" or UI.current == "dis" or UI.current == "home"
  local delay = (GL.Scanner.state ~= "idle" or deals) and 3 or UI.current == "level" and 1.5 or 0.5
  C_Timer.After(delay, function()
    waiting = false
    if UI.frame:IsShown() and UI.current ~= "dungeons" and UI.current ~= "armory" then UI:RefreshCurrent() end
  end)
end)
GL:On("TRIP_CHANGED", function() if UI.frame and UI.frame:IsShown() and UI.current == "level" then UI:RefreshLevel(true) end end)

-- As you craft: follow your skill (unless you typed a start), redraw the plan, and say in chat when the
-- cheapest recipe changes.
local tipped = {}
local function skillMoved()
  local prof = lvl.prof
  local now = prof and detectSkill(prof)
  if not now then return end
  if not lvl.manual and now ~= lvl.skill then lvl.skill = now; lvl.step = nil end
  if UI.frame and UI.frame:IsShown() and UI.current == "level" then UI:RefreshLevel() end
  if lvl.watched and GL.settings.levelTips ~= false and GL.settings.levelMode ~= "guide" and now < (skillCap(prof) or 300) then
    local row = GL.Planner:Now(prof, now)
    local key = row and row.name
    if key and tipped[prof] ~= key then
      if tipped[prof] then
        GL:Print(("Cheapest %s skill-up at %d is now %s (%s a craft). Professions > Leveling has the plan."):format(prof, now, row.name,
          row.per and GL.Money(math.max(row.per, 0), true) or "?"))
      end
      tipped[prof] = key
    end
  end
end
local pending = false
for _, e in ipairs({ "SKILL_LINES_CHANGED", "TRADE_SKILL_LIST_UPDATE" }) do
  GL:On(e, function()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function() pending = false; skillMoved() end)
  end)
end
GL:On("BAG_UPDATE_DELAYED", function()
  if UI.frame and UI.frame:IsShown() and UI.current == "level" then UI:RefreshLevel(true) end
end)

-- the window's size: 60 to 140 percent (or 0.6 to 1.4)
function UI.SetScale(n)
  n = tonumber(n)
  if not n then return end
  if n > 3 then n = n / 100 end
  n = math.max(0.6, math.min(1.4, n))
  GL.settings.scale = n
  if UI.frame then UI.frame:SetScale(n) end
  return n
end
