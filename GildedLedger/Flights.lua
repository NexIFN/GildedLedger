-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Flight timer: while you fly, a small bar with where you're going and the time left. Times are learned from your
-- own flights: each route you fly is remembered (the average of your flights), and your pace over the flight map
-- (seconds per map unit) estimates the routes you haven't flown yet ("about"); with the client's flight paths
-- (Data\FlightPaths.lua) the estimate goes by each route's real length in yards instead. The flight map's tooltips show the
-- time too. Settings key: flightTimer (on).
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local F = {}
GL.Flights = F

local function db()
  GL.db.flights = GL.db.flights or { routes = {} }
  return GL.db.flights
end
local function on() return GL.settings.flightTimer ~= false end
local function clock(s) s = math.max(0, math.floor(s + 0.5)); return ("%d:%02d"):format(math.floor(s / 60), s % 60) end
F.Clock = clock

local function current()
  if not (NumTaxiNodes and TaxiNodeGetType) then return nil end
  for i = 1, NumTaxiNodes() do if TaxiNodeGetType(i) == "CURRENT" then return i end end
end
local function name(i) local n = i and TaxiNodeName and TaxiNodeName(i); return type(n) == "string" and n or nil end
local function distance(a, b)
  if not (a and b and TaxiNodePosition) then return nil end
  local ax, ay = TaxiNodePosition(a)
  local bx, by = TaxiNodePosition(b)
  if not (ax and bx) then return nil end
  return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- the client's flight paths (Data\FlightPaths.lua): a taxi slot's node ID, and the length of a route in yards over its
-- hops (plus the stops' waiting time in seconds)
local function nodeId(slot)
  if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and GetTaxiMapID then
    local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, GetTaxiMapID())
    for _, n in ipairs(ok and nodes or {}) do if n.slotIndex == slot then return n.nodeID end end
  end
  return GL.FLIGHT_NODES and GL.FLIGHT_NODES[name(slot) or ""]
end
F.NodeId = nodeId
-- what each flight costs, noted at every flight master you talk to (2.97.0): shown in the ways the route planner finds
function F.SaveCosts()
  if not (NumTaxiNodes and TaxiNodeCost and TaxiNodeGetType) then return end
  local from = nodeId(current())
  if not from then return end
  GL.db.flightCost = GL.db.flightCost or {}
  for i = 1, NumTaxiNodes() or 0 do
    if TaxiNodeGetType(i) == "REACHABLE" then
      local to, c = nodeId(i), TaxiNodeCost(i)
      if to and type(c) == "number" and c > 0 then GL.db.flightCost[from .. ">" .. to] = c end
    end
  end
end
function F.Cost(a, b) return a and b and GL.db.flightCost and GL.db.flightCost[a .. ">" .. b] or nil end
GL:On("TAXIMAP_OPENED", function() C_Timer.After(0.3, function() pcall(F.SaveCosts) end) end)
local function leg(a, b)
  local P = GL.FLIGHT_PATHS
  local v = P and P[a] and P[a][b]
  if type(v) == "table" then return v[1], (v[2] or 0) / 1000 end
  return v, 0
end
function F.Yards(cur, i)
  if not (GL.FLIGHT_PATHS and cur and i) then return nil end
  local yards, wait = 0, 0
  local hops = GetNumRoutes and GetNumRoutes(i) or 0
  if hops > 0 and TaxiGetNodeSlot then
    for h = 1, hops do
      local a, b = nodeId(TaxiGetNodeSlot(i, h, true)), nodeId(TaxiGetNodeSlot(i, h, false))
      local y, w = leg(a, b)
      if not y then return nil end
      yards, wait = yards + y, wait + w
    end
    return yards, wait
  end
  local y, w = leg(nodeId(cur), nodeId(i))
  return y, w
end
function F.Pace() return GL.db and db().yardPace or 1 / F.YARDS_PER_SECOND end -- seconds a yard
F.YARDS_PER_SECOND = 30 -- (331 timed flights in WoW Forever: 30 yards a second, nearly every one) until your own flights say otherwise

-- the time to node i from where you stand: what you've flown (sure), or an estimate from the route's length and your
-- pace (about)
function F.TimeTo(i)
  local cur = current()
  if not cur or i == cur then return nil end
  local from, to = name(cur), name(i)
  if not (from and to) then return nil end
  local known = db().routes[from .. ">" .. to]
  if known then return known, false end
  local yards, wait = F.Yards(cur, i)
  if yards then return yards * (db().yardPace or 1 / F.YARDS_PER_SECOND) + (wait or 0), true end
  local d, pace = distance(cur, i), db().pace
  if d and d > 0 and pace then return d * pace, true end
end

