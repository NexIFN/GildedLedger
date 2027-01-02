-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The dock window: near a boat dock, a zeppelin tower or an airship landing, when the next one arrives and when it
-- leaves, for each place it goes (Transport.lua has the clock, Data\\MapLandmarks.lua the docks). It goes away when you
-- walk off, and with its x until you next come to a dock. Where you are is looked at every 3 seconds.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local TR, Nav = GL.Transport, GL.Nav
local BW = {}
GL.BoatWindow = BW
GL.defaults.boatWindow = true
BW.NEAR, BW.FAR = 180, 240 -- yards: comes up within the first, goes past the second

local MAX, ROW, WIDE = 5, 40, 290
local docks
-- the docks your side uses: { p = { map, x, y }, kind, to = { destinations } }
function BW.Docks()
  if docks then return docks end
  docks = {}
  local LM = GL.MAP_LANDMARKS or {}
  local side = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A"
  local function add(kind, t, first)
    local to = {}
    for i = first, #t do to[#to + 1] = t[i] end
    docks[#docks + 1] = { p = { map = t[1], x = t[2] / 100, y = t[3] / 100 }, kind = kind, to = to }
  end
  for _, t in ipairs(LM.zeppelin or {}) do add("Zeppelin", t, 4) end
  for _, t in ipairs(LM.ship or {}) do if t[4]:find(side, 1, true) then add("Boat", t, 5) end end
  for _, t in ipairs(LM.air or {}) do if t[4]:find(side, 1, true) then add("Airship", t, 5) end end
  return docks
end
function BW.Forget() docks = nil end

-- the docks around you, nearest first
function BW.Around(range)
  local out = {}
  if IsInInstance and IsInInstance() or UnitOnTaxi and UnitOnTaxi("player") then return out end
  local map, x, y = Nav.Player()
  if not map then return out end
  -- (2.103.1) where you are is asked once, and where a dock is only the first time: it used to be both for every dock
  local cont, north, west = Nav.World(map, x, y)
  for _, d in ipairs(BW.Docks()) do
    if cont and not d.cont then d.cont, d.north, d.west = Nav.World(d.p.map, d.p.x, d.p.y) end
    local yards, far, _
    if cont and d.cont then
      far = cont ~= d.cont
      if not far then yards = math.sqrt((d.north - north) ^ 2 + (d.west - west) ^ 2) end
    else yards, _, far = Nav.Measure(d.p) end
    if yards and not far and yards <= range then out[#out + 1] = { dock = d, yards = yards } end
  end
  table.sort(out, function(a, b) return a.yards < b.yards end)
  return out
end
-- one line per place you can go from here
function BW.Lines(around, now)
  local out, seen = {}, {}
  for _, a in ipairs(around) do
    for _, to in ipairs(a.dock.to) do
      local key = a.dock.p.map .. ":" .. to
      local t = not seen[key] and TR.Next(key, now)
      if t then seen[key] = true; t.to, t.kind = to, a.dock.kind; out[#out + 1] = t end
    end
  end
  return out
end

local f
local function build()
  local kit = GL.UI.kit
  local C, text = kit.C, kit.text
  f = kit.box(UIParent, WIDE, 100, "window"); f:Hide()
  f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  local at = GL.settings.boatWindowPos
  if at then f:SetPoint(at[1], UIParent, at[2], at[3], at[4]) else f:SetPoint("TOP", UIParent, "TOP", 0, -120) end
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local a, _, b, x, y = self:GetPoint(); GL.settings.boatWindowPos = { a, b, x, y } end)
  f:SetScript("OnMouseUp", function(_, b) if b == "RightButton" then GL.UI:Show("boats") end end)
  f:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine("Next departures", 1, 0.82, 0)
    GameTooltip:AddLine("Drag to move. Right-click: every boat and zeppelin. Settings > Map & travel turns this off.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.title = text(f, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.title:SetPoint("TOPLEFT", 12, -10); f.title:SetWidth(WIDE - 50)
  f.close = kit.button(f, "x", 20, 18, function() BW.closed = true; f:Hide() end); f.close:SetPoint("TOPRIGHT", -8, -8)
  f.rows = {}
  for i = 1, MAX do
    local r = { }
    local y = -34 - (i - 1) * ROW
    r.to = text(f, 13, C.text); r.to:SetPoint("TOPLEFT", 12, y); r.to:SetWidth(WIDE - 92)
    r.sub = text(f, 11, C.muted); r.sub:SetPoint("TOPLEFT", 12, y - 17); r.sub:SetWidth(WIDE - 92)
    r.big = text(f, 18, C.gold, "RIGHT"); r.big:SetPoint("TOPRIGHT", -12, y - 1); r.big:SetWidth(76)
    r.word = text(f, 10, C.muted, "RIGHT"); r.word:SetPoint("TOPRIGHT", -12, y - 21); r.word:SetWidth(76)
    f.rows[i] = r
  end
  f.note = text(f, 10, C.muted); f.note:SetPoint("BOTTOMLEFT", 12, 8); f.note:SetWidth(WIDE - 24)
  local t = 0
  f:SetScript("OnUpdate", function(_, dt) t = t + dt; if t >= 0.5 then t = 0; BW.Paint() end end)
  BW.frame = f
  return f
end

function BW.Paint(now)
  local lines = BW.Lines(BW.around or {}, now)
  if #lines == 0 then f:Hide(); return end
  local kinds, q = {}, 0
  local clock = TR.Clock
  for i, r in ipairs(f.rows) do
    local l = lines[i]
    for _, w in pairs(r) do w:SetShown(l ~= nil) end
    if l then
      kinds[l.kind] = true; q = math.max(q, l.q)
      r.to:SetText("To " .. (l.to:match("^[^,]+") or l.to))
      if l.docked then
        r.sub:SetText("|cff73e68cHere now|r, the next in " .. clock(l.again))
        r.big:SetText(clock(l.leave)); r.word:SetText("until it leaves")
        r.big:SetTextColor(unpack(l.leave <= 15 and GL.UI.kit.C.red or GL.UI.kit.C.green))
      else
        r.sub:SetText("Leaves in " .. clock(l.leave))
        r.big:SetText(clock(l.arrive)); r.word:SetText("until it arrives")
        r.big:SetTextColor(unpack(GL.UI.kit.C.gold))
      end
    end
  end
  local n = math.min(#lines, MAX)
  f.title:SetText(kinds.Zeppelin and "Zeppelins" or kinds.Airship and "Airship" or "Boats")
  f.note:SetText(q >= 10 and ("Can be up to %d seconds off."):format(q) or ""); f.note:SetShown(q >= 10)
  f:SetHeight(34 + n * ROW + (q >= 10 and 22 or 6))
end

function BW.Check()
  local up = f and f:IsShown()
  if GL.settings.boatWindow == false then if up then f:Hide() end return end
  local around = BW.Around((up or BW.closed) and BW.FAR or BW.NEAR)
  BW.around = around
  if #around == 0 then BW.closed = nil; if up then f:Hide() end return end
  if BW.closed then return end
  if not f then build() end
  if not f:IsShown() then f:Show() end
  BW.Paint()
end
GL:On("READY", function()
  if C_Timer.NewTicker then C_Timer.NewTicker(3, GL.Timed and GL.Timed("dock window", BW.Check) or BW.Check) end
end)
