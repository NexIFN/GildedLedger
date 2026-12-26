-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The quickest way from here to there (2.77.0): on foot, by the flight paths you know (their real length:
-- Data\FlightPaths.lua), by ship, zeppelin and tram (their real timetables: Data\TransportTimes.lua), or by hearthstone.
-- Everything is compared in seconds. And the best order for several places.
local _, GL = ...
local Nav, TV = GL.Nav, GL.Travel
local R = {}
GL.Route = R
GL.defaults.prepTravel = true -- flights and ships in the way to a dungeon's quests
GL.defaults.prepHearth = true -- and the hearthstone
GL.Register("HEARTHSTONE_BOUND", "PLAYER_ENTERING_WORLD", "TAXIMAP_OPENED", "UNIT_SPELLCAST_SUCCEEDED")

-- the flight master of each stop (Data\MapLandmarks.lua has where they stand)
local STOP = { Bragok = 80, Devrak = 25, ["Omusa Thunderhorn"] = 77, ["Cedrik Prose"] = 16, Urda = 17, Gorrik = 21, ["Alexandra Constantine"] = 45,
  ["Karos Razok"] = 10, ["Bibilfaz Featherwhistle"] = 66, Georgia = 68, ["Khaelyn Steelwing"] = 67, ["Darla Harris"] = 14, Zarise = 13, Gorkas = 76,
  ["Guthrum Thunderfist"] = 43, Grisha = 75, ["Lanie Reed"] = 74, ["Borgus Stoutarm"] = 71, Vahgruk = 70, ["Felicia Maline"] = 12,
  ["Thorgrum Borrelson"] = 8, ["Ariena Stormfeather"] = 5, Gringer = 18, Gyll = 19, Thysta = 20, Breyk = 56, Thor = 4, ["Shellei Brondir"] = 7,
  Vesprystus = 27, ["Caylais Moonfeather"] = 26, Andruk = 58, Daelyshia = 28, Vhulgra = 61, Nyse = 30, Teloren = 33, Tharm = 29,
  ["Baritanas Skyriver"] = 37, Thalon = 38, ["Fyldren Moonfeather"] = 41, Shyn = 42, Thyssiana = 31, Baldruc = 32, Shardi = 55,
  ["Bera Stonehammer"] = 39, ["Bulkrek Ragefist"] = 40, Jarrodenus = 64, Kroum = 44, Brakkar = 48, Mishellena = 65, Gryfe = 79, Faustron = 69,
  Sindrayl = 49, ["Cloud Skydancer"] = 73, ["Runk Windtamer"] = 72, Maethrya = 52, Yugrek = 53, ["Dungar Longdrink"] = 2, Doras = 23,
  ["Gryth Thurden"] = 6, Tal = 22, ["Michael Garrett"] = 11, Bluebell = 3242, ["Fayran Elthas"] = 559, Grakna = 3203, ["Gretchen Mayberry"] = 3276 }
