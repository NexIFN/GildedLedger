-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- "Up next" on the Home page: one short list of what is worth doing now, from every part of the addon - talent points
-- to learn, the dungeon for your level, cooldowns that are ready, books and Reals to hand in, Favor to spend, a flight
-- path you're missing, a repair. Each entry opens the page it comes from. Only what is already known is read here
-- (no waiting); the slower lists (Questie's world index, the books) are started in the background and fill in.
local _, GL = ...
local A = {}
GL.Agenda = A

local function level() return UnitLevel and UnitLevel("player") or 1 end

-- each source: returns an entry { icon, text, sub, go = function, prio } or nil
A.sources = {}
local function add(fn) A.sources[#A.sources + 1] = fn end

-- talent points planned up to your level and not learned
add(function()
  local T = GL.Talents
  local n = T and T.Pending and T.Pending() or 0
  if n <= 0 then return nil end
  return { icon = "Interface\\Icons\\Ability_Marksmanship", text = ("%d talent point%s to learn"):format(n, n == 1 and "" or "s"),
    sub = "From your plan. Learn them on the Talents page.", go = function() GL.UI:Select("talents") end, prio = 90 }
end)

-- repair
add(function()
  local dur = GL.Chars and GL.Chars.Durability and GL.Chars.Durability()
  if not dur or dur >= 30 then return nil end
  return { icon = "Interface\\Icons\\Trade_BlackSmithing", text = ("Repair: your gear is at %d%%"):format(dur),
    sub = "Below 30% durability.", prio = 95 }
end)

-- the dungeon that fits your level best
add(function()
  local WD = GL.World
  local ix = WD and WD.index
  if not ix then return nil end
  local me, best, bestD = level(), nil, nil
  for area, d in pairs(ix.dungeons) do
    if not d.raid and d.min and d.max and me >= d.min - 1 and me <= d.max + 1 then
      local mid = d.rec or (d.min + d.max) / 2
      local dist = math.abs(me - mid)
      if not bestD or dist < bestD then best, bestD = { area = area, d = d }, dist end
    end
  end
  if not best then return nil end
  local d = best.d
  return { icon = "Interface\\Icons\\INV_Misc_Key_14", text = d.name,
    sub = ("Dungeon for your level (%s)%s"):format(d.open and (d.min .. "+") or (d.min .. "-" .. d.max),
      #d.quests > 0 and (", %d quest%s"):format(#d.quests, #d.quests == 1 and "" or "s") or ""),
    go = function() GL.UI:Show("dungeons"); GL.UI.ShowDungeon(best.area) end, prio = 50 }
end)

-- the next attunement step you can do
add(function()
  local WD = GL.World
  if not (WD and WD.index and WD.Attunements) then return nil end
  for _, a in ipairs(WD.Attunements()) do
    if a.next and a.done > 0 and (a.next.level or 99) <= level() + 2 then
      return { icon = "Interface\\Icons\\INV_Misc_Key_11", text = "Next: " .. (a.next.name or "?"),
        sub = ("Attunement: %s (%d of %d done)"):format(a.name, a.done, #a.chain), go = function() GL.UI:Select("attune") end, prio = 40 }
    end
  end
end)

-- profession cooldowns ready
add(function()
  local CD = GL.Cooldowns
  local n = CD and CD.Ready and CD.Ready() or 0
  if n <= 0 then return nil end
  return { icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", text = ("%d profession cooldown%s ready"):format(n, n == 1 and "" or "s"),
    sub = "Transmutes, cloth and the like, on any character.", go = function() GL.UI:Select("cooldowns") end, prio = 70 }
end)

-- Library Books in your bags, or a reward tier you've reached
add(function()
  local CO = GL.Collect
  if not (CO and CO.books) then return nil end
  local got, have = CO.BookCounts(CO.books)
  if have > 0 then
    return { icon = "Interface\\Icons\\INV_Misc_Book_09", text = ("%d Library Book%s to hand in"):format(have, have == 1 and "" or "s"),
      sub = ("%d turned in so far"):format(got), go = function() GL.UI:Select("library") end, prio = 75 }
  end
  for _, t in ipairs(GL.BOOK_REWARD_TIERS or {}) do
    local n = tonumber(t.books:match("%d+")) or 99
    if got >= n and not (GL.World and GL.World.Done(t.questID)) and level() >= (t.req or 1) then
      return { icon = "Interface\\Icons\\INV_Misc_Book_09", text = "Library reward ready: " .. t.quest,
        sub = ("%s turned in"):format(t.books), go = function() GL.UI:Select("library") end, prio = 75 }
    end
  end
end)

-- Undermine Reals to spend
add(function()
  local CO = GL.Collect
  local n = CO and CO.REAL and GL.Owned and GL.Owned(CO.REAL) or 0
  if n <= 0 then return nil end
  return { icon = GL.ItemIcon and GL.ItemIcon(CO.REAL) or "Interface\\Icons\\INV_Misc_Coin_17",
    text = ("%d Undermine Real%s"):format(n, n == 1 and "" or "s"), sub = "See what they buy.", go = function() GL.UI:Select("reals") end, prio = 30 }
end)

-- Merchant's Favor recipes you can buy now, for your professions
add(function()
  local CO = GL.Collect
  local bal = CO and CO.FavorBalance and CO.FavorBalance()
  if not bal or bal <= 0 then return nil end
  local mine = {}
  for _, p in ipairs(GL.Chars and GL.Chars.Professions() or {}) do mine[p.name] = p.rank end
  local n = 0
  for _, r in ipairs(GL.MERCHANT_RECIPES or {}) do
    if mine[r.profession] and r.cost <= bal and mine[r.profession] >= (r.skill or 0) - 25 then n = n + 1 end
  end
  if n == 0 then return nil end
  return { icon = "Interface\\Icons\\INV_Scroll_03", text = ("%d Favor recipe%s you can buy"):format(n, n == 1 and "" or "s"),
    sub = ("You have %d Merchant's Favor."):format(bal), go = function() GL.UI:Select("favor") end, prio = 60 }
end)

-- a flight path in this zone you haven't learned
add(function()
  local TV = GL.Travel
  local zone = GetRealZoneText and GetRealZoneText()
  if not (TV and A.masters and zone) then return nil end
  local miss = TV.Missing(zone, A.masters)
  if #miss == 0 then return nil end
  return { icon = "Interface\\Icons\\Ability_Mount_Wyvern_01", text = "Flight path: " .. miss[1].name,
    sub = ("Not learned yet, here in %s."):format(zone), go = function() TV.GoNearest() end, prio = 65 }
end)

-- bags nearly full
add(function()
  local c = GL.Chars and GL.Chars:Me()
  if not (c and c.slots and c.slots > 0 and (c.free or 99) <= 3) then return nil end
  return { icon = "Interface\\Icons\\INV_Misc_Bag_08", text = ("Bags almost full: %d free"):format(c.free or 0),
    sub = "The Sell page shows the best way to clear them.", go = function() GL.UI:Select("sell") end, prio = 80 }
end)

-- every entry, most urgent first
function A.List()
  local out = {}
  for _, fn in ipairs(A.sources) do
    local ok, e = pcall(fn)
    if ok and e then out[#out + 1] = e end
  end
  table.sort(out, function(a, b) return (a.prio or 0) > (b.prio or 0) end)
  return out
end

-- start the slower lists once; Home refreshes when they're in
function A.Warm(done)
  if A.warmed then return end
  A.warmed = true
  local function again() if done then done() end end
  if GL.World and GL.World.Build then GL.World.Build(again) end
  if GL.Collect and GL.Collect.Books then GL.Collect.Books(again) end
  if GL.Travel and GL.Travel.Masters then GL.Travel.Masters(function(list) A.masters = list; again() end) end
end
