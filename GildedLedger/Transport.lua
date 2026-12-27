-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Boats, zeppelins and the Deeprun Tram: when each one leaves. Every vessel follows the server's millisecond counter
-- (Unix time in 32 bits, wrapping every 49.7 days), so its place in its loop is the time since the last wrap modulo the
-- loop's length - no ride or sync needed. The loops are Data\TransportTimes.lua (Azeroth Tripview by Cloverdev, GPL-3,
-- via OneForAll); the arithmetic is ported from OneForAll's MapLandmarks.lua (GPL-3).
local _, GL = ...
local TR = {}
GL.Transport = TR

local WRAP = 4294967.296
-- "mapID:destination" -> "dock" and seconds until it leaves, or "away" and seconds until it arrives; and q, how many
-- seconds the known loop length can leave it off
function TR.Time(key, now)
  local T = GL.TRANSPORT_TIMES
  local list = T and key and T.at[key]
  if not list then return end
  now = now or (GetServerTime and GetServerTime())
  if not now then return end
  local since = now - math.floor((now - 1) / WRAP) * WRAP
  local state, secs, q, bestLeave
  for _, h in ipairs(list) do
    local r = T.routes[h[1]]
    local d = r and r[h[2]]
    if d then
      local t = since % r.period
      local stay, into = (d[2] - d[1]) % r.period, (t - d[1]) % r.period
      local leave = into <= stay and (stay - into) or ((d[1] - t) % r.period + stay)
      if not bestLeave or leave < bestLeave then
        bestLeave, q = leave, r.q
        if into <= stay then state, secs = "dock", stay - into else state, secs = "away", (d[1] - t) % r.period end
      end
    end
  end
  return state, secs, q
end

-- the next stop of a vessel at a dock: { docked, arrive (seconds, nil while docked), leave, again (the arrival after that), q }
function TR.Next(key, now)
  local T = GL.TRANSPORT_TIMES
  local state, secs, q = TR.Time(key, now)
  if not state then return nil end
  local stay, period = 60, nil
  for _, h in ipairs(T.at[key]) do
    local r = T.routes[h[1]]; local d = r and r[h[2]]
    if d then stay, period = (d[2] - d[1]) % r.period, r.period; break end
  end
  if state == "dock" then return { docked = true, leave = secs, again = secs + period - stay, q = q or 0, stay = stay, period = period } end
  return { docked = false, arrive = secs, leave = secs + stay, again = secs + period, q = q or 0, stay = stay, period = period }
end

function TR.MapName(map)
  local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  return info and info.name or ("Map " .. tostring(map))
end
function TR.Clock(s) s = math.max(0, math.floor(s + 0.5)); return ("%d:%02d"):format(math.floor(s / 60), s % 60) end
local function kind(dest, map)
  local T = GL.TRANSPORT_TIMES
  for _, h in ipairs(T.at[map .. ":" .. dest] or {}) do
    if h[1]:find("^TRAM") then return "Tram" end
  end
  return nil
end

-- every departure: { map, from, to, toMap, state, secs, q, here, kind }, the ones from where you are first
function TR.Rows(now)
  local T = GL.TRANSPORT_TIMES
  if not T then return {} end
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local out = {}
  for key, e in pairs(T.at) do
    local map, dest = key:match("^(%d+):(.+)$")
    map = tonumber(map)
    local state, secs, q = TR.Time(key, now)
    if state then
      out[#out + 1] = { key = key, map = map, from = TR.MapName(map), to = dest, toMap = e.map, state = state, secs = secs, q = q,
        here = map == here, kind = kind(dest, map) }
    end
  end
  table.sort(out, function(a, b)
    if a.here ~= b.here then return a.here end
    if a.from ~= b.from then return a.from < b.from end
    return a.to < b.to
  end)
  return out
end

function TR.Print()
  local rows = TR.Rows()
  local n = 0
  for _, r in ipairs(rows) do
    if r.here then
      n = n + 1
      GL:Print(("%s -> %s: %s"):format(r.from, r.to, r.state == "dock" and ("at the dock, leaves in " .. TR.Clock(r.secs)) or ("arrives in " .. TR.Clock(r.secs))))
    end
  end
  if n == 0 then GL:Print("No boat, zeppelin or tram leaves from this zone. World > Boats shows them all.") end
end
