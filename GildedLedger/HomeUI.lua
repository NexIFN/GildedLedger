-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Home: the front page of your ledger. Who you are, your balance and how it moved over two weeks, this
-- week's book (bought, sold, net), the best ways to make gold right now, and your professions.
local _, GL = ...
local UI = GL.UI
local kit = UI.kit
local C, box, text, icon, button, tex = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.tex
local Art, Chars = GL.Art, GL.Chars
local PATH = "Interface\\AddOns\\GildedLedger\\Media\\"

-- a small heading in the ledger's hand
local function caps(parent, label, size)
  local fs = text(parent, size or 13, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); fs:SetText(label); fs:SetWidth(260)
  return fs
end
UI.caps = caps

-- a progress bar: a dark track, a metal fill, an optional second fill (rested)
function UI.Bar(parent, w, h)
  local b = box(parent, w, h, "field")
  b.fill = Art.image(b, "barfill", "ARTWORK"); b.fill:SetPoint("LEFT", 2, 0); b.fill:SetHeight(h - 4)
  b.extra = b:CreateTexture(nil, "ARTWORK", nil, -1); b.extra:SetPoint("LEFT", b.fill, "RIGHT"); b.extra:SetHeight(h - 4)
  b.extra:SetColorTexture(0.35, 0.55, 1, 0.55); b.extra:Hide()
  function b:Set(frac, extraFrac)
    frac = math.max(0, math.min(frac or 0, 1))
    self.fill:SetShown(frac > 0); self.fill:SetWidth(math.max(1, (w - 4) * frac))
    local e = math.max(0, math.min(extraFrac or 0, 1 - frac))
    self.extra:SetShown(e > 0); self.extra:SetWidth(math.max(1, (w - 4) * e))
  end
  return b
end

-- a ruled ledger line: label .......... value
function UI.LedgerLine(parent, x, y, w, label)
  local l = text(parent, 12, C.muted); l:SetPoint("TOPLEFT", x, y); l:SetText(label)
  local v = text(parent, 12, C.text, "RIGHT"); v:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + w, y); v:SetWidth(w * 0.55)
  local dots = parent:CreateTexture(nil, "BORDER"); dots:SetTexture(PATH .. "leader", "REPEAT", "REPEAT")
  dots:SetPoint("TOPLEFT", x + 4, y - 9); dots:SetSize(w - 8, 4); dots:SetTexCoord(0, (w - 8) / 64, 0, 0.5)
  Art.tint(dots, C.goldDim); dots:SetAlpha(0.6)
  return v, l
end

