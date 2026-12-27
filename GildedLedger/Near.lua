-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Getting around (2.97.0): the nearest repair, vendor, inn, bank or auctioneer by travel time; a round through every quest
-- in your log in the quickest order; and the arrow back to your body. Places come from Questie's database when it's there.
local _, GL = ...
local Nav = GL.Nav
local N = {}
GL.Near = N
GL.defaults.bodyArrow = true
-- (what a creature does, as numbers of the game's own npc flags)
N.KINDS = {
  repair = { 4096, "Repairs", "INV_Hammer_20" }, vendor = { 128, "Vendor", "INV_Misc_Bag_10" }, inn = { 65536, "Innkeeper", "INV_Misc_Rune_01" },
  bank = { 131072, "Bank", "INV_Misc_Bag_10_Blue" }, auction = { 2097152, "Auctioneer", "INV_Misc_Coin_02" }, trainer = { 16, "Trainer", "INV_Misc_Book_09" },
}
N.ORDER = { "repair", "vendor", "inn", "bank", "auction" }
local function on(flags, f) return type(flags) == "number" and math.floor(flags / f) % 2 == 1 end

-- every creature of your side by kind, read once in the background
local lists
function N.Build(done)
  if lists then return done(lists) end
  local lib = GL.GearSources and GL.GearSources.Lib and GL.GearSources.Lib()
  if not (lib and lib.Npc and lib.Npc.GetAllIds) then return done(nil) end
  GL.Run("nearby", function()
    local out = {}
    for k in pairs(N.KINDS) do out[k] = {} end
    local get = GL.GearSources.Get
    local me = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A"
    local ok, ids = pcall(lib.Npc.GetAllIds, true)
    for id in pairs(ok and type(ids) == "table" and ids or {}) do
      GL.Yield()
      local flags = get("Npc", id, "npcFlags")
      for k, d in pairs(N.KINDS) do
        if on(flags, d[1]) then
          local friend = get("Npc", id, "friendlyToFaction")
          if friend and tostring(friend):find(me, 1, true) then out[k][#out[k] + 1] = id end
        end
      end
    end
    for _, l in pairs(out) do table.sort(l) end
    lists = out
    done(out)
  end)
end
-- the dozen nearest as the crow flies, then the one you reach first: done({ id, name, points, secs, yards } or nil, why)
function N.Find(kind, done)
  N.Build(function(all)
    if not all then return done(nil, "This needs Questie: its database knows where everyone stands.") end
    GL.Run("nearest", function()
      local near = {}
      for _, id in ipairs(all[kind] or {}) do
        GL.Yield()
        for _, p in ipairs(Nav.Points("npc", id)) do
          local d, _, far = Nav.Measure(p)
          if d and not far and not p.dungeon then near[#near + 1] = { id = id, p = p, d = d } end
        end
      end
      if #near == 0 then return done(nil, "None found on this continent.") end
      table.sort(near, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.id < b.id end)
      local best
      for i = 1, math.min(12, #near) do
        GL.Yield()
        local c = near[i]
        c.secs = GL.Way and GL.Way.Secs({ c.p }, 30) or c.d / 7
        if not best or c.secs < best.secs then best = c end
      end
      done({ id = best.id, name = GL.GearSources.Get("Npc", best.id, "name") or N.KINDS[kind][2], points = { best.p }, secs = best.secs, yards = best.d })
    end)
  end)
end
function N.Go(kind)
  local k = N.KINDS[kind]
  if not k then return end
  N.Find(kind, function(r, why)
    if not r then GL:Print(why) return end
    GL.Collect.GoTo(r.name, r.points, k[2])
    GL:Print(("%s: %s, %s away."):format(k[2], r.name, r.secs < 90 and ("%d yards"):format(r.yards) or (GL.Route.Time(r.secs):gsub("^about ", "about "))))
  end)
end

-- ------------------------------------------------------------------ a round through your quests
local QR = { order = nil }
GL.QuestRoute = QR
GL.Register("QUEST_LOG_UPDATE", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_DEAD")
-- what's to do now for every quest in your log: { { key, name, text, sub, points } }
function QR.Tasks()
  local out, L = {}, C_QuestLog
  if not (L and L.GetNumQuestLogEntries and L.GetInfo) then return out end
  for i = 1, L.GetNumQuestLogEntries() or 0 do
    local q = L.GetInfo(i)
    if q and not q.isHeader and not q.isHidden and q.questID then
      local ok, s = pcall(GL.Prep.Status, q.questID, { name = q.title, level = q.level })
      for _, t in ipairs(ok and s.tasks or {}) do
        if t.points and #t.points > 0 then
          out[#out + 1] = { key = t.kind .. t.quest .. ":" .. t.text, quest = q.questID, name = q.title, text = t.text, sub = t.sub, points = t.points }
          if t.kind ~= "do" then break end
        end
      end
    end
  end
  return out
end
local function mine() return GL.db.trip and GL.db.trip.title == "quest route" end
function QR.Running() return QR.on == true end
function QR.Stop(quiet)
  local was = QR.on
  QR.on, QR.order, QR.sig = nil, nil, nil
  if mine() then GL.db.trip = nil; GL:Fire("TRIP_CHANGED") end
  if was and not quiet then GL:Print("Quest route stopped.") end
end
local function follow()
  local byKey = {}
  for _, t in ipairs(QR.tasks) do byKey[t.key] = t end
  local now, left
  for i, k in ipairs(QR.order or {}) do if byKey[k] then now, left = byKey[k], #QR.order - i break end end
  if not now then QR.Stop(true); GL:Print("Quest route: nothing left with a known place."); return end
  QR.now = now
  local text = now.text
  GL.db.trip = { name = now.name or "Quests", title = "quest route", points = now.points, text = text, sub = left > 0 and ("then %d more stop%s"):format(left, left == 1 and "" or "s") or "last stop" }
  GL.settings.arrow = true
  GL:Fire("TRIP_CHANGED")
end
function QR.Look(again)
  if not QR.on or QR.working then return end
  QR.tasks = QR.Tasks()
  local keys = {}
  for _, t in ipairs(QR.tasks) do keys[#keys + 1] = t.key end
  table.sort(keys)
  local sig = table.concat(keys, "|")
  if sig == QR.sig and not again then return end
  QR.sig = sig
  if #keys == 0 and QR.order then QR.Stop(true); GL:Print("Quest route: done, nothing left with a known place."); return end
  if #keys == 0 then QR.Stop(true); GL:Print("Quest route: none of your quests has a place I know. With Questie installed it knows most of them."); return end
  local stops = {}
  for _, t in ipairs(QR.tasks) do stops[#stops + 1] = { key = t.key, points = t.points } end
  if #stops == 1 then QR.order = { stops[1].key } return follow() end
  QR.working = true
  GL.Route.Order(stops, nil, function(order)
    QR.working = nil
    if not QR.on then return end
    QR.order = order or keys
    follow()
  end)
end
function QR.Start()
  if IsInInstance and IsInInstance() then GL:Print("Quest route: step outside first.") return end
  QR.on, QR.sig = true, nil
  GL:Print("Quest route: working out the quickest round through your quests. Right-click the arrow to stop.")
  QR.Look(true)
end
function QR.Toggle() if QR.on then QR.Stop() else QR.Start() end end
local soon
GL:On("QUEST_LOG_UPDATE", function()
  if not QR.on or soon then return end
  soon = true
  C_Timer.After(1.5, function() soon = nil; QR.Look() end)
end)
-- something else took the arrow, or it was sent away
GL:On("TRIP_CHANGED", function()
  if QR.on and not mine() and not (GL.db.trip and GL.db.trip.title == "your body") then QR.on, QR.order, QR.sig = nil, nil, nil end
end)

-- ------------------------------------------------------------------ back to your body
local BD = {}
GL.Body = BD
function BD.Point()
  local D = C_DeathInfo
  if not (D and D.GetCorpseMapPosition and C_Map and C_Map.GetBestMapForUnit) then return nil end
  local map = C_Map.GetBestMapForUnit("player")
  for _ = 1, 4 do -- (this zone, or a bigger map around it)
    if not map then return nil end
    local ok, pos = pcall(D.GetCorpseMapPosition, map)
    local x, y
    if ok and pos then if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end end
    if x and (x > 0 or y > 0) then return { map = map, x = x, y = y, label = "Your body" } end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    map = info and info.parentMapID ~= 0 and info.parentMapID or nil
  end
end
function BD.Look(try)
  if not GL.db then return end
  local ghost = GL.QoL.Plain(UnitIsGhost and UnitIsGhost("player")) == true
  local on = GL.db.trip and GL.db.trip.title == "your body"
  if not ghost then
    if on then GL.db.trip = GL.db.tripBefore; GL.db.tripBefore = nil; GL:Fire("TRIP_CHANGED") end
    return
  end
  if on or GL.settings.bodyArrow == false then return end
  local p = BD.Point()
  if not p then
    if (try or 0) < 6 then C_Timer.After(1, function() BD.Look((try or 0) + 1) end) end
    return
  end
  GL.db.tripBefore = GL.db.trip
  GL.db.trip = { name = "Your body", title = "your body", points = { p }, text = "Back to your body", sub = "Right-click to stop" }
  GL:Fire("TRIP_CHANGED")
end
GL:On("PLAYER_ALIVE", function() C_Timer.After(0.5, BD.Look) end)
GL:On("PLAYER_UNGHOST", function() C_Timer.After(0.2, BD.Look) end)
GL:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(1.5, BD.Look) end)
