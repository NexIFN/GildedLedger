-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Unexplored areas on the world map (Helpers > "Show unexplored areas"): the zone pictures you haven't uncovered yet,
-- drawn a little darker, from the client's overlay list (Data\MapOverlays.lua). The ones you have explored the game
-- draws itself.
local _, GL = ...
local Q = GL.QoL
local MF = { pool = {} }
GL.MapFog = MF
GL.defaults.qMapFog = false
local ART_W = 1002 -- the map art's width in its own units (1002 x 668)

-- an overlay string -> { { w, h, x, y, files = { fileID ... } } }
function MF.Parse(str)
  local out = {}
  for part in tostring(str or ""):gmatch("[^;]+") do
    local w, h, x, y, files = part:match("^(%d+),(%d+),(%d+),(%d+),(.+)$")
    if w then
      local f = {}
      for id in files:gmatch("%d+") do f[#f + 1] = tonumber(id) end
      out[#out + 1] = { w = tonumber(w), h = tonumber(h), x = tonumber(x), y = tonumber(y), files = f }
    end
  end
  return out
end
-- the overlays of a map you haven't explored yet
function MF.Unexplored(mapID)
  local art = C_Map and C_Map.GetMapArtID and C_Map.GetMapArtID(mapID)
  local data = art and GL.MAP_OVERLAYS and GL.MAP_OVERLAYS[art]
  if not data then return {} end
  local seen = {}
  local E = C_MapExplorationInfo
  local ok, explored = pcall(function() return E and E.GetExploredMapTextures and E.GetExploredMapTextures(mapID) end)
  for _, e in ipairs(ok and explored or {}) do seen[(e.offsetX or 0) .. "," .. (e.offsetY or 0)] = true end
  local out = {}
  for _, o in ipairs(MF.Parse(data)) do if not seen[o.x .. "," .. o.y] then out[#out + 1] = o end end
  return out
end

local function pow2(n) local p = 1; while p < n do p = p * 2 end; return math.min(p, 256) end
function MF.HideAll() for _, t in ipairs(MF.pool) do t:Hide() end end
function MF.Refresh()
  MF.HideAll()
  if not Q.Get("qMapFog") then return end
  local m = rawget(_G, "WorldMapFrame")
  local child = m and m.ScrollContainer and m.ScrollContainer.Child
  local mapID = m and m.GetMapID and m:GetMapID()
  if not (child and mapID) then return end
  local scale = (child:GetWidth() or 0) / ART_W
  if scale <= 0 then return end
  if not MF.frame then
    MF.frame = CreateFrame("Frame", nil, child)
    MF.frame:SetAllPoints()
  end
  local host = MF.frame
  if host:GetParent() ~= child then host:SetParent(child); host:SetAllPoints() end
  host:SetFrameLevel((child:GetFrameLevel() or 1) + 1)
  local n = 0
  for _, o in ipairs(MF.Unexplored(mapID)) do
    local cols = math.ceil(o.w / 256)
    for i, file in ipairs(o.files) do
      local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
      local tw, th = math.min(256, o.w - col * 256), math.min(256, o.h - row * 256)
      if tw > 0 and th > 0 then
        n = n + 1
        local t = MF.pool[n]
        if not t then t = host:CreateTexture(nil, "ARTWORK"); MF.pool[n] = t end
        t:SetTexture(file)
        -- a last, narrower tile sits in a smaller texture file (the next power of two), as the game's own overlays do
        local fw, fh = pow2(tw), pow2(th)
        t:SetTexCoord(0, tw / fw, 0, th / fh)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", host, "TOPLEFT", (o.x + col * 256) * scale, -(o.y + row * 256) * scale)
        t:SetSize(tw * scale, th * scale)
        t:SetVertexColor(0.62, 0.62, 0.62, 1)
        t:Show()
      end
    end
  end
  return n
end

GL:On("READY", function()
  local m = rawget(_G, "WorldMapFrame")
  if not m then return end
  m:HookScript("OnShow", MF.Refresh)
  m:HookScript("OnHide", MF.HideAll)
  if m.OnMapChanged and hooksecurefunc then hooksecurefunc(m, "OnMapChanged", MF.Refresh) end
end)
Q.OnChange("qMapFog", MF.Refresh)