-- both sides have a stop of this name: the other side's number -> the one the name list has
local TWIN = { [18] = 19, [67] = 68, [75] = 74, [69] = 49, [53] = 52, [72] = 73, [39] = 40 }
-- where the inns are, by the names the hearthstone gives them (innkeepers: QuestieDB)
local INNS = {
  { 1445, 66.6, 45.2, "Theramore Isle" }, { 1425, 14.2, 41.6, "Aerie Peak", "Wildhammer Keep" }, { 1423, 71.8, 48.5, "Light's Hope Chapel" },
  { 1418, 2.8, 45.9, "Kargath" }, { 1433, 21.9, 44.8, "Lakeshire", "Lakeshire Inn" }, { 1413, 62.0, 39.4, "Ratchet", "Broken Keel Tavern" },
  { 1432, 35.5, 48.4, "Thelsamar", "Stoutlager Inn" }, { 1417, 73.8, 32.5, "Hammerfall" }, { 1438, 55.6, 59.8, "Dolanaar" }, { 1411, 51.5, 41.6, "Razor Hill" },
  { 1439, 37.0, 44.1, "Auberdine" }, { 1454, 54.1, 68.4, "Orgrimmar", "Valley of Strength" }, { 1440, 37.0, 49.2, "Astranaar" }, { 1435, 45.2, 56.7, "Stonard" },
  { 1440, 74.0, 60.6, "Splintertree Post" }, { 1442, 35.8, 5.7, "Stonetalon Peak" }, { 1421, 43.2, 41.3, "The Sepulcher" },
  { 1453, 60.4, 75.3, "Stormwind City", "Stormwind", "Trade District", "The Gilded Rose" }, { 1458, 67.7, 37.9, "Undercity", "The Trade Quarter", "Trade Quarter" },
  { 1426, 47.4, 52.5, "Kharanos", "Thunderbrew Distillery" }, { 1434, 27.0, 77.3, "Booty Bay", "The Salty Sailor Tavern" }, { 1425, 78.1, 81.4, "Revantusk Village" },
  { 1456, 45.8, 64.7, "Thunder Bluff" }, { 1412, 45.9, 64.2, "Bloodhoof Village" }, { 1447, 12.6, 77.4, "Talrendis Point" },
  { 1437, 10.7, 61.0, "Menethil Harbor", "Deepwater Tavern" }, { 1424, 51.2, 58.9, "Southshore" }, { 1413, 45.6, 59.0, "Camp Taurajo" }, { 1451, 51.9, 39.2, "Cenarion Hold" },
  { 1424, 62.8, 19.0, "Tarren Mill" }, { 1429, 43.8, 65.8, "Goldshire", "Lion's Pride Inn" }, { 1443, 24.1, 68.2, "Shadowprey Village" }, { 1442, 47.5, 62.1, "Sun Rock Retreat" },
  { 1443, 66.3, 6.5, "Nijel's Point" }, { 1446, 52.5, 27.9, "Gadgetzan" }, { 1434, 31.5, 29.8, "Grom'gol Base Camp" }, { 1441, 46.1, 51.5, "Freewind Post" },
  { 1455, 18.1, 51.5, "Ironforge", "The Commons", "The Stonefire Tavern" }, { 1452, 61.4, 38.8, "Everlook" }, { 1420, 61.7, 52.0, "Brill", "Gallows' End Tavern" },
  { 1444, 31.0, 43.5, "Feathermoon Stronghold" }, { 1444, 74.8, 45.2, "Camp Mojache" }, { 1436, 52.9, 53.7, "Sentinel Hill" }, { 1413, 52.0, 29.9, "The Crossroads", "Crossroads" },
  { 1457, 67.4, 15.7, "Darnassus" }, { 1431, 73.9, 44.4, "Darkshire", "Scarlet Raven Tavern" }, { 2548, 78.8, 54.0, "Powderfuse Port" }, { 2548, 58.0, 45.1, "Rog'mar" },
  { 2548, 64.6, 84.1, "Farholde Keep" },
}
local HEARTH, HEARTH_SPELL = 6948, 8690
local TALK, CAST, SAVES = 8, 25, 120 -- seconds: with a flight master; the hearthstone and its loading screen; what it must save

-- ------------------------------------------------------------------ places
-- islands the map puts on a continent although no road leads there
local ISLE = { [1438] = "teldrassil", [1457] = "teldrassil", [2665] = "zephras", [2521] = "zephras", [2652] = "zephras" }
local function place(p) -- fills in p.n, p.w (yards north and west) and p.land (where you can walk between)
  if p.land ~= nil then return p.land and p end
  p.land = false
  p.map = p.map or Nav.MapFor(p.area)
  if not p.map then return nil end
  local c, n, w = Nav.World(p.map, p.x, p.y)
  if not (c and n) then return nil end
  p.n, p.w = n, w
  p.land = ISLE[p.map] or p.map == 1444 and p.x < 0.36 and p.y > 0.35 and p.y < 0.52 and "feathermoon" or c
  return p
end
local pace = 7
function R.Pace()
  local _, run = nil, nil
  if GetUnitSpeed then _, run = GetUnitSpeed("player") end
  local lv = UnitLevel and UnitLevel("player") or 1
  local least = lv >= 60 and 14 or lv >= 40 and 11.2 or 7 -- (your mount)
  run = GL.QoL.Plain and GL.QoL.Plain(run) or run
  if type(run) == "number" and run > pace and run <= 16 then pace = run end
  return math.max(least, pace)
end
local function walk(a, b, v)
  if a.land ~= b.land then return nil end
  local d = math.sqrt((a.n - b.n) ^ 2 + (a.w - b.w) ^ 2)
  return d * (d > 600 and 1.4 or 1.2) / v, d -- (roads bend; across zones more so)
end

-- ------------------------------------------------------------------ the net: flight stops and docks
local nameOf
local function stopName(id)
  if not nameOf then nameOf = {}; for n, i in pairs(GL.FLIGHT_NODES or {}) do nameOf[i] = n end end
  return nameOf[TWIN[id] or id] or nameOf[id]
