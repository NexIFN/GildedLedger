-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- What the World tab works out: which zones fit your level and how many of their quests you've done, which bosses still
-- owe you a Real today, and what each dock is called. The lists are in Data\WorldTab.lua.
local _, GL = ...
local ZT = {}
GL.WorldTab = ZT

local function horde() return UnitFactionGroup and UnitFactionGroup("player") == "Horde" end
local function flagged(q) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(q) or false end
local function level() return UnitLevel and UnitLevel("player") or 1 end
ZT.Level = level

-- ------------------------------------------------------------------ zones
local quests, counts, countsAt = {}, {}, {}
-- the quests that start in a zone for your side (class, profession and repeatable ones left out)
function ZT.Quests(z)
  local side = horde() and 7 or 6
  local key = z[1] * 10 + side
  if not quests[key] then
    local l, id = {}, 0
    for step in z[side]:gmatch("%d+") do id = id + tonumber(step); l[#l + 1] = id end
    quests[key] = l
  end
  return quests[key]
end
-- done, all; read again after a minute or a quest
function ZT.Done(z)
  local now = GetTime and GetTime() or 0
  if not counts[z] or now - countsAt[z] > 60 then
    local n = 0
    for _, q in ipairs(ZT.Quests(z)) do if flagged(q) then n = n + 1 end end
    counts[z], countsAt[z] = n, now
  end
  return counts[z], #ZT.Quests(z)
end
GL:On("QUEST_TURNED_IN", function() counts = {} end)
function ZT.Forget() counts, quests = {}, {} end
function ZT.Zone(map) for _, z in ipairs(GL.ZONES) do if z[1] == map then return z end end end
-- "fit", "soon" (within 3 levels), "hard", "easy", or "enemy" (the other side's own land)
function ZT.Fit(z, lvl)
  lvl = lvl or level()
  if z[5] == (horde() and "A" or "H") then return "enemy" end
  if lvl > z[4] + 1 and not (z[4] >= 60 and lvl >= 60) then return "easy" end
  if lvl < z[3] then return z[3] - lvl <= 3 and "soon" or "hard" end
  return "fit"
end
-- the zones for you now, the one with the most quests left first
function ZT.Picks()
  local out = {}
  for _, z in ipairs(GL.ZONES) do
    if ZT.Fit(z) == "fit" then
      local done, all = ZT.Done(z)
      if all - done > 0 then out[#out + 1] = { z = z, left = all - done } end
    end
  end
  table.sort(out, function(a, b) if a.left ~= b.left then return a.left > b.left end return a.z[1] < b.z[1] end)
  return out
end
local dungeons
-- the dungeons whose door is in a zone
function ZT.Dungeons(map)
  local ix = GL.World and GL.World.index
  if not ix then if GL.World and GL.World.Build then GL.World.Build() end return {} end
  if not dungeons then
    dungeons = {}
    for area, dg in pairs(ix.dungeons or {}) do
      local seen = {}
      for _, p in ipairs(GL.World.EntrancePoints(dg)) do
        local m = p.map or GL.Nav.MapFor(p.area)
        if m and not seen[m] then
          seen[m] = true; dungeons[m] = dungeons[m] or {}
          table.insert(dungeons[m], { area = area, name = dg.name, min = dg.min, max = dg.max, raid = dg.raid })
        end
      end
    end
    for _, l in pairs(dungeons) do table.sort(l, function(a, b) if (a.min or 0) ~= (b.min or 0) then return (a.min or 0) < (b.min or 0) end return a.name < b.name end) end
  end
  return dungeons[map] or {}
end
-- your side's flight masters in a zone: { name, x, y }
function ZT.Flights(map)
  local side, out = horde() and "H" or "A", {}
  for _, f in ipairs(GL.MAP_LANDMARKS and GL.MAP_LANDMARKS.flight or {}) do
    if f[1] == map and f[4]:find(side, 1, true) then out[#out + 1] = { name = f[5], x = f[2] / 100, y = f[3] / 100 } end
  end
  return out
end

-- ------------------------------------------------------------------ Reals
-- { { name, bosses = { { id, name, n, got } }, left, got } }, how many bosses still give one today, how many Reals that is
function ZT.Reals()
  local CO = GL.Collect
  local mine, learned, known = CO.MyReals(), CO.RealsData().bosses, {}
  local out, open, worth = {}, 0, 0
  for _, d in ipairs(GL.REAL_BOSSES) do
    local e = { name = d[1], bosses = {}, left = 0, got = 0, max = d[3] } -- (max: how many give one, where which ones isn't settled)
    local w = 0
    for _, b in ipairs(d[2]) do
      known[b[1]] = true
      local n = math.max(b[3] or 1, learned[b[1]] and learned[b[1]].n or 1)
      local got = mine.got[b[1]] ~= nil
      e.bosses[#e.bosses + 1] = { id = b[1], name = b[2], n = n, got = got, maybe = b[4] and not learned[b[1]] or nil }
      if got then e.got = e.got + 1 else e.left = e.left + 1; w = w + n end
    end
    if e.max then e.left = math.max(0, math.min(e.left, e.max - e.got)); w = e.left end
    open, worth = open + e.left, worth + w
    out[#out + 1] = e
  end
  local more = { name = "Others that gave you one", bosses = {}, left = 0, got = 0 }
  for id, b in pairs(learned) do
    if not known[id] then
      local got = mine.got[id] ~= nil
      more.bosses[#more.bosses + 1] = { id = id, name = b.name or ("Creature " .. id), n = b.n or 1, got = got }
      if got then more.got = more.got + 1 else more.left = more.left + 1; open = open + 1; worth = worth + (b.n or 1) end
    end
  end
  table.sort(more.bosses, function(a, b) return a.name < b.name end)
  if #more.bosses > 0 then out[#out + 1] = more end
  return out, open, worth
end
function ZT.Weekly()
  local out = {}
  for _, q in ipairs(GL.REAL_WEEKLY) do
    local on = C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(q[1]) or false
    out[#out + 1] = { id = q[1], name = q[2], items = q[3], done = flagged(q[1]), on = on }
  end
  return out
end

-- ------------------------------------------------------------------ docks
local docks
-- "mapID:destination" -> { kind, side, map, x, y, from = what this dock is called }
function ZT.Docks()
  if docks then return docks end
  docks = {}
  local LM, T = GL.MAP_LANDMARKS or {}, GL.TRANSPORT_TIMES or { at = {} }
  local function add(kind, t, side, first)
    for i = first, #t do docks[t[1] .. ":" .. t[i]] = { kind = kind, side = side, map = t[1], x = t[2] / 100, y = t[3] / 100, to = t[i] } end
  end
  for _, t in ipairs(LM.zeppelin or {}) do add("zeppelin", t, "H", 4) end
  for _, t in ipairs(LM.ship or {}) do add("boat", t, t[4], 5) end
  for _, t in ipairs(LM.air or {}) do add("air", t, t[4], 5) end
  for _, t in ipairs(LM.tram or {}) do add("tram", t, "A", 4) end
  -- what this dock is called: how the other end names it
  for key, d in pairs(docks) do
    local here = T.at[key]
    for k2, there in pairs(T.at) do
      local m2, dest = k2:match("^(%d+):(.+)$")
      if here and tonumber(m2) == here.map and there.map == d.map then
        for _, a in ipairs(here) do for _, b in ipairs(there) do if a[1] == b[1] then d.from = dest end end end
      end
    end
  end
  return docks
end
-- every departure for your side (all = both): the ones near you first, then the soonest
function ZT.Boats(all, now)
  local side = horde() and "H" or "A"
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local out = {}
  for key, d in pairs(ZT.Docks()) do
    if all or d.side:find(side, 1, true) then
      local t = GL.Transport.Next(key, now)
      if t then t.key, t.dock, t.here = key, d, d.map == here; out[#out + 1] = t end
    end
  end
  table.sort(out, function(a, b)
    if a.here ~= b.here then return a.here end
    local fa, fb = a.dock.from or "", b.dock.from or ""
    if fa ~= fb then return fa < fb end
    return a.dock.to < b.dock.to
  end)
  return out
end
