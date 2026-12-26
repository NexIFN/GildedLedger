-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Icons on the world map: flight masters (red: not learned yet), dungeon and raid entrances, Library Books you still
-- need, guild members, and the zone's level range in the corner. Pins are placed only when the map opens or changes.
local _, GL = ...
local Q = GL.QoL
local Nav = GL.Nav
local MP = { pool = {}, used = 0 }
GL.MapPins = MP

local KIND = {
  flight = { tex = "Interface\\Minimap\\Tracking\\FlightMaster", size = 18 },
  dungeon = { atlas = "Dungeon", tex = "Interface\\Minimap\\Dungeon", size = 26 },
  book = { tex = "Interface\\Icons\\INV_Misc_Book_09", size = 18 },
  guild = { tex = "Interface\\Minimap\\PartyRaidBlips", size = 12 },
  transition = { tex = "Interface\\Icons\\INV_Misc_Map_01", size = 16 },
  boat = { tex = "Interface\\Icons\\INV_Misc_Anchor", size = 18 },
  leyline = { tex = "Interface\\Icons\\Spell_Arcane_PortalStormwind", size = 16 },
  convergence = { tex = "Interface\\Icons\\Spell_Nature_ElementalShields", size = 16 },
  zeppelin = { tex = "Interface\\Icons\\INV_Misc_Bomb_01", size = 18 },
  air = { tex = "Interface\\Icons\\INV_Gizmo_RocketBoot_01", size = 18 },
  tram = { tex = "Interface\\Icons\\INV_Gizmo_02", size = 18 },
  lock = { tex = "Interface\\Icons\\INV_Box_02", size = 18 },
}
-- other features add their own pins: fn(mapID, out)
MP.providers = {}
function MP.AddProvider(fn) MP.providers[#MP.providers + 1] = fn end
GL.defaults.qMapTransport = true
GL.defaults.qMapTransitions = true
GL.defaults.qMapSkyborne = true

local function canvas()
  local m = rawget(_G, "WorldMapFrame")
  local child = m and m.ScrollContainer and m.ScrollContainer.Child
  if not child then return end
  local w, h = child:GetWidth(), child:GetHeight()
  if not (w and h and w > 0 and h > 0) then return end
  local sc = m.ScrollContainer
  -- (pins keep their size on screen as the map zooms; capped so they never grow over the map)
  local scale = sc.GetCanvasScale and 1 / math.max(0.1, sc:GetCanvasScale() or 1) or 1
  scale = math.max(0.5, math.min(2, scale))
  return child, w, h, scale
end
-- a click that started and ended on the pin without the mouse moving, inside the round icon
function MP.RealClick(p)
  if not GetCursorPosition then return true end
  local x, y = GetCursorPosition()
  local d = p.downAt
  p.downAt = nil
  if not (d and d[1]) then return false end                                   -- (the press began somewhere else)
  if math.abs(x - d[1]) > 6 or math.abs(y - d[2]) > 6 then return false end   -- a drag, not a click
  local s = p.GetEffectiveScale and p:GetEffectiveScale() or 1
  local cx, cy = p:GetCenter()
  if not (cx and cy) then return true end
  local r = (p:GetWidth() or 0) * 0.45
  local dx, dy = x / s - cx, y / s - cy
  return dx * dx + dy * dy <= r * r
end
local function acquire(child)
  MP.used = MP.used + 1
  local p = MP.pool[MP.used]
  if not p then
    p = CreateFrame("Button", nil, child)
    p.tex = p:CreateTexture(nil, "OVERLAY"); p.tex:SetAllPoints()
    p:SetScript("OnEnter", function(self)
      local e = self.entry
      if not e then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(e.title, 1, 0.82, 0)
      if e.sub then GameTooltip:AddLine(e.sub, 1, 1, 1, true) end
      if e.click then GameTooltip:AddLine(e.click, 0.7, 0.7, 0.7) end
      GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- 2.60.0: a pin acts only on a real left-click on its icon - not when a drag of the map starts or ends on it,
    -- and not on the edge of its square (the icon art is round)
    if p.RegisterForClicks then p:RegisterForClicks("LeftButtonUp") end
    p:SetScript("OnMouseDown", function(self) self.downAt = { GetCursorPosition() } end)
    p:SetScript("OnClick", function(self, button)
      local e = self.entry
      if not (e and e.onClick) or (button and button ~= "LeftButton") then return end
      if not MP.RealClick(self) then return end
      e.onClick()
    end)
    MP.pool[MP.used] = p
  end
  if p:GetParent() ~= child then p:SetParent(child) end
  return p
end
function MP.HideAll()
  for i = 1, MP.used do MP.pool[i]:Hide(); MP.pool[i].entry = nil end
  MP.used = 0
end

-- everything to show on one map: { kind, x, y (0..1), title, sub, click, onClick, tint }
function MP.Entries(mapID)
  local out = {}
  local function onThisMap(points, fn)
    for _, p in ipairs(points or {}) do
      p.map = p.map or Nav.MapFor(p.area)
      if p.map == mapID then fn(p) end
    end
  end
  -- flight masters
  local TV = GL.Travel
  for _, m in ipairs(TV and TV.list or {}) do
    local known = TV.Known(m)
    onThisMap(Nav.Points("npc", m.id, m.name), function(p)
      out[#out + 1] = { kind = "flight", x = p.x, y = p.y, title = m.name, sub = known == false and "|cffff6060You haven't learned this flight path.|r"
        or known and "Flight master" or "Flight master (open a flight map so I know if you have it)",
        tint = known == false and { 1, 0.35, 0.35 } or nil, click = known == false and "Click: arrow" or nil,
        onClick = known == false and function() GL.Collect.GoTo(m.name, { p }, "Learn the flight path") end or nil }
    end)
  end
  -- dungeon entrances
  local WD = GL.World
  for _, d in ipairs(Nav.Dungeons()) do
    for _, e in ipairs(Nav.Entrance(d.area) or {}) do
      local m = Nav.MapFor(e[1])
      if m == mapID and not (WD.index and WD.index.moved and WD.index.moved[d.area]) then -- (its two halves have their own)
        local dg = WD.index and WD.index.dungeons[d.area]
        out[#out + 1] = { kind = "dungeon", x = e[2] / 100, y = e[3] / 100, title = d.name,
          sub = dg and dg.min and ("Level %d-%d"):format(dg.min, dg.max) or nil, click = "Click: dungeon info",
          onClick = function() GL.UI:Show("dungeons"); GL.UI.ShowDungeon(d.area) end }
      end
    end
  end
  -- dungeons and raids only the reference list knows (new in WoW Forever, not in Questie yet)
  local seenDoor, extra = {}, {}
  for area, dg in pairs(WD.index and WD.index.dungeons or {}) do if type(area) ~= "number" then extra[#extra + 1] = { area, dg } end end
  table.sort(extra, function(a, b) return (a[2].min or 0) < (b[2].min or 0) or (a[2].min or 0) == (b[2].min or 0) and a[2].name < b[2].name end)
  for _, e in ipairs(extra) do
    local area, dg = e[1], e[2]
    do
      for _, p in ipairs(WD.EntrancePoints(dg)) do
        if p.map == mapID then
          -- wings behind the same door get one pin with the name they share
          local base = dg.name:match("^([^:]+): ") or dg.name:match("^%a+ (Blackrock Spire)$")
          local at = base and ("%s %.1f %.1f"):format(base, p.x * 100, p.y * 100)
          if at and seenDoor[at] then seenDoor[at].title = base
          else
            out[#out + 1] = { kind = "dungeon", x = p.x, y = p.y, title = dg.name,
              sub = dg.min and (dg.raid and "Raid, level %d+" or "Level %d+"):format(dg.min) or nil, click = "Click: dungeon info",
              onClick = function() GL.UI:Show("dungeons"); GL.UI.ShowDungeon(area) end }
            if at then seenDoor[at] = out[#out] end
          end
        end
      end
    end
  end
  -- zone transitions (Carbonite's list, via OneForAll): where this zone meets the next; a click opens that map
  if Q.Get("qMapTransitions") then
    for _, t in ipairs(GL.ZONE_TRANSITIONS or {}) do
      if t[1] == mapID then
        local to = t[4]
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(to)
        out[#out + 1] = { kind = "transition", x = t[2] / 100, y = t[3] / 100, title = "To " .. (info and info.name or "the next zone"),
          click = "Click: open that map", onClick = function()
            local m = rawget(_G, "WorldMapFrame")
            if m and m.SetMapID and not (InCombatLockdown and InCombatLockdown()) then m:SetMapID(to) end
          end }
      end
    end
  end
  -- Skyborne spots: Ley Lines (Alliance) or Elemental Convergences (Horde)
  if Q.Get("qMapSkyborne") and GL.SKYBORNE_SPOTS then
    local horde = UnitFactionGroup and UnitFactionGroup("player") == "Horde"
    for _, p in ipairs(GL.SKYBORNE_SPOTS[horde and "conv" or "ley"] or {}) do
      if p[1] == mapID then
        out[#out + 1] = { kind = horde and "convergence" or "leyline", x = p[2] / 100, y = p[3] / 100,
          title = horde and "Elemental Convergence" or "Ley Line", sub = "Skyborne spot" }
      end
    end
  end
  -- boats, zeppelins, airships and the tram (Data\MapLandmarks.lua), with the next departure from Data\TransportTimes.lua
  local LM = GL.MAP_LANDMARKS
  if LM and Q.Get("qMapTransport") then
    local side = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A"
    local TR = GL.Transport
    local function times(dest)
      if not TR then return "" end
      local state, secs = TR.Time(mapID .. ":" .. dest)
      if not (state and secs) then return "" end
      return state == "dock" and ("  |cff73e68cat the dock, leaves in %s|r"):format(GL.Flights.Clock(secs)) or ("  (arrives in %s)"):format(GL.Flights.Clock(secs))
    end
    local function add(kind, t, first, title)
      if t[1] ~= mapID then return end
      local lines = {}
      for i = first, #t do lines[#lines + 1] = "To " .. t[i] .. times(t[i]) end
      out[#out + 1] = { kind = kind, x = t[2] / 100, y = t[3] / 100, title = title, sub = table.concat(lines, "\n"),
        click = "Click: Boats page", onClick = function() GL.UI:Show("boats") end }
    end
    for _, t in ipairs(LM.zeppelin or {}) do add("zeppelin", t, 4, "Zeppelin tower") end
    for _, t in ipairs(LM.ship or {}) do if t[4]:find(side, 1, true) then add("boat", t, 5, "Ship") end end
    for _, t in ipairs(LM.air or {}) do if t[4]:find(side, 1, true) then add("air", t, 5, "Airship") end end
    for _, t in ipairs(LM.tram or {}) do add("tram", t, 4, "Deeprun Tram") end
    -- flight masters, when Questie isn't there to place them
    if not (TV and TV.list and #TV.list > 0) then
      for _, t in ipairs(LM.flight or {}) do
        if t[1] == mapID and t[4]:find(side, 1, true) then
          out[#out + 1] = { kind = "flight", x = t[2] / 100, y = t[3] / 100, title = t[5], sub = "Flight master" }
        end
      end
    end
  end
  -- Library Books still to find
  local CO = GL.Collect
  for _, b in ipairs(CO and CO.books or {}) do
    if CO.BookState(b) == "missing" then
      onThisMap(b.points, function(p)
        out[#out + 1] = { kind = "book", x = p.x, y = p.y, title = b.name, sub = "Library Book you still need", click = "Click: arrow",
          onClick = function() CO.GoTo(b.name, b.points, "Pick up " .. b.name) end }
      end)
    end
  end
  -- guild members
  for _, g in ipairs(WD.OnMap(mapID)) do
    local c = g.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[g.class]
    out[#out + 1] = { kind = "guild", x = g.x, y = g.y, title = g.name, sub = g.level and ("Level %d, in your guild"):format(g.level) or "In your guild",
      tint = c and { c.r, c.g, c.b } or nil }
  end
  for _, fn in ipairs(MP.providers) do
    local ok, err = pcall(fn, mapID, out)
    if not ok and GL.LogError then GL.LogError("map pins: " .. tostring(err)) end
  end
  return out
end

local levelText
function MP.Refresh()
  MP.HideAll()
  local m = rawget(_G, "WorldMapFrame")
  if not (m and m.IsShown and m:IsShown()) then return end
  local mapID = m.GetMapID and m:GetMapID()
  if not mapID then return end
  -- the zone's level range
  if Q.Get("qZoneLevels") and m.ScrollContainer then
    if not levelText then
      levelText = m.ScrollContainer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
      levelText:SetPoint("TOPLEFT", m.ScrollContainer, "TOPLEFT", 12, -12)
    end
    local lo, hi = GL.World.RangeForMap(mapID)
    local known = GL.ZONE_LEVELS and GL.ZONE_LEVELS[mapID]
    if known then lo, hi = known[1], known[2] end -- the known ranges first (OneForAll's list), Questie's quest levels else
    levelText:SetText(lo and ("Level %d-%d"):format(lo, hi) or "")
    levelText:Show()
  elseif levelText then levelText:Hide() end
  if not Q.Get("qMapPins") then return end
  local child, w, h, scale = canvas()
  if not child then return end
  for _, e in ipairs(MP.Entries(mapID)) do
    if e.kind ~= "guild" or Q.Get("qGuildMap") then
      local k = KIND[e.kind]
      local p = acquire(child)
      p.entry = e
      if not (k.atlas and p.tex.SetAtlas and pcall(p.tex.SetAtlas, p.tex, k.atlas)) then p.tex:SetTexture(k.tex) end
      if e.kind == "guild" then p.tex:SetTexCoord(0.875, 1, 0, 0.25) else p.tex:SetTexCoord(0, 1, 0, 1) end
      local t = e.tint
      p.tex:SetVertexColor(t and t[1] or 1, t and t[2] or 1, t and t[3] or 1)
      p:SetSize(e.size or k.size, e.size or k.size); p:SetScale(scale)
      p:SetFrameLevel(math.min((child:GetFrameLevel() or 1) + 1000, 9000))
      p:ClearAllPoints(); p:SetPoint("CENTER", child, "TOPLEFT", e.x * w / scale, -e.y * h / scale)
      p:Show()
    end
  end
end
GL:On("GUILD_MAP_CHANGED", function() local m = rawget(_G, "WorldMapFrame"); if m and m:IsShown() then MP.Refresh() end end)
GL:On("READY", function()
  local m = rawget(_G, "WorldMapFrame")
  if not m then return end
  m:HookScript("OnShow", function()
    -- the indexes fill in the background the first time; the pins follow
    if GL.Travel then GL.Travel.Masters() end
    GL.World.Build(function() MP.Refresh() end)
    if GL.Collect then GL.Collect.Books() end
    MP.Refresh()
  end)
  m:HookScript("OnHide", MP.HideAll)
  if m.OnMapChanged and hooksecurefunc then hooksecurefunc(m, "OnMapChanged", MP.Refresh) end
end)
Q.OnChange("qMapPins", MP.Refresh)
Q.OnChange("qZoneLevels", MP.Refresh)
