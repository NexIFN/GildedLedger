-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Home in the card look (2.46.0): you along the top, eight cards on the left, and the card you open on the right -
-- a path, a title, one main button, three numbers and the rows, each with the button that does it. Under it, your tools
-- (2.91.0): one click opens each. 
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local C, box, text, icon, button, tex = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.tex
local Art, Chars = GL.Art, GL.Chars
local HC = {}
UI.HomeCards = HC
local LW, RW, PH = 400, 496, 326 -- left column, open panel (the tools take the 216 under it)

-- ------------------------------------------------------------------ the cards
-- each card: key, title, colour, face(c) -> value, sub, tag, and open(c) -> what the panel shows
local function money(v) return GL.Money(math.abs(v or 0), true) end
local function signed(v) return ((v or 0) >= 0 and "|cff73e68c+" or "|cfff26b6b-") .. money(v) .. "|r" end
local RANK = function(max)
  if max >= 300 then return "Artisan" elseif max >= 225 then return "Expert" elseif max >= 150 then return "Journeyman" end
  return "Apprentice"
end

-- the best gold to be made now: flips, crafts (found in the background) and disenchants
local crafts, craftsAt, looking = {}, -1e9, false
local function findCrafts()
  if looking or not (GetTime and GL.Run and GL.Profit) or GetTime() - craftsAt < 60 then return end
  looking, craftsAt = true, GetTime()
  GL.Run("homecrafts", function()
    local rows = GL.Profit:Query({ prof = "All", search = "", sort = "profit", desc = true, knownOnly = true, profitOnly = true, sellTo = GL.settings.sellTo })
    local out = {}
    for _, r in ipairs(rows) do
      if r.profit and r.profit > 0 and not r.warn then out[#out + 1] = r end
      if #out >= 3 then break end
    end
    crafts, looking = out, false
    if #out > 0 and C_Timer then C_Timer.After(0, function() if UI.current == "home" then UI:RefreshHome() end end) end
  end)
end
function HC.Opps()
  local opps = {}
  for i = 1, 4 do local f = GL.Flips and GL.Flips.cache and GL.Flips.cache[i]; if f then opps[#opps + 1] = { icon = f.icon, item = f.itemID, link = f.link, name = f.name, kind = "Flip", profit = f.profit, go = "flips" } end end
  for _, r in ipairs(crafts) do opps[#opps + 1] = { icon = GL.ItemIcon(r.recipe.item), item = r.recipe.item, name = r.name, kind = "Craft (" .. r.recipe.prof .. ")", profit = r.profit, go = "profit" } end
  local best = {}
  for _, d in ipairs(GL.Disenchant and GL.Disenchant.cache or {}) do if not d.close then best[#best + 1] = d end end
  table.sort(best, function(x, y) return x.profit > y.profit end)
  for i = 1, 2 do
    local de = best[i]
    if de then opps[#opps + 1] = { icon = de.icon, item = de.itemID, link = de.link, name = de.name, kind = "Disenchant", profit = de.profit, go = "dis" } end
  end
  table.sort(opps, function(a, b) return (a.profit or 0) > (b.profit or 0) end)
  return opps
end
local function week()
  return GL.Ledger and GL.Ledger:Totals(time() - 7 * 86400) or { spent = 0, earned = 0, profit = 0, count = 0 }
end
local function goldWeek(c)
  local days = Chars.GoldDays(c, 14)
  local w = 0
  for i = 8, 14 do w = w + (days[i].change or 0) end
  return w, days
end

-- "Do next" is asked for by the card and by its open panel: worked out once for both
local todoList
local function todoNow()
  if not todoList then
    todoList = GL.Agenda and GL.Agenda.List() or {}
    C_Timer.After(0, function() todoList = nil end)
  end
  return todoList
end
HC.CARDS = {
  { key = "next", title = "Do next", color = "gold",
    face = function()
      local todo = todoNow()
      return tostring(#todo), #todo == 0 and "nothing waiting" or (todo[1].text or ""), #todo > 0 and "open" or ""
    end,
    open = function()
      local todo = todoNow()
      local rows = {}
      for _, e in ipairs(todo) do rows[#rows + 1] = { icon = e.icon, name = e.text, sub = e.sub, act = e.go and "Go", go = e.go } end
      return { path = "Home > Do next", title = "Do next", sub = #todo == 0 and "Nothing waiting." or (#todo == 1 and "1 thing" or ("%d things, the most useful first"):format(#todo)), rows = rows,
        empty = "Nothing waiting. Talent points, dungeons for your level, cooldowns, books, Favor and flight paths show up here." }
    end },
  { key = "gold", title = "Gold", color = "gold",
    face = function(c)
      local w = goldWeek(c)
      return GL.Money(c.gold or 0, true), w ~= 0 and ((w > 0 and "up " or "down ") .. money(w) .. " this week") or "no change this week", ""
    end,
    open = function(c)
      local w, days = goldWeek(c)
      local t = week()
      local mail = GL.MailGold and GL.MailGold:Line(true) or ""
      local rows = {}
      if mail ~= "" then rows[#rows + 1] = { name = "On its way", sub = "auction sales and the mailbox", right = mail } end
      for _, d in ipairs(days) do
        if d.gold and (d.change or 0) ~= 0 then table.insert(rows, 1, { name = d.today and "Today" or ("Day " .. d.day), right = signed(d.change), sub = "balance " .. GL.Money(d.gold, true) }) end
      end
      return { path = "Home > Gold", title = GL.Money(c.gold or 0, true), sub = w ~= 0 and (signed(w) .. " this week") or "no change this week",
        act = "Ledger", go = function() UI:Select("ledger") end, chart = days,
        stats = { { "Bought", t.count > 0 and money(t.spent) or "-" }, { "Sold, after the cut", t.count > 0 and money(t.earned) or "-", "gold" },
          { "Net trade", t.count > 0 and signed(t.profit) or "-" } }, rows = rows }
    end },
  { key = "opps", title = "Gold right now", color = "green",
    face = function()
      findCrafts()
      local o = HC.Opps()[1]
      return o and ("+" .. money(o.profit)) or "-", o and o.name or "scan the auction house", o and o.kind or ""
    end,
    open = function()
      local rows = {}
      for _, o in ipairs(HC.Opps()) do
        rows[#rows + 1] = { icon = o.icon, item = o.item, name = o.name, sub = o.kind, right = "|cff73e68c+" .. money(o.profit) .. "|r", act = "Open", go = function() UI:Select(o.go) end }
      end
      return { path = "Home > Gold right now", title = "Gold right now", sub = "the best flips, crafts and disenchants from your last scan",
        act = "Scan auctions", go = function() if GL.Scanner.state == "idle" then GL.Scanner:Start() end end, rows = rows,
        empty = "Scan the auction house (at an auctioneer) and the best ways to make gold show up here." }
    end },
  { key = "auctions", title = "Your auctions", color = "info",
    face = function()
      local owned = GL.Sell and GL.Sell.owned or {}
      local relist, sold = 0, 0
      for _, a in ipairs(owned) do if a.verdict == "relist" then relist = relist + 1 end; if a.sold then sold = sold + 1 end end
      return #owned > 0 and (#owned .. " up") or "-", #owned == 0 and "open the auction house to read them"
        or (relist > 0 and (relist .. " to relist") or sold > 0 and (sold .. " sold") or "all fine"), relist > 0 and "relist" or ""
    end,
    open = function()
      local rows = {}
      local owned = {}
      for _, a in ipairs(GL.Sell and GL.Sell.owned or {}) do owned[#owned + 1] = a end
      table.sort(owned, function(a, b) return (a.rank or 0) > (b.rank or 0) end)
      for _, a in ipairs(owned) do
        rows[#rows + 1] = { icon = GL.ItemIcon(a.id), item = a.id, name = (a.name or "?") .. ((a.qty or 1) > 1 and (" x" .. a.qty) or ""), sub = a.status,
          right = a.unit and GL.Money(a.unit, true) or "" }
      end
      return { path = "Home > Your auctions", title = "Your auctions", sub = "what each one should do, from the last look", act = "Sell page",
        go = function() UI:Select("sell") end, rows = rows, empty = "Open the auction house and Gilded Ledger reads your auctions." }
    end },
  { key = "cooldowns", title = "Cooldowns", color = "amber",
    face = function()
      local ready = GL.Cooldowns and GL.Cooldowns.Ready() or 0
      local rows = GL.Cooldowns and GL.Cooldowns.Rows() or {}
      return ready > 0 and "Ready" or (#rows > 0 and "Waiting" or "-"), ready > 0 and (ready .. " ready to craft") or (#rows > 0 and (rows[1].name or "") or "none tracked"), ready > 0 and tostring(ready) or ""
    end,
    open = function()
      local rows = {}
      for _, r in ipairs(GL.Cooldowns and GL.Cooldowns.Rows() or {}) do
        rows[#rows + 1] = { name = r.name, sub = r.who, right = r.left <= 0 and "|cff73e68cready|r" or (GL.Cooldowns.Left and GL.Cooldowns.Left(r.left) or "") }
      end
      return { path = "Home > Cooldowns", title = "Cooldowns", sub = "transmutes, cloth and the like, on every character", act = "Cooldowns page",
        go = function() UI:Select("cooldowns") end, rows = rows, empty = "Crafts with a cooldown show here once you've made one." }
    end },
  { key = "profs", title = "Professions", color = "info",
    face = function(c)
      local profs = c.profs or {}
      local low
      for _, p in ipairs(profs) do if p.rank < p.max and (not low or p.rank / p.max < low.rank / low.max) then low = p end end
      return tostring(#profs), low and (low.name .. " " .. low.rank .. " / " .. low.max) or (#profs > 0 and "all capped for now" or "none learned"), ""
    end,
    open = function(c)
      local rows = {}
      for _, p in ipairs(c.profs or {}) do
        local lvl = GL.Routes[p.name] and p.rank < p.max
        rows[#rows + 1] = { icon = p.icon or ("Interface\\Icons\\" .. (Chars.PROF_ICON[p.name] or "INV_Misc_QuestionMark")), name = p.name,
          sub = RANK(p.max), right = ("%d / %d"):format(p.rank, p.max), bar = p.max > 0 and p.rank / p.max or 0,
          act = lvl and "Level it" or (p.rank >= p.max and p.max < 300 and "Trainer") or nil,
          go = lvl and function() UI:Select("level"); UI:PickProfession(p.name) end or function() if UI.FindTrainer then UI:FindTrainer(p.name) end end }
      end
      return { path = "Home > Professions", title = "Professions", sub = "your skill, the next rank and the guide", act = "Leveling",
        go = function() UI:Select("level") end, rows = rows, empty = "No professions learned yet." }
    end },
  { key = "you", title = "Bags and gear", color = "text",
    face = function(c)
      local dur = Chars.Durability()
      return dur and (dur .. "%") or "-", c.slots and (("%d of %d bag slots free"):format(c.free or 0, c.slots)) or "", dur and dur < 25 and "repair" or ""
    end,
    open = function(c)
      local dur = Chars.Durability()
      local rest = Chars.RestedPercent(c, true)
      return { path = "Home > Bags and gear", title = "Bags and gear", sub = c.zone or "",
        stats = { { "Durability", dur and (dur .. "%") or "-", dur and dur < 25 and "red" or nil }, { "Bag space", c.slots and (("%d free"):format(c.free or 0)) or "-" },
          { "Rested", rest and (rest .. "%") or "-" } },
        rows = { { name = "Materials in your bags and bank", right = GL.Money(Chars.MaterialsWorth and Chars.MaterialsWorth(Chars.Key()) or 0, true) } },
        act = "Gear page", go = function() UI:Select("gear") end }
    end },
  { key = "alts", title = "All characters", color = "gold",
    face = function()
      local total, n = 0, 0
      for _, a in pairs(Chars:All()) do total = total + (a.gold or 0); n = n + 1 end
      return GL.Money(total, true), n .. (n == 1 and " character" or " characters"), ""
    end,
    open = function()
      local list = {}
      for _, a in pairs(Chars:All()) do list[#list + 1] = a end
      table.sort(list, function(a, b) return (a.gold or 0) > (b.gold or 0) end)
      local rows = {}
      for _, a in ipairs(list) do rows[#rows + 1] = { name = a.name or "?", sub = ("level %d %s"):format(a.level or 0, a.class or ""), right = GL.Money(a.gold or 0, true) } end
      return { path = "Home > All characters", title = "All characters", sub = "gold on every character you've logged in", act = "Alts",
        go = function() UI:Select("alts") end, rows = rows }
    end },
}
HC.BY = {}
for _, cd in ipairs(HC.CARDS) do HC.BY[cd.key] = cd end

-- ------------------------------------------------------------------ the tools under it
-- { name, icon, what it opens, tooltip, line under the name (or nil), who for (nil = everyone) }: the first 12 that fit you
local function is(class) return function() return GL.Gear.PlayerClass() == class end end
local function has(prof)
  return function() for _, p in ipairs(Chars.Professions() or {}) do if p.name == prof then return true end end return false end
end
HC.TOOLS = {
  { "Wish list", "INV_Misc_Gem_Topaz_01", function() UI:Show("wishlist") end, "The gear you want, by dungeon. A big alert when it's up for a roll.",
    function() local n = GL.Wish.Count(); return n > 0 and (n .. (n == 1 and " item" or " items")) or "nothing on it yet" end },
  { "BiS lists", "INV_Crown_01", function() UI:Show("bislists") end, "Pre-raid and Tier 1 best in slot, every class and spec.", function() return "pre-raid, Tier 1" end },
  { "Lockboxes", "INV_Misc_Bag_10_Black", function() GL.Actions.Pick:Toggle() end, "Pick or open the next lockbox with one button.", function() return "pick and open" end, is("ROGUE") },
  { "Lockpicking guide", "Spell_Nature_MoonKey", function() UI:Show("lockpicking") end, "The route to 300, with the box spots and the arrow.", function() return "route to 300" end, is("ROGUE") },
  { "Buff icon", "Spell_Holy_WordFortitude", function() GL.Buffer.ToggleIcon(); UI:RefreshHome() end, "The buff icon on your screen, on or off. Right-click that icon for its list.",
    function() return GL.settings.buffIcon ~= false and "on" or "off" end, function() return GL.Buffer.CanBuffOthers() end },
  { "Disenchant bags", "INV_Enchant_Disenchant", function() GL.Actions.Disenchant:Toggle() end, "Disenchant what's in your bags, one press at a time.", function() return "one press each" end, has("Enchanting") },
  { "Boats and zeppelins", "INV_Misc_Anchor", function() UI:Show("boats") end, "When every boat and zeppelin arrives and leaves.", function() return "arrival times" end },
  { "Shopping window", "INV_Misc_Note_02", function() GL.ShopWindow.Toggle() end, "The shopping list on your screen: what you still need, counted as you get it.", function() local n = 0; for _ in pairs(GL.Lists:Queue()) do n = n + 1 end return n > 0 and (n .. (n == 1 and " craft" or " crafts")) or "nothing on it yet" end },
  { "Item tracker", "INV_Misc_Note_01", function() GL.Tracker.Slash("") end, "Show or hide the window that counts what you're collecting.", function() return "count what you farm" end },
  { "Flight paths", "Ability_Mount_Wyvern_01", function() GL.Travel.GoNearest() end, "The arrow to the nearest flight master you haven't learned.", function() return "nearest you lack" end },
  { "Assistant", "gl:ask", function() GL.Assistant.Toggle(true) end, "Ask in plain words: what now, gold, prices, professions, quests.", function() return "ask a question" end },
  { "Class quests", "INV_Scroll_03", function() UI:Show("classquests") end, "Every class quest chain and the next step.", function() return "chains and steps" end },
  { "Gear hunts", "Ability_Marksmanship", function() UI:ShowHunts() end, "Gear you're hunting, with the arrow to it.", function() return "with the arrow" end },
  { "Trainers", "Trade_BlackSmithing", function() UI:FindTrainer() end, "Where to train your profession's next rank.", function() return "next rank" end },
  { "Roll window", "INV_Misc_Coin_02", function() GL.LootRoll.Test() end, "A pretend Need / Greed roll: drag it where you want rolls to show.", function() return "move or try it" end },
  { "Experience bar", "INV_Misc_PocketWatch_01", function() UI:ToggleXP() end, "Set up Gilded Ledger's experience bar.", function() return "set it up" end },
}
function HC.ToolsForMe()
  local out = {}
  for _, t in ipairs(HC.TOOLS) do
    local ok, yes = true, true
    if t[6] then ok, yes = pcall(t[6]) end
    if ok and yes and #out < 12 then out[#out + 1] = t end
  end
  return out
end

-- ------------------------------------------------------------------ the quest glow (2.110.0): on or off, and its looks
local glow
function HC.BuildGlow(page, y)
  local H, FX = 98, GL.QuestFX
  local g = box(page, LW, H, "card"); g:SetPoint("TOPLEFT", 0, y)
  glow = g; page.glow = g
  local top = CreateFrame("Frame", nil, g); top:SetAllPoints(); top:SetFrameLevel(g:GetFrameLevel() + 2)
  g.title = text(top, 11, C.muted); g.title:SetPoint("TOPLEFT", 12, -12); g.title:SetWidth(70); g.title:SetText("Quest glow")
  g.sub = text(top, 11, C.text); g.sub:SetPoint("TOPLEFT", 84, -12); g.sub:SetWidth(168)
  g.more = button(top, "Options", 66, 22, function() GL.QuestGlowUI.Show() end); g.more:SetPoint("TOPRIGHT", -10, -7)
  g.power = button(top, "Off", 48, 22, function() GL.QuestGlow.Toggle(nil, true) end); g.power:SetPoint("TOPRIGHT", -82, -7); g.power.label:SetWidth(44)
  g.looks = {}
  local TW = (LW - 20 - 7 * 4) / 8
  for i, st in ipairs(FX.STYLES) do
    local b = box(top, TW, 54, "field", "Button"); b:SetPoint("TOPLEFT", 10 + (i - 1) * (TW + 4), -36)
    local over = CreateFrame("Frame", nil, b); over:SetAllPoints(); over:SetFrameLevel(b:GetFrameLevel() + 2); over:EnableMouse(false)
    b.st = st
    local look = FX.LOOKS[st.key]
    local size = look.center and 0.33 or 0.44
    b.fx = FX.Build(over, st.key, size); b.fx:SetPoint("CENTER", over, "CENTER", 0, look.center and 0 or -(look.top or 60) * size / 2)
    b:SetScript("OnEnter", function(self)
      self.fx:Still(false)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(st.name, 1, 0.82, 0); GameTooltip:AddLine(st.text, 1, 1, 1, true)
      GameTooltip:AddLine("Click: use this look", 0.7, 0.7, 0.7); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) GameTooltip:Hide(); self.fx:Still(not self.mine) end)
    b:SetScript("OnClick", function()
      Art.sound("click"); GL.settings.questGlowStyle = st.key
      if GL.settings.questGlow then GL.QuestGlow.Changed() else GL.QuestGlow.Toggle(true, true) end -- (picking one is wanting it)
      GL.QuestGlowUI.Refresh(); HC.PaintGlow()
    end)
    g.looks[i] = b
  end
end
function HC.PaintGlow()
  if not (glow and glow:IsVisible()) then return end
  local FX, s = GL.QuestFX, GL.settings
  local on, pick = s.questGlow and true or false, FX.Known(s.questGlowStyle)
  glow.power.label:SetText(on and "On" or "Off"); glow.power:SetActive(on)
  for _, b in ipairs(glow.looks) do
    b.mine = b.st.key == pick
    b.art:Set(b.mine and "open" or "field"); b:SetAlpha((b.mine or not on) and 1 or 0.75)
    b.fx:Tint(FX.Color(s.questGlowColor or "gold")); b.fx:Still(not b.mine)
    if b.mine then glow.sub:SetText(on and b.st.name or "off, click a look") end
  end
end
GL:On("QUEST_GLOW", function() HC.PaintGlow() end)

-- ------------------------------------------------------------------ the page
local function colour(name) return C[name] or C.text end
function UI.BuildHomeCards(page)
  -- you, along the top of the left column
  local me = box(page, LW, 56, "card"); me:SetPoint("TOPLEFT", 0, 0)
  page.portrait = me:CreateTexture(nil, "ARTWORK"); page.portrait:SetSize(38, 38); page.portrait:SetPoint("LEFT", 10, 0)
  page.portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  page.name = text(me, 14, C.text); page.name:SetPoint("TOPLEFT", 58, -11); page.name:SetWidth(180)
  page.line = text(me, 11, C.muted); page.line:SetPoint("TOPLEFT", 58, -30); page.line:SetWidth(200)
  page.xpText = text(me, 10, C.muted, "RIGHT"); page.xpText:SetPoint("TOPRIGHT", -12, -12); page.xpText:SetWidth(130)
  page.xp = UI.Bar(me, 120, 8); page.xp:SetPoint("TOPRIGHT", -12, -32)
  -- the cards
  page.cards = {}
  local CW, CH = (LW - 10) / 2, 90
  for i, cd in ipairs(HC.CARDS) do
    local b = box(page, CW, CH, "card", "Button")
    b:SetPoint("TOPLEFT", ((i - 1) % 2) * (CW + 10), -64 - math.floor((i - 1) / 2) * (CH + 8))
    b.title = text(b, 11, C.muted); b.title:SetPoint("TOPLEFT", 12, -11); b.title:SetWidth(CW - 70); b.title:SetText(cd.title)
    b.tag = text(b, 10, colour(cd.color), "RIGHT"); b.tag:SetPoint("TOPRIGHT", -12, -12); b.tag:SetWidth(60)
    b.value = text(b, 20, colour(cd.color)); b.value:SetPoint("TOPLEFT", 12, -26); b.value:SetWidth(CW - 24)
    b.sub = text(b, 11, C.text); b.sub:SetPoint("TOPLEFT", 12, -53); b.sub:SetWidth(CW - 24); b.sub:SetWordWrap(true); b.sub:SetHeight(30)
    b.sub:SetJustifyV("TOP")
    b.key = cd.key
    b:SetScript("OnClick", function() HC.Open(cd.key); Art.sound("click") end)
    b:SetScript("OnEnter", function(self) if HC.open ~= self.key then self.art:Set("sub_on") end end)
    b:SetScript("OnLeave", function(self) if HC.open ~= self.key then self.art:Set("card") end end)
    page.cards[i] = b
  end
  HC.BuildGlow(page, -64 - 4 * (CH + 8))
  -- the open card
  local p = box(page, RW, PH, "card"); p:SetPoint("TOPLEFT", LW + 12, 0)
  page.panel = p
  p.path = text(p, 11, C.muted); p.path:SetPoint("TOPLEFT", 18, -16); p.path:SetWidth(RW - 36)
  p.title = text(p, 20, C.text); p.title:SetPoint("TOPLEFT", 18, -34); p.title:SetWidth(RW - 200)
  p.sub = text(p, 11, C.muted); p.sub:SetPoint("TOPLEFT", 18, -60); p.sub:SetWidth(RW - 36)
  p.act = button(p, "", 150, 28, function(self) if self.go then self.go() end end); p.act:SetPoint("TOPRIGHT", -16, -30)
  p.act:SetActive(true); p.act.label:SetWidth(180)
  p.stats = {}
  local SW = (RW - 36 - 16) / 3
  for i = 1, 3 do
    local s = box(p, SW, 52, "field"); s:SetPoint("TOPLEFT", 18 + (i - 1) * (SW + 8), -84)
    s.k = text(s, 10, C.muted); s.k:SetPoint("TOPLEFT", 10, -8); s.k:SetWidth(SW - 20)
    s.v = text(s, 16, C.text); s.v:SetPoint("TOPLEFT", 10, -24); s.v:SetWidth(SW - 20)
    p.stats[i] = s
  end
  -- two weeks of your balance, one bar a day
  p.chart = CreateFrame("Frame", nil, p); p.chart:SetSize(RW - 36, 70); p.chart:SetPoint("TOPLEFT", 18, -146)
  p.chart.bars = {}
  local BW = (RW - 36) / 14
  for i = 1, 14 do
    local t = tex(p.chart, C.green, "ARTWORK"); t:SetWidth(BW - 6)
    t.day = text(p.chart, 9, C.muted, "CENTER"); t.day:SetWidth(BW)
    p.chart.bars[i] = t
  end
  -- the rows
  p.rows = {}
  for i = 1, 9 do
    local r = CreateFrame("Button", nil, p); r:SetSize(RW - 36, 38)
    r.back = Art.round(r, "field")
    r.icon = icon(r, 22); r.icon:SetPoint("LEFT", 8, 0)
    r.name = text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 40, -5); r.name:SetWidth(RW - 220)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("BOTTOMLEFT", 40, 5); r.sub:SetWidth(RW - 220)
    r.right = text(r, 12, C.gold, "RIGHT"); r.right:SetPoint("RIGHT", -12, 0); r.right:SetWidth(110)
    r.bar = UI.Bar(r, 90, 6); r.bar:SetPoint("BOTTOMRIGHT", -12, 6); r.bar:Hide()
    r.act = button(r, "", 74, 24, function(self) if self.go then self.go() end end); r.act:SetPoint("RIGHT", -8, 0)
    r.act.label:SetWidth(70)
    r:SetScript("OnEnter", function(self)
      if self.item then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.item); GameTooltip:Show() end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.rows[i] = r
  end
  p.empty = text(p, 12, C.muted); p.empty:SetWidth(RW - 60); p.empty:SetWordWrap(true)
  p.more = text(p, 11, C.muted); p.more:SetPoint("BOTTOMLEFT", 18, 12); p.more:SetWidth(RW - 36)
  -- more rows than fit: the wheel goes through them
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, way)
    local off = math.max(0, math.min((HC.off or 0) - way, HC.most or 0))
    if off ~= (HC.off or 0) then HC.off = off; UI:RefreshHome() end
  end)
  -- the tools: a picture, a name and a line each
  local tb = box(page, RW, 216, "card"); tb:SetPoint("TOPLEFT", LW + 12, -PH - 12)
  page.toolbox = tb
  tb.title = text(tb, 14, C.text); tb.title:SetPoint("TOPLEFT", 16, -12); tb.title:SetWidth(200); tb.title:SetText("Tools")
  tb.all = button(tb, "All tools", 90, 22, function() UI:Show("tools") end); tb.all:SetPoint("TOPRIGHT", -12, -8)
  tb.buttons = {}
  local TW = (RW - 24 - 12) / 3
  for i = 1, 12 do
    local b = box(tb, TW, 38, "button", "Button")
    b:SetPoint("TOPLEFT", 12 + ((i - 1) % 3) * (TW + 6), -38 - math.floor((i - 1) / 3) * 43)
    b.icon = icon(b, 22); b.icon:SetPoint("LEFT", 9, 0)
    b.name = text(b, 11, C.text); b.name:SetPoint("TOPLEFT", 40, -6); b.name:SetWidth(TW - 46)
    b.sub = text(b, 9, C.muted); b.sub:SetPoint("BOTTOMLEFT", 40, 6); b.sub:SetWidth(TW - 46)
    b:SetScript("OnClick", function(self) Art.sound("click"); if self.t then self.t[3]() end end)
    b:SetScript("OnEnter", function(self)
      self.name:SetTextColor(unpack(C.gold))
      if not self.t then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(self.t[1], 1, 0.82, 0); GameTooltip:AddLine(self.t[4], 1, 1, 1, true); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self.name:SetTextColor(unpack(C.text)); GameTooltip:Hide() end)
    tb.buttons[i] = b
  end
end
function HC.PaintTools(page)
  local list = HC.ToolsForMe()
  for i, b in ipairs(page.toolbox.buttons) do
    local t = list[i]
    b.t = t; b:SetShown(t ~= nil)
    if t then
      b.icon:SetTexture(GL.Tools.IconPath(t[2])); b.name:SetText(t[1])
      local ok, s = pcall(t[5]); b.sub:SetText(ok and s or "")
    end
  end
end

function HC.Open(key)
  HC.open, HC.off = HC.BY[key] and key or "next", 0
  GL.settings.homeCard = HC.open
  UI:RefreshHome()
end

function HC.Refresh(page)
  Chars:Update()
  local c = Chars:Me()
  if SetPortraitTexture then SetPortraitTexture(page.portrait, "player") end
  local color = RAID_CLASS_COLORS and c.classFile and RAID_CLASS_COLORS[c.classFile]
  page.name:SetText(c.name or "?")
  page.line:SetText(("Level %d %s %s%s"):format(c.level or 0, c.race or "", color and ("|c" .. (color.colorStr or "ffffffff") .. (c.class or "") .. "|r") or (c.class or ""),
    c.zone and c.zone ~= "" and (" - " .. c.zone) or ""))
  local maxed = (c.level or 0) >= ((GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60)
  if c.xpMax and c.xpMax > 0 and not maxed then
    page.xp:Set(c.xp / c.xpMax, (c.rested or 0) / c.xpMax)
    page.xpText:SetText(("%d%%  -  %d%% rested"):format(c.xp / c.xpMax * 100, math.min((c.rested or 0) / c.xpMax * 100, 150)))
  else page.xp:Set(1); page.xpText:SetText(maxed and "Maximum level" or "") end
  GL.Agenda.Warm(function() if C_Timer then C_Timer.After(0, function() if UI.current == "home" then UI:RefreshHome() end end) end end)
  HC.open = HC.open or (HC.BY[GL.settings.homeCard or ""] and GL.settings.homeCard) or "next"
  -- the faces
  for _, b in ipairs(page.cards) do
    local cd = HC.BY[b.key]
    local ok, v, sub, tag = pcall(cd.face, c)
    if not ok then v, sub, tag = "-", "", "" end
    b.value:SetText(v or "-"); b.sub:SetText(sub or ""); b.tag:SetText(tag or "")
    b.art:Set(HC.open == b.key and "open" or "card")
  end
  -- the open one
  local p = page.panel
  local ok, d = pcall(HC.BY[HC.open].open, c)
  if not ok or type(d) ~= "table" then d = { title = HC.BY[HC.open].title, rows = {}, empty = "Couldn't read this just now." } end
  HC.shown = d
  p.path:SetText(d.path or ""); p.title:SetText(d.title or ""); p.sub:SetText(d.sub or "")
  p.act:SetShown(d.act ~= nil); p.act.label:SetText(d.act or ""); p.act.go = d.go
  if d.act then
    local tw = p.act.label.GetStringWidth and p.act.label:GetStringWidth()
    p.act:SetWidth(math.max(110, (type(tw) == "number" and tw or #d.act * 7) + 30))
  end
  local y = -84
  for i, s in ipairs(p.stats) do
    local st = d.stats and d.stats[i]
    s:SetShown(st ~= nil)
    if st then s.k:SetText(st[1]); s.v:SetText(st[2]); s.v:SetTextColor(unpack(colour(st[3] or "text"))) end
  end
  if d.stats then y = y - 62 end
  -- the chart
  p.chart:SetShown(d.chart ~= nil)
  if d.chart then
    p.chart:ClearAllPoints(); p.chart:SetPoint("TOPLEFT", 18, y)
    local lo, hi
    for _, day in ipairs(d.chart) do if day.gold then lo, hi = math.min(lo or day.gold, day.gold), math.max(hi or day.gold, day.gold) end end
    local span = (hi and lo and hi > lo) and (hi - lo) or 1
    local BW = (RW - 36) / 14
    for i, t in ipairs(p.chart.bars) do
      local day = d.chart[i]
      t:SetShown(day and day.gold ~= nil); t.day:SetShown(day ~= nil)
      if day then
        local h = day.gold and (6 + (day.gold - (lo or 0)) / span * 44) or 1
        t:ClearAllPoints(); t:SetPoint("BOTTOMLEFT", p.chart, "BOTTOMLEFT", (i - 1) * BW + 3, 14); t:SetHeight(h)
        Art.tint(t, day.today and C.gold or ((day.change or 0) < 0 and C.red or C.green))
        t.day:ClearAllPoints(); t.day:SetPoint("BOTTOM", p.chart, "BOTTOMLEFT", (i - 0.5) * BW, 0)
        t.day:SetText((i % 2 == 0 or day.today) and (day.today and "now" or tostring(day.day or "")) or "")
      end
    end
    y = y - 80
  end
  -- the rows
  local rows = d.rows or {}
  local room = math.max(1, math.floor((PH + y - 26) / 42))
  HC.most = math.max(0, #rows - room)
  local off = math.min(HC.off or 0, HC.most); HC.off = off
  for i, r in ipairs(p.rows) do
    local row = i <= room and rows[i + off]
    r:SetShown(row and true or false)
    if row then
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 18, y - (i - 1) * 42)
      local hasIcon = row.icon ~= nil
      r.icon:SetShown(hasIcon); if r.icon.ring then r.icon.ring:SetShown(hasIcon) end
      if hasIcon then r.icon:SetTexture(row.icon) end
      local x = hasIcon and 40 or 12
      r.name:ClearAllPoints(); r.sub:ClearAllPoints()
      if row.sub and row.sub ~= "" then r.name:SetPoint("TOPLEFT", x, -5); r.sub:SetPoint("BOTTOMLEFT", x, 5)
      else r.name:SetPoint("LEFT", x, 0) end
      r.name:SetText(row.name or ""); r.sub:SetText(row.sub or "")
      r.item = row.item
      r.act:SetShown(row.act ~= nil); r.act.label:SetText(row.act or ""); r.act.go = row.go
      r.right:ClearAllPoints(); r.right:SetPoint("RIGHT", row.act and -90 or -12, row.bar and 5 or 0)
      r.right:SetText(row.right or "")
      r.bar:SetShown(row.bar ~= nil)
      if row.bar then r.bar:ClearAllPoints(); r.bar:SetPoint("BOTTOMRIGHT", row.act and -90 or -12, 5); r.bar:Set(row.bar) end
    end
  end
  p.empty:SetShown(#rows == 0 and d.empty ~= nil)
  if #rows == 0 then p.empty:ClearAllPoints(); p.empty:SetPoint("TOPLEFT", 18, y - 4); p.empty:SetText(d.empty or "") end
  p.more:SetText(#rows > room and ("%d-%d of %d, scroll for more"):format(off + 1, math.min(off + room, #rows), #rows) or "")
  HC.PaintTools(page); HC.PaintGlow()
end

UI.BuildHome = UI.BuildHomeCards
function UI:RefreshHome()
  local page = self.pages and self.pages.home
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  todoList = nil
  return HC.Refresh(page)
end
