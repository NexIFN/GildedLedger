-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gear > Gear by level: pick a class, a spec and a level; the best piece for every slot and how to get it (2.101.0).
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, LG, Gear = GL.UI, GL.LevelGear, GL.Gear
local kit = UI.kit
local C, box, text, icon, button, input, list, check = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.input, kit.list, kit.check
local W, LW = 908, 560
local RW = W - LW - 12
local st = {}
UI.levelGearState = st

local function className(c) return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c] or (c:sub(1, 1) .. c:sub(2):lower()) end
local function hex(q) local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]; return c and c.hex or "|cffffffff" end
local function iconOf(id) return GL.ItemIcon and GL.ItemIcon(id) or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or "Interface\\Icons\\INV_Misc_QuestionMark" end
local function short(e)
  local s = e.ways[1]
  return Gear.Describe(s) .. (#e.ways > 1 and (" (+%d)"):format(#e.ways - 1) or "")
end
local function myFaction() return UnitFactionGroup and UnitFactionGroup("player") == "Alliance" and "Alliance" or "Horde" end
local function setLevel(v) st.level = math.max(1, math.min(60, math.floor(tonumber(v) or 1))); st.open = nil end

local function tip(self, e)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetItemByID(e.id)
  GameTooltip:AddLine(" ")
  if e.roll then GameTooltip:AddLine("Random stats. The best roll for this spec: " .. e.roll, 1, 0.82, 0, true) end
  for _, s in ipairs(e.ways) do GameTooltip:AddLine(Gear.Describe(s), 1, 1, 1, true) end
  GameTooltip:Show()
end

-- a source in full, one line each
local function howto(s)
  local t = { Gear.Describe(s) }
  local function add(l) t[#t + 1] = "|cffb39e7d" .. l .. "|r" end
  if s.kind == "Quest" then
    if s.first then add(("Quest %d of a chain. It starts with \"%s\"%s."):format(s.chain or 2, s.first, s.giver and (", from " .. s.giver) or ""))
    elseif s.giver then add(s.giver:find("^item: ") and ("Starts from an item: " .. s.giver:sub(7) .. ".") or ("From " .. s.giver .. ".")) end
    if s.questDungeon then add("You need to go into " .. s.questDungeon .. ".") end
    if (s.from or 0) > 1 then add(("Doable from about level %d."):format(s.from)) end
  elseif s.kind == "Drop" and not s.world then
    if s.chance then add(("Drops about %s%% of the time."):format(s.chance >= 1 and tostring(math.floor(s.chance + 0.5)) or ("%.1f"):format(s.chance))) end
    if s.elite then add("It's an elite: bring friends.") elseif s.rare then add("It's a rare: it isn't always there.") end
  elseif s.kind == "Crafted" and not s.own then add("Have it made, or look on the auction house.")
  elseif s.world then add("From any creature of its level. The auction house is the way to get it.") end
  local zone, x, y = tostring(s.place or ""):match("^(.-)@([%d%.]+),([%d%.]+)$")
  if zone then add(("%s, %s, %s"):format(zone, x, y)) end
  return table.concat(t, "\n")
end
UI.HowToGet = howto

function UI.BuildLevelGear(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Gear by level")
  page.sum = text(page, 11, C.muted, "RIGHT"); page.sum:SetPoint("TOPRIGHT", 0, -7); page.sum:SetWidth(720)
  page.classes = {}
  for i, c in ipairs(LG.CLASSES) do
    local b = button(page, className(c), 96, 24, function() st.class, st.spec, st.open = c, c == Gear.PlayerClass() and Gear.MySpec(c) or 1, nil; UI:RefreshLevelGear() end)
    b:SetPoint("TOPLEFT", (i - 1) * 101.5, -28); b.key = c; page.classes[i] = b
  end
  page.specs = {}
  for i = 1, 4 do
    local b = button(page, "", 104, 24, function() st.spec, st.open = i, nil; UI:RefreshLevelGear() end)
    b:SetPoint("TOPLEFT", (i - 1) * 108, -57); page.specs[i] = b
  end
  local lv = text(page, 11, C.muted); lv:SetPoint("TOPLEFT", 446, -63); lv:SetText("Level")
  local down = button(page, "-", 24, 24, function() setLevel(st.level - 1); UI:RefreshLevelGear() end); down:SetPoint("TOPLEFT", 482, -57)
  page.level = input(page, 40, "", function(v) if tonumber(v) and tonumber(v) ~= st.level then setLevel(v); UI:RefreshLevelGear(true) end end, true); page.level:SetPoint("TOPLEFT", 510, -57)
  local up = button(page, "+", 24, 24, function() setLevel(st.level + 1); UI:RefreshLevelGear() end); up:SetPoint("TOPLEFT", 554, -57)
  local mine = button(page, "Mine", 50, 24, function() setLevel(UnitLevel and UnitLevel("player") or 1); UI:RefreshLevelGear() end); mine:SetPoint("TOPLEFT", 584, -57)
  page.bands = {}
  for i, n in ipairs({ 10, 20, 30, 40, 50, 60 }) do
    local b = button(page, tostring(n), 40, 24, function() setLevel(n); UI:RefreshLevelGear() end); b:SetPoint("TOPLEFT", 644 + (i - 1) * 44, -57); b.n = n; page.bands[i] = b
  end

  page.list = list(page, LW, 23, 17, function(r)
    r.slot = text(r, 11, C.muted); r.slot:SetPoint("LEFT", 6, 0); r.slot:SetWidth(62)
    r.icon = icon(r, 18); r.icon:SetPoint("LEFT", 70, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 96, 0); r.name:SetWidth(200)
    r.src = text(r, 10, C.muted); r.src:SetPoint("LEFT", 300, 0); r.src:SetWidth(LW - 318)
    r:SetScript("OnClick", function(self) if self.d and self.d.s.pick then st.open, st.alt = self.d.i, nil; UI:RefreshLevelGear(true) end end)
  end, function(r, d)
    r.d = d
    local e = d.s.pick
    r.slot:SetText(d.name); r.icon:SetShown(e ~= nil); if r.icon.ring then r.icon.ring:SetShown(e ~= nil) end
    r.hi:SetShown(d.i == st.open)
    if e then
      r.icon:SetTexture(iconOf(e.id)); r.name:SetText(hex(e.quality) .. e.name .. "|r"); r.src:SetText((e.from == st.level and "|cff73e68cnew|r  " or "") .. short(e))
      r.tip = function(self) tip(self, e) end
    else
      r.name:SetText("|cff8a7a62" .. (d.s.both and "the weapon takes both hands" or d.i == 17 and (st.class == "DRUID" or st.class == "PALADIN" or st.class == "SHAMAN") and "relics can't be compared by stats" or "nothing yet at this level") .. "|r"); r.src:SetText(""); r.tip = nil
    end
  end)
  page.list:SetPoint("TOPLEFT", 0, -90)

  local d = box(page, RW, 391, "card"); d:SetPoint("TOPLEFT", LW + 12, -90); page.card = d
  d.icon = icon(d, 34); d.icon:SetPoint("TOPLEFT", 12, -12)
  d.name = text(d, 14, C.gold); d.name:SetPoint("TOPLEFT", 56, -12); d.name:SetWidth(RW - 96)
  d.sub = text(d, 10, C.muted); d.sub:SetPoint("TOPLEFT", 56, -31); d.sub:SetWidth(RW - 70)
  d.star = UI.WishStar(d, 20, function() return d.e and d.e.id end); d.star:SetPoint("TOPRIGHT", -10, -12)
  d.head = text(d, 11, C.gold); d.head:SetPoint("TOPLEFT", 12, -56); d.head:SetText("How to get it")
  d.how = text(d, 11, C.text); d.how:SetPoint("TOPLEFT", 12, -72); d.how:SetWidth(RW - 24); d.how:SetWordWrap(true); d.how:SetSpacing(2)
  if d.how.SetMaxLines then d.how:SetMaxLines(8) end
  d.go = button(d, "Show the way", 112, 24, function()
    local e = d.e
    for _, s in ipairs(e and e.ways or {}) do
      local p = GL.ItemDB.Point(s)
      if p then
        GL.db.trip = { name = e.name, title = "gear", points = { p }, text = ("%s: %s"):format(e.name, Gear.Describe(s)) }
        GL.settings.arrow = true; GL:Fire("TRIP_CHANGED"); return
      end
    end
  end); d.go:SetPoint("TOPLEFT", 12, -188)
  d.ah = button(d, "Find in AH", 96, 24, function() if d.e then kit.findInAH(GL.ItemName(d.e.id)) end end); d.ah:SetPoint("LEFT", d.go, "RIGHT", 6, 0)
  d.also = text(d, 11, C.gold); d.also:SetPoint("TOPLEFT", 12, -222); d.also:SetText("Next best")
  d.rows = {}
  for i = 1, 6 do
    local r = CreateFrame("Button", nil, d); r:SetSize(RW - 16, 24); r:SetPoint("TOPLEFT", 8, -238 - (i - 1) * 25)
    r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 0.85, 0.4, 0.08); r.bg:Hide()
    r.icon = icon(r, 18); r.icon:SetPoint("LEFT", 4, 0)
    r.name = text(r, 11); r.name:SetPoint("TOPLEFT", 30, -1); r.name:SetWidth(RW - 100)
    r.src = text(r, 9, C.muted); r.src:SetPoint("BOTTOMLEFT", 30, 1); r.src:SetWidth(RW - 60)
    r.pct = text(r, 10, C.muted, "RIGHT"); r.pct:SetPoint("TOPRIGHT", -6, -2); r.pct:SetWidth(60)
    r:SetScript("OnClick", function(self) if self.e then st.alt = self.e; UI:RefreshLevelGear(true) end end)
    r:SetScript("OnEnter", function(self) self.bg:Show(); if self.e then tip(self, self.e) end end)
    r:SetScript("OnLeave", function(self) self.bg:Hide(); GameTooltip:Hide() end)
    d.rows[i] = r
  end

  page.checks = {}
  local x = 0
  for i, def in ipairs({ { "World and lucky drops", "lgWorld", 160 }, { "PvP gear", "lgPvp", 90 }, { "Raids", "lgRaid", 70 } }) do
    local c = check(page, def[1], def[2], function() st.open = nil; UI:RefreshLevelGear() end); c:SetWidth(def[3]); c:SetPoint("TOPLEFT", 52 + x, -487); page.checks[i] = c; x = x + def[3] + 10
  end
  local cl = text(page, 11, C.muted); cl:SetPoint("TOPLEFT", 0, -489); cl:SetText("Count:")
  page.pair = text(page, 10, C.muted, "RIGHT"); page.pair:SetPoint("TOPRIGHT", 0, -489); page.pair:SetWidth(440)
end

function UI:RefreshLevelGear(keep)
  local page = self.pages and self.pages.levelgear
  if not page or not page:IsShown() then return end
  if not st.class then
    st.class = Gear.PlayerClass(); st.spec = (GL.db.gearRole or {})[st.class] or Gear.MySpec(st.class) or 1; setLevel(UnitLevel and UnitLevel("player") or 1)
  end
  local specs = LG.Specs(st.class)
  if not specs[st.spec] then st.spec = 1 end
  for _, b in ipairs(page.classes) do b:SetActive(b.key == st.class) end
  for i, b in ipairs(page.specs) do b:SetShown(specs[i] ~= nil); if specs[i] then b.label:SetText(specs[i][1]); b:SetActive(i == st.spec) end end
  for _, b in ipairs(page.bands) do b:SetActive(b.n == st.level) end
  for _, c in ipairs(page.checks) do c:Refresh() end
  if not (page.level.HasFocus and page.level:HasFocus()) and page.level:GetText() ~= tostring(st.level) then page.level:SetText(tostring(st.level)) end
  local res = LG.Get(st.class, st.spec, st.level, myFaction())
  page.sum:SetText(res and ("The best you can get by level %d, and how. Click a piece for details.%s"):format(st.level, st.class == Gear.PlayerClass() and GL.PawnLink and GL.PawnLink.WeightsFor(st.class, specs[st.spec][1]) and "  |cffffd36aScored with Pawn.|r" or "") or "Going through the gear...")
  if not res then return end -- (the last list stays until the new one is there)
  local rows = {}
  for i, name in ipairs(LG.SLOTS) do rows[i] = { i = i, name = name, s = res[i] } end
  if not (st.open and res[st.open] and res[st.open].pick) then
    st.open, st.alt = nil, nil
    for i = 1, 17 do local k = i == 1 and 15 or i - 1; if not st.open and res[k] and res[k].pick then st.open = k end end
  end
  page.list:Set(rows, keep)
  local d, s = page.card, st.open and res[st.open]
  d:SetShown(s ~= nil)
  if not s then page.pair:SetText(""); return end
  local e = s.pick
  if st.alt then
    for _, a in ipairs(s.more) do if a.id == st.alt.id then e = a end end
    if s.ah and s.ah.id == st.alt.id then e = s.ah end
  end
  d.e = e
  d.icon:SetTexture(iconOf(e.id)); d.name:SetText(hex(e.quality) .. e.name .. "|r")
  d.sub:SetText(("%s, item level %d%s"):format(LG.SLOTS[st.open], e.ilvl, e.req > 0 and (", needs level " .. e.req) or "") .. (e.roll and not e.ways[1].world and ("\nRandom stats, best " .. e.roll) or ""))
  d.star:Paint()
  local t, point = {}, false
  for i, w in ipairs(e.ways) do if i <= 2 then t[#t + 1] = howto(w) end; if GL.ItemDB.Point(w) then point = true end end
  if #e.ways > 2 then t[#t + 1] = ("|cffb39e7dand %d more ways (hover it in the list)|r"):format(#e.ways - 2) end
  d.how:SetText(table.concat(t, "\n")); d.go:SetShown(point); d.ah:ClearAllPoints(); d.ah:SetPoint("TOPLEFT", point and 130 or 12, -188)
  local others = {}
  if s.ah then others[1] = { s.ah, true } end
  if e ~= s.pick then others[#others + 1] = { s.pick } end
  for _, a in ipairs(s.more) do if a ~= e then others[#others + 1] = { a } end end
  for i, r in ipairs(d.rows) do
    local o = others[i]; if o and o[1] == e then o = nil end
    r:SetShown(o ~= nil); r.e = o and o[1]
    if o then
      local a = o[1]
      r.icon:SetTexture(iconOf(a.id)); r.name:SetText(hex(a.quality) .. a.name .. "|r")
      r.src:SetText(o[2] and (a.ways[1].own and "|cffffd36aTip:|r " .. Gear.Describe(a.ways[1]) or a.ways[1].world and "|cffffd36aAuction house tip:|r a world drop" or "|cffffd36aLucky drop:|r " .. Gear.Describe(a.ways[1])) or short(a))
      local p = s.pick.score > 0 and math.floor((a.score / s.pick.score - 1) * 100 + 0.5) or 0
      r.pct:SetText(p > 0 and ("|cff73e68c+%d%%|r"):format(p) or p < 0 and ("%d%%"):format(p) or "same")
    end
  end
  local h = res[15]
  local o = h and h.other
  page.pair:SetText(h and h.pick and o and o[1] and (h.two and ("With two weapons instead: %s%s"):format(o[1].name, o[2] and (" and " .. o[2].name) or "") or ("As a two-hander instead: " .. o[1].name)) or "")
end
UI.AddPage("levelgear", "Gear by level", "gear", UI.BuildLevelGear, function(keep) UI:RefreshLevelGear(keep) end)
GL:On("LEVELGEAR_READY", function() UI:RefreshLevelGear(true) end)
