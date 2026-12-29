-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Crafting Profit (list plus detail panel) and the Shopping List.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local C, box, text, icon, button, input, list, check = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.input, kit.list, kit.check
local Lists = GL.Lists

local craft = { sort = "profit", desc = true, search = "", qty = 1 }
local DIFFICULTY = { [0] = { "|cffff8040", "orange: sure skill-up" }, [1] = { "|cffffff00", "yellow: likely skill-up" },
                     [2] = { "|cff40bf40", "green: rare skill-up" }, [3] = { "|cff808080", "grey: no skill-up" } }

local function name(id) return GL.ItemName(id) end
local function money(c) return c and GL.Money(c, true) or "|cffb39e7dunknown|r" end

local function findItem(id) kit.findInAH(name(id), select(2, GL.ItemInfo(id))) end

local function windowCanCraft(spell)
  local T = C_TradeSkillUI
  if not (T and T.CraftRecipe and T.IsTradeSkillReady and T.IsTradeSkillReady()) then return false end
  if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild()) then return false end
  local info = T.GetRecipeInfo(spell)
  return info and info.learned or false
end

-- ---------------------------------------------------------------- crafting profit
local CCOLS = { -- field, title, x, width, align
  { "name", "Craft", 40, 196, "LEFT" }, { "cost", "Materials", 238, 92, "RIGHT" },
  { "sale", "Sells for", 336, 92, "RIGHT" }, { "profit", "Profit", 434, 114, "RIGHT" },
}

local function buildDetail(page)
  local d = box(page, 330, 418); d:SetPoint("TOPRIGHT", 0, -62)
  page.detail = d
  d.icon = icon(d, 34); d.icon:SetPoint("TOPLEFT", 10, -10)
  d.name = text(d, 17, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); d.name:SetPoint("TOPLEFT", 52, -11); d.name:SetWidth(270)
  UI.ItemHover(d, d.icon, function() return craft.row and craft.row.recipe.item end)
  d.sub = text(d, 11, C.muted); d.sub:SetPoint("TOPLEFT", 52, -30); d.sub:SetWidth(270)
  local function cell(x, w, y, align, size, color)
    local fs = text(d, size or 11, color or C.text, align or "LEFT"); fs:SetPoint("TOPLEFT", x, y); fs:SetWidth(w); return fs
  end
  cell(10, 140, -52, "LEFT", 10, C.muted):SetText("Material")
  cell(154, 36, -52, "RIGHT", 10, C.muted):SetText("Need")
  cell(192, 36, -52, "RIGHT", 10, C.muted):SetText("Have")
  cell(232, 88, -52, "RIGHT", 10, C.muted):SetText("Buy cost")
  d.mats = {}
  for i = 1, 8 do
    local y = -52 - i * 18
    d.mats[i] = { name = cell(10, 142, y), need = cell(154, 36, y, "RIGHT"), have = cell(192, 36, y, "RIGHT"), cost = cell(232, 88, y, "RIGHT") }
    local m = d.mats[i]
    local h = UI.ItemHover(d, m.name, function() return m.id end)
    h:ClearAllPoints(); h:SetPoint("TOPLEFT", 6, y + 3); h:SetSize(318, 18)
    m.hover = h
  end
  d.lines = {}
  d.labels = {}
  for i, label in ipairs({ "Materials cost", "Sells for", "Profit", "Gold needed now", "Can craft now" }) do
    local y = -216 - i * 19
    d.labels[i] = cell(10, 130, y, "LEFT", 12, C.muted); d.labels[i]:SetText(label)
    d.lines[i] = cell(140, 180, y, "RIGHT", 12)
  end
  cell(10, 40, -342, "LEFT", 12, C.muted):SetText("Make")
  d.qty = input(d, 48, "1", function(v) craft.qty = math.max(1, math.min(tonumber(v) or 1, 999)); UI:RefreshDetail(true) end, true)
  d.qty:SetPoint("TOPLEFT", 52, -335)
  local less = button(d, "-", 26, 26, function() craft.qty = math.max(1, craft.qty - 1); UI:RefreshDetail() end); less:SetPoint("TOPLEFT", 104, -335)
  local more = button(d, "+", 26, 26, function() craft.qty = math.min(999, craft.qty + 1); UI:RefreshDetail() end); more:SetPoint("TOPLEFT", 133, -335)
  d.add = button(d, "Add to shopping list", 150, 28, function()
    if craft.row then Lists:Add(craft.row.recipe.spell, craft.qty); GL:Print(("Added %d x %s to the shopping list."):format(craft.qty, craft.row.name)) end
  end)
  d.add:SetPoint("BOTTOMLEFT", 10, 12)
  d.craft = button(d, "Craft", 72, 28, function()
    if craft.row and windowCanCraft(craft.row.recipe.spell) then C_TradeSkillUI.CraftRecipe(craft.row.recipe.spell, craft.qty)
    else GL:Print("Open that profession's window first, with the recipe learned.") end
  end)
  d.craft:SetPoint("BOTTOMLEFT", 166, 12)
  local find = button(d, "Find in AH", 78, 28, function() if craft.row then findItem(craft.row.recipe.item) end end)
  find:SetPoint("BOTTOMRIGHT", -10, 12)
  d.hint = text(d, 13, C.muted, "CENTER"); d.hint:SetPoint("CENTER"); d.hint:SetWidth(280)
