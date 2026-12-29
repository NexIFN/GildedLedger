-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Merchant's Favor page. (The Library and Undermine Reals are in WorldTabUI.lua since 2.92.0.)
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local CO = GL.Collect
local kit = UI.kit
local C, text, icon, button, input, list = kit.C, kit.text, kit.icon, kit.button, kit.input, kit.list
local W = 908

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
    r.itemID = d.bundle and d.bundle[1] or d.id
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
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(d.id); GameTooltip:AddLine(" ")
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

UI.AddPage("favor", "Merchant's Favor", "craft", UI.BuildFavor, function() UI:RefreshFavor() end)
GL:On("FAVOR_CHANGED", function() if UI.current == "favor" then UI:RefreshFavor() end end)

function UI.ShowFavor(prof) fav.prof = prof; UI:Show("favor"); UI:RefreshFavor() end
