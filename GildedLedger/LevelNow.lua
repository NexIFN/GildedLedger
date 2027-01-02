-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Leveling, the front view (2.107.0, layout A): what to make now, what it still needs, and the next three things. The whole
-- route, the shopping list and the missing recipes are behind "All steps". The professions are behind the title.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, Art = GL.UI, GL.Art
local kit = UI.kit
local C, box, text, tex, icon, button = kit.C, kit.box, kit.text, kit.tex, kit.icon, kit.button
local MEDIA = "Interface\\AddOns\\GildedLedger\\Media\\"
local HERO, MATS, MORPHEUS = 292, 6, "Fonts\\MORPHEUS.TTF"

-- a clickable card's look under the mouse
local function hover(b)
  b.lit = tex(b, C.gold, "OVERLAY"); b.lit:SetPoint("BOTTOMLEFT", 12, 1); b.lit:SetPoint("BOTTOMRIGHT", -12, 1); b.lit:SetHeight(2); b.lit:Hide()
  b:SetScript("OnEnter", function(self) self.lit:Show(); if self.tip then self:tip() end end)
  b:SetScript("OnLeave", function(self) self.lit:Hide(); GameTooltip:Hide() end)
end

-- api: what the page knows (UI.lua): lvl, recipeFor, recipeStop, goRecipe, skillCap
function UI.BuildLevelNow(page, W, api)
  local lvl = api.lvl
  local f = CreateFrame("Frame", nil, page); f:SetPoint("TOPLEFT", 0, -72); f:SetSize(W, 476); f:Hide()
  page.front = f

  -- now: the theme's painting behind it, dark enough to read on
  local hero = box(f, W, HERO, "card"); hero:SetPoint("TOPLEFT"); f.hero = hero
  local pic = CreateFrame("Frame", nil, hero); pic:SetPoint("TOPLEFT", 3, -3); pic:SetSize(W - 6, HERO - 6)
  local paint = Art.Banner(pic, W - 6, HERO - 6, "BACKGROUND", 0, 0.5, nil, 0.55, 0.55); paint:SetPoint("TOPLEFT")
  local dim = tex(pic, { 0, 0, 0, 0.45 }, "BORDER"); dim:SetAllPoints()
  for i, side in ipairs({ "LEFT", "RIGHT" }) do
    local s = pic:CreateTexture(nil, "ARTWORK"); s:SetTexture(MEDIA .. "fade.png"); s:SetVertexColor(0, 0, 0, 0.75)
    s:SetSize((W - 6) * 0.6, HERO - 6); s:SetPoint(side); if i == 2 then s:SetTexCoord(1, 0, 0, 1) end
  end
  local top = CreateFrame("Frame", nil, pic); top:SetAllPoints(hero)
  f.top = top
  local halo = top:CreateTexture(nil, "BACKGROUND"); halo:SetTexture(MEDIA .. "halo.png"); halo:SetSize(180, 180); halo:SetPoint("CENTER", top, "TOPLEFT", 64, -66)
  halo:SetBlendMode("ADD"); halo:SetAlpha(0.5); Art.tint(halo, C.gold)
  f.icon = icon(top, 68); f.icon:SetPoint("TOPLEFT", 30, -32)
  UI.ItemHover(top, f.icon, function() local r = page.current and api.recipeFor(lvl.prof, page.current.name); return r and r.item end)
  f.when = text(top, 12, C.muted); f.when:SetPoint("TOPLEFT", 124, -30); f.when:SetWidth(310)
  f.name = text(top, 25, C.gold, "LEFT", MORPHEUS); f.name:SetPoint("TOPLEFT", 124, -47); f.name:SetWidth(320)
  f.many = text(top, 15, C.text); f.many:SetPoint("TOPLEFT", 124, -80); f.many:SetWidth(310)
  -- how far into this step you are
  f.from = text(top, 12, C.muted); f.from:SetPoint("TOPLEFT", 30, -124); f.from:SetWidth(40)
  f.to = text(top, 12, C.muted, "RIGHT"); f.to:SetPoint("TOPLEFT", 390, -124); f.to:SetWidth(40)
  f.part = text(top, 12, C.text, "CENTER"); f.part:SetPoint("TOPLEFT", 80, -124); f.part:SetWidth(300)
  f.bar = UI.Bar(top, 400, 8); f.bar:SetPoint("TOPLEFT", 30, -142)
  f.source = text(top, 12, C.text); f.source:SetPoint("TOPLEFT", 30, -164); f.source:SetWidth(400)
  f.facts = text(top, 11, C.muted); f.facts:SetPoint("TOPLEFT", 30, -182); f.facts:SetWidth(400); f.facts:SetWordWrap(true); f.facts:SetHeight(28)
  f.shop = button(top, "Shop for this", 122, 32, function() page.AddStep() end); f.shop:SetActive(true)
  f.shopAll = button(top, "Shop for the whole guide", 178, 32, function() UI:RouteToList() end)
  f.learn = button(top, "Get recipe", 128, 32, function() if page.current then api.goRecipe(lvl.prof, page.current) end end)
  f.back = button(top, "Back to my step", 122, 24, function() lvl.step = nil; UI:RefreshLevel(true) end); f.back:SetPoint("TOPRIGHT", -18, -14)

  -- what it needs: a thin bar under each that fills as your bags do
  local RX, RW = 490, W - 490 - 30
  f.needs = {}
  for i = 1, MATS do
    local r = CreateFrame("Button", nil, top); r:SetSize(RW, 36)
    r.icon = icon(r, 24); r.icon:SetPoint("LEFT", 2, 2)
    r.name = text(r, 13); r.name:SetPoint("LEFT", 38, 3); r.name:SetWidth(RW - 130)
    r.n = text(r, 13, C.text, "RIGHT"); r.n:SetPoint("RIGHT", 0, 3); r.n:SetWidth(90)
    r.track = tex(r, { 0, 0, 0, 0.6 }, "ARTWORK"); r.track:SetPoint("BOTTOMLEFT", 38, 1); r.track:SetSize(RW - 38, 2)
    r.fill = tex(r, C.gold, "OVERLAY"); r.fill:SetPoint("BOTTOMLEFT", 38, 1); r.fill:SetSize(1, 2)
    r:SetScript("OnEnter", function(self)
      if not self.id then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.id)
      local node, prof = GL.Reagents.Gatherable(self.id)
      if node then GameTooltip:AddLine(("You can gather it: %s (%s)"):format(node, prof), 0.45, 0.9, 0.55, true) end
      GameTooltip:AddLine("Click: arrow to the nearest place to get it", 0.7, 0.7, 0.7)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self) if self.id then GL.Reagents.Go(self.id) end end)
    f.needs[i] = r
  end
  f.costLabel = text(top, 13, C.muted); f.costLabel:SetPoint("BOTTOMLEFT", RX + 2, 26); f.costLabel:SetText("This step costs")
  f.cost = text(top, 17, C.gold, "RIGHT"); f.cost:SetPoint("BOTTOMRIGHT", -30, 24); f.cost:SetWidth(200)

  -- after that: three cards
  f.after = text(f, 15, C.gold, "LEFT", MORPHEUS); f.after:SetPoint("TOPLEFT", 2, -HERO - 14); f.after:SetText("After that")
  local rule = Art.image(f, "divider", "ARTWORK"); rule:SetPoint("TOPLEFT", 90, -HERO - 18); rule:SetSize(W - 92, 8); f.rule = rule
  f.cards = {}
  local CW = math.floor((W - 24) / 3)
  for i = 1, 3 do
    local b = box(f, CW, 82, "panel", "Button"); b:SetPoint("TOPLEFT", (i - 1) * (CW + 12), -HERO - 40)
    b.icon = icon(b, 38); b.icon:SetPoint("LEFT", 16, 0)
    b.name = text(b, 13, C.text); b.name:SetPoint("TOPLEFT", 68, -15); b.name:SetWidth(CW - 80)
    b.sub = text(b, 11, C.muted); b.sub:SetPoint("TOPLEFT", 68, -34); b.sub:SetWidth(CW - 80)
    b.cost = text(b, 12, C.gold); b.cost:SetPoint("TOPLEFT", 68, -52); b.cost:SetWidth(CW - 80)
    hover(b)
    b:SetScript("OnClick", function(self)
      local d = self.d
      if not d then return end
      if d.kind == "rank" then GL.Trainers:Route(lvl.prof, GL.Trainers.NextTier and GL.Trainers.NextTier(d.at) or 4)
      else lvl.step = d.i; UI:RefreshLevel(true) end
    end)
    function b.tip(self)
      if not self.d then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(self.d.kind == "rank" and "Click: route to a trainer" or "Click: look at this step", 1, 1, 1); GameTooltip:Show()
    end
    f.cards[i] = b
  end
  -- the foot: something to know, and the one thing to press about it
  f.warn = text(f, 12, C.muted); f.warn:SetPoint("TOPLEFT", 2, -HERO - 142); f.warn:SetWidth(W - 290)
  f.update = button(f, "Update prices", 118, 26, function() page.Update() end); f.update:SetPoint("TOPRIGHT", 0, -HERO - 134)
  f.trainer = button(f, "Route to trainer", 124, 26, function()
    GL.Trainers:Route(lvl.prof, GL.Trainers.NextTier(api.skillCap(lvl.prof)) or 4)
  end)
  f.trainer:SetPoint("RIGHT", f.update, "LEFT", -8, 0)