function UI.BuildHome(page)
  local W = 908
  -- who you are
  local who = box(page, 300, 126, "card"); who:SetPoint("TOPLEFT", 0, 0)
  page.portrait = who:CreateTexture(nil, "ARTWORK"); page.portrait:SetSize(64, 64); page.portrait:SetPoint("TOPLEFT", 16, -16)
  page.portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local ring = Art.image(who, "iconframe", "OVERLAY"); ring:SetPoint("CENTER", page.portrait, "CENTER"); ring:SetSize(80, 80)
  page.name = text(who, 20, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.name:SetPoint("TOPLEFT", 94, -16); page.name:SetWidth(196)
  page.line = text(who, 12, C.text); page.line:SetPoint("TOPLEFT", 94, -42); page.line:SetWidth(196)
  page.zone = text(who, 11, C.muted); page.zone:SetPoint("TOPLEFT", 94, -60); page.zone:SetWidth(196)
  page.xp = UI.Bar(who, 268, 12); page.xp:SetPoint("TOPLEFT", 16, -92)
  page.xpText = text(who, 10, C.muted); page.xpText:SetPoint("TOPLEFT", 16, -108); page.xpText:SetWidth(268)

  -- the balance and how it moved
  local bal = box(page, W - 312, 126, "card"); bal:SetPoint("TOPLEFT", 312, 0)
  page.bal = bal
  local bl = caps(bal, "Balance", 14); bl:SetPoint("TOPLEFT", 16, -12)
  page.gold = text(bal, 24, C.text); page.gold:SetPoint("TOPLEFT", 16, -40); page.gold:SetWidth(220)
  page.change = text(bal, 12, C.muted); page.change:SetPoint("TOPLEFT", 16, -74); page.change:SetWidth(220)
  page.changeNote = text(bal, 10, C.muted); page.changeNote:SetPoint("TOPLEFT", 16, -108); page.changeNote:SetWidth(220)
  -- gold on its way: auction sales not delivered yet, and what's in the mailbox
  page.mail = text(bal, 11, C.gold); page.mail:SetPoint("TOPLEFT", 16, -90); page.mail:SetWidth(228)
  -- two weeks as beads on threads: one bead per day at that day's balance
  local CX, CW, CH = 250, W - 312 - 270, 84
  page.chartX, page.chartW, page.chartH = CX, CW, CH
  local floorLine = tex(bal, C.goldDim); floorLine:SetPoint("TOPLEFT", CX, -18 - CH); floorLine:SetSize(CW, 1)
  page.beads = {}
  for i = 1, 14 do
    local b = {}
    b.thread = bal:CreateTexture(nil, "BORDER"); b.thread:SetWidth(1); b.thread:SetColorTexture(1, 1, 1, 1); Art.tint(b.thread, C.goldDim)
    b.bead = Art.image(bal, "iconframe", "ARTWORK"); b.bead:SetSize(9, 9)
    b.day = text(bal, 9, C.muted, "CENTER"); b.day:SetWidth(24)
    page.beads[i] = b
  end
  page.hiLabel = text(bal, 9, C.muted, "RIGHT"); page.hiLabel:SetPoint("TOPRIGHT", bal, "TOPLEFT", CX - 4, -14); page.hiLabel:SetWidth(80)
  page.loLabel = text(bal, 9, C.muted, "RIGHT"); page.loLabel:SetPoint("TOPRIGHT", bal, "TOPLEFT", CX - 4, -12 - CH); page.loLabel:SetWidth(80)

  -- this week's book
  local book = box(page, 300, 214, "card"); book:SetPoint("TOPLEFT", 0, -138)
  local hl = caps(book, "This week's book", 14); hl:SetPoint("TOPLEFT", 16, -12)
  page.lines = {}
  for i, label in ipairs({ "Bought", "Sold (after the cut)", "Net trade", "Bag space", "Durability", "Rested" }) do
    page.lines[label] = UI.LedgerLine(book, 16, -42 - (i - 1) * 27, 268, label)
  end

  -- the best ways to make gold right now, and what's worth doing next
  local HW = math.floor((W - 312 - 12) / 2)
  local opp = box(page, HW, 214, "card"); opp:SetPoint("TOPLEFT", 312, -138)
  local ol = caps(opp, "Gold right now", 14); ol:SetPoint("TOPLEFT", 16, -12)
  page.oppNote = text(opp, 10, C.muted, "RIGHT"); page.oppNote:SetPoint("TOPRIGHT", -14, -16); page.oppNote:SetWidth(150)
  page.opps = {}
  local function row(parent, i, w)
    local r = CreateFrame("Button", nil, parent); r:SetSize(w - 24, 28); r:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 29)
    r.hi = Art.image(r, "rowhi", "BACKGROUND"); r.hi:SetAllPoints(); r.hi:SetBlendMode("ADD"); r.hi:Hide()
    r.icon = icon(r, 20); r.icon:SetPoint("LEFT", 4, 0)
    r.name = text(r, 12); r.name:SetPoint("TOPLEFT", 32, -1); r.name:SetWidth(w - 150); r.name:SetWordWrap(false)
    r.kind = text(r, 9, C.muted); r.kind:SetPoint("BOTTOMLEFT", 32, 1); r.kind:SetWidth(w - 70); r.kind:SetWordWrap(false)
    r:SetScript("OnEnter", function(self) self.hi:Show() end)
    r:SetScript("OnLeave", function(self) self.hi:Hide() end)
    return r
  end
  for i = 1, 6 do
    local r = row(opp, i, HW)
    r.profit = text(r, 12, C.green, "RIGHT"); r.profit:SetPoint("TOPRIGHT", -6, -2); r.profit:SetWidth(100)
    r:SetScript("OnClick", function(self) if self.go then UI:Select(self.go) end end)
    page.opps[i] = r
  end
  local nxt = box(page, HW, 214, "card"); nxt:SetPoint("TOPLEFT", 312 + HW + 12, -138)
  local nl = caps(nxt, "Up next", 14); nl:SetPoint("TOPLEFT", 16, -12)
  page.nextNote = text(nxt, 10, C.muted, "RIGHT"); page.nextNote:SetPoint("TOPRIGHT", -14, -16); page.nextNote:SetWidth(150)
  page.next = {}
  for i = 1, 6 do
    local r = row(nxt, i, HW)
    r.name:SetWidth(HW - 70)
    r:SetScript("OnClick", function(self) if self.go then self.go() end end)
    page.next[i] = r
  end
  page.nextEmpty = text(nxt, 12, C.muted); page.nextEmpty:SetPoint("TOPLEFT", 18, -44); page.nextEmpty:SetWidth(HW - 36); page.nextEmpty:SetWordWrap(true)
  page.nextEmpty:SetText("Nothing waiting. Talent points, dungeons for your level, cooldowns, books, Favor and flight paths show up here.")

  -- professions
  local pro = box(page, W, 184, "card"); pro:SetPoint("TOPLEFT", 0, -364)
  local pl = caps(pro, "Professions", 14); pl:SetPoint("TOPLEFT", 16, -12)
  page.profs = {}
  for i = 1, 6 do
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    local px, py = 16 + col * (W / 2), -44 - row * 46
    local r = {}
    r.icon = icon(pro, 26); r.icon:SetPoint("TOPLEFT", px, py)
    r.name = text(pro, 13); r.name:SetPoint("TOPLEFT", px + 36, py - 1); r.name:SetWidth(150)
    r.rank = text(pro, 10, C.muted); r.rank:SetPoint("TOPLEFT", px + 36, py - 17); r.rank:SetWidth(150)
    r.bar = UI.Bar(pro, 120, 12); r.bar:SetPoint("TOPLEFT", px + 180, py - 7)
    r.val = text(pro, 11, C.text, "RIGHT"); r.val:SetPoint("TOPLEFT", px + 304, py - 6); r.val:SetWidth(60)
    r.go = button(pro, "Level it", 64, 22, function() if r.prof then UI:Select("level"); UI:PickProfession(r.prof) end end)
    r.go:SetPoint("TOPLEFT", px + 0, py - 30); r.go:Hide()
    r.train = button(pro, "Trainer", 64, 22, function() if r.name:GetText() then UI:FindTrainer(r.name:GetText()) end end)
    r.train:Hide()
    page.profs[i] = r
  end
  page.noProfs = text(pro, 12, C.muted); page.noProfs:SetPoint("TOPLEFT", 16, -46); page.noProfs:SetText("No professions learned yet.")