end

function UI:RefreshDetail(typing)
  local page = self.pages and self.pages.profit
  if not page then return end
  local d, row, qty = page.detail, craft.row, craft.qty
  d.hint:SetShown(not row); d.hint:SetText("Pick a craft to see its materials")
  d.icon:SetShown(row ~= nil); d.icon.ring:SetShown(row ~= nil)
  if not typing then d.qty:SetText(tostring(qty)) end
  local needed, known, canMake = 0, true, nil
  local lines = row and row.lines or {}
  for i, m in ipairs(d.mats) do
    local l = lines[i]
    if l then
      local have, alts = GL.Owned(l.id), GL.settings.useAlts and (Lists:Alts(l.id)) or 0
      local missing = math.max(l.n * qty - have, 0)
      m.id = l.id; m.hover:Show()
      m.name:SetText(name(l.id))
      m.need:SetText(l.n * qty)
      m.have:SetText(have + alts)
      m.have:SetTextColor(unpack(have + alts >= l.n * qty and C.green or C.amber))
      m.cost:SetText(l.cost and money(l.cost * qty) or "|cffb39e7dunknown|r")
      if missing > 0 then
        if l.cost then needed = needed + l.cost / l.n * math.max(l.n * qty - have - alts, 0) else known = false end
      end
      local times = math.floor(have / l.n)
      canMake = canMake and math.min(canMake, times) or times
    else
      m.id = nil; m.hover:Hide()
      m.name:SetText(""); m.need:SetText(""); m.have:SetText(""); m.cost:SetText("")
    end
  end
  d.name:SetText(row and row.name or "")
  if not row then
    for _, fs in ipairs(d.lines) do fs:SetText("") end
    d.sub:SetText("")
    return
  end
  local r = row.recipe
  d.icon:SetTexture(GL.ItemIcon(r.item))
  local diff = DIFFICULTY[GL.Profit:Difficulty(r.spell)]
  d.sub:SetText(r.prof .. (r.skill > 0 and (" " .. r.skill) or "") .. (diff and ("  -  " .. diff[1] .. diff[2] .. "|r") or ""))
  d.lines[1]:SetText(row.cost and money(row.cost * qty) or "|cffb39e7dunknown|r")
  d.labels[2]:SetText(row.where == "vendor" and "Vendor pays" or row.tsm and "Sells for (TSM)" or "Sells for (AH)")
  d.lines[2]:SetText(row.sale and (money(row.sale * r.yield * qty) .. (r.yield ~= 1 and ("  (" .. r.yield * qty .. " items)") or ""))
    or (row.loading and "|cffb39e7dloading...|r") or (row.where == "vendor" and "|cffb39e7dvendors won't buy it|r") or "|cffb39e7dnot listed|r")
  d.lines[3]:SetText(row.profit and ((row.profit > 0 and "+" or "") .. money(row.profit * qty) .. ("  (%d%%)"):format(math.max(-999, math.min(row.roi * 100, 9999)))) or "-")
  d.lines[3]:SetTextColor(unpack(row.profit and (row.profit > 0 and C.green or C.red) or C.muted))
  d.lines[4]:SetText(not known and "|cffb39e7dunknown|r" or needed <= 0 and "|cff61db8fnothing|r" or money(needed))
  d.lines[5]:SetText(canMake and tostring(canMake) or "0")
  local able = windowCanCraft(r.spell)
  d.craft:SetAlpha(able and 1 or 0.45)
end