end
local function short(name) return (name or "?"):match("^([^,]+)") end
-- true: learned, false: not, nil: that continent's flight map hasn't been opened since
function R.KnowsStop(id, map)
  local s = TV.Store()
  if s.ids and s.ids[id] or s.nodes[stopName(id) or ""] then return true end
  local cont = Nav.Continent(map)
  if cont and s.seen[cont] then return false end
end
GL:On("TAXIMAP_OPENED", function()
  local s, F = TV.Store(), GL.Flights
  s.ids = s.ids or {}
  if F and F.NodeId and NumTaxiNodes and TaxiNodeGetType then
    for i = 1, NumTaxiNodes() or 0 do
      local kind = TaxiNodeGetType(i)
      local id = (kind == "REACHABLE" or kind == "CURRENT") and F.NodeId(i)
      if id then s.ids[id] = true end
    end
  end
  R.net = nil
  if GL.Prep and GL.Prep.Active() then GL.Prep:Changed() end
end)
function R.Forget() R.net = nil end

function R.Net()
  if R.net then return R.net end
  local LM, T = GL.MAP_LANDMARKS or {}, GL.TRANSPORT_TIMES or { at = {}, routes = {} }
  local f = UnitFactionGroup and UnitFactionGroup("player")
  local me = f == "Alliance" and "A" or f == "Horde" and "H" or "?"
  local net, byStop, docks = {}, {}, {}
  for _, m in ipairs(LM.flight or {}) do
    local id = STOP[m[5]]
    if id and m[4]:find(me, 1, true) then
      local known = R.KnowsStop(id, m[1])
      if known ~= false then
        local p = place({ kind = "flight", map = m[1], x = m[2] / 100, y = m[3] / 100, stop = id, master = m[5], name = short(stopName(id)), maybe = known == nil, to = {} })
        if p then net[#net + 1] = p; byStop[id] = p end
      end
    end
  end
  local F = GL.Flights
  local flown = F and F.Pace and F.Pace() or 1 / (F and F.YARDS_PER_SECOND or 32)
  for id, p in pairs(byStop) do
    for to, y in pairs(GL.FLIGHT_PATHS and GL.FLIGHT_PATHS[id] or {}) do
      local wait = 0
      if type(y) == "table" then y, wait = y[1], (y[2] or 0) / 1000 end
      if byStop[to] and to ~= id then p.to[#p.to + 1] = { byStop[to], y * flown + wait + TALK, "fly" } end
    end
  end
  local function dock(kind, side, m, first)
    if not side:find(me, 1, true) then return end
    for i = first, #m do
      local at = T.at[m[1] .. ":" .. m[i]]
      if at and at[1] then
        local p = place({ kind = kind, map = m[1], x = m[2] / 100, y = m[3] / 100, route = at[1][1], dock = at[1][2], dest = at.map, name = short(m[i]), to = {} })
        if p then net[#net + 1] = p; docks[#docks + 1] = p end
      end
    end
  end
  for _, m in ipairs(LM.ship or {}) do dock("ship", m[4], m, 5) end
  for _, m in ipairs(LM.air or {}) do dock("airship", m[4], m, 5) end
  for _, m in ipairs(LM.zeppelin or {}) do dock("zeppelin", "H", m, 4) end
  for _, m in ipairs(LM.tram or {}) do dock("tram", "A", m, 4) end
  for _, a in ipairs(docks) do
    for _, b in ipairs(docks) do
      local r = T.routes[a.route]
      if r and a.route == b.route and a.dock ~= b.dock and a.dest == b.map and r[a.dock] and r[b.dock] then
        local ride = (r[b.dock][1] - r[a.dock][2]) % r.period
        a.to[#a.to + 1] = { b, r.period / 2 + ride, a.kind }; a.here = b.name -- (the other side's sign says where this one is)
      end
    end
  end
  for i, p in ipairs(net) do p.i = i end
  R.net = net
  return net
end

-- ------------------------------------------------------------------ the hearthstone
function R.Home()
  local name = GetBindLocation and GL.QoL.Plain(GetBindLocation())
  if type(name) ~= "string" or name == "" then return nil end
  local own = GL.MyEntry((function() GL.db.homes = GL.db.homes or {}; return GL.db.homes end)(), function() return {} end)
  if own.name == name and own.map then return { map = own.map, x = own.x, y = own.y, name = name } end
  for _, inn in ipairs(INNS) do
    for i = 4, #inn do if inn[i] == name then return { map = inn[1], x = inn[2] / 100, y = inn[3] / 100, name = name } end end
  end
end
local function rememberHome()
  local map, x, y = Nav.Player()
  local name = GetBindLocation and GL.QoL.Plain(GetBindLocation())
  if not (GL.db and map and type(name) == "string") then return end
  GL.db.homes = GL.db.homes or {}
  local own = GL.MyEntry(GL.db.homes, function() return {} end)
  own.name, own.map, own.x, own.y = name, map, x, y
end
GL:On("HEARTHSTONE_BOUND", function() C_Timer.After(1, rememberHome) end)
local came
GL:On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spell) if unit == "player" and GL.QoL.Plain(spell) == HEARTH_SPELL then came = GetTime() end end)
GL:On("PLAYER_ENTERING_WORLD", function()
  if came and GetTime() - came < 90 then came = nil; C_Timer.After(4, rememberHome) end
end)
-- seconds until it can be used, nil without one
function R.HearthWait()
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  if count and (count(HEARTH) or 0) == 0 then return nil end
  local fn = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if not fn then return 0 end
  local start, long = fn(HEARTH)
  start, long = GL.QoL.Plain(start), GL.QoL.Plain(long)
  if type(start) ~= "number" or type(long) ~= "number" or long <= 2 then return 0 end
  return math.max(0, start + long - GetTime())
end

-- ------------------------------------------------------------------ from one place to everywhere
-- { d = seconds to every stop and dock, prev, how }: from you (no p), or from p
function R.From(p, hearth)
  if not p then
    local map, x, y = Nav.Player()
    if not map then return nil end
    p = { map = map, x = x, y = y }
  end
  if not place(p) then return nil end
  local net = GL.settings.prepTravel ~= false and R.Net() or {}
  local v = R.Pace()
  local d, prev, how, out = {}, {}, {}, {}
  for i, q in ipairs(net) do d[i] = walk(p, q, v); how[i] = d[i] and "walk" end
  local t = { p = p, d = d, prev = prev, how = how, v = v, net = net }
  local wait = hearth and GL.settings.prepHearth ~= false and R.HearthWait()
  if wait and wait <= 60 then
    local home = R.Home()
    if home and place(home) then
      t.home, t.homeCost = home, wait + CAST + SAVES
      for i, q in ipairs(net) do
        local c = walk(home, q, v)
        if c and (not d[i] or c + t.homeCost < d[i]) then d[i], how[i] = c + t.homeCost, "hearth" end
      end
    end
  end
  for _ = 1, #net do
    local at, best
    for i = 1, #net do if d[i] and not out[i] and (not best or d[i] < best) then at, best = i, d[i] end end
    if not at then break end
    out[at] = true
    local a = net[at]
    for i, q in ipairs(net) do
      if not out[i] and how[at] ~= "walk" and how[at] ~= "hearth" then -- (two walks in a row are one)
        local c = walk(a, q, v)
        if c and (not d[i] or best + c < d[i]) then d[i], prev[i], how[i] = best + c, at, "foot" end
      end
    end
    for _, e in ipairs(a.to) do
      local i = e[1].i
      if not out[i] and (not d[i] or best + e[2] < d[i]) then d[i], prev[i], how[i] = best + e[2], at, e[3] end
    end
  end
  return t
end
-- the time from there to p, and the last stop on the way (nil: straight on foot; "home": from the inn)
function R.To(t, p)
  if not (t and place(p)) then return nil end
  local best, last = walk(t.p, p, t.v), nil
  if t.home then
    local c = walk(t.home, p, t.v)
    if c and (not best or c + t.homeCost < best) then best, last = c + t.homeCost, "home" end
  end
  for i, q in ipairs(t.net) do
    if t.d[i] then
      local c = walk(q, p, t.v)
      if c and (not best or t.d[i] + c < best) then best, last = t.d[i] + c, i end
    end
  end
  return best, last
end
function R.Best(t, points)
  local best, bp, last
  for _, p in ipairs(points or {}) do
    local c, l = R.To(t, p)
    if c and (not best or c < best) then best, bp, last = c, p, l end
  end
  return best, bp, last
end

-- the way there in steps: { { kind = walk / fly / ship / zeppelin / airship / tram / hearth, text, points, secs } }
function R.Legs(t, p, last, text)
  local net, back = t.net, {}
  local i, home = last, last == "home"
  while type(i) == "number" do
    table.insert(back, 1, i)
    if t.how[i] == "hearth" then home = true end
    i = t.prev[i]
  end
  local legs = {}
  local function add(l) legs[#legs + 1] = l end
  if home then add({ kind = "hearth", text = "Use your Hearthstone to " .. t.home.name, points = {}, secs = t.homeCost - SAVES, to = t.home }) end
  local from = home and t.home or t.p
  for _, n in ipairs(back) do
    local q, how = net[n], t.how[n]
    local prior = legs[#legs]
    if how == "walk" or how == "hearth" or how == "foot" then
      local secs, yards = walk(from, q, t.v)
      add({ kind = "walk", secs = secs, yards = yards, points = { q }, to = q,
        text = q.kind == "flight" and ("Flight master %s, %s"):format(q.master, q.name)
          or ("The %s in %s"):format(q.kind == "ship" and "dock" or q.kind, q.here or Nav.MapName(q) or "?") })
    elseif how == "fly" and prior and prior.kind == "fly" then -- (a stop on the way: one flight)
      prior.text, prior.secs, prior.to, prior.points, prior.maybe = "Fly to " .. q.name, prior.secs + t.d[n] - t.d[t.prev[n]] - TALK, q, prior.points, prior.maybe or q.maybe
    else
      local a = net[t.prev[n]]
      add({ kind = how, secs = t.d[n] - t.d[t.prev[n]], points = { a }, from = a, to = q, dest = how ~= "fly" and a.name or nil, maybe = how == "fly" and (a.maybe or q.maybe) or nil,
        text = how == "fly" and "Fly to " .. q.name or ("Take the %s to %s"):format(how, a.name) })
    end
    from = q
  end
  local secs, yards = walk(from, p, t.v)
  add({ kind = "walk", last = true, secs = secs, yards = yards, points = { p }, to = p, text = text })
  return legs
end
function R.Time(s)
  if not s then return "" end
  if s < 50 then return "under a minute" end
  return ("about %d min"):format(math.max(1, math.floor(s / 60 + 0.5)))
end

-- ------------------------------------------------------------------ the best order
-- stops: { { key, points } }; finish: points to end at (or nil). Calls done({ key, ... }) with the shortest round found.
local MOST = 24
function R.Order(stops, finish, done)
  GL.Run("routeorder", function()
    local start = R.From(nil, true)
    if not start then return done(nil) end
    local list = {}
    for _, s in ipairs(stops) do
      local c, p = R.Best(start, s.points)
      if c then list[#list + 1] = { key = s.key, p = p, c = c } end
      GL.Yield()
    end
    table.sort(list, function(a, b) if a.c ~= b.c then return a.c < b.c end return a.key < b.key end)
    while #list > MOST do table.remove(list) end
    local n = #list
    if n == 0 then return done(nil) end
    local M, F = {}, {}
    for i, a in ipairs(list) do
      GL.Yield()
      local t = R.From(a.p)
      M[i] = {}
      for j, b in ipairs(list) do M[i][j] = i == j and 0 or R.To(t, b.p) or 1e5 end
      F[i] = finish and R.Best(t, finish) or 0
    end
    local function cost(o)
      local s = list[o[1]].c
      for k = 1, n - 1 do s = s + M[o[k]][o[k + 1]] end
      return s + F[o[n]]
    end
    -- the nearest next, from each possible first stop; then turning parts round and moving single stops until nothing helps
    local best, bestC
    for first = 1, n do
      GL.Yield()
      local o, used = { first }, { [first] = true }
      for k = 2, n do
        local at, c
        for j = 1, n do if not used[j] and (not c or M[o[k - 1]][j] < c) then at, c = j, M[o[k - 1]][j] end end
        o[k] = at; used[at] = true
      end
      local c = cost(o)
      if not bestC or c < bestC then best, bestC = o, c end
    end
    local better, rounds = true, 0
    while better and rounds < 30 do
      better, rounds = false, rounds + 1
      for i = 1, n do
        GL.Yield()
        for j = 1, n do
          if i < j then
            local o = {}
            for k = 1, n do o[k] = (k >= i and k <= j) and best[i + j - k] or best[k] end
            local c = cost(o)
            if c < bestC - 0.5 then best, bestC, better = o, c, true end
          end
          if i ~= j then
            local o = {}
            for k = 1, n do if k ~= i then o[#o + 1] = best[k] end end
            table.insert(o, j, best[i])
            local c = cost(o)
            if c < bestC - 0.5 then best, bestC, better = o, c, true end
          end
        end
      end
    end
    local out = {}
    for k, i in ipairs(best) do out[k] = list[i].key end
    done(out, bestC)
  end)
end
