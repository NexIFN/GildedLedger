-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Library, Undermine Reals and Merchant's Favor pages (under More).
local _, GL = ...
local UI = GL.UI
local CO = GL.Collect
local kit = UI.kit
local C, box, text, icon, button, input, list, check = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.input, kit.list, kit.check
local W = 908

local function head(page, y, cols)
  local h = box(page, cols.w or W, 22); h:SetPoint("TOPLEFT", cols.x or 0, y)
  for _, c in ipairs(cols) do
    local fs = text(h, 10, C.muted, c[4] or "LEFT"); fs:SetPoint("LEFT", c[2], 0); fs:SetWidth(c[3]); fs:SetText(c[1])
  end
  return h
end

-- ------------------------------------------------------------------ Library Books
local lib = { missingOnly = false }
function UI.BuildLibrary(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Library Books")
  page.count = text(page, 12, C.text); page.count:SetPoint("TOPLEFT", 150, -8); page.count:SetWidth(360)
  page.alerts = check(page, "Tell me when one is nearby", "bookAlerts", function() CO.ApplyAlerts() end)
  page.alerts:SetWidth(200); page.alerts:SetPoint("TOPRIGHT", -170, -6)
  page.filter = button(page, "", 150, 24, function() lib.missingOnly = not lib.missingOnly; UI:RefreshLibrary() end)
  page.filter:SetPoint("TOPRIGHT", 0, -2)
  head(page, -34, { { "Book", 34, 300 }, { "Where", 350, 260 }, { "", 620, 120 } })
  page.list = list(page, W, 32, 12, function(r)
    r.icon = icon(r, 22); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 34, 0); r.name:SetWidth(310)
    r.where = text(r, 11, C.muted); r.where:SetPoint("LEFT", 350, 0); r.where:SetWidth(260)
    r.state = text(r, 11, C.text); r.state:SetPoint("LEFT", 620, 0); r.state:SetWidth(150)
    r.go = button(r, "Go", 50, 22, function() CO.GoTo(r.d.name, r.d.points, "Pick up " .. r.d.name) end); r.go:SetPoint("RIGHT", -6, 0); r.go.label:SetWidth(46)
  end, function(r, b)
    r.d = b
    r.icon:SetTexture(GL.ItemIcon(b.item))
    r.name:SetText(b.name)
    local p = GL.Nav.Nearest(b.points or {})
    r.where:SetText(p and (("%s  %s"):format(GL.Nav.MapName(p) or "?", GL.Nav.Coords(p))) or "|cffb39e7dunknown|r")
    local s = CO.BookState(b)
    r.state:SetText(s == "done" and "|cff73e68cTurned in|r" or s == "bags" and "|cffffd36aIn your bags|r" or "|cffb39e7dNot found yet|r")
    r.go:SetShown(s == "missing" and #(b.points or {}) > 0)
  end)
  page.list:SetPoint("TOPLEFT", 0, -58)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOP", 0, -200); page.empty:SetWidth(600); page.empty:SetWordWrap(true)
  local rt = text(page, 13, C.gold); rt:SetPoint("TOPLEFT", 0, -452); rt:SetText("The librarian's rewards")
  page.tiers = {}
  for i = 1, 3 do
    local row = CreateFrame("Frame", nil, page); row:SetSize(W - 20, 18); row:SetPoint("TOPLEFT", 10, -456 - i * 20)
    local l = text(row, 11, C.text); l:SetPoint("LEFT"); l:SetWidth(W - 20)
    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self)
      local t = (GL.BOOK_REWARD_TIERS or {})[i]
      if not t then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(t.quest, 1, 0.82, 0)
      for _, it in ipairs(t.items or {}) do GameTooltip:AddDoubleLine(it[2], it[4] or "", 1, 1, 1, 0.7, 0.7, 0.7) end
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    page.tiers[i] = l
  end
end
-- one line per reward tier: books, quest, the items to choose from, done or not
function UI.BookTierLine(t, got)
  local items = {}
  for i, it in ipairs(t.items or {}) do
    items[i] = ("%s%s|r"):format(ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it[3]] and ITEM_QUALITY_COLORS[it[3]].hex or "|cffffffff", it[2])
  end
  local done = GL.World and GL.World.Done and GL.World.Done(t.questID)
  local n = tonumber(t.books:match("%d+")) or 0
  local state = done and "|cff73e68cdone|r" or (got or 0) >= n and "|cffffd36aready to turn in|r" or ("|cffb39e7d%d / %d|r"):format(got or 0, n)
  return ("%s  -  %s (level %d):  %s   %s"):format(t.books, t.quest, t.req or 1, table.concat(items, " or "), state)
