-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Where things are: turns Questie's spawn coordinates (zone, x, y) into map points, finds the nearest one,
-- and works out the distance and direction from you. Dungeon bosses point to the dungeon's entrance.
-- Everything is read in the game from Questie's database when it is installed; nothing is copied from it.
local _, GL = ...
local Nav = {}
GL.Nav = Nav

local function lib() return GL.GearSources and GL.GearSources.Lib and GL.GearSources.Lib() end
local function zoneModule()
  local loader = rawget(_G, "QuestieLoader")
  if type(loader) ~= "table" or type(loader.ImportModule) ~= "function" then return nil end
  local ok, z = pcall(loader.ImportModule, loader, "ZoneDB")
  if ok and type(z) == "table" and type(z.GetUiMapIdByAreaId) == "function" then return z end
end

-- Questie keeps its zone tables as Lua text; read them once.
local private, mapCache, contCache, byName = nil, {}, {}, nil
local function zoneData()
  if private ~= nil then return private or nil end
  private = false
  local L = lib()
  local ok, z = pcall(function() return L and L.Support and L.Support.Get and L.Support.Get("ZoneDB") end)
  z = ok and type(z) == "table" and z.private
  if type(z) ~= "table" then return nil end
  local function decode(v)
    if type(v) == "table" then return v end
    if type(v) ~= "string" or not loadstring then return nil end
    local chunk = loadstring(v)
    if not chunk then return nil end
    setfenv(chunk, {})
    local good, t = pcall(chunk)
    return good and type(t) == "table" and t or nil
  end
  local map = decode(z.areaIdToUiMapId) or {}
  for k, v in pairs(decode(z.areaIdToUiMapIdOverride) or {}) do map[k] = v end
  local dungeons = type(z.dungeons) == "table" and z.dungeons or {}
  local alt = {}
  for id, d in pairs(dungeons) do
    if type(d) == "table" and type(d[2]) == "table" then for _, a in ipairs(d[2]) do alt[a] = id end end
  end
  private = { map = map, dungeons = dungeons, alt = alt }
  return private
end

function Nav.Forget() private, byName = nil, nil; mapCache = {}; contCache = {} end

local function areaName(id) return id and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(id) or nil end
Nav.AreaName = areaName

-- last resort: match the area's name to a map's name
function Nav.MapByName(name)
  if not (name and C_Map and C_Map.GetMapInfo) then return nil end
  if not byName then
    byName = {}
    for m = 1, 2500 do
      local info = C_Map.GetMapInfo(m)
      if info and info.name and not byName[info.name] then byName[info.name] = m end
    end
  end
  return byName[name]
end
local function mapByName(id) return Nav.MapByName(areaName(id)) end

function Nav.MapFor(areaId)
  if not areaId then return nil end
  local m = mapCache[areaId]
  if m == nil then
    local Z = zoneModule()
    if Z then local ok, v = pcall(Z.GetUiMapIdByAreaId, Z, areaId); if ok then m = v end end
    if not m then local d = zoneData(); m = d and d.map[areaId] end
    m = m or mapByName(areaId) or false
    mapCache[areaId] = m
  end
  return m or nil
end

-- a dungeon's entrance(s): { { areaId, x, y }, ... }
function Nav.Entrance(areaId)
  if not areaId then return nil end
  local Z = zoneModule()
  if Z and Z.GetDungeonLocation then
    local ok, v = pcall(Z.GetDungeonLocation, Z, areaId)
    if ok and type(v) == "table" and v[1] then return v end
  end
  local d = zoneData()
  if not d then return nil end
  local entry = d.dungeons[areaId] or (d.alt[areaId] and d.dungeons[d.alt[areaId]])
  return type(entry) == "table" and type(entry[4]) == "table" and entry[4][1] and entry[4] or nil
