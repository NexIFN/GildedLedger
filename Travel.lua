-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Travel helpers: the world map fades while you move, and flight paths you haven't learned yet are named when you
-- enter their zone (/gl fp points the arrow at the nearest one).
local _, GL = ...
local Q = GL.QoL
local Nav = GL.Nav
local TV = {}
GL.Travel = TV
GL.Register("PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "TAXIMAP_OPENED")

-- ------------------------------------------------------------------ map fade
local function mapAlpha() return math.max(0.1, (tonumber(Q.Get("qMapFadeAlpha")) or 50) / 100) end
function TV.FadeMap(moving)
  local m = rawget(_G, "WorldMapFrame")
  if not (m and m.SetAlpha) then return end
  local F = rawget(_G, "PlayerMovementFrameFader")
  if F and F.AddFrame and Q.Get("qMapFade") then
    -- the game fades its map itself and would undo ours: tell its fader our strength instead
    if not TV.faderSet then
      TV.faderSet = true
      pcall(F.AddFrame, m, mapAlpha(), 1.0, 0.5, function() return Q.Get("qMapFade") and not m:IsMouseOver() end)
    end
    return
  end
  m:SetAlpha((Q.Get("qMapFade") and moving and not m:IsMouseOver()) and mapAlpha() or 1)
end
GL:On("PLAYER_STARTED_MOVING", function() if Q.Get("qMapFade") then TV.FadeMap(true) end end)
GL:On("PLAYER_STOPPED_MOVING", function() if Q.Get("qMapFade") then TV.FadeMap(false) end end)
Q.OnChange("qMapFade", function(on)
  TV.faderSet = nil
  local F, m = rawget(_G, "PlayerMovementFrameFader"), rawget(_G, "WorldMapFrame")
  if not on and F and F.RemoveFrame and m then pcall(F.RemoveFrame, m) end
  if m and m.SetAlpha and not on then m:SetAlpha(1) end
end)
Q.OnChange("qMapFadeAlpha", function() TV.faderSet = nil end)

-- ------------------------------------------------------------------ flight paths
local FLIGHT_FLAG = 8192
local function lib() return GL.GearSources and GL.GearSources.Lib and GL.GearSources.Lib() end
local function side()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end
local function areaName(id)
  return id and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(id) or nil
end

-- every flight master on your side, read once in the background from Questie
function TV.Masters(done)
  if TV.list then if done then done(TV.list) end; return end
  TV.waiting = TV.waiting or {}
  if done then TV.waiting[#TV.waiting + 1] = done end
  if TV.building then return end
  local L = lib()
  if not (L and L.Npc and L.Npc.GetAllIds) then
    TV.list = {}
    for _, f in ipairs(TV.waiting) do f(TV.list) end
    TV.waiting = nil
    return
  end
  TV.building = true
  local get = GL.GearSources.Get
  GL.Run("flightmasters", function()
    local ok, ids = pcall(L.Npc.GetAllIds, true)
    local out, me = {}, side()
    for id in pairs(ok and type(ids) == "table" and ids or {}) do
      GL.Yield()
      local flags = get("Npc", id, "npcFlags")
      if type(flags) == "number" and bit and bit.band(flags, FLIGHT_FLAG) ~= 0 then
        local friend = get("Npc", id, "friendlyToFaction")
        if not me or not friend or tostring(friend):find(me, 1, true) then
          local zone = get("Npc", id, "zoneID")
          out[#out + 1] = { id = id, name = get("Npc", id, "name") or "?", zone = areaName(zone), zoneId = zone }
        end
      end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    TV.list, TV.building = out, nil
    local w = TV.waiting or {}
    TV.waiting = nil
    for _, f in ipairs(w) do f(out) end
  end)
end

function TV.Store()
  GL.db.flightPaths = GL.db.flightPaths or {}
  return GL.MyEntry(GL.db.flightPaths, function() return { npc = {}, nodes = {}, seen = {} } end)
end
local function npcId(unit)
  local guid = Q.Plain(UnitGUID and UnitGUID(unit))
  if type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)")
  return kind == "Creature" and tonumber(id) or nil
end
local function myContinent()
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  return map and Nav.Continent(map)
end

-- the flight map is open: the master in front of you and every point the map shows as known
function TV.ReadTaxiMap()
  local s = TV.Store()
  local here = npcId("npc")
  if here then s.npc[here] = true end
  local got = 0
  if NumTaxiNodes and TaxiNodeName and TaxiNodeGetType then
    for i = 1, NumTaxiNodes() or 0 do
      local kind = TaxiNodeGetType(i)
      if kind == "REACHABLE" or kind == "CURRENT" then
        local name = Q.Plain(TaxiNodeName(i))
        if type(name) == "string" then s.nodes[name] = true; got = got + 1 end
      end
    end
  end
  local cont = myContinent()
  if cont and got > 0 then s.seen[cont] = true end
end
GL:On("TAXIMAP_OPENED", function() TV.ReadTaxiMap() end)

-- true = learned, false = not learned, nil = can't tell yet (the flight map of that continent wasn't opened)
function TV.Known(m)
  local s = TV.Store()
  if s.npc[m.id] then return true end
  for node in pairs(s.nodes) do
    local place = node:match(",%s*(.+)$") or node
    if m.zone and (node:find(m.zone, 1, true) or m.zone:find(place, 1, true)) then return true end
  end
  local cont = myContinent()
  if cont and s.seen[cont] then return false end
  return nil
end

-- the ones in this zone you lack
function TV.Missing(zone, list)
  local out = {}
  for _, m in ipairs(list or {}) do
    if m.zone == zone and TV.Known(m) == false then out[#out + 1] = m end
  end
  return out
end

local told = {}
function TV.Remind()
  if not Q.Get("qFlightRemind") or (UnitOnTaxi and UnitOnTaxi("player")) or (IsInInstance and IsInInstance()) then return end
  local zone = GetRealZoneText and Q.Plain(GetRealZoneText())
  if not zone or told[zone] then return end
  TV.Masters(function(list)
    local miss = TV.Missing(zone, list)
    if #miss > 0 and not told[zone] then
      told[zone] = true
      GL:Print(("You haven't learned the flight path in %s yet: %s. Home > Tools > Nearest flight path points the arrow there."):format(zone, miss[1].name))
    end
  end)
end
GL:On("ZONE_CHANGED_NEW_AREA", function() C_Timer.After(3, TV.Remind) end)
GL:On("PLAYER_CONTROL_GAINED", function() C_Timer.After(2, TV.Remind) end)

-- /gl fp: the nearest flight master you haven't learned
function TV.GoNearest()
  TV.Masters(function(list)
    local best, bestD, bestP
    for _, m in ipairs(list) do
      if TV.Known(m) == false then
        local pts = Nav.Points("npc", m.id, m.name)
        for _, p in ipairs(pts) do
          local d = Nav.Measure(p)
          if d and (not bestD or d < bestD) then best, bestD, bestP = m, d, pts end
        end
      end
    end
    if not best then
      GL:Print(#list == 0 and "Install Questie to find flight masters." or
        "No unlearned flight path found on this continent. Open a flight map once so I know which ones you have.")
      return
    end
    GL.db.trip = { npc = best.id, name = best.name, title = "Flight Master", points = bestP,
      text = ("Learn the flight path from %s"):format(best.name) }
    GL.settings.arrow = true
    GL:Fire("TRIP_CHANGED")
    GL:Print(("Heading to %s%s."):format(best.name, best.zone and (" in " .. best.zone) or ""))
  end)
end