end
function UI:RefreshLibrary()
  local page = self.pages and self.pages.library
  if not page or not page:IsShown() then return end
  page.alerts:Refresh()
  page.filter.label:SetText(lib.missingOnly and "Show all" or "Only missing ones")
  CO.Books(function(books)
    if not page:IsShown() then return end
    local got, have, n = CO.BookCounts(books)
    page.count:SetText(n > 0 and ("%d of %d turned in,  %d in your bags"):format(got, n, have) or "")
    local rows = {}
    for _, b in ipairs(books) do if not lib.missingOnly or CO.BookState(b) == "missing" then rows[#rows + 1] = b end end
    page.list:Set(rows, true)
    for i, l in ipairs(page.tiers) do
      local t = (GL.BOOK_REWARD_TIERS or {})[i]
      l:SetText(t and UI.BookTierLine(t, got) or "")
    end
    page.empty:SetShown(n == 0)
    page.empty:SetText(CO.noDB and "Install Questie: the books, the librarian and where each book lies come from its database."
      or "No Library Books found in Questie's database.")
  end)
end

-- ------------------------------------------------------------------ Undermine Reals
function UI.BuildReals(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Tarnished Undermine Reals")
  page.count = text(page, 12, C.text); page.count:SetPoint("TOPLEFT", 260, -8); page.count:SetWidth(400)
  page.go = button(page, "Go to the vendor", 140, 24, function()
    local v = CO.RealsData().vendor
    local pts = v and v.id and GL.Nav.Points("npc", v.id, v.name) or {}
    if #pts == 0 then GL:Print("Pix Xizzix in Booty Bay sells the rewards. Open his window once and I'll remember where he is."); return end
    CO.GoTo(v.name or "the vendor", pts, "Spend your Reals")
  end)
  page.go:SetPoint("TOPRIGHT", 0, -2)
  local t1 = text(page, 13, C.gold); t1:SetPoint("TOPLEFT", 0, -38); t1:SetText("Bosses that give them")
  page.bosses = list(page, 300, 30, 14, function(r)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 8, 0); r.name:SetWidth(200)
    r.today = text(r, 11, C.muted, "RIGHT"); r.today:SetPoint("RIGHT", -10, 0); r.today:SetWidth(90)
  end, function(r, d)
    r.name:SetText(d.name)
    r.today:SetText(d.got and "|cff73e68cgot today|r" or ("%d a day"):format(d.n))
  end)
  page.bosses:SetPoint("TOPLEFT", 0, -60)
  local t2 = text(page, 13, C.gold); t2:SetPoint("TOPLEFT", 316, -38); t2:SetText("What they buy")
  page.rewards = list(page, W - 316, 30, 14, function(r)
    r.icon = icon(r, 20); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 32, 0); r.name:SetWidth(330)
    r.cost = text(r, 12, C.gold, "RIGHT"); r.cost:SetPoint("LEFT", 370, 0); r.cost:SetWidth(70)
    r.can = text(r, 11, C.muted); r.can:SetPoint("LEFT", 452, 0); r.can:SetWidth(130)
  end, function(r, d)
    r.icon:SetTexture(GL.ItemIcon(d.id)); r.name:SetText(d.name or GL.ItemName(d.id))
    r.cost:SetText(d.cost and ((d.seen and "%d" or "|cffb39e7d~%d|r"):format(d.cost)) or "|cffb39e7d?|r")
    r.can:SetText(not d.cost and "" or d.cost <= CO.RealCount() and "|cff73e68cyou can buy it|r" or ("%d more"):format(d.cost - CO.RealCount()))
    r.tip = function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(d.id); GameTooltip:Show() end
  end)
  page.rewards:SetPoint("TOPLEFT", 316, -60)
  page.empty = text(page, 12, C.muted); page.empty:SetPoint("TOPLEFT", 330, -110); page.empty:SetWidth(540); page.empty:SetWordWrap(true)
  page.empty:SetText("Open Pix Xizzix's window in Booty Bay once: his rewards and what they cost are remembered here.")
  page.noBoss = text(page, 12, C.muted); page.noBoss:SetPoint("TOPLEFT", 10, -110); page.noBoss:SetWidth(280); page.noBoss:SetWordWrap(true)
  page.noBoss:SetText("Each boss you loot a Real from is noted here, and whether it gave yours today.")