-- ---------------------------------------------------------------- the bar
local bar, flight, ticker
local function build()
  local kit = GL.UI.kit
  local C = kit.C
  local f = kit.box(UIParent, 270, 50, "panel")
  f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    if x then db().pos = { math.floor(x), math.floor(y) } end
  end)
  local pos = db().pos
  if pos then f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos[1], pos[2]) else f:SetPoint("TOP", UIParent, "TOP", 0, -120) end
  f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(22, 22); f.icon:SetPoint("TOPLEFT", 8, -8)
  f.icon:SetTexture("Interface\\Minimap\\Tracking\\FlightMaster")
  f.dest = kit.text(f, 12, C.gold); f.dest:SetPoint("TOPLEFT", 36, -8); f.dest:SetWidth(130); f.dest:SetWordWrap(false)
  f.zone = kit.text(f, 10, C.muted); f.zone:SetPoint("TOPLEFT", 36, -24); f.zone:SetWidth(130); f.zone:SetWordWrap(false)
  f.left = kit.text(f, 15, C.text, "RIGHT"); f.left:SetPoint("TOPRIGHT", -10, -10); f.left:SetWidth(60)
  f.track = kit.tex(f, { 0, 0, 0, 0.6 }); f.track:SetPoint("BOTTOMLEFT", 8, 7); f.track:SetSize(254, 3)
  f.fill = kit.tex(f, C.gold, "OVERLAY"); f.fill:SetPoint("LEFT", f.track, "LEFT"); f.fill:SetHeight(3)
  -- land at the next flight master on the way (the game's own "Request Stop")
  f.land = kit.button(f, "Land", 44, 20, function()
    if TaxiRequestEarlyLanding then
      TaxiRequestEarlyLanding()
      if flight then flight.early = true end
      f.land.label:SetText("..."); GL:Print("Landing at the next flight master.")
    end
  end)
  f.land:SetPoint("TOPRIGHT", -76, -8)
  f.land:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine("Land at the next flight master on the way", 1, 1, 1); GameTooltip:Show()
  end)
  f.land:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(flight and flight.to or "Flight", 1, 0.82, 0.3)
    GameTooltip:AddLine("Gilded Ledger learns each route's time from your flights. Drag to move.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f:Hide()
  bar = f
  return f
end

local function paint()
  if not (bar and flight) then return end
  local t = GetTime() - flight.start
  if flight.est then
    bar.left:SetText((flight.about and "~" or "") .. clock(flight.est - t))
    bar.fill:Show(); bar.fill:SetWidth(math.max(1, 254 * math.min(1, t / flight.est)))
  else
    bar.left:SetText(clock(t)); bar.fill:Hide()
  end
  bar.dest:SetText(flight.to:match("^(.-),") or flight.to)
  bar.zone:SetText(flight.to:match(",%s*(.+)$") or "")
end

local function landed()
  if ticker then ticker:Cancel(); ticker = nil end
  if bar then bar:Hide() end
  local f = flight
  flight = nil
  if not f then return end
  local t = GetTime() - f.start
  if t < 5 or f.early then return end -- (landed early on purpose: not a full route)
  -- a flight far off what we expected was cut short or broken off: not kept
  if f.est and not f.about and (t < f.est * 0.6 or t > f.est * 1.6) then return end
  local d = db()
  local key = f.from .. ">" .. f.to
  d.routes[key] = d.routes[key] and math.floor((d.routes[key] + t) / 2 + 0.5) or math.floor(t + 0.5)
  if f.dist and f.dist > 0 then
    local pace = t / f.dist
    d.pace = d.pace and (d.pace * 0.8 + pace * 0.2) or pace
  end
  if f.yards and f.yards > 0 then
    local pace = math.max(0, t - (f.wait or 0)) / f.yards
    d.yardPace = d.yardPace and (d.yardPace * 0.8 + pace * 0.2) or pace
  end
  GL:Fire("FLIGHT_LANDED", f.from, f.to, t)
end
F.Landed = landed

local picked
function F.Pick(i)
  if not on() then return end
  local cur = current()
  local from, to = name(cur), name(i)
  if not (from and to) then return end
  local est, about = F.TimeTo(i)
  local yards, wait = F.Yards(cur, i)
  picked = { from = from, to = to, est = est, about = about, dist = distance(cur, i), yards = yards, wait = wait }
end

function F.TakeOff()
  if not (picked and on()) then return end
  flight, picked = picked, nil
  flight.start = GetTime()
  local f = bar or build()
  f.land:SetShown(TaxiRequestEarlyLanding ~= nil); f.land.label:SetText("Land")
  paint()
  f:Show()
  if ticker then ticker:Cancel() end
  ticker = C_Timer.NewTicker(1, function()
    if not flight then return end
    if UnitOnTaxi and not UnitOnTaxi("player") then return landed() end
    -- never seen landing: give up well after the expected time
    if flight.est and GetTime() - flight.start > flight.est + 30 then flight.est = nil; return landed() end
    paint()
  end)
end
function F.Now() return flight end

GL:On("READY", function()
  if hooksecurefunc and TakeTaxiNode then hooksecurefunc("TakeTaxiNode", function(i) F.Pick(i) end) end
  -- the flight map's tooltips: the time to each destination
  if hooksecurefunc and type(TaxiNodeOnButtonEnter) == "function" then
    hooksecurefunc("TaxiNodeOnButtonEnter", function(button)
      if not (on() and button and button.GetID) then return end
      local t, about = F.TimeTo(button:GetID())
      if t then GameTooltip:AddLine(("Flight time: %s%s"):format(about and "about " or "", clock(t)), 1, 0.82, 0.3); GameTooltip:Show() end
    end)
  end
end)
GL:On("PLAYER_CONTROL_LOST", function()
  C_Timer.After(0.5, function() if UnitOnTaxi and UnitOnTaxi("player") then F.TakeOff() end end)
end)
GL:On("PLAYER_CONTROL_GAINED", function()
  if flight then C_Timer.After(0.5, function() if flight and not (UnitOnTaxi and UnitOnTaxi("player")) then landed() end end) end
end)
-- a loading screen mid-flight: that flight's time isn't a real one
GL:On("PLAYER_ENTERING_WORLD", function()
  if flight and not (UnitOnTaxi and UnitOnTaxi("player")) then
    flight = nil
    if ticker then ticker:Cancel(); ticker = nil end
    if bar then bar:Hide() end
  end
end)
