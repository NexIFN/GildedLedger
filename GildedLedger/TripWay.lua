-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The way there for everything the arrow points at (2.82.0): box runs, trainers, recipes, gathering, gear, class quests.
-- Until now only the dungeon quests had it; the rest pointed straight at a spot half the world away. When a flight you
-- know, a ship, a zeppelin or your hearthstone is quicker than walking, the arrow leads you to that first (Route.lua).
local _, GL = ...
local Nav, R, P = GL.Nav, GL.Route, GL.Prep
local W = {}
GL.Way = W
W.CLOSE = 350 -- yards: just walk
W.WORTH = 60  -- seconds it has to save

-- copies, because Route.lua keeps its sums on a point and a trip is saved with your settings
local copies = setmetatable({}, { __mode = "k" })
local function copyOf(points)
  local c = copies[points]
  if c and #c == #points then return c end
  c = {}
  for i, p in ipairs(points) do c[i] = { map = p.map, area = p.area, x = p.x, y = p.y, label = p.label } end
  copies[points] = c
  return c
end
-- your quickest ways from here, worked out again after some seconds
local tree, treeAt
function W.Tree(age)
  local now = GetTime()
  if treeAt and now - treeAt < (age or 4) then return tree end
  tree, treeAt = nil, now
  if IsInInstance and IsInInstance() then return nil end
  tree = R.From(nil, true)
  return tree
end
function W.Forget() tree, treeAt = nil, nil end
-- seconds to the soonest reached of these points (nil: can't tell)
function W.Secs(points, age)
  local t = W.Tree(age)
  if not t or not points or #points == 0 then return nil end
  return (R.Best(t, copyOf(points)))
end
-- the way to them: { secs, legs = { ... } or nil when it's only walking, ... }, ready for P.Way and P.StepOf
function W.To(points, text, age)
  local t = W.Tree(age)
  if not t or not points or #points == 0 then return nil end
  return P.Travel({ text = text, points = copyOf(points) }, t)
end

local function sign(t) return t and (t.riding or "") .. "/" .. (t.legs and #t.legs .. (P.StepOf(t) or "") or "") or "" end
local function keyOf(points) local p = points[1]; return ("%s:%.4f:%.4f"):format(tostring(p.map or p.area), p.x, p.y) end
function W.Shown() W.shown = sign(W.now) end
-- what the arrow shows on the way there: text, step; nil when you're close or walking is quickest
function W.For(points, text, fresh)
  W.points, W.text = points, text
  if not points or #points == 0 or (IsInInstance and IsInInstance()) then W.points, W.now = nil, nil return nil end
  local riding = P.Riding()
  local key = keyOf(points)
  local old = W.now
  if riding and old and old.key == key then
    W.now = P.Aboard({ text = text, points = points }, old) or old
    W.now.key = key
    return P.StepOf(W.now)
  end
  local _, d = Nav.Nearest(points)
  if riding or d and d < W.CLOSE then W.now = nil return nil end -- (in the air for something else: nothing to say yet)
  local t = W.To(points, text, fresh and 0 or 2)
  if not (t and t.legs) then W.now = nil return nil end
  -- (a flight that saves under a minute isn't worth the detour; one you're already on your way to is kept)
  if d and not (old and old.key == key) and t.secs + W.WORTH > d * 1.3 / R.Pace() then W.now = nil return nil end
  t.key = key
  W.now = t
  return P.StepOf(t)
end

local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(self, dt)
  self.t = (self.t or 0) + dt
  if self.t < 4 then return end
  self.t = 0
  W.Look()
end)
function W.Look()
  local f = GL.Arrow and GL.Arrow.frame
  if not (GL.db and W.points and f and f:IsShown()) then return end
  local was = W.shown -- (what the arrow says now: standing at the flight master turns "Go to" into "Talk to")
  W.For(W.points, W.text, true)
  if sign(W.now) ~= was then
    GL.Arrow:Refresh()
    if GL.db.trip and GL.db.trip.title == "lockpicking" then GL:Fire("LOCK_GUIDE") end
  end
end
GL:On("TAXIMAP_OPENED", W.Forget)
GL:On("PLAYER_ENTERING_WORLD", function() W.Forget(); C_Timer.After(2, W.Look) end)