end
function UI:RefreshReals()
  local page = self.pages and self.pages.reals
  if not page or not page:IsShown() then return end
  local r, d = CO.RealsData(), CO.MyReals()
  page.count:SetText(("You have |cffffd36a%d|r.   Today: +%d"):format(CO.RealCount(), d.total))
  local bosses = {}
  for id, b in pairs(r.bosses) do bosses[#bosses + 1] = { id = id, name = b.name or ("Creature " .. id), n = b.n or 1, got = d.got[id] } end
  table.sort(bosses, function(a, b) return a.name < b.name end)
  page.bosses:Set(bosses, true)
  page.noBoss:SetShown(#bosses == 0)
  -- every reward Pix sells (Data\RealRewards.lua; ~ = a players' guide price until you've seen his window)
  local rewards, seen = {}, {}
  for id, cost in pairs(r.costs) do rewards[#rewards + 1] = { id = id, cost = cost, seen = true }; seen[id] = true end
  for _, x in ipairs(GL.REAL_REWARDS or {}) do
    if not seen[x[1]] then rewards[#rewards + 1] = { id = x[1], name = x[2], cost = x[5], seen = false } end
  end
  table.sort(rewards, function(a, b)
    if (a.cost or 1e9) ~= (b.cost or 1e9) then return (a.cost or 1e9) < (b.cost or 1e9) end
    return a.id < b.id
  end)
  page.rewards:Set(rewards, true)
  page.empty:SetShown(#rewards == 0)
end

-- ------------------------------------------------------------------ Merchant's Favor
local fav = { want = 500 }
local FAVOR_PROFS = { "All", "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring", "Cooking" }
function UI.BuildFavor(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Merchant's Favor")
  page.balance = text(page, 12, C.text); page.balance:SetPoint("TOPLEFT", 170, -8); page.balance:SetWidth(200)
  local wl = text(page, 11, C.muted); wl:SetPoint("TOPLEFT", 380, -9); wl:SetText("Favor I want")
  page.want = input(page, 64, "500", function(v) fav.want = math.max(0, math.min(6000, tonumber(v) or 0)) end, true)
  page.want:SetPoint("TOPLEFT", 456, -2)
  page.work = button(page, "Cheapest way", 120, 24, function() fav.plan = CO.FavorPlan(fav.want); UI:RefreshFavor() end)
  page.work:SetPoint("TOPLEFT", 528, -2)
  page.bonus = UI.kit.check(page, "Performance Bonus (+15%)", "favorBonus", function() if fav.plan then fav.plan = CO.FavorPlan(fav.want) end; UI:RefreshFavor() end)
  page.bonus:SetPoint("TOPLEFT", 300, -36); page.bonus:SetWidth(240)
  page.export = button(page, "", 130, 24, function()
    local items = {}
    for id, n in pairs(fav.plan and fav.plan.buy or {}) do items[#items + 1] = { id = id, n = n } end
    GL.Export.Send(items, "Gilded Ledger Favor")
  end)
  page.export:SetPoint("TOPRIGHT", 0, -2)
  local t1 = text(page, 13, C.gold); t1:SetPoint("TOPLEFT", 0, -38); t1:SetText("The cheapest way there")
  page.plan = list(page, 560, 30, 7, function(r)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 8, 0); r.name:SetWidth(220)
    r.bundle = text(r, 11, C.muted); r.bundle:SetPoint("LEFT", 232, 0); r.bundle:SetWidth(200)
    r.cost = text(r, 12, C.text, "RIGHT"); r.cost:SetPoint("RIGHT", -10, 0); r.cost:SetWidth(110)
  end, function(r, d)
    r.name:SetText(("%d x %s"):format(d.n, d.name or "Crate"))
    r.bundle:SetText(d.bundle and ("each with %d %s"):format(d.bundle[2], GL.ItemName(d.bundle[1])) or "")
    r.cost:SetText(GL.Money(d.cost, true))
  end)
  page.plan:SetPoint("TOPLEFT", 0, -60)
  page.result = text(page, 12, C.text); page.result:SetPoint("TOPLEFT", 0, -276); page.result:SetWidth(560); page.result:SetWordWrap(true)
  local t2 = text(page, 13, C.gold); t2:SetPoint("TOPLEFT", 0, -318); t2:SetText("Crates and their cheapest bundle")
  page.crates = list(page, 560, 30, 7, function(r)
    r.icon = icon(r, 20); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 32, 0); r.name:SetWidth(230)
    r.favor = text(r, 12, C.gold, "RIGHT"); r.favor:SetPoint("LEFT", 268, 0); r.favor:SetWidth(80)
    r.bundles = text(r, 11, C.muted); r.bundles:SetPoint("LEFT", 360, 0); r.bundles:SetWidth(190)
  end, function(r, d)
    r.icon:SetTexture(GL.ItemIcon(d.id)); r.name:SetText(d.c.name or GL.ItemName(d.id))
    local fv, guess = CO.CrateFavor(d.id, d.c)
    r.favor:SetText(fv and (guess and ("|cffb39e7d~%d Favor|r"):format(fv) or (fv .. " Favor")) or "|cffb39e7d? Favor|r")
    local cb, cost = CO.CheapestBundle(d.c)
    r.bundles:SetText(cb and ("%d %s, %s"):format(cb[2], GL.ItemName(cb[1]) or "?", GL.Money(cost, true))
      or d.c.bundles and ("%d bundle choice%s"):format(#d.c.bundles, #d.c.bundles == 1 and "" or "s") or "|cffb39e7dbundles not read yet|r")
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(d.c.name or "Crate", 1, 0.82, 0)
      if d.c.tier then GameTooltip:AddLine(({ "Apprentice", "Journeyman", "Expert", "Artisan" })[d.c.tier] .. (d.c.kind == "c" and ", crafted goods" or ", gathered goods"), 0.7, 0.7, 0.7) end
      GameTooltip:AddLine("Any one bundle fills it:", 0.9, 0.79, 0.55)
      for _, b in ipairs(d.c.bundles or {}) do
        local p = GL.AuctionPrice and GL.AuctionPrice(b[1])
        GameTooltip:AddDoubleLine(("%d %s"):format(b[2], GL.ItemName(b[1])), p and GL.Money(p * b[2], true) or "no price", 1, 1, 1, 0.9, 0.9, 0.9)
      end
      if not d.c.favor then GL.UI.TipNote((guess and "~ is the reported reward for this kind of crate. " or "")
        .. "Hand one in and the Favor it brings is remembered.") end
      GameTooltip:Show()
    end
  end)
  page.crates:SetPoint("TOPLEFT", 0, -340)
  local t3 = text(page, 13, C.gold); t3:SetPoint("TOPLEFT", 576, -38); t3:SetText("What Favor buys")
  page.prof = button(page, "", 130, 22, function()
    local i = 1
    for k, v in ipairs(FAVOR_PROFS) do if v == fav.prof then i = k end end
    fav.prof = FAVOR_PROFS[i % #FAVOR_PROFS + 1]
    if fav.prof == "All" then fav.prof = nil end
    UI:RefreshFavor()
  end)
  page.prof:SetPoint("TOPRIGHT", 0, -34)
  page.rewards = list(page, W - 576, 30, 14, function(r)
    r.icon = icon(r, 20); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 11); r.name:SetPoint("LEFT", 32, 0); r.name:SetWidth(200)
    r.skill = text(r, 10, C.muted, "RIGHT"); r.skill:SetPoint("RIGHT", -62, 0); r.skill:SetWidth(40)
    r.cost = text(r, 11, C.gold, "RIGHT"); r.cost:SetPoint("RIGHT", -10, 0); r.cost:SetWidth(50)
  end, function(r, d)
    r.icon:SetTexture(d.id and GL.ItemIcon(d.id) or "Interface\\Icons\\INV_Scroll_03"); r.name:SetText(d.name)
    r.skill:SetText(d.skill or "")
    local bal = CO.FavorBalance() or 0
    r.cost:SetText((d.cost <= bal and "|cff73e68c%d|r" or "%d"):format(d.cost))
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      if d.id then GameTooltip:SetItemByID(d.id) else GameTooltip:AddLine(d.item, 1, 0.82, 0) end
      if d.prof then GameTooltip:AddLine(("%s %d,  %d Merchant's Favor"):format(d.prof, d.skill or 0, d.cost), 1, 1, 1) end
      local who = d.prof and CO.Quartermaster(d.prof)
      if who then UI.TipNote("Sold by " .. who .. (d.seen and "" or ". Cost as reported; checked when you open their window.")) end
      GameTooltip:Show()
    end
  end)
  page.rewards:SetPoint("TOPLEFT", 576, -60)
  page.note = text(page, 11, C.muted); page.note:SetPoint("TOPLEFT", 590, -110); page.note:SetWidth(300); page.note:SetWordWrap(true)
  page.note:SetText("Open a profession quartermaster's window once: what they sell for Favor is remembered here.")
  page.qm = button(page, "Quartermaster", 156, 24, function()
    local who, p = CO.Quartermaster(fav.prof or "Alchemy")
    if fav.prof == nil then
      local hub = CO.Hub(); who = hub and hub.name; p = hub and hub.x and { map = GL.Nav.MapByName(hub.zone), x = hub.x / 100, y = hub.y / 100 }
      if p and not p.map then p = nil end
    end
    CO.GoTo(who or "the quartermaster", p and { p } or nil, fav.prof and (fav.prof .. " quartermaster") or "Trade hub")
  end)
  page.qm:SetPoint("TOPLEFT", 576, -486)
  page.handin = button(page, "Hand in crates", 156, 24, function()
    local who, p = CO.HandIn()
    CO.GoTo(who or "the supply representative", p and { p } or nil, "Hand in your crates")
  end)
  page.handin:SetPoint("TOPRIGHT", 0, -486)
  page.hub = text(page, 11, C.muted); page.hub:SetPoint("TOPLEFT", 576, -516); page.hub:SetWidth(W - 576); page.hub:SetWordWrap(true)
  page.crateNote = text(page, 11, C.muted); page.crateNote:SetPoint("TOPLEFT", 10, -380); page.crateNote:SetWidth(540); page.crateNote:SetWordWrap(true)
end
function UI.TipNote(t) GameTooltip:AddLine(t, 0.7, 0.7, 0.7, true) end
function UI:RefreshFavor()
  local page = self.pages and self.pages.favor
  if not page or not page:IsShown() then return end
  local bal = CO.FavorBalance()
  page.balance:SetText(bal and ("You have |cffffd36a%d|r Favor"):format(bal) or "")
  page.bonus:Refresh()
  page.want:SetText(tostring(fav.want))
  CO.FavorData()
  local p = fav.plan
  page.plan:Set(p and p.rows or {}, true)
  page.result:SetText(not p and "Enter the Favor you want and press Cheapest way." or #p.rows == 0 and
    "|cfffab84dNo crate can be planned yet: I need a crate's bundles (have one in your bags) and auction prices.|r"
    or ("%d Favor for %s%s%s%s"):format(p.favor, GL.Money(p.cost, true), p.label and ("  |cff73e68c(+%d from your first crate's Shipping Label)|r"):format(p.label) or "", p.short and "  |cfffab84d(the auction house ran short before your target)|r" or "",
      p.estimated and "  |cffb39e7d(some crates' Favor is the reported amount: hand one in to confirm)|r" or ""))
  local exportTo = GL.Export.Label()
  page.export:SetShown(exportTo ~= nil and p ~= nil and next(p.buy or {}) ~= nil)
  if exportTo then page.export.label:SetText(exportTo) end
  local crates = {}
  for id, c in pairs(CO.AllCrates()) do crates[#crates + 1] = { id = id, c = c } end
  table.sort(crates, function(a, b)
    if (a.c.tier or 0) ~= (b.c.tier or 0) then return (a.c.tier or 0) < (b.c.tier or 0) end
    return (a.c.name or "") < (b.c.name or "")
  end)
  page.crates:Set(crates, true)
  page.crateNote:SetShown(#crates == 0)
  local rewards = CO.FavorRecipes(fav.prof)
  page.rewards:Set(rewards, true)
  page.note:SetShown(#rewards == 0)
  page.prof.label:SetText(fav.prof or "All professions")
  local qm = fav.prof and CO.Quartermaster(fav.prof)
  page.qm.label:SetText(fav.prof and "Quartermaster" or "Trade hub")
  local hub, handin = CO.Hub(), CO.HandIn()
  page.hub:SetText(hub and ("%s, %s (%s). Hand crates in to %s%s."):format(hub.name, hub.place, hub.zone, handin or "?",
    qm and (";  " .. fav.prof .. " recipes: " .. qm) or "") or "")
  local steps = {}
  for i, st in ipairs(GL.CRATE_STEPS or {}) do steps[i] = i .. ". " .. st end
  page.crateNote:SetText("Waylaid Crates in your bags are read here, with the bundles each one takes.\n" .. table.concat(steps, "\n"))
end

UI.AddPage("library", "Library Books", "list", UI.BuildLibrary, function() UI:RefreshLibrary() end)
UI.AddPage("reals", "Undermine Reals", "sell", UI.BuildReals, function() UI:RefreshReals() end)
UI.AddPage("favor", "Merchant's Favor", "craft", UI.BuildFavor, function() UI:RefreshFavor() end)
GL:On("REALS_CHANGED", function() if UI.current == "reals" then UI:RefreshReals() end end)
GL:On("FAVOR_CHANGED", function() if UI.current == "favor" then UI:RefreshFavor() end end)

function UI.ShowFavor(prof) fav.prof = prof; UI:Show("favor"); UI:RefreshFavor() end