end

function UI.RefreshLevelNow(page, plan, entries, n, auto, skill, api)
  local f, lvl, row = page.front, api.lvl, plan.rows[n]
  f.update.label:SetText(page.update.label:GetText())
  for _, w in ipairs({ f.icon, f.icon.ring, f.bar, f.from, f.to, f.part, f.shop, f.costLabel, f.cost }) do w:SetShown(row ~= nil) end
  f.shopAll:SetShown(#plan.rows > 0)
  f.back:SetShown(row ~= nil and n ~= auto)
  local stop
  if row then
    local rec = api.recipeFor(lvl.prof, row.name)
    f.icon:SetTexture(rec and GL.ItemIcon(rec.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.when:SetText(n == auto and "Make now" or n < auto and "You're past this one" or ("Step %d of %d"):format(n, #plan.rows))
    f.name:SetText(row.gap and "No recipe known yet" or row.name)
    f.many:SetText(row.gap and "" or UI.CraftCount(row) .. (row.crafts == 1 and " craft" or " crafts"))
    local all, got = math.max(1, row.to - row.from), math.max(0, math.min(skill, row.to) - row.from)
    f.from:SetText(row.from); f.to:SetText(row.to)
    f.part:SetText(got > 0 and ("%d of %d points"):format(got, all) or ("%d point%s"):format(all, all == 1 and "" or "s"))
    f.bar:Set(got / all)
    f.source:SetText(page.source:GetText()); f.facts:SetText(page.facts:GetText())
    stop = page.getRecipe:IsShown()
    f.cost:SetText(page.total:GetText())
  else
    f.when:SetText(""); f.name:SetText(#plan.rows == 0 and "Nothing to do here" or "All done"); f.many:SetText("No steps between these skill levels."); f.source:SetText(""); f.facts:SetText("")
  end
  f.learn:SetShown(stop and true or false); if stop then f.learn.label:SetText(page.getRecipe.label:GetText()) end
  f.shop:SetActive(not stop); f.learn:SetActive(stop and true or false)
  local x = 30
  for _, b in ipairs({ f.learn, f.shop, f.shopAll }) do
    if b:IsShown() then b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", f.top, "BOTTOMLEFT", x, 22); x = x + b:GetWidth() + 8 end
  end
  local mats = row and row.mats or {}
  local count = math.min(#mats, MATS)
  local step = count > 5 and 36 or 40
  local y = n ~= auto and -46 or -28
  for i, r in ipairs(f.needs) do
    local m = i <= count and mats[i]
    r.id = m and m.id; r:SetShown(m and true or false)
    if m then
      local have = GL.Owned(m.id)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", f.top, "TOPLEFT", 490, y - (i - 1) * step)
      r.icon:SetTexture(GL.ItemIcon(m.id)); r.name:SetText(GL.ItemName(m.id))
      r.n:SetText(("%d / %d"):format(math.min(have, m.n), m.n)); r.n:SetTextColor(unpack(have >= m.n and C.green or have > 0 and C.amber or C.text))
      r.fill:SetWidth(math.max(1, (r:GetWidth() - 38) * math.min(1, have / math.max(1, m.n)))); r.fill:SetShown(have > 0)
      Art.tint(r.fill, have >= m.n and C.green or C.gold)
    end
  end

  local at
  for i, d in ipairs(entries) do if d.kind == "step" and d.i == n then at = i end end
  local any
  for i, b in ipairs(f.cards) do
    local d = at and entries[at + i]
    b.d = d; b:SetShown(d ~= nil); any = any or d
    if d and d.kind == "rank" then
      local info = GL.Planner.RankInfo and GL.Planner.RankInfo(lvl.prof, d.name)
      b.icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
      b.name:SetText("Learn " .. d.name); b.sub:SetText(("At skill %d%s"):format(d.at, info and (info.level or 0) > 0 and (", level " .. info.level) or ""))
      b.cost:SetText(info and (info.item and ("Book: " .. (GL.ItemName(info.item) or "a book")) or info.quest and "From a quest" or (info.copper or 0) > 0 and GL.Money(info.copper, true)) or "From a trainer")
    elseif d then
      local s = d.row
      local rec = not s.gap and api.recipeFor(lvl.prof, s.name)
      b.icon:SetTexture(rec and GL.ItemIcon(rec.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
      b.name:SetText(s.gap and "No recipe known yet" or ("%s  |cffb39e7dx%s|r"):format(s.name, UI.CraftCount(s)))
      b.sub:SetText(("Skill %d to %d%s"):format(s.from, s.to, d.learn and (",  |cfffab84d" .. (d.learn.kind == "trainer" and "learn it first" or "get the recipe") .. "|r") or ""))
      b.cost:SetText(s.rank == 2 and "|cffb39e7dneeds prices|r" or s.cost < 0 and ("|cff73e68cprofit " .. GL.Money(-s.cost, true) .. "|r") or GL.Money(s.cost, true))
    end
  end
  f.after:SetShown(any and true or false); f.rule:SetShown(any and true or false)
  -- your trainer rank stops you on the way: that first, then prices
  local cap = api.skillCap(lvl.prof)
  local blocked = row and cap and cap < lvl.target and row.to >= cap
  f.trainer:SetShown(blocked and true or false)
  f.warn:SetText(blocked and ("|cfffab84dYour %s stops at %d until you learn %s.|r"):format(lvl.prof, cap, ({ [75] = "Journeyman", [150] = "Expert", [225] = "Artisan" })[cap] or "the next rank")
    or page.warn:GetText() or "")
end

-- ---------------------------------------------------------------- the professions, behind the title
function UI.BuildProfPicker(page, api)
  local hit = CreateFrame("Button", nil, page); hit:SetPoint("TOPLEFT", -4, 2); hit:SetSize(200, 32); page.pickHit = hit
  page.chevron = page:CreateTexture(nil, "OVERLAY"); page.chevron:SetTexture(MEDIA .. "chevron.png"); page.chevron:SetSize(14, 14)
  page.chevron:SetPoint("LEFT", page.title, "RIGHT", 7, -1); Art.tint(page.chevron, C.gold)
  local p = box(page, 498, 190, "panel"); p:SetPoint("TOPLEFT", 0, -36); p:SetFrameLevel(page:GetFrameLevel() + 40); p:EnableMouse(true); p:Hide()
  page.picker = p; p.items = {}
  hit:SetScript("OnEnter", function() page.title:SetTextColor(unpack(C.text)) end)
  hit:SetScript("OnLeave", function() page.title:SetTextColor(unpack(C.gold)) end)
  hit:SetScript("OnClick", function() if p:IsShown() then p:Hide() else UI.ShowProfPicker(page, api) end end)
  page:HookScript("OnHide", function() p:Hide() end)
end
function UI.ShowProfPicker(page, api)
  local p, i = page.picker, 0
  for _, prof in ipairs(UI.profOrder) do
    if GL.Routes[prof] ~= nil or GL.Gather.PROFS[prof] then
      i = i + 1
      local b = p.items[i]
      if not b then
        b = CreateFrame("Button", nil, p); b:SetSize(156, 38); b:SetPoint("TOPLEFT", 12 + ((i - 1) % 3) * 159, -12 - math.floor((i - 1) / 3) * 42)
        b.hi = tex(b, C.gold, "BACKGROUND"); b.hi:SetAllPoints(); b.hi:SetAlpha(0.14); b.hi:Hide()
        b.icon = icon(b, 26); b.icon:SetPoint("LEFT", 6, 0)
        b.name = text(b, 12); b.name:SetPoint("TOPLEFT", 42, -6); b.name:SetWidth(112)
        b.skill = text(b, 10, C.muted); b.skill:SetPoint("TOPLEFT", 42, -21); b.skill:SetWidth(112)
        b:SetScript("OnEnter", function(self) self.hi:Show() end); b:SetScript("OnLeave", function(self) self.hi:Hide() end)
        b:SetScript("OnClick", function(self) p:Hide(); Art.sound("click"); UI:PickProfession(self.prof) end)
        p.items[i] = b
      end
      local skill, cap = GL.Gather.Skill(prof)
      b.prof = prof; b:Show()
      b.icon:SetTexture(UI.profs[prof].art)
      b.icon:SetDesaturated(not skill)
      b.name:SetText(prof); b.name:SetTextColor(unpack(prof == api.lvl.prof and C.gold or skill and C.text or C.muted))
      b.skill:SetText(skill and ("%d / %d"):format(skill, cap or 300) or "not learned")
    end
  end
  for k = i + 1, #p.items do p.items[k]:Hide() end
  p:SetHeight(20 + math.ceil(i / 3) * 42)
  p:Show()
end
