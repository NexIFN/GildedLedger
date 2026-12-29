-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Dungeon maps: the rooms (the game's own minimap pictures), the way through, bosses, the entrance, quest givers
-- and rares, from Data\DungeonMaps.lua, DungeonMapsRaids.lua, DungeonRoutes.lua and DungeonMapNPCs.lua; which wing a
-- creature lives in from Data\DungeonWings.lua; quest prerequisites from Data\DungeonQuestChains.lua.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local DM = {}
GL.DMap = DM

local function norm(s) s = (s or ""):lower():gsub("^the ", ""); return (s:gsub("[^%w:]", "")) end
local ALIAS = {
  blackrockspire = { "Lower Blackrock Spire", "Upper Blackrock Spire" },
  sunkentemple = { "The Temple of Atal'Hakkar" },
  templeofatalhakkar = { "The Temple of Atal'Hakkar" },
  barrowdeeps = { "Barrow Deeps" },
  dalaran = { "City of Dalaran" },
  hallofthanes = { "Hall of Thanes" },
  stratholme = { "Stratholme: Living", "Stratholme: Undead" },
  diremaul = { "Dire Maul: East", "Dire Maul: North", "Dire Maul: West" },
  scarletmonastery = { "Scarlet Monastery: Graveyard", "Scarlet Monastery: Library", "Scarlet Monastery: Armory", "Scarlet Monastery: Cathedral" },
}
-- the map parts for a dungeon name, in order (one, or the wings of an instance in parts)
function DM.Keys(name)
  local M = GL.DUNGEON_MAPS
  if not (M and name) then return {} end
  if M[name] then return { name } end
  local n = norm(name)
  local out = {}
  for _, k in ipairs(ALIAS[(n:gsub(":", ""))] or {}) do if M[k] then out[#out + 1] = k end end
  if #out > 0 then return out end
  for k in pairs(M) do if norm(k) == n then return { k } end end
  for k in pairs(M) do if norm(k):sub(1, #n + 1) == n .. ":" then out[#out + 1] = k end end
  table.sort(out)
  return out
end
-- a short label for a map part ("Scarlet Monastery: Library" -> "Library")
function DM.PartLabel(key) return (key:match(":%s*(.+)$")) or (key:match("^(%a+) Blackrock Spire$")) or key end

local WING_NAME = { smarm = "Armory", smcath = "Cathedral", smgy = "Graveyard", smlib = "Library", lbrs = "Lower", ubrs = "Upper",
  stratlive = "Living side", stratud = "Undead side", dme = "East", dmn = "North", dmw = "West" }
-- the wing a creature lives in, or nil
function DM.Wing(npc)
  for _, t in pairs(GL.DUNGEON_WINGS or {}) do
    local w = t[npc]
    if w then return WING_NAME[w] or w end
  end
end

-- quest prerequisites: { { id, name, optional, done } } for your race and class, and the first one still to do
local function done(q) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(q) or false end
local function fits(st)
  if st.races then
    local race = select(3, UnitRace("player"))
    if race and bit and bit.band and st.races < 2 ^ 31 and bit.band(st.races, 2 ^ (race - 1)) == 0 then return false end
  end
  if st.cls then local _, _, c = UnitClass("player"); if c and c ~= st.cls then return false end end
  return true
end
function DM.Prereqs(quest)
  local chain = GL.QUEST_PREREQ_CHAINS and GL.QUEST_PREREQ_CHAINS[quest]
  if not chain then return nil end
  local out, nextStep = {}, nil
  for _, st in ipairs(chain) do
    if fits(st) then
      local d = done(st.id)
      out[#out + 1] = { id = st.id, name = st.name, optional = st.optional, done = d }
      if not d and not st.optional and not nextStep then nextStep = out[#out] end
    end
  end
  return out, nextStep
end
function DM.Detail(quest) return GL.QUEST_PREREQ_DETAILS and GL.QUEST_PREREQ_DETAILS[quest] end

-- ------------------------------------------------------------------ drawing
local CELL = 1600 / 3
-- draws a map part into canvas (a frame with clipping): returns false when there is no map
function DM.Draw(canvas, key, opts)
  opts = opts or {}
  local M = GL.DUNGEON_MAPS and GL.DUNGEON_MAPS[key]
  local data = M and GL.DUNGEON_MAP_DATA and GL.DUNGEON_MAP_DATA[M.map]
  canvas.texPool = canvas.texPool or {}; canvas.linePool = canvas.linePool or {}; canvas.pinPool = canvas.pinPool or {}
  for _, t in ipairs(canvas.texPool) do t:Hide() end
  for _, l in ipairs(canvas.linePool) do l:Hide() end
  for _, p in ipairs(canvas.pinPool) do p:Hide() end
  if not (M and data) then return false end
  local W, H = canvas:GetWidth(), canvas:GetHeight()
  local b = M.bounds
  local pad = 14
  local s = math.min((W - 2 * pad) / (b[3] - b[1]), (H - 2 * pad) / (b[4] - b[2]))
  local ox = (W - (b[3] - b[1]) * s) / 2
  local oy = (H - (b[4] - b[2]) * s) / 2
  local function at(u, v) return ox + (u - b[1]) * s, oy + (v - b[2]) * s end
  canvas.toMap = at
  local nt, nl, np = 0, 0, 0
  local function tex(layer, sub)
    nt = nt + 1
    local t = canvas.texPool[nt]
    if not t then t = canvas:CreateTexture(nil, layer, nil, sub); canvas.texPool[nt] = t end
    t:SetDrawLayer(layer, sub); t:ClearAllPoints(); t:SetVertexColor(1, 1, 1, 1); t:SetRotation(0); t:SetTexCoord(0, 1, 0, 1); t:Show()
    return t
  end
  -- outdoor squares under the rooms (darkened unless the dungeon is outdoors)
  if data.terrain then
    for cell, file in pairs(data.terrain) do
      local row, col = math.floor(cell / 64), cell % 64
      local u1, v1 = col * CELL, row * CELL
      if u1 < b[3] and u1 + CELL > b[1] and v1 < b[4] and v1 + CELL > b[2] then
        -- only the part inside the canvas (cropped with texture coordinates)
        local x, y = at(u1, v1)
        local size = CELL * s
        local x1, y1, x2, y2 = math.max(0, x), math.max(0, y), math.min(W, x + size), math.min(H, y + size)
        if x2 > x1 and y2 > y1 then
          local t = tex("BACKGROUND", 1)
          t:SetTexture(file); t:SetSize(x2 - x1, y2 - y1); t:SetPoint("TOPLEFT", canvas, "TOPLEFT", x1, -y1)
          t:SetTexCoord((x1 - x) / size, (x2 - x) / size, (y1 - y) / size, (y2 - y) / size)
          local k = data.ground and 1 or 0.35
          t:SetVertexColor(k, k, k, 1)
        end
      end
    end
  end
  -- rooms: lower floors first, a little darker, upper floors on top
  local rooms = {}
  local part = M.part
  local low, high
  for _, tl in ipairs(data.tiles or {}) do
    if type(tl[1]) == "number" and (not part or (tl[2] >= part[1] and tl[2] <= part[3] and tl[3] >= part[2] and tl[3] <= part[4])) then
      rooms[#rooms + 1] = tl
      low, high = math.min(low or tl[7] or 0, tl[7] or 0), math.max(high or tl[7] or 0, tl[7] or 0)
    end
  end
  table.sort(rooms, function(a, c) return (a[7] or 0) < (c[7] or 0) end)
  for i, tl in ipairs(rooms) do
    local t = tex("BORDER", math.max(-8, math.min(7, (tl[7] or 0))))
    local x, y = at(tl[2], tl[3])
    t:SetTexture(tl[1]); t:SetSize(tl[4] * s, tl[5] * s); t:SetPoint("CENTER", canvas, "TOPLEFT", x, -y)
    t:SetRotation(tl[6] or 0)
    local f = (high and high > low) and (0.55 + 0.45 * ((tl[7] or 0) - low) / (high - low)) or 1
    t:SetVertexColor(f, f, f, 1)
  end
  -- the way through: the main way gold, side ways grey
  local route = GL.DUNGEON_ROUTES and GL.DUNGEON_ROUTES[key]
  if route and opts.route ~= false then
    for _, seg in ipairs(route) do
      local main = seg[1] == 1
      for i = 2, #seg - 3, 2 do
        nl = nl + 1
        local l = canvas.linePool[nl]
        if not l then l = canvas:CreateLine(nil, "ARTWORK"); canvas.linePool[nl] = l end
        local x1, y1 = at(seg[i], seg[i + 1])
        local x2, y2 = at(seg[i + 2], seg[i + 3])
        l:SetStartPoint("TOPLEFT", canvas, x1, -y1); l:SetEndPoint("TOPLEFT", canvas, x2, -y2)
        l:SetThickness(main and 3 or 2)
        if main then l:SetColorTexture(1, 0.78, 0.25, 0.85) else l:SetColorTexture(0.75, 0.75, 0.75, 0.6) end
        l:Show()
      end
    end
  end
  -- pins
  local function pin(u, v, kind, label, tip, onClick)
    np = np + 1
    local p = canvas.pinPool[np]
    if not p then
      p = CreateFrame("Button", nil, canvas); p:SetSize(20, 20); p:SetFrameLevel(canvas:GetFrameLevel() + 5)
      p.bg = p:CreateTexture(nil, "OVERLAY"); p.bg:SetAllPoints()
      p.num = p:CreateFontString(nil, "OVERLAY"); p.num:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE"); p.num:SetPoint("CENTER", 0, 0)
      p:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        for i, line in ipairs(self.tipLines or {}) do
          if i == 1 then GameTooltip:AddLine(line, 1, 0.82, 0) else GameTooltip:AddLine(line, 1, 1, 1, true) end
        end
        GameTooltip:Show()
      end)
      p:SetScript("OnLeave", function() GameTooltip:Hide() end)
      p:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
      canvas.pinPool[np] = p
    end
    local x, y = at(u, v)
    p:ClearAllPoints(); p:SetPoint("CENTER", canvas, "TOPLEFT", x, -y)
    local col = kind == "boss" and { 0.75, 0.12, 0.1 } or kind == "entrance" and { 0.2, 0.7, 0.25 }
      or kind == "rare" and { 0.55, 0.35, 0.85 } or kind == "mark" and { 0.2, 0.45, 0.8 } or { 0.95, 0.75, 0.1 }
    p:SetSize(kind == "boss" and 20 or 16, kind == "boss" and 20 or 16)
    p.bg:SetColorTexture(col[1], col[2], col[3], 0.95)
    p.num:SetText(label or "")
    p.tipLines, p.onClick = tip, onClick
    p:Show()
    return p
  end
  for i, bs in ipairs(M.bosses or {}) do
    pin(bs[2], bs[3], "boss", tostring(i), { bs[1], "Boss " .. i .. (opts.bossClick and "   (click: its loot)" or "") },
      opts.bossClick and function() opts.bossClick(bs[1]) end)
  end
  for _, n in ipairs(GL.DUNGEON_MAP_NPCS and GL.DUNGEON_MAP_NPCS[key] or {}) do
    local kind = n[3] == "r" and "rare" or "quest"
    local lines = { n[2], kind == "rare" and ("Rare" .. (n[6] and n[6] ~= 0 and (", level " .. n[6]) or "")) or (n[3] == "o" and "Object for a quest" or "Quest giver") }
    pin(n[4], n[5], kind, kind == "rare" and "R" or "!", lines)
    for _, m in ipairs(n.more or {}) do pin(m[1], m[2], kind, "R", { n[2], "Rare, another spawn point" }) end
  end
  if M.entrance then pin(M.entrance[1], M.entrance[2], "entrance", "E", { "Entrance" }) end
  -- numbered marks (Data\DungeonMapsExtras.lua: the Atal'ai statues in their order)
  local marks = M.marks
  for _, mk in ipairs(marks or {}) do
    pin(mk[2], mk[3], "mark", mk[1], { (marks.title or "%s"):format(mk[1]), marks.tip })
  end
  return true, M
end