end

local RANK = function(max)
  if max >= 300 then return "Artisan" elseif max >= 225 then return "Expert" elseif max >= 150 then return "Journeyman" end
  return "Apprentice"
end

-- the best crafts take a moment to work out, so they're found in the background
local crafts, craftsAt, looking = {}, -1e9, false
local function findCrafts()
  if looking or GetTime() - craftsAt < 60 then return end
  looking, craftsAt = true, GetTime()
  GL.Run("homecrafts", function()
    local rows = GL.Profit:Query({ prof = "All", search = "", sort = "profit", desc = true, knownOnly = true, profitOnly = true, sellTo = GL.settings.sellTo })
    local out = {}
    for _, r in ipairs(rows) do
      if r.profit and r.profit > 0 and not r.warn then out[#out + 1] = r end
      if #out >= 3 then break end
    end
    crafts, looking = out, false
    if #out > 0 then C_Timer.After(0, function() if UI.current == "home" then UI:RefreshHome() end end) end
  end)
end

function UI:RefreshHome()
  local page = self.pages and self.pages.home
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  Chars:Update()
  local c = Chars:Me()
  if SetPortraitTexture then SetPortraitTexture(page.portrait, "player") end
  local color = RAID_CLASS_COLORS and c.classFile and RAID_CLASS_COLORS[c.classFile]
  page.name:SetText(c.name or "?")
  page.line:SetText(("Level %d %s %s"):format(c.level or 0, c.race or "", color and ("|c" .. (color.colorStr or "ffffffff") .. (c.class or "") .. "|r") or (c.class or "")))
  page.zone:SetText(c.zone or "")
  local maxed = (c.level or 0) >= ((GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60)
  if c.xpMax and c.xpMax > 0 and not maxed then
    page.xp:Set(c.xp / c.xpMax, (c.rested or 0) / c.xpMax)
    page.xpText:SetText(("%d%% of level %d%s"):format(c.xp / c.xpMax * 100, (c.level or 0) + 1,
      (c.rested or 0) > 0 and ("  |cff6f9fff+ %d%% rested|r"):format(math.min((c.rested or 0) / c.xpMax * 100, 150)) or ""))
  else page.xp:Set(1); page.xpText:SetText(maxed and "Maximum level" or "") end

  -- balance over two weeks
  page.gold:SetText(GL.Money(c.gold or 0))
  local days = Chars.GoldDays(c, 14)
  local lo, hi
  for _, d in ipairs(days) do if d.gold then lo, hi = math.min(lo or d.gold, d.gold), math.max(hi or d.gold, d.gold) end end
  local week = 0
  for i = 8, 14 do week = week + (days[i].change or 0) end
  page.change:SetText(week ~= 0 and (((week > 0) and "|cff73e68cup " or "|cfff26b6bdown ") .. GL.Money(math.abs(week), true) .. "|r this week") or "no change this week")
  page.changeNote:SetText(lo and "" or "Noted each day you play; fills in over time.")
  local mail = GL.MailGold and GL.MailGold:Line(true) or ""
  page.mail:SetText(mail ~= "" and ("Mail: " .. mail) or "")
  local span = (hi and lo and hi > lo) and (hi - lo) or 1
  local step = page.chartW / 13
  for i, b in ipairs(page.beads) do
    local d = days[i]
    local x = page.chartX + (i - 1) * step
    local show = d.gold ~= nil
    b.thread:SetShown(show); b.bead:SetShown(show)
    if show then
      local h = 6 + (d.gold - (lo or 0)) / span * (page.chartH - 12)
      b.thread:ClearAllPoints(); b.thread:SetPoint("BOTTOMLEFT", page.bal, "TOPLEFT", x, -18 - page.chartH); b.thread:SetHeight(h)
      b.bead:ClearAllPoints(); b.bead:SetPoint("CENTER", page.bal, "TOPLEFT", x, -18 - page.chartH + h)
      Art.tint(b.bead, d.today and C.gold or C.text)
    end
    b.day:ClearAllPoints(); b.day:SetPoint("TOP", page.bal, "TOPLEFT", x, -22 - page.chartH)
    b.day:SetText((i % 2 == 0 or d.today) and (d.today and "now" or tostring(d.day)) or "")
  end
  page.hiLabel:SetText(hi and GL.Money(hi, true) or ""); page.loLabel:SetText(lo and hi ~= lo and GL.Money(lo, true) or "")

  -- the week's book
  local t = GL.Ledger and GL.Ledger:Totals(time() - 7 * 86400) or { spent = 0, earned = 0, profit = 0, count = 0 }
  page.lines["Bought"]:SetText(t.count > 0 and GL.Money(t.spent, true) or "-")
  page.lines["Sold (after the cut)"]:SetText(t.count > 0 and GL.Money(t.earned, true) or "-")
  page.lines["Net trade"]:SetText(t.count > 0 and ((t.profit >= 0 and "|cff73e68c+" or "|cfff26b6b-") .. GL.Money(math.abs(t.profit), true) .. "|r") or "-")
  page.lines["Bag space"]:SetText(c.slots and ("%d of %d free"):format(c.free or 0, c.slots) or "-")
  local dur = Chars.Durability()
  page.lines["Durability"]:SetText(dur and ((dur < 25 and "|cfff26b6b" or dur < 50 and "|cfffab84d" or "") .. dur .. "%|r") or "-")
  local rest = Chars.RestedPercent(c, true)
  page.lines["Rested"]:SetText(rest and ("%d%%"):format(rest) or "-")

  -- gold to be made: best flips, crafts and disenchants
  findCrafts()
  local opps = {}
  for i = 1, 2 do local f = GL.Flips.cache and GL.Flips.cache[i]; if f then opps[#opps + 1] = { icon = f.icon, name = f.name, kind = "Flip", profit = f.profit, go = "flips" } end end
  for _, r in ipairs(crafts) do opps[#opps + 1] = { icon = GL.ItemIcon(r.recipe.item), name = r.name, kind = "Craft (" .. r.recipe.prof .. ")", profit = r.profit, go = "profit" } end
  local de = GL.Disenchant and GL.Disenchant.cache and GL.Disenchant.cache[1]
  if de then opps[#opps + 1] = { icon = de.icon, name = de.name, kind = "Disenchant", profit = de.profit, go = "dis" } end
  table.sort(opps, function(a, b) return (a.profit or 0) > (b.profit or 0) end)
  for i, r in ipairs(page.opps) do
    local o = opps[i]
    r:SetShown(o ~= nil)
    if o then
      r.icon:SetTexture(o.icon); r.name:SetText(o.name or "?"); r.kind:SetText(o.kind)
      r.profit:SetText("+" .. GL.Money(o.profit or 0, true)); r.go = o.go
    end
  end
  page.oppNote:SetText(#opps == 0 and "Scan the auction house." or "")

  -- up next
  GL.Agenda.Warm(function() C_Timer.After(0, function() if UI.current == "home" then UI:RefreshHome() end end) end)
  local todo = GL.Agenda.List()
  for i, r in ipairs(page.next) do
    local e = todo[i]
    r:SetShown(e ~= nil)
    if e then r.icon:SetTexture(e.icon); r.name:SetText(e.text); r.kind:SetText(e.sub or ""); r.go = e.go end
  end
  page.nextEmpty:SetShown(#todo == 0)
  page.nextNote:SetText(#todo > 6 and ("+%d more"):format(#todo - 6) or "")

  -- professions
  local profs = c.profs or {}
  for i, r in ipairs(page.profs) do
    local p = profs[i]
    for _, w in ipairs({ r.icon, r.icon.ring, r.name, r.rank, r.bar, r.val }) do w:SetShown(p ~= nil) end
    r.prof = p and GL.Routes[p.name] and p.name or nil
    r.go:SetShown(r.prof ~= nil and p.rank < p.max)
    if not p then r.train:Hide() end
    if p then
      r.icon:SetTexture(p.icon or ("Interface\\Icons\\" .. (Chars.PROF_ICON[p.name] or "INV_Misc_QuestionMark")))
      r.name:SetText(p.name); r.rank:SetText(RANK(p.max))
      r.bar:Set(p.max > 0 and p.rank / p.max or 0)
      r.val:SetText(("%d / %d"):format(p.rank, p.max))
      if r.go:IsShown() then r.go:ClearAllPoints(); r.go:SetPoint("TOPLEFT", r.val, "TOPRIGHT", 8, 5) end
      r.train:SetShown(p.rank >= p.max and p.max < 300)
      if r.train:IsShown() then r.train:ClearAllPoints(); r.train:SetPoint("TOPLEFT", r.val, "TOPRIGHT", 8, 5) end
    end
  end
  page.noProfs:SetShown(#profs == 0)
end

GL:On("CHARS_CHANGED", function() if UI.frame and UI.frame:IsShown() and UI.current == "home" then UI:RefreshHome() end end)
GL:On("FLIPS_READY", function() if UI.frame and UI.frame:IsShown() and UI.current == "home" then UI:RefreshHome() end end)
GL:On("MAIL_GOLD", function() if UI.frame and UI.frame:IsShown() and UI.current == "home" then UI:RefreshHome() end end)
