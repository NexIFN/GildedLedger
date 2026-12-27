-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The arrow: points from you to the step you are on for the gear you follow, with the distance.
-- Drag it to move it; right-click hides it (bring it back with /gl arrow or Settings).
local _, GL = ...
local Arrow = {}
GL.Arrow = Arrow
local Nav = GL.Nav

local function build()
  local kit = GL.UI.kit
  local C = kit.C
  local f = kit.box(UIParent, 220, 146, "panel", "Button")
  f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:RegisterForClicks("RightButtonUp", "LeftButtonUp")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local _, _, _, x, y = self:GetPoint(1)
    GL.db.arrowPos = { x = x, y = y }
  end)
  f:SetScript("OnClick", function(_, button)
    local lock = GL.db.trip and GL.db.trip.title == "lockpicking"
    if lock and IsShiftKeyDown and IsShiftKeyDown() and GL.LockGuide then GL.LockGuide.Skip()
    elseif lock and button == "RightButton" then GL.db.trip = nil; GL:Fire("TRIP_CHANGED"); GL:Fire("LOCK_GUIDE"); GL:Print("Box run stopped. Professions > Lockpicking starts it again.")
    elseif lock then GL.UI:Show("lockpicking")
    elseif button == "RightButton" and GL.db.trip then GL.Trainers:Stop()
    elseif button == "LeftButton" and GL.db.trip and GL.db.trip.title == "class quest" then GL.UI:Show("classquests")
    elseif button == "LeftButton" and GL.db.trip then GL.UI:Show("level")
    elseif Arrow.hunt and Arrow.hunt.prep then
      if button == "RightButton" then GL.Prep:Data().follow = nil; Arrow:Refresh(); GL:Print("The arrow stopped following the dungeon quests. Click one in its window to go on.")
      else GL.UI:Show("dungeons"); GL.UI.ShowPrep(Arrow.hunt.name) end
    elseif button == "LeftButton" and Arrow.hunt and Arrow.hunt.classQuest then GL.UI:Show("classquests")
    elseif button == "RightButton" and Arrow.hunt and Arrow.hunt.classQuest then GL.ClassQuests:Follow(nil); GL:Print("The arrow stopped following the class quest. Click a chain on the tracker to follow it again.")
    elseif button == "RightButton" then GL.settings.arrow = false; Arrow:Refresh(); GL:Print("Arrow hidden. Settings or Tools bring it back.")
    else GL.UI:ShowHunts() end
  end)
  local pos = GL.db.arrowPos
  f:SetPoint("CENTER", UIParent, "CENTER", pos and pos.x or 0, pos and pos.y or 230)
  f.title = kit.text(f, 11, C.gold, "CENTER"); f.title:SetPoint("TOP", 0, -8); f.title:SetWidth(204)
  f.arrow = f:CreateTexture(nil, "ARTWORK")
  f.arrow:SetTexture(GL.Art.path("arrow")); f.arrow:SetSize(54, 54); f.arrow:SetPoint("TOP", 0, -22)
  f.here = kit.text(f, 15, C.green, "CENTER"); f.here:SetPoint("TOP", 0, -40); f.here:SetWidth(204)
  f.dist = kit.text(f, 14, C.text, "CENTER"); f.dist:SetPoint("TOP", 0, -78); f.dist:SetWidth(204)
  f.place = kit.text(f, 10, C.muted, "CENTER"); f.place:SetPoint("TOP", 0, -95); f.place:SetWidth(204)
  f.step = kit.text(f, 11, C.text, "CENTER"); f.step:SetPoint("TOP", 0, -110); f.step:SetWidth(204); f.step:SetWordWrap(true)
  f:SetScale(GL.settings.arrowScale or 1)
  f:Hide()
  f:SetScript("OnUpdate", function(self, elapsed)
    self.t = (self.t or 0) + elapsed
    if self.t < 0.05 then return end
    self.t = 0
    Arrow:Tick()
  end)
  Arrow.frame = f
  return f
end