function UI.BuildProfit(page)
  page.modes = {}
  local function mode(label, known, x)
    local b = button(page, label, 130, 26, function() GL.settings.knownOnly = known; UI:RefreshProfit() end)
    b:SetPoint("TOPLEFT", x, 0); page.modes[known] = b
  end
  mode("All recipes", false, 0); mode("Known recipes", true, 134)
  local search = input(page, 184, "Search crafts...", function(v) craft.search = v; UI:RefreshProfit() end)
  search:SetPoint("TOPLEFT", 278, 0)
  page.search = search

  local function sorter(field)
    if craft.sort == field then craft.desc = not craft.desc
    else craft.sort, craft.desc = field, field ~= "name" end
    UI:RefreshProfit()
  end
  page.quick = {}
  -- where the crafted goods are sold
  local SELL = { ah = { "Sell to: Auction house", "vendor" }, vendor = { "Sell to: Vendor", "best" }, best = { "Sell to: Best of both", "ah" } }
  page.sellTo = button(page, "", 150, 26, function()
    GL.settings.sellTo = SELL[GL.settings.sellTo or "ah"][2]
    UI:RefreshProfit()
  end)
  page.sellTo:SetPoint("TOPLEFT", 472, 0)
  page.sellTo.SELL = SELL
  local price = button(page, "Price: high to low", 138, 26, function() sorter("cost") end)
  price:SetPoint("TOPRIGHT", -140, 0); page.quick.cost = price
  local profit = button(page, "Profit: high to low", 136, 26, function() sorter("profit") end)
  profit:SetPoint("TOPRIGHT", 0, 0); page.quick.profit = profit

  page.checks = {}
  for i, def in ipairs({ { "Profitable only", "profitableOnly" }, { "Can craft now", "canCraft" }, { "Gives skill-ups", "skillUps" } }) do
    local c = check(page, def[1], def[2], function() UI:RefreshProfit() end)
    c:SetWidth(130); c:SetPoint("TOPLEFT", (i - 1) * 140, -36); page.checks[i] = c
  end

  local head = box(page, 568, 22); head:SetPoint("TOPLEFT", 0, -62)
  page.heads = {}
  for _, col in ipairs(CCOLS) do
    local field, title, x, w, align = unpack(col)
    local h = CreateFrame("Button", nil, head); h:SetSize(w, 20); h:SetPoint("LEFT", x, 0)
    h.fs = text(h, 11, C.muted, align); h.fs:SetAllPoints(); h.title = title
    h:SetScript("OnClick", function() sorter(field) end)
    page.heads[field] = h
  end

  page.list = list(page, 568, 36, 11, function(r)
    r.mark = GL.Art.image(r, "rowhi", "BORDER", 1); r.mark:SetAllPoints(); r.mark:SetBlendMode("ADD")
    r.icon = icon(r, 24); r.icon:SetPoint("LEFT", 9, 0)
    r.cells = {}
    for _, col in ipairs(CCOLS) do
      local field, _, x, w, align = unpack(col)
      local fs = text(r, 12, C.text, align); fs:SetPoint("LEFT", x, field == "name" and 7 or 0); fs:SetWidth(w)
      r.cells[field] = fs
    end
    r.tag = text(r, 10, C.muted); r.tag:SetPoint("LEFT", 40, -8); r.tag:SetWidth(196)
    r:SetScript("OnClick", function(self) if UI.ItemClick(self.itemID) then return end craft.row, craft.qty = self.d, 1; page.list:Render(); UI:RefreshDetail() end)
  end, function(r, d)
    r.d = d
    local rc = d.recipe
    r.itemID = rc.item
    r.mark:SetShown(craft.row ~= nil and craft.row.recipe.spell == rc.spell)
    r.icon:SetTexture(GL.ItemIcon(rc.item))
    local diff = DIFFICULTY[GL.Profit:Difficulty(rc.spell)]
    r.cells.name:SetText((diff and diff[1] or "") .. d.name .. (diff and "|r" or "") .. (d.yield ~= 1 and ("  x" .. d.yield) or ""))
    local note = d.warn or (not d.cost and ("No price: " .. name(d.missing[1])))
      or (d.loading and "Loading vendor price...")
      or (GL.settings.sellTo == "vendor" and d.sale == nil and "Vendors won't buy this")
    local where = GL.settings.sellTo == "best" and d.sale and (d.where == "vendor" and "  |cff8fd0ffvendor|r" or "  |cffffd36aAH|r") or ""
    if d.tsm and d.where ~= "vendor" then where = where .. "  |cff9d8cffTSM price|r" end
    r.tag:SetText(rc.prof .. (rc.skill > 0 and (" " .. rc.skill) or "") .. where .. (note and ("  |cfffab84d" .. note .. "|r") or ""))
    r.cells.cost:SetText(money(d.cost))
    r.cells.sale:SetText(d.sale and money(d.sale)
      or (d.loading and "|cffb39e7d...|r") or (GL.settings.sellTo == "vendor" and "|cffb39e7dno vendor|r") or "|cffb39e7dnot listed|r")
    r.cells.profit:SetText(d.profit and ((d.profit > 0 and "+" or "") .. money(d.profit)) or "-")
    r.cells.profit:SetTextColor(unpack(d.profit and (d.profit > 0 and C.green or C.red) or C.muted))
  end)
  page.list:SetPoint("TOPLEFT", 0, -86)

  buildDetail(page)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", 40, -220); page.empty:SetWidth(488); page.empty:SetWordWrap(true)
  page.foot = text(page, 11, C.muted); page.foot:SetPoint("BOTTOMLEFT", 0, 2)