end
function Nav.IsDungeon(areaId) return Nav.Entrance(areaId) ~= nil end
-- the dungeon an area belongs to (itself, or the dungeon it's a wing or floor of), or nil
-- Questie's table holds the dungeons of every expansion (2.75.1: the list showed Black Temple and Dragon Soul). These are
-- the ones WoW Forever has; its own new areas are numbered from 16500 on. Molten Core and the other old raids aren't open.
local FOREVER = {}
for _, id in ipairs({ 209, 491, 717, 718, 719, 721, 722, 796, 1176, 1337, 1477, 1581, 1583, 1584, 2017, 2057, 2100, 2159, 2437, 2557 }) do FOREVER[id] = true end
-- one dungeon listed more than once: its other entrances and wings
local SAME = { [10001] = 2017, [6066] = 2057, [10022] = 2557, [10023] = 2557, [10024] = 2557, [10025] = 2557, [10026] = 2557, [10027] = 2557 }
function Nav.InForever(id) return type(id) == "number" and (FOREVER[id] or id >= 16500) or false end
function Nav.DungeonArea(areaId)
  local d = zoneData()
  if not (d and areaId) then return nil end
  local id = d.dungeons[areaId] and areaId or d.alt[areaId]
  id = SAME[id or areaId] or id
  return id and Nav.InForever(id) and id or nil
end
-- every dungeon and raid of WoW Forever that Questie knows: { { area, name }, ... }
function Nav.Dungeons()
  local d = zoneData()
  local out = {}
  for id, e in pairs(d and d.dungeons or {}) do
    if type(e) == "table" and Nav.InForever(id) then out[#out + 1] = { area = id, name = areaName(id) or e[1] or ("Dungeon " .. id) } end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end
function Nav.DungeonName(areaId)
  local d = zoneData()
  local entry = d and (d.dungeons[areaId] or (d.alt[areaId] and d.dungeons[d.alt[areaId]]))
  return areaName(areaId) or (type(entry) == "table" and entry[1]) or nil
end

-- every place an NPC or object stands; bosses inside a dungeon give the entrance instead
function Nav.Points(kind, id, label)
  local Src = GL.GearSources
  local spawns = Src and Src.Get(kind == "object" and "Object" or "Npc", id, "spawns")
  local out = {}
  if type(spawns) ~= "table" then return out end
  for areaId, list in pairs(spawns) do
    local entrance = Nav.Entrance(areaId)
    if entrance then
      for _, e in ipairs(entrance) do
        out[#out + 1] = { area = e[1], x = e[2] / 100, y = e[3] / 100, label = label, dungeon = areaId }
      end
    elseif type(list) == "table" then
      for i, c in ipairs(list) do
        if type(c) == "table" and c[1] and c[1] >= 0 and c[2] >= 0 then
          out[#out + 1] = { area = areaId, x = c[1] / 100, y = c[2] / 100, label = label }
        end
        if i >= 40 then break end -- a few dozen spawns are plenty to find the nearest
      end
    end
  end
  return out
end

-- ---------------------------------------------------------------- continents and positions
function Nav.Continent(map)
  if not map then return nil end
  if contCache[map] ~= nil then return contCache[map] or nil end
  local m, guard = map, 0
  local CONT = (Enum and Enum.UIMapType and Enum.UIMapType.Continent) or 2
  while m and guard < 10 do
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
    if not info then break end
    if info.mapType == CONT then contCache[map] = m; return m end
    m, guard = info.parentMapID, guard + 1
    if m == 0 then break end
  end
  contCache[map] = false
  return nil
end

local function vec(x, y)
  if CreateVector2D then return CreateVector2D(x, y) end
  return { x = x, y = y, GetXY = function(v) return v.x, v.y end }
end
local function xy(v) if not v then return nil end; if v.GetXY then return v:GetXY() end; return v.x, v.y end

-- a point in world yards: north, west, and which continent
local function world(map, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos) then return nil end
  local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, map, vec(x, y))
  if not ok or not pos then return nil end
  local north, west = xy(pos)
  return cont, north, west
end

Nav.World = world

function Nav.Player()
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
  local map = C_Map.GetBestMapForUnit("player")
  if not map then return nil end
  local pos = C_Map.GetPlayerMapPosition(map, "player")
  local x, y = xy(pos)
  if not x then return nil end
  return map, x, y
end

-- distance (yards) and bearing (radians, counter-clockwise from north) from you to a point;
-- far = the point is on another continent (or you are somewhere with no map, like inside a dungeon)
function Nav.Measure(p)
  p.map = p.map or Nav.MapFor(p.area)
  if not p.map then return nil end
  local map, px, py = Nav.Player()
  if not map then return nil, nil, true end
  local c1, n1, w1 = world(map, px, py)
  local c2, n2, w2 = world(p.map, p.x, p.y)
  if c1 and c2 then
    if c1 ~= c2 then return nil, nil, true, c2 end
    local dn, dw = n2 - n1, w2 - w1
    return math.sqrt(dn * dn + dw * dw), math.atan2(dw, dn), false, c2
  end
  -- no world positions: work on the continent map instead
  local cont = Nav.Continent(map)
  local tcont = Nav.Continent(p.map)
  if not cont or cont ~= tcont then return nil, nil, true, tcont end
  local function onCont(m, x, y)
    if m == cont then return x, y end
    local l, r, t, b = C_Map.GetMapRectOnMap(m, cont)
    if not l then return nil end
    return l + x * (r - l), t + y * (b - t)
  end
  local ax, ay = onCont(map, px, py)
  local bx, by = onCont(p.map, p.x, p.y)
  if not (ax and bx) then return nil, nil, true, tcont end
  local wide, tall = 10000, 10000
  if C_Map.GetMapWorldSize then wide, tall = C_Map.GetMapWorldSize(cont) end
  local dx, dy = (bx - ax) * wide, (by - ay) * tall
  return math.sqrt(dx * dx + dy * dy), math.atan2(-dx, -dy), false, cont
end

-- the closest of several points; when none is on your continent, the first one, marked far
function Nav.Nearest(points)
  local best, bestD, first
  for _, p in ipairs(points or {}) do
    local d, _, far = Nav.Measure(p)
    if p.map then first = first or p end
    if d and not far and (not bestD or d < bestD) then best, bestD = p, d end
  end
  return best or first, bestD
end

function Nav.ContinentName(cont)
  local info = cont and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(cont)
  return info and info.name or nil
end

function Nav.MapName(p)
  local map = p and (p.map or Nav.MapFor(p.area))
  local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  return info and info.name or areaName(p and p.area)
end

function Nav.Coords(p) return ("%.1f, %.1f"):format(p.x * 100, p.y * 100) end

-- ---------------------------------------------------------------- map pin, TomTom and the world map
local tomtomId, waiting
-- the game's own pin waits until the world map is closed: set while it's open, the map would redraw as ours, and the game can
-- then refuse its quest pins in the next fight
GL.OnWorldMap({ hide = function() local p = waiting; waiting = nil; if p then Nav.Pin(p, p.pinTitle, true) end end })
function Nav.Pin(p, title, late)
  if not p then return end
  p.map = p.map or Nav.MapFor(p.area)
  if not p.map then return end
  local open = WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown()
  waiting = open and p or nil; if open then p.pinTitle = title end
  if not open and GL.settings.mapPin ~= false and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
    pcall(function()
      if not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(p.map) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(p.map, p.x, p.y))
        -- (not super-tracked: that runs the map's own pin code as ours, and the game then blocks its pins in combat)
      end
    end)
  end
  local TT = rawget(_G, "TomTom")
  if not late and GL.settings.tomtom == true and type(TT) == "table" and TT.AddWaypoint then
    pcall(function()
      if tomtomId and TT.RemoveWaypoint then TT:RemoveWaypoint(tomtomId) end
      tomtomId = TT:AddWaypoint(p.map, p.x, p.y, { title = title or p.label or "Gilded Ledger", persistent = false, from = "Gilded Ledger" })
    end)
  end
end

function Nav.Unpin()
  waiting = nil
  if C_Map and C_Map.ClearUserWaypoint and GL.settings.mapPin ~= false then pcall(C_Map.ClearUserWaypoint) end
  local TT = rawget(_G, "TomTom")
  if tomtomId and type(TT) == "table" and TT.RemoveWaypoint then pcall(TT.RemoveWaypoint, TT, tomtomId) end
  tomtomId = nil
end

function Nav.TomTom() local TT = rawget(_G, "TomTom"); return GL.settings.tomtom == true and type(TT) == "table" and TT.AddWaypoint ~= nil end

function Nav.ShowOnMap(p, title)
  if not p then return end
  p.map = p.map or Nav.MapFor(p.area)
  if not p.map then return end
  Nav.Pin(p, title)
  GL.ShowMap(p.map)
end
