-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- A rare monster nearby (2.97.0): a sound and a small window with its name, and the arrow to it. It hears of one from a
-- nameplate, your target or mouse, or the game's own mark on the minimap. Once per creature.
local _, GL = ...
local R = { seen = {} }
GL.Rares = R
GL.defaults.rareAlert, GL.defaults.rareSound = true, true
R.STAY, R.AGAIN = 12, 15 * 60
GL.Register("NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "VIGNETTE_MINIMAP_UPDATED")
local function P(v) return GL.QoL.Plain(v) end
local KIND = { rare = "Rare", rareelite = "Rare elite" }

local pop
local function build()
  local kit = GL.UI.kit
  local f = kit.box(UIParent, 300, 84, "window"); f:Hide()
  f:SetFrameStrata("HIGH"); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  local at = GL.settings.rarePos
  if at then f:SetPoint(at[1], UIParent, at[2], at[3], at[4]) else f:SetPoint("TOP", UIParent, "TOP", 0, -190) end
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local a, _, b, x, y = self:GetPoint(); GL.settings.rarePos = { a, b, x, y } end)
  f.icon = kit.icon(f, 34); f.icon:SetPoint("TOPLEFT", 14, -14); f.icon:SetTexture("Interface\\Icons\\INV_Misc_Head_Dragon_01")
  f.name = kit.text(f, 15, kit.C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.name:SetPoint("TOPLEFT", 60, -13); f.name:SetWidth(208)
  f.sub = kit.text(f, 11, kit.C.muted); f.sub:SetPoint("TOPLEFT", 60, -33); f.sub:SetWidth(220)
  f.close = kit.button(f, "x", 20, 18, function() f:Hide() end); f.close:SetPoint("TOPRIGHT", -8, -8)
  f.go = kit.button(f, "Arrow to it", 100, 22, function() f:Hide(); if f.point then GL.Collect.GoTo(f.who, { f.point }, "Rare") end end); f.go:SetPoint("BOTTOMLEFT", 60, 9)
  f:SetScript("OnUpdate", function(self, dt)
    self.left = self.left - dt
    if self.left <= 0 then self:Hide() else self:SetAlpha(math.min(1, self.left)) end
  end)
  return f
end
-- name, what it is, where: its own mark's place, or where you stood when it was seen
function R.Tell(key, name, kind, level, point)
  local t = GetTime()
  if R.seen[key] and t - R.seen[key] < R.AGAIN then return end
  R.seen[key] = t
  if not point then
    local map, x, y = GL.Nav.Player()
    if map then point = { map = map, x = x, y = y, label = name } end
  end
  GL:Print(("%s nearby: |cffffd36a%s|r%s."):format(kind, name, level and level > 0 and (", level " .. level) or ""))
  if GL.settings.rareSound ~= false and PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master") end
  pop = pop or build(); R.pop = pop
  pop.who, pop.point, pop.left = name, point, R.STAY
  pop.name:SetText(name)
  pop.sub:SetText(kind .. (level and level > 0 and ("  -  level " .. level) or ""))
  pop.go:SetShown(point ~= nil); pop:SetAlpha(1); pop:Show()
  return true
end
local function quiet() return not GL.db or GL.settings.rareAlert == false or (IsInInstance and IsInInstance()) or (UnitOnTaxi and UnitOnTaxi("player")) end
function R.Unit(unit)
  if quiet() or type(unit) ~= "string" then return end
  local kind = KIND[P(UnitClassification and UnitClassification(unit)) or ""]
  if not kind or P(UnitIsDead(unit)) or P(UnitIsPlayer and UnitIsPlayer(unit)) then return end
  local name, guid = P(UnitName(unit)), P(UnitGUID(unit))
  if type(name) ~= "string" then return end
  local npc = type(guid) == "string" and guid:match("^Creature%-.-%-.-%-.-%-.-%-(%d+)")
  return R.Tell(npc or name, name, kind, P(UnitLevel(unit)))
end
function R.Marks()
  local V = C_VignetteInfo
  if quiet() or not (V and V.GetVignettes and V.GetVignetteInfo) then return end
  local ok, all = pcall(V.GetVignettes)
  for _, g in ipairs(ok and type(all) == "table" and all or {}) do
    local ok2, i = pcall(V.GetVignetteInfo, g)
    local name, guid = ok2 and i and P(i.name), ok2 and i and P(i.objectGUID)
    -- (chests and events have marks too: only creatures)
    local npc = type(guid) == "string" and guid:match("^Creature%-.-%-.-%-.-%-.-%-(%d+)")
    if npc and type(name) == "string" and not P(i.isDead) then
      local point
      local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
      local ok3, pos = false, nil
      if map and V.GetVignettePosition then ok3, pos = pcall(V.GetVignettePosition, g, map) end
      if map and ok3 and pos then
        local x, y; if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
        if x then point = { map = map, x = x, y = y, label = name } end
      end
      R.Tell(npc, name, "Rare", nil, point)
    end
  end
end
GL:On("NAME_PLATE_UNIT_ADDED", function(u) R.Unit(u) end)
GL:On("PLAYER_TARGET_CHANGED", function() R.Unit("target") end)
GL:On("UPDATE_MOUSEOVER_UNIT", function() R.Unit("mouseover") end)
GL:On("VIGNETTE_MINIMAP_UPDATED", R.Marks)