-- choose what to point at: the step to do now for the hunt you follow
function Arrow:Refresh()
  if not GL.db then return end
  local trip = GL.db.trip
  local h = not trip and GL.Hunts:Followed() or nil
  local text, step = nil, nil
  -- a class quest chain you follow: when you picked it last, or when no gear hunt is followed
  local cq, cqText, cqStep
  if not trip and GL.ClassQuests and (GL.db.arrowFollow == "quest" or not h) then
    local ok, a, b, c = pcall(GL.ClassQuests.ArrowTarget, GL.ClassQuests)
    if ok then cq, cqText, cqStep = a, b, c end
  end
  -- a dungeon being prepared (2.75.0)
  local pq, pqText, pqStep
  if not trip and GL.Prep and (GL.db.arrowFollow == "prep" or not (h or cq)) then
    local ok, a, b, c = pcall(GL.Prep.ArrowTarget)
    if ok then pq, pqText, pqStep = a, b, c end
  end
  if trip then
    h = { name = trip.name, link = ("%s <%s>"):format(trip.name or "?", trip.title or "trainer"), trip = true }
    text, step = trip.text, { text = trip.text, sub = trip.sub or "Right-click to stop", points = trip.points }
  elseif pq then h, text, step = pq, pqText, pqStep
  elseif cq then h, text, step = cq, cqText, cqStep
  elseif h then text, step = GL.Hunts:Now(h) end
  if type(step) ~= "table" then step = nil end
  -- far away: the flight, ship or hearthstone that gets you there first (the dungeon quests bring their own)
  if GL.Way then
    local t2, s2
    if step and not pq then
      local ok, a, b = pcall(GL.Way.For, step.points, trip and trip.title == "lockpicking" and trip.stop and "Pick the boxes at " .. (trip.name or "the spot") or text)
      if ok then t2, s2 = a, b elseif GL.LogError then GL.LogError("way: " .. tostring(a)) end
    else GL.Way.points, GL.Way.now = nil, nil end
    if s2 then text, step = t2, s2 end
    GL.Way.Shown()
  end
  self.hunt, self.step = h, step
  self.points = step and step.points or nil
  self.target = self.points and Nav.Nearest(self.points) or nil
  self.picked = GetTime()
  local key = self.target and (tostring(self.target.area) .. ":" .. self.target.x .. ":" .. self.target.y) or nil
  if key ~= self.pinned then
    self.pinned = key
    if self.target then Nav.Pin(self.target, (h and h.name or "") .. ": " .. (text or "")) else Nav.Unpin() end
  end
  local show = h ~= nil and GL.settings.arrow ~= false and not (self.target and Nav.TomTom())
  local f = self.frame or (show and build())
  if not f then return end
  f:SetShown(show)
  if not show then return end
  f.title:SetText(h.link or h.name)
  f.step:SetText(step and (step.text .. (step.sub and ("\n|cff8a7a62" .. step.sub .. "|r") or "")) or "All steps done")
  self:Tick()
end

local function yards(d)
  if d >= 1000 then return ("%.1f km"):format(d / 1093.6) end
  return ("%d yd"):format(d)
end

function Arrow:Tick()
  local f = self.frame
  if not (f and f:IsShown()) then return end
  -- the nearest spawn can change as you move
  if self.points and GetTime() - (self.picked or 0) > 5 then
    self.picked = GetTime()
    local best = Nav.Nearest(self.points)
    if best and best ~= self.target then self.target = best; self.pinned = nil; Nav.Pin(best, self.hunt and self.hunt.name) end
  end
  local p = self.target
  f.place:SetText("")
  if not p then
    f.arrow:Hide(); f.here:Show(); f.here:SetText(self.step and "No map spot" or "Done!")
    f.dist:SetText(self.step and "Follow the step below" or "")
    return
  end
  local d, bearing, far, cont = Nav.Measure(p)
  local facing = GetPlayerFacing and GetPlayerFacing()
  if far or not d then
    f.arrow:Hide(); f.here:Show()
    local where = Nav.MapName(p) or "?"
    local name = cont and Nav.ContinentName(cont)
    if not Nav.Player() then
      f.here:SetText("Inside"); f.dist:SetText("Leave this place for the arrow")
    else
      f.here:SetText("Far away"); f.dist:SetText("Travel to " .. where .. (name and (", " .. name) or ""))
    end
    return
  end
  if d < 12 then
    f.arrow:Hide(); f.here:Show(); f.here:SetText(p.box and ("Here: " .. p.box) or "You're here")
    f.dist:SetText(""); f.place:SetText((Nav.MapName(p) or "") .. " " .. Nav.Coords(p))
    return
  end
  f.here:Hide(); f.arrow:Show()
  f.dist:SetText(p.box and (yards(d) .. "  |cffb39e7d" .. p.box .. (p.skill and (" " .. p.skill) or "") .. "|r") or yards(d))
  f.place:SetText((Nav.MapName(p) or "") .. " " .. Nav.Coords(p))
  if not facing then f.arrow:SetRotation(0); f.arrow:SetVertexColor(0.6, 0.6, 0.6); return end
  local turn = bearing - facing
  f.arrow:SetRotation(turn)
  -- gold when roughly ahead, warmer red as it swings behind you
  local off = math.abs(((turn + math.pi) % (2 * math.pi)) - math.pi) / math.pi
  f.arrow:SetVertexColor(1, 1 - off * 0.55, 1 - off * 0.8)
end

GL:On("HUNTS_CHANGED", function() Arrow:Refresh() end)
GL:On("TRIP_CHANGED", function() Arrow:Refresh() end)
GL:On("CLASSQUESTS_CHANGED", function() Arrow:Refresh() end)
GL:On("READY", function() C_Timer.After(2, function() if GL.db then GL.Hunts:Changed(true) end end) end)
