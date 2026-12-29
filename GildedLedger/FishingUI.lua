-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Professions > Fishing: where you stand (skill, this water, the next rank), the one-key and sound settings, and tabs
-- for the leveling route, where to fish, gear and lures, trainers, WoW Forever's additions and your catches.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, FB = GL.UI, GL.Fishing
local kit = UI.kit
local C, text, icon, button, check = kit.C, kit.text, kit.icon, kit.button, kit.check
local W = 908
local view = { tab = "level" }
FB.view = view
FB.TABS = { { "level", "Leveling" }, { "where", "Where to fish" }, { "gear", "Gear & lures" }, { "trainers", "Trainers" },
  { "forever", "Forever's extras" }, { "catch", "My catches" } }
local SOUNDS = { off = "Splash: normal", focus = "Splash: loud", loud = "Splash: loudest" }

local function N(n) return tostring(math.floor(n + 0.5)) end
local function side() return UnitFactionGroup and UnitFactionGroup("player") end

-- the three lines at the top, and the arrows they offer
function FB.Status()
  local F = GL.FISH or {}
  local rank, max, mod = FB.Skill()
  local lines, acts = {}, {}
  if not rank then
    lines[1] = "You haven't learned Fishing. Any fishing trainer teaches it from level 5."
    acts[#acts + 1] = { "Arrow to a fishing trainer", FB.GoTrainer }
    return lines, acts
  end
  local eff = rank + (mod or 0)
  local rankName = "Apprentice"
  for _, r in ipairs(F.RANKS or {}) do if r.max == max then rankName = r.name end end
  local toMax = FB.CatchesTo(rank, max)
  lines[1] = ("Fishing %d / %d%s - %s.%s"):format(rank, max, (mod or 0) > 0 and (" (+%d from gear)"):format(mod) or "", rankName,
    rank < max and ("  About %s catches to %d, %s to 300."):format(N(toMax), max, N(FB.CatchesTo(rank, 300))) or "")
  local _, t, where = FB.Zone()
  if t then
    local lure, bonus = FB.PickLure(eff, t.sure, false)
    local v = eff >= t.sure and "nothing gets away" or eff >= t.cast and "some get away" or "nothing bites yet"
    lines[2] = ("Here (%s): bites from %d, sure at %d - you're at %d, %s.%s"):format(where or t.name, t.cast, t.sure, eff, v,
      eff < t.sure and (lure and ("  %s (+%d) takes you to %d%s."):format(GL.ItemName(lure) or "A lure", bonus, eff + bonus,
        eff + bonus >= t.sure and " - enough" or eff + bonus >= t.cast and ", some still get away" or ", still short") or "  No lure in your bags helps.") or "")
  else
    lines[2] = "Here: not a zone in the list - see Where to fish."
  end
  local nx = FB.NextRank(rank, max, UnitLevel and UnitLevel("player") or 1)
  if nx then
    local r = nx.rank
    if nx.ready then lines[3] = ("Learn %s now: %s"):format(r.name, r.how)
    else lines[3] = ("Next: %s at Fishing %d and level %d. %s"):format(r.name, r.from, r.level, r.how) end
    if r.npc then acts[#acts + 1] = { "Arrow to " .. r.npc[1], function() FB.GoTo(r.npc[1], r.npc[2], r.npc[3], r.npc[4], r.npc[5], r.name .. " Fishing") end } end
  else
    lines[3] = "Artisan - the most there is. Lures and gear take you past 300 for the hardest water."
  end
  acts[#acts + 1] = { "Arrow to nearest trainer", FB.GoTrainer }
  return lines, acts
end

-- ------------------------------------------------------------------ the tabs' rows
-- { head } or { name, body, right, sub, item, go, tip, hot }
local function rowsLevel()
  local F = GL.FISH or {}
  local rank = FB.Skill() or 0
  local s = side()
  local out = {}
  for _, st in ipairs(F.ROUTE or {}) do
    local here = rank >= st[1] and rank < st[2] or (st[2] == 300 and rank >= 300)
    out[#out + 1] = { head = ("Fishing %d - %d  (about %s catches)%s"):format(st[1], st[2], N(FB.CatchesTo(st[1], st[2])), here and "  - you're here" or ""), hot = here }
    out[#out + 1] = { name = "Where", body = st.both .. "  " .. ((s == "Horde" and st.H) or (s == "Alliance" and st.A) or (st.A .. " / " .. st.H)) }
    out[#out + 1] = { name = "Cook along", body = st.cook }
    out[#out + 1] = { name = "Pools", body = st.pools }
    out[#out + 1] = { name = "Tip", body = st.tip }
  end
  out[#out + 1] = { head = "Ranks" }
  for _, r in ipairs(F.RANKS or {}) do
    out[#out + 1] = { name = ("%s (to %d)"):format(r.name, r.max), body = ("From Fishing %d, level %d. %s"):format(r.from, r.level, r.how),
      right = r.npc and "arrow" or nil, go = r.npc and function() FB.GoTo(r.npc[1], r.npc[2], r.npc[3], r.npc[4], r.npc[5], r.name .. " Fishing") end }
  end
  out[#out + 1] = { head = "Nat Pagle's four fish (keep them for the Artisan quest)" }
  for _, f in ipairs(F.ARTISAN or {}) do out[#out + 1] = { name = f[1], body = f[2] } end
  out[#out + 1] = { head = "How skill works" }
  out[#out + 1] = { name = "Catches a point", body = "About 1 catch a point to 75, 2 to 145, 3 to 190, 4 to 225, 5 to 265 and 6 to 300 - about 900 catches in all. Only fish you land count." }
  out[#out + 1] = { name = "Zones", body = F.TIER_NOTE }
  return out
end
local function rowsWhere()
  local F = GL.FISH or {}
  local rank, _, mod = FB.Skill()
  local eff = (rank or 0) + (mod or 0)
  local mine = FB.Zone()
  local out = { { head = "Bites from / nothing gets away at - your skill " .. eff } }
  for i, t in ipairs(F.TIERS or {}) do
    local v = eff >= t.sure and "|cff73e68call yours|r" or eff >= t.cast and "|cfffab84dsome get away|r" or "|cffff6060not yet|r"
    out[#out + 1] = { name = ("%d / %d"):format(t.cast, t.sure), body = t.name .. ": " .. table.concat(t.zones, ", ") .. ".", right = v,
      sub = i == mine and "you're here" or nil, hot = i == mine }
  end
  local subs = {}
  for z, i in pairs(F.SUBZONES or {}) do subs[#subs + 1] = ("%s (%d)"):format(z, F.TIERS[i].sure) end
  table.sort(subs)
  out[#out + 1] = { name = "Harder water", body = "Inside a zone: " .. table.concat(subs, ", ") .. "." }
  out[#out + 1] = { name = "Why it matters", body = F.TIER_NOTE }
  -- where your own got-aways happened
  local away = {}
  for z, n in pairs(GL.db.fishAway or {}) do away[#away + 1] = ("%s %d"):format(z, n) end
  if #away > 0 then table.sort(away); out[#out + 1] = { name = "Your got-aways", body = table.concat(away, ", ") .. "." } end
  return out
end
local function rowsGear()
  local F = GL.FISH or {}
  local rank = FB.Skill() or 0
  local out = { { head = "Poles" } }
  for _, p in ipairs(F.POLES or {}) do
    local have = GL.Owned(p[1]) > 0 or (GetInventoryItemID and GetInventoryItemID("player", 16) == p[1])
    out[#out + 1] = { item = p[1], name = GL.ItemName(p[1]) or ("item " .. p[1]), body = p[4] .. (p[3] and ("  Needs " .. p[3] .. ".") or ""),
      right = "+" .. p[2], sub = have and "|cff73e68cyou have it|r" or nil }
  end
  out[#out + 1] = { head = "Lures (on the pole for a few minutes; the one-key button picks for you)" }
  for _, l in ipairs(F.LURES or {}) do
    local n = GL.Owned(l[1])
    out[#out + 1] = { item = l[1], name = GL.ItemName(l[1]) or l[5]:match("^[^%-]+"), body = l[5] .. (l[4] > 0 and ("  Fishing " .. l[4] .. "+.") or ""),
      right = ("+%d, %d min"):format(l[2], l[3]), sub = n > 0 and ("|cff73e68cyou have %d|r"):format(n) or (l[4] > rank and "|cfffab84dneeds more skill|r" or nil) }
  end
  out[#out + 1] = { head = "Other boosts" }
  for _, b in ipairs(F.BOOSTS or {}) do
    local id = type(b[1]) == "number" and b[1] or nil
    out[#out + 1] = { item = id, name = id and GL.ItemName(id) or b[3]:match("^[^%-(]+"), body = b[3], right = "+" .. b[2] }
  end
  out[#out + 1] = { head = "Fish dishes that say +Fishing (Well Fed, 15 min - not confirmed in the game yet)" }
  local food = {}
  for _, f in ipairs(F.FOOD or {}) do food[#food + 1] = ("%s +%d"):format(f[1], f[2]) end
  out[#out + 1] = { name = "Dishes", body = table.concat(food, ", ") .. "." }
  return out
end
local function rowsTrainers()
  local F = GL.FISH or {}
  local out = { { head = "Ranks you can't learn from a trainer" } }
  for _, r in ipairs(F.RANKS or {}) do
    if r.npc then
      out[#out + 1] = { name = r.npc[1], body = ("%s Fishing - %s %.1f, %.1f"):format(r.name, r.npc[5], r.npc[3], r.npc[4]), right = "arrow",
        go = function() FB.GoTo(r.npc[1], r.npc[2], r.npc[3], r.npc[4], r.npc[5], r.name .. " Fishing") end }
    end
  end
  out[#out + 1] = { head = view.allTrainers and "Every fishing trainer (Apprentice and Journeyman)" or "Fishing trainers on your side, nearest first" }
  for _, t in ipairs(FB.Trainers(view.allTrainers)) do
    out[#out + 1] = { name = t.name, body = ("%s %.1f, %.1f%s"):format(t.zone, t.x, t.y, t.side == "Both" and " - both sides" or (view.allTrainers and (" - " .. t.side) or "")),
      right = t.dist and (N(t.dist) .. " yd") or "arrow", go = function() FB.GoTo(t.name, t.point and t.point.map, t.x, t.y, t.zone, "fishing trainer") end }
  end
  return out
end
local function rowsForever()
  local out = { { head = "What WoW Forever added to fishing (as of " .. ((GL.FISH and GL.FISH.ASOF) or "?") .. ")" } }
  for _, f in ipairs(GL.FISH and GL.FISH.FOREVER or {}) do out[#out + 1] = { name = f[1], body = f[2] } end
  return out
end
local function rowsCatch()
  local rows = {}
  for zone, items in pairs(FB.Log()) do
    for id, n in pairs(items) do rows[#rows + 1] = { zone = zone, id = id, n = n } end
  end
  table.sort(rows, function(a, b) if a.zone ~= b.zone then return a.zone < b.zone end return a.n > b.n end)
  local out, last = {}, nil
  local s = FB.session
  if s and s.casts > 0 then
    local med, fast, n = FB.BiteTime()
    out[#out + 1] = { head = "This session" }
    out[#out + 1] = { name = ("%d caught"):format(s.n), body = ("%d casts, %d with no bite, %d got away, %d reeled too soon.%s"):format(s.casts, s.noBite, s.away, s.early,
      med and ("  Bites come after about %.0fs (fastest %.0fs, last %d)."):format(med, fast, n) or ""), right = GL.Money(s.worth, true) }
  end
  for _, r in ipairs(rows) do
    if r.zone ~= last then out[#out + 1] = { head = r.zone }; last = r.zone end
    local p = GL.AuctionPrice(r.id)
    out[#out + 1] = { item = r.id, name = GL.ItemName(r.id) or ("item " .. r.id), body = p and (GL.Money(p, true) .. " each") or "", right = tostring(r.n) }
  end
  if #out == 0 then out[1] = { name = "Nothing yet", body = "Everything you fish is noted here by zone." } end
  return out
end
FB.ROWS = { level = rowsLevel, where = rowsWhere, gear = rowsGear, trainers = rowsTrainers, forever = rowsForever, catch = rowsCatch }

-- ------------------------------------------------------------------ the page
function UI.BuildFishing(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Fishing")
  page.lines = {}
  for i = 1, 3 do
    page.lines[i] = text(page, i == 1 and 13 or 11, i == 1 and C.text or C.muted); page.lines[i]:SetPoint("TOPLEFT", 90, -8 - (i - 1) * 18)
    page.lines[i]:SetWidth(600); page.lines[i]:SetWordWrap(false)
  end
  page.acts = {}
  for i = 1, 2 do
    page.acts[i] = button(page, "", 200, 24, function(self) if self.fn then self.fn() end end)
    page.acts[i]:SetPoint("TOPRIGHT", page, "TOPLEFT", W, -2 - (i - 1) * 28)
  end
  -- one-key fishing and sound
  page.key = button(page, "", 190, 24, function()
    if IsShiftKeyDown and IsShiftKeyDown() then FB.SetKey(nil) else FB.PickKey() end
  end)
  page.key:SetPoint("TOPLEFT", 0, -66)
  page.key:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("One-key fishing", 1, 0.82, 0.3)
    GameTooltip:AddLine("Press it to cast (or to put on the lure this water needs), press it again when you hear the splash to reel in.", 1, 1, 1, true)
    GameTooltip:AddLine("Only while you hold a fishing pole and out of combat - otherwise the key does what it always does.", 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine("If reeling in does nothing, clear your target first: the game's Interact goes to a target before the bobber.", 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine("Click to choose a key; Shift-click to clear it. It can also be set in Key Bindings > AddOns.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  page.key:HookScript("OnLeave", function() GameTooltip:Hide() end)
  page.sound = button(page, "", 150, 24, function() FB.Slash("sound"); UI:RefreshFishing() end)
  page.sound:SetPoint("LEFT", page.key, "RIGHT", 8, 0)
  page.sound:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("The splash", 1, 0.82, 0.3)
    GameTooltip:AddLine("The game doesn't let addons know when a fish bites, so the game's own splash is the cue. While you hold a pole:", 1, 1, 1, true)
    GameTooltip:AddLine("loud - sound effects up; music, ambience and dialog off; sound keeps playing with the game in the background.", 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine("loudest - the same and the main volume up too.", 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine("Your volumes come back when you put the pole away. Click to change.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  page.sound:HookScript("OnLeave", function() GameTooltip:Hide() end)
  local function refresh() FB.HookWorld(); FB.Update(); UI:RefreshFishing() end
  page.checks = {}
  local ticks = { { "One key", "fishOneKey" }, { "Double right-click casts", "fishDouble" }, { "Lure automatically", "fishAutoLure" },
    { "Lure even when not needed", "fishLureAlways" }, { "Sound on no bite", "fishNoBite" }, { "Fishing bar", "fishBar" } }
  local x, y = 360, -66
  for i, t in ipairs(ticks) do
    local c = check(page, t[1], t[2], refresh)
    if i == 4 then x, y = 360, -88 end
    c:SetPoint("TOPLEFT", x, y - 3)
    c:SetWidth(180)
    x = x + 182
    page.checks[#page.checks + 1] = c
  end
  page.tabs = {}
  local tx = 0
  for _, t in ipairs(FB.TABS) do
    local w = math.max(80, #t[2] * 7 + 24)
    local b = button(page, t[2], w, 24, function() view.tab = t[1]; UI:RefreshFishing() end)
    b:SetPoint("TOPLEFT", tx, -118); tx = tx + w + 4
    page.tabs[t[1]] = b
  end
  page.all = button(page, "", 150, 24, function() view.allTrainers = not view.allTrainers; UI:RefreshFishing() end)
  page.all:SetPoint("TOPRIGHT", page, "TOPLEFT", W, -118)
  page.list = kit.list(page, W, 36, 10, function(r)
    r.head = text(r, 13, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); r.head:SetPoint("LEFT", 8, 0); r.head:SetWidth(W - 30)
    r.icon = icon(r, 22); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12, C.text); r.name:SetPoint("LEFT", 34, 0); r.name:SetWidth(200); r.name:SetWordWrap(true)
    r.body = text(r, 11, C.muted); r.body:SetPoint("LEFT", 240, 0); r.body:SetWidth(520); r.body:SetWordWrap(true)
    r.right = text(r, 12, C.gold, "RIGHT"); r.right:SetPoint("TOPRIGHT", -12, -5); r.right:SetWidth(130)
    r.sub = text(r, 10, C.muted, "RIGHT"); r.sub:SetPoint("BOTTOMRIGHT", -12, 5); r.sub:SetWidth(130)
    r:SetScript("OnClick", function(self) if self.d and self.d.go then self.d.go() end end)
  end, function(r, d)
    r.d = d
    local isHead = d.head ~= nil
    r.head:SetShown(isHead)
    for _, w in ipairs({ r.icon, r.icon.ring, r.name, r.body, r.right, r.sub }) do if w then w:SetShown(not isHead) end end
    if isHead then
      r.head:SetText(d.head); r.head:SetTextColor(unpack(d.hot and C.green or C.gold)); r.bg:SetAlpha(0.25); r.tip = nil; return
    end
    r.bg:SetAlpha(1)
    r.icon:SetShown(d.item ~= nil); if r.icon.ring then r.icon.ring:SetShown(d.item ~= nil) end
    if d.item then r.icon:SetTexture(GL.ItemIcon(d.item)) end
    r.name:SetText(d.name or ""); r.name:SetTextColor(unpack(d.hot and C.green or C.text))
    r.body:SetText(d.body or ""); r.body:SetWidth((d.right or d.sub) and 520 or 650)
    r.right:SetText(d.right or ""); r.sub:SetText(d.sub or "")
    r.tip = d.item and function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(d.item); GameTooltip:Show() end
      or (d.go and function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine("Click: the arrow points there.", 0.8, 0.8, 0.8); GameTooltip:Show() end) or nil
  end)
  page.list:SetPoint("TOPLEFT", 0, -148)
end

function UI:RefreshFishing()
  local page = self.pages and self.pages.fishing
  if not page or not page.list or not page:IsShown() then return end
  local lines, acts = FB.Status()
  for i, fs in ipairs(page.lines) do fs:SetText(lines[i] or "") end
  for i, b in ipairs(page.acts) do
    local a = acts[i]
    b:SetShown(a ~= nil)
    if a then b.label:SetText(a[1]); b.fn = a[2] end
  end
  local k = FB.KeyText()
  page.key.label:SetText(k and ("Fishing key: " .. k) or "Choose a fishing key")
  page.sound.label:SetText(SOUNDS[FB.SoundMode()] or "Splash")
  for _, c in ipairs(page.checks) do c:Refresh() end
  for key, b in pairs(page.tabs) do b:SetActive(key == view.tab) end
  page.all:SetShown(view.tab == "trainers")
  page.all.label:SetText(view.allTrainers and "Both sides" or "My side")
  page.list:Set((FB.ROWS[view.tab] or rowsLevel)(), true)
end

UI.AddPage("fishing", "Fishing", "gear", UI.BuildFishing, function() UI:RefreshFishing() end)