end

function UI:RefreshProfit(keep)
  local page = self.pages and self.pages.profit
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  for _, c in ipairs(page.checks) do c:Refresh() end
  for known, b in pairs(page.modes) do b:SetActive(known == GL.settings.knownOnly) end
  for field, h in pairs(page.heads) do
    local on = field == craft.sort
    h.fs:SetText(h.title .. (on and (craft.desc and "  v" or "  ^") or ""))
    h.fs:SetTextColor(unpack(on and C.gold or C.muted))
  end
  for field, b in pairs(page.quick) do
    local on = field == craft.sort
    b.label:SetText((field == "cost" and "Price" or "Profit") .. ((on and not craft.desc) and ": low to high" or ": high to low"))
    b:SetActive(on)
  end
  local to = GL.settings.sellTo or "ah"
  page.sellTo.label:SetText(page.sellTo.SELL[to][1])
  page.sellTo:SetActive(to ~= "ah")
  page.heads.sale.title = to == "vendor" and "Vendor pays" or to == "best" and "Best price" or "Sells for"
  page.heads.sale.fs:SetText(page.heads.sale.title .. (craft.sort == "sale" and (craft.desc and "  v" or "  ^") or ""))
  self:RefreshDetail()
  local opts = { prof = UI.prof or "All", search = craft.search, sort = craft.sort, desc = craft.desc, knownOnly = GL.settings.knownOnly, sellTo = to,
    profitOnly = GL.settings.profitableOnly, canCraft = GL.settings.canCraft, skillUps = GL.settings.skillUps }
  page.foot:SetText("Working out costs...")
  GL.Run("profit", function()
    local rows, _, matched, count = GL.Profit:Query(opts)
    page.list:Set(rows, keep)
    -- keep the selected craft, with fresh numbers
    local selected = craft.row and craft.row.recipe.spell
    craft.row = nil
    for _, row in ipairs(rows) do if row.recipe.spell == selected then craft.row = row; break end end
    craft.row = craft.row or rows[1]
    page.list:Render(); UI:RefreshDetail()
    local scanned = GL:Market().scanned > 0
    page.foot:SetText(scanned
      and (to == "vendor" and "%d crafts: %d with vendor profit worked out, %d vendors won't buy or still loading, %d missing a material price"
        or "%d crafts: %d with profit worked out, %d not listed, %d missing a material price"):format(matched, count.priced, count.unlisted, count.nomats)
      or "|cfffab84dNo scan yet. Press Scan auctions on the Flip Finder to get sale prices.|r")
    page.empty:SetShown(#rows == 0)
    page.empty:SetText((opts.knownOnly and matched == 0) and "No known recipes here yet.\nOpen your profession window once so the addon can read them."
      or (matched > 0) and "None of these crafts pass your tick boxes.\nUntick them to see everything."
      or opts.skillUps and "Skill-up colors are read from your profession window. Open it once."
      or "No crafts match these filters.")
  end)
end

-- ---------------------------------------------------------------- shopping list
local function matDeal(row)
  local id = row.id
  local e = GL.Lowest(id)
  local link = select(2, GL.ItemInfo(id))
  return { kind = "Materials", need = row.short, units = row.short, maxUnit = e and e.min or 0, key = tostring(id), itemID = id,
           itemKey = { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }, name = name(id),
           icon = GL.ItemIcon(id), link = link, quality = select(3, GL.ItemInfo(id)) or 1, detail = "For your shopping list" }
end

function UI.BuildList(page)
  local t1 = text(page, 17, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); t1:SetPoint("TOPLEFT", 0, -6); t1:SetText("Crafts to make")
  local clear = button(page, "Clear list", 90, 24, function()
    if page.clearArmed then page.clearArmed = false; Lists:Clear() else page.clearArmed = true; UI:RefreshList() end
  end)
  clear:SetPoint("TOPLEFT", 210, 0); page.clear = clear
  local track = button(page, "Track", 60, 24, function()
    local n = 0
    for _, d in ipairs(page.plan and page.plan.buy or {}) do if (d.short or 0) > 0 then GL.Tracker.Add(d.id, d.short); n = n + 1 end end
    GL:Print(n > 0 and ("Tracking %d material%s you still need."):format(n, n == 1 and "" or "s") or "You have everything on the list.")
  end)
  track:SetPoint("TOPLEFT", 140, 0)
  page.crafts = list(page, 304, 36, 11, function(r)
    r.icon = icon(r, 22); r.icon:SetPoint("LEFT", 5, 0)
    r.name = text(r, 11); r.name:SetPoint("LEFT", 32, 0); r.name:SetWidth(148)
    local less = button(r, "-", 22, 22, function() Lists:Add(r.d.recipe.spell, -1) end); less:SetPoint("LEFT", 184, 0)
    r.qty = text(r, 12, C.gold, "CENTER"); r.qty:SetPoint("LEFT", 208, 0); r.qty:SetWidth(30)
    local more = button(r, "+", 22, 22, function() Lists:Add(r.d.recipe.spell, 1) end); more:SetPoint("LEFT", 240, 0)
    local gone = button(r, "x", 22, 22, function() Lists:Add(r.d.recipe.spell, -9999) end); gone:SetPoint("LEFT", 266, 0)
    r:SetScript("OnClick", function(self) UI.ItemClick(self.itemID) end)
  end, function(r, d)
    r.d = d
    r.itemID = d.recipe.item
    r.icon:SetTexture(GL.ItemIcon(d.recipe.item)); r.name:SetText(d.recipe.name); r.qty:SetText(d.qty)
  end)
  page.crafts:SetPoint("TOPLEFT", 0, -30)

  local t2 = text(page, 17, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); t2:SetPoint("TOPLEFT", 316, -6); t2:SetText("Materials")
  local alts = check(page, "Count my alts' materials", "useAlts", function() UI:RefreshList() end)
  alts:SetWidth(170); alts:SetPoint("TOPRIGHT", 0, -4); page.alts = alts
  local head = box(page, 592, 20); head:SetPoint("TOPLEFT", 316, -28)
  for _, col in ipairs({ { "Material", 32, 160, "LEFT" }, { "Need", 196, 40, "RIGHT" }, { "Have", 240, 40, "RIGHT" },
                         { "Buy", 284, 40, "RIGHT" }, { "From", 336, 84, "LEFT" }, { "Cost", 420, 96, "RIGHT" } }) do
    local fs = text(head, 10, C.muted, col[4]); fs:SetPoint("LEFT", col[2], 0); fs:SetWidth(col[3]); fs:SetText(col[1])
  end
  page.mats = list(page, 592, 30, 11, function(r)
    r.icon = icon(r, 20); r.icon:SetPoint("LEFT", 6, 0)
    local function cell(x, w, align, color) local fs = text(r, 11, color or C.text, align); fs:SetPoint("LEFT", x, 0); fs:SetWidth(w); return fs end
    r.name, r.need, r.have = cell(32, 160, "LEFT"), cell(196, 40, "RIGHT"), cell(240, 40, "RIGHT")
    r.short, r.from, r.cost = cell(284, 40, "RIGHT", C.gold), cell(336, 84, "LEFT", C.muted), cell(420, 96, "RIGHT")
    r.buy = button(r, "Buy", 54, 22, function() GL.Buy:Open(matDeal(r.d)) end); r.buy:SetPoint("RIGHT", -4, 0); r.buy.label:SetWidth(48)
    r:SetScript("OnClick", function(self) UI.ItemClick(self.d.id) end)
  end, function(r, d)
    r.d = d
    r.icon:SetTexture(GL.ItemIcon(d.id)); r.name:SetText(name(d.id))
    local alt = GL.settings.useAlts and d.alts or 0
    r.need:SetText(d.need); r.have:SetText(d.have + alt + d.mail)
    r.short:SetText(d.short > 0 and d.short or "")
    r.from:SetText(d.source); r.from:SetTextColor(unpack(d.source == "No price" and C.amber or d.source == "You have it" and C.green or C.muted))
    r.cost:SetText(d.cost and d.cost > 0 and money(d.cost) or "")
    r.buy:SetShown(d.source == "Auction")
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(d.id)
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(("This character (bags and bank): %d"):format(d.have), 1, 1, 1)
      local _, who = Lists:Alts(d.id)
      for _, a in ipairs(who) do GameTooltip:AddLine(("%s: %d"):format(a.name, a.n), 1, 1, 1) end
      if d.mail > 0 then GameTooltip:AddLine(("Bought, still in the mail: %d"):format(d.mail), 1, 1, 1) end
      GameTooltip:Show()
    end
  end)
  page.mats:SetPoint("TOPLEFT", 316, -50)

  page.total = text(page, 12, C.text); page.total:SetPoint("TOPLEFT", 316, -392); page.total:SetWidth(592)
  page.profit = text(page, 12, C.text); page.profit:SetPoint("TOPLEFT", 316, -412); page.profit:SetWidth(592)
  -- buying from a vendor takes two clicks, like every purchase here
  page.vendor = button(page, "", 300, 28, function()
    local rows = Lists:AtVendor(page.plan)
    if #rows == 0 then return end
    if page.vendorArmed and GetTime() >= page.vendorArmed then
      page.vendorArmed = nil
      Lists:BuyFromVendor(rows)
      UI:RefreshList(true)
    else page.vendorArmed = GetTime() + 0.5; UI:RefreshList(true) end
  end)
  page.vendor:SetPoint("TOPLEFT", 316, -436)
  page.export = button(page, "", 150, 28, function()
    local items = {}
    for _, d in ipairs(page.plan and page.plan.buy or {}) do
      if d.source == "Auction" and (d.short or 0) > 0 then items[#items + 1] = { id = d.id, n = d.short } end
    end
    GL.Export.Send(items, "Gilded Ledger crafts")
  end)
  page.export:SetPoint("TOPRIGHT", 0, -436)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", 360, -150); page.empty:SetWidth(500); page.empty:SetWordWrap(true)
  page.empty:SetText("Your list is empty.\nPick a craft on Crafting Profit and press Add to shopping list.")
end

function UI:RefreshList(keep)
  local page = self.pages and self.pages.list
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  Lists:Snapshot()
  local plan = Lists:Plan()
  page.plan = plan
  page.alts:Refresh()
  page.crafts:Set(plan.crafts, true)
  page.mats:Set(plan.buy, true)
  page.empty:SetShown(#plan.crafts == 0)
  page.clear.label:SetText(page.clearArmed and "Really clear?" or "Clear list")
  page.total:SetText(#plan.crafts == 0 and "" or ("Gold needed: %s  (auction %s, vendor %s)%s"):format(GL.Money(plan.spend, true),
    GL.Money(plan.auction, true), GL.Money(plan.vendor, true), plan.unknown > 0 and ("  |cfffab84d+" .. plan.unknown .. " with no price|r") or ""))
  page.profit:SetText(#plan.crafts == 0 and "" or plan.sales > 0 and ("Selling the results at today's lowest price brings in %s"):format(GL.Money(plan.sales, true))
    or "None of the results are listed, so there is no sale estimate.")
  local exportTo = GL.Export.Label()
  page.export:SetShown(exportTo ~= nil and #plan.crafts > 0)
  if exportTo then page.export.label:SetText(exportTo) end
  local rows, total = Lists:AtVendor(plan)
  page.vendor:SetShown(#rows > 0)
  if #rows > 0 then
    page.vendor.label:SetText((page.vendorArmed and "Confirm: spend " or ("Buy " .. #rows .. " from this vendor: ")) .. GL.Money(total, true))
    page.vendor:SetActive(page.vendorArmed ~= nil)
  else page.vendorArmed = nil end
end

GL:On("LIST_CHANGED", function()
  if not (UI.frame and UI.frame:IsShown()) then return end
  UI:UpdateNav()
  if UI.current == "list" then UI:RefreshList(true)
  elseif UI.current == "profit" then UI:RefreshDetail() end
end)

-- open Crafting Profit searching for one craft (the search box in the header uses it)
function UI.ShowCraft(name)
  craft.search = name or ""
  UI:Show("profit")
  local page = UI.pages.profit
  if page and page.search then page.search:SetText(craft.search); page.search.hint:SetShown(craft.search == "") end
  UI:RefreshProfit()
end
