-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gathering nodes on the minimap: ore veins and herbs of the professions you have, only the ones your skill can
-- gather. Spots come from the nodes you've gathered and Questie's spawn data (Gather.lua). Nodes that still give
-- skill-ups pulse; the nearest one has a turning glow. Hover a pin for what it is; click it for the arrow.
-- Also the arrow to the nearest node (/gl ore, /gl herb, /gl node, or a key under Key Bindings > AddOns).
local _, GL = ...
local G, Nav = GL.Gather, GL.Nav
local P = { pins = {}, list = {}, MAX = 80, seen = {}, gone = {}, SEEN_FOR = 600, GONE_FOR = 900 }
GL.GatherPins = P
GL.defaults.qMinimapNodes = true
-- "seen": only nodes seen there in the last minutes (the game's minimap dots can't be read by addons any more,
-- so a spawn spot alone doesn't say the node is up); "all": every known spawn spot, the unconfirmed ones faint
GL.defaults.qNodePinMode = "seen"

local MINING_ICON, HERB_ICON = "Interface\\Icons\\INV_Ore_Copper_01", "Interface\\Icons\\INV_Misc_Herb_10"
-- minimap diameter in yards at each zoom level, outdoors and indoors (the game's fixed scale)
local OUTDOOR = { [0] = 466 + 2 / 3, [1] = 400, [2] = 333 + 1 / 3, [3] = 266 + 2 / 3, [4] = 200, [5] = 133 + 1 / 3 }
local INDOOR = { [0] = 300, [1] = 240, [2] = 180, [3] = 120, [4] = 80, [5] = 50 }

local function on() return GL.settings and GL.QoL.Get("qMinimapNodes") end

-- the item a node gives, for its icon: from the reagent data ("Copper Vein" -> Copper Ore)
local nodeItem
local function itemOf(name)
  if not nodeItem then
    nodeItem = {}
    for id, src in pairs(GL.REAGENT_SOURCES or {}) do
      if type(src) == "table" and type(src.o) == "string" and not nodeItem[src.o] then nodeItem[src.o] = id end
    end
  end
  return nodeItem[name]
end
P.ItemOf = itemOf

-- the professions you can gather with, and your skill in each
function P.MyGathering()
  local out = {}
  for prof in pairs({ Mining = true, Herbalism = true }) do
    local skill = G.Skill(prof)
    if skill then out[prof] = skill end
  end
  return out
end

-- every node spot on a map you can gather: { map, x, y, name, prof, need, chance, n (world north), w (west) }
function P.Spots(map)
  local out = {}
  for prof, skill in pairs(P.MyGathering()) do
    for _, e in pairs(G.Nodes(prof)) do
      if e.need and e.need <= skill then
        local chance = G.Chance(e.need, skill)
        for _, p in ipairs(e.points) do
          if p.map == map then
            local _, n, w = Nav.World(map, p.x, p.y)
            if n then
              out[#out + 1] = { map = map, x = p.x, y = p.y, label = e.name, name = e.name, prof = prof, need = e.need,
                                chance = chance, n = n, w = w }
            end
          end
        end
      end
    end
  end
  return out
end

-- ---------------------------------------------------------------- sightings
-- Where a node was seen up, and where one was just gathered. From: your mouse over a node in the world or over a
-- dot on the minimap (its tooltip names it), the node the game's soft targeting picks in front of you (node glow),
-- and gathering it. A sighting snaps to the nearest known spawn spot of that node.
local function dist(a, b) local dn, dw = a.n - b.n, a.w - b.w; return math.sqrt(dn * dn + dw * dw) end
local function spotNear(map, n, w, name, range)
  local best, bestD
  for _, s in ipairs(P.list or {}) do
    if s.map == map and (not name or s.name == name) then
      local d = dist(s, { n = n, w = w })
      if d <= range and (not bestD or d < bestD) then best, bestD = s, d end
    end
  end
  return best
end
function P.Sighted(name, map, x, y, range, src)
  if not (name and map and x) then return end
  local _, n, w = Nav.World(map, x, y)
  if not n then return end
  local spot = spotNear(map, n, w, name, range or 25)
  if spot then map, x, y, n, w = spot.map, spot.x, spot.y, spot.n, spot.w; P.empty[P.SpotKey(spot)] = nil end
  local now = time()
  for _, s in ipairs(P.seen) do
    if s.map == map and s.name == name and dist(s, { n = n, w = w }) < 12 then s.t, s.src = now, src or s.src; return s end
  end
  local s = { name = name, map = map, x = x, y = y, n = n, w = w, t = now, src = src }
  P.seen[#P.seen + 1] = s
  return s
end
-- seen close to you (the node in front of you): range in yards around you
function P.SightedHere(name, range, src)
  local map, x, y = Nav.Player()
  if map then return P.Sighted(name, map, x, y, range or 20, src) end
end
-- you gathered it: gone for a while, and no longer "seen"
function P.Gathered(name)
  local map, x, y = Nav.Player()
  if not map then return end
  local _, n, w = Nav.World(map, x, y)
  if not n then return end
  local spot = spotNear(map, n, w, name, 20)
  local g = spot and { map = spot.map, n = spot.n, w = spot.w, name = name, t = time() } or { map = map, n = n, w = w, name = name, t = time() }
  P.gone[#P.gone + 1] = g
  for i = #P.seen, 1, -1 do
    local s = P.seen[i]
    if s.map == g.map and dist(s, g) < 20 then table.remove(P.seen, i) end
  end
end
local function goneAt(s, now)
  for _, g in ipairs(P.gone) do
    if g.map == s.map and now - g.t < P.GONE_FOR and dist(g, s) < 12 and (not s.t or s.t <= g.t) then return true end
  end
  return false
end
local function tidy(now)
  for i = #P.seen, 1, -1 do if now - P.seen[i].t > P.SEEN_FOR then table.remove(P.seen, i) end end
  for i = #P.gone, 1, -1 do if now - P.gone[i].t > P.GONE_FOR then table.remove(P.gone, i) end end
end
-- spots the minimap sweep (NodeSweep.lua) just found empty: not shown faint for a few minutes
P.empty, P.EMPTY_FOR = {}, 180
function P.SpotKey(s) return ("%s:%s:%.4f:%.4f"):format(s.map or 0, s.name or "", s.x or 0, s.y or 0) end
function P.EmptyNow(s, now)
  local t = P.empty[P.SpotKey(s)]
  return t and (now or time()) - t < P.EMPTY_FOR
end
function P.Empty(s)
  P.empty[P.SpotKey(s)] = time()
  for i = #P.seen, 1, -1 do
    local v = P.seen[i]
    if v.map == s.map and v.name == s.name and dist(v, s) < 12 then table.remove(P.seen, i) end
  end
end
-- what goes on the minimap now: { spot, confirmed }
function P.Visible(map)
  local now, out = time(), {}
  tidy(now)
  local mode = GL.settings.qNodePinMode or "seen"
  local seenAt = {}
  for _, s in ipairs(P.seen) do
    if s.map == map and not goneAt(s, now) then
      local spot = spotNear(map, s.n, s.w, s.name, 3)
      local e = spot or s
      if not spot then -- seen where no spawn spot was known: what it is comes from its name
        local skill = G.Skill(G.ProfOf(s.name) or "")
        local need = G.Need(s.name)
        if not (skill and need and need <= skill) then e = nil
        else e.prof, e.need, e.chance = G.ProfOf(s.name), need, G.Chance(need, skill) end
      end
      if e then seenAt[e] = s.t; out[#out + 1] = { spot = e, confirmed = true, at = s.t } end
    end
  end
  if mode == "all" then
    for _, s in ipairs(P.list) do
      if not seenAt[s] and not goneAt(s, now) and not P.EmptyNow(s, now) then out[#out + 1] = { spot = s, confirmed = false } end
    end
  end
  return out
end

-- the minimap's tooltip names the dots under your mouse: where the mouse is, in the world
-- a point on the minimap, in pixels from its centre (the minimap's own scale), as a place in the world
function P.MinimapPointToWorld(px, py)
  local zoom = Minimap.GetZoom and Minimap:GetZoom() or 0
  local diam = ((IsIndoors and IsIndoors()) and INDOOR or OUTDOOR)[zoom] or 466
  local yardsPerPixel = (diam / 2) / ((Minimap:GetWidth() or 140) / 2)
  local east, north = px * yardsPerPixel, py * yardsPerPixel
  if GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing then
    local f = GetPlayerFacing() or 0
    east, north = east * math.cos(f) - north * math.sin(f), east * math.sin(f) + north * math.cos(f)
  end
  local map, x, y = Nav.Player()
  if not map then return end
  -- yards per map unit around you, to turn the offset into map coordinates
  local _, n0, w0 = Nav.World(map, x, y)
  local _, _, w1 = Nav.World(map, x + 0.01, y)
  local _, n2 = Nav.World(map, x, y + 0.01)
  if not (n0 and w1 and n2) then return end
  local perX, perY = (w0 - w1) / 0.01, (n0 - n2) / 0.01 -- yards east per unit x, yards south per unit y
  if perX == 0 or perY == 0 then return end
  return map, x + east / perX, y - north / perY
end
-- where a spot is on the minimap: pixels from its centre (nil when it's off the minimap)
function P.SpotPixels(s, pn, pw)
  local yards = (((IsIndoors and IsIndoors()) and INDOOR or OUTDOOR)[Minimap.GetZoom and Minimap:GetZoom() or 0] or 466) / 2
  local pixels = (Minimap:GetWidth() or 140) / 2
  local x, y = -(s.w - pw), s.n - pn
  local d = math.sqrt(x * x + y * y)
  if GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing then
    local f = GetPlayerFacing() or 0
    local cf, sf = math.cos(f), math.sin(f)
    x, y = x * cf + y * sf, -x * sf + y * cf
  end
  return x / yards * pixels, y / yards * pixels, d, yards
end
-- the minimap's tooltip names the dots under your mouse: where the mouse is, in the world
-- (centre: where the minimap's centre is, when it was just moved)
function P.MinimapMouse(mx, my)
  if not (Minimap and GetCursorPosition) then return end
  local cx, cy = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale() or 1
  if not mx then mx, my = Minimap:GetCenter() end
  if not mx then return end
  return P.MinimapPointToWorld(cx / scale - mx, cy / scale - my)
end
local function minimapTooltip(tt)
  if not (tt.GetOwner and tt:GetOwner() == Minimap) then return end
  local map, x, y = P.MinimapMouse()
  if not map then return end
  for i = 1, tt:NumLines() or 0 do
    local fs = _G[tt:GetName() .. "TextLeft" .. i]
    local raw = fs and fs:GetText()
    if type(raw) == "string" and not (issecretvalue and issecretvalue(raw)) then
      for part in raw:gsub("|n", "\n"):gmatch("[^\n]+") do
        local name = part:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if G.ProfOf(name) then P.Sighted(name, map, x, y, 25, "minimap") end
      end
    end
  end
end
P.MinimapTooltip = minimapTooltip
GL:On("READY", function()
  if GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnShow", function(tt)
      if tt.GetOwner and tt:GetOwner() == Minimap then pcall(minimapTooltip, tt) return end
      -- your mouse on a node in the world: it's there (within sight, so a wider snap)
      -- (a world object's tooltip: anchored to the screen, not to a bag slot or a list, and no item in it -
      -- the herb "Silverleaf" in your bags has the same name as the plant)
      local owner = tt.GetOwner and tt:GetOwner()
      if owner ~= UIParent and owner ~= WorldFrame then return end
      if tt.GetItem and tt:GetItem() then return end
      local fs = _G.GameTooltipTextLeft1
      local raw = fs and fs:GetText()
      if type(raw) == "string" and not (issecretvalue and issecretvalue(raw)) and G.ProfOf(raw) and not (UnitExists and UnitExists("mouseover")) then
        pcall(P.SightedHere, raw, 45, "mouse")
      end
    end)
  end
end)

-- ---------------------------------------------------------------- the pins
local function pin(i)
  local b = P.pins[i]
  if b then return b end
  b = CreateFrame("Button", nil, Minimap)
  b:SetSize(14, 14); b:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 5)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
  if b.icon.SetTexCoord then b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  -- the nearest: a soft glow behind the icon that breathes
  b.glow = b:CreateTexture(nil, "BACKGROUND")
  b.glow:SetTexture("Interface\\Cooldown\\star4"); b.glow:SetBlendMode("ADD")
  b.glow:SetPoint("CENTER"); b.glow:SetSize(30, 30); b.glow:SetVertexColor(1, 0.85, 0.35); b.glow:Hide()
  -- skill-up nodes: the icon pulses; the nearest one's glow turns
  local pulse = b.icon.CreateAnimationGroup and b.icon:CreateAnimationGroup()
  if pulse then
    pulse:SetLooping("BOUNCE")
    local a = pulse:CreateAnimation("Alpha"); a:SetFromAlpha(1); a:SetToAlpha(0.35); a:SetDuration(0.7)
    b.pulse = pulse
  end
  local spin = b.glow.CreateAnimationGroup and b.glow:CreateAnimationGroup()
  if spin then
    spin:SetLooping("REPEAT")
    local r = spin:CreateAnimation("Rotation"); r:SetDegrees(-360); r:SetDuration(4)
    b.spin = spin
  end
  b:SetScript("OnEnter", function(self)
    local s = self.spot
    if not s then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(s.name, 1, 0.82, 0.3)
    local col = G.COLOURS[G.Colour(s.need, G.Skill(s.prof) or 1)] or { 1, 1, 1 }
    GameTooltip:AddLine(("Needs %s %d  -  %s"):format(s.prof, s.need, s.chance > 0 and ("%d%% skill-up"):format(math.floor(s.chance * 100 + 0.5)) or "no skill-up"),
      col[1], col[2], col[3])
    GameTooltip:AddLine(("%d yards away"):format(self.dist or 0), 0.8, 0.8, 0.8)
    if self.confirmed and self.at then
      GameTooltip:AddLine(("Seen up %s"):format(time() - self.at < 60 and "just now" or ("%d min ago"):format(math.floor((time() - self.at) / 60))), 0.45, 0.9, 0.55)
    else
      GameTooltip:AddLine("A spawn spot - nobody has seen it up yet", 0.6, 0.6, 0.6)
    end
    GameTooltip:AddLine("Click: arrow to it", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self)
    local s = self.spot
    if s then P.GoTo({ s }, s.name) end
  end)
  P.pins[i] = b
  return b
end

local function hideFrom(i)
  for k = i, #P.pins do
    local b = P.pins[k]
    b:Hide(); b.spot = nil
    if b.pulse then b.pulse:Stop() end
    if b.spin then b.spin:Stop() end
  end
end

-- which spots: rebuilt when the zone, your skill or the setting changes (and now and then for new spots)
function P:Rebuild()
  self.dirty = false
  if not on() then self.list, self.map = {}, nil; hideFrom(1); return end
  local map = Nav.Player()
  self.map = map
  self.list = map and P.Spots(map) or {}
  self.builtAt = GetTime()
end

local function radiusYards()
  local zoom = Minimap.GetZoom and Minimap:GetZoom() or 0
  local indoor = IsIndoors and IsIndoors()
  return ((indoor and INDOOR or OUTDOOR)[zoom] or 233) / 2
end

-- place the pins around you (10 times a second)
function P:Place()
  if not on() then hideFrom(1); return end
  local map, px, py = Nav.Player()
  if not map then hideFrom(1); return end
  if map ~= self.map or self.dirty or GetTime() - (self.builtAt or 0) > 60 then self:Rebuild() end
  local _, pn, pw = Nav.World(map, px, py)
  if not pn then hideFrom(1); return end
  local yards = radiusYards()
  local pixels = (Minimap:GetWidth() or 140) / 2
  local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
  local f = rotate and GetPlayerFacing and GetPlayerFacing() or 0
  local cf, sf = math.cos(f), math.sin(f)
  -- nearest first, so the closest ones get the pins when there are many
  local near = {}
  for _, v in ipairs(P.Visible(map)) do
    local s = v.spot
    local dn, dw = s.n - pn, s.w - pw
    local d = math.sqrt(dn * dn + dw * dw)
    if d < yards * 0.98 then near[#near + 1] = { s = s, dx = -dw, dy = dn, d = d, confirmed = v.confirmed, at = v.at } end
  end
  table.sort(near, function(a, b) return a.d < b.d end)
  local n = math.min(#near, self.MAX)
  local first -- the nearest node seen up gets the glow
  for i = 1, n do if near[i].confirmed then first = i; break end end
  for i = 1, n do
    local e, b = near[i], pin(i)
    local x, y = e.dx, e.dy
    if rotate then x, y = x * cf + y * sf, -x * sf + y * cf end
    b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", x / yards * pixels, y / yards * pixels)
    if b.spot ~= e.s then
      b.spot = e.s
      local item = itemOf(e.s.name)
      b.icon:SetTexture(item and GL.ItemIcon(item) or (e.s.prof == "Mining" and MINING_ICON or HERB_ICON))
      if b.pulse then if e.s.chance > 0 then b.pulse:Play() else b.pulse:Stop(); b.icon:SetAlpha(1) end end
    end
    b.dist, b.confirmed, b.at = math.floor(e.d), e.confirmed, e.at
    b:SetAlpha(e.confirmed and 1 or 0.45) -- a spawn spot nobody has seen up: faint
    local nearest = i == first
    b.glow:SetShown(nearest)
    if b.spin then if nearest then if not b.spin:IsPlaying() then b.spin:Play() end else b.spin:Stop() end end
    b:SetSize(nearest and 16 or 13, nearest and 16 or 13)
    b:Show()
  end
  hideFrom(n + 1)
  self.nearest = first and near[first].s or nil
  self.shown = n
end

local ticker
local function start()
  if ticker or not Minimap then return end
  ticker = CreateFrame("Frame", nil, Minimap)
  ticker:SetScript("OnUpdate", function(_, elapsed)
    P.t = (P.t or 0) + elapsed
    if P.t < 0.1 then return end
    P.t = 0
    local ok = pcall(P.Place, P)
    if not ok then hideFrom(1) end
  end)
end
GL.Register("ZONE_CHANGED_NEW_AREA", "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL")
GL:On("READY", function() start() end)
GL:On("ZONE_CHANGED_NEW_AREA", function() P.dirty = true end)
GL:On("SKILL_LINES_CHANGED", function() P.dirty = true end)
GL:On("CHAT_MSG_SKILL", function() P.dirty = true end)

-- ---------------------------------------------------------------- the arrow to the nearest node
function P.GoTo(points, title)
  GL.db.trip = { name = title or "Node", title = "gathering", points = points, text = "Nearest node", gather = true }
  GL.settings.arrow = true
  GL:Fire("TRIP_CHANGED")
end

-- prof: "Mining", "Herbalism" or nil (any you have). Nodes that still give points first; otherwise any you can gather.
function P.GoNearest(prof)
  local mine = P.MyGathering()
  local profs = {}
  if prof then if mine[prof] then profs[prof] = mine[prof] end else profs = mine end
  if not next(profs) then
    GL:Print(prof and ("You don't have %s."):format(prof) or "You have no gathering profession (Mining or Herbalism).")
    return false
  end
  local useful, any = {}, {}
  for p, skill in pairs(profs) do
    for _, e in pairs(G.Nodes(p)) do
      if e.need and e.need <= skill then
        local into = G.Chance(e.need, skill) > 0 and useful or any
        for _, pt in ipairs(e.points) do into[#into + 1] = pt end
      end
    end
  end
  local points = #useful > 0 and useful or any
  if #points == 0 then
    GL:Print(GL.GearSources and GL.GearSources:Available() and "No node spots for this here yet. Gather a few (they're remembered)."
      or "No node spots known yet. Gather a few (they're remembered), or install Questie (with QuestieDB on) for every spawn.")
    return false
  end
  local label = prof and (prof == "Mining" and "ore" or "herb") or "node"
  P.GoTo(points, ("Nearest %s%s"):format(label, #useful > 0 and " (skill-up)" or ""))
  return true
end

-- a key binding: Key Bindings > AddOns > Gilded Ledger
_G["BINDING_NAME_CLICK GildedLedgerNodeButton:LeftButton"] = "Arrow to the nearest ore or herb"
local keyButton = CreateFrame("Button", "GildedLedgerNodeButton", UIParent)
keyButton:SetSize(1, 1); keyButton:SetAlpha(0); keyButton:EnableMouse(false); keyButton:Show()
keyButton:SetScript("OnClick", function() P.GoNearest() end)
GL:On("READY", function() if GL.QoL.OnChange then GL.QoL.OnChange("qMinimapNodes", function() P.dirty = true end) end end)
