-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Quest marks on nameplates: a sword over a mob you need to kill for a quest, a bag over one that drops a quest item
-- you still need, with the progress ("3/10"). Kill objectives come from the game's own unit tooltip data; which mobs
-- drop quest items comes from Questie. Inside instances the game hides that data, so no marks there.
local _, GL = ...
local Q = GL.QoL
local QM = {}
GL.QuestMarks = QM
GL.Register("NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED")

local KILL_ATLAS, LOOT_ATLAS = "Crosshair_Attack_32", "Crosshair_pickup_32"
local KILL_TEX, LOOT_TEX = "Interface\\Cursor\\Attack", "Interface\\Cursor\\Pickup"

local function on() return Q.Get("qQuestMarks") end
local function norm(t) return (t:lower():gsub("[%d%p%s]", "")) end

-- what the quest log says each objective is: "monster" = kill, "item" = loot
local kinds, drops = {}, {}
function QM.ReadLog()
  wipe(kinds); wipe(drops)
  local L = C_QuestLog
  if not (L and L.GetNumQuestLogEntries and L.GetInfo and L.GetQuestObjectives) then return end
  local Src = GL.GearSources
  local questie = Src and Src:Available()
  for i = 1, L.GetNumQuestLogEntries() or 0 do
    local info = L.GetInfo(i)
    if info and not info.isHeader and info.questID then
      for _, o in ipairs(L.GetQuestObjectives(info.questID) or {}) do
        local text = Q.Plain(o.text)
        if type(text) == "string" and o.type then kinds[norm(text)] = (o.type == "monster") end
      end
      -- which mobs drop this quest's items
      if questie then
        local obj = Src.Get("Quest", info.questID, "objectives")
        local items = type(obj) == "table" and obj[3]
        for _, it in ipairs(type(items) == "table" and items or {}) do
          local itemId = type(it) == "table" and it[1] or it
          local npcs = type(itemId) == "number" and Src.Get("Item", itemId, "npcDrops")
          for _, nid in ipairs(type(npcs) == "table" and npcs or {}) do
            drops[nid] = drops[nid] or {}
            table.insert(drops[nid], { quest = info.questID, item = itemId })
          end
        end
      end
    end
  end
end

local function npcOf(unit)
  local g = Q.Plain(UnitGUID and UnitGUID(unit))
  if type(g) ~= "string" then return nil end
  local kind, id = g:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
  return kind == "Creature" and tonumber(id) or nil
end
-- a quest item this mob drops that you still need: false (loot), "3/10"
local function lootObjective(unit)
  local list = drops[npcOf(unit) or 0]
  if not list then return end
  for _, d in ipairs(list) do
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(d.item)
    for _, o in ipairs(C_QuestLog.GetQuestObjectives(d.quest) or {}) do
      local text = Q.Plain(o.text)
      if o.type == "item" and not o.finished and type(text) == "string" and (not name or text:find(name, 1, true)) then
        return false, (o.numFulfilled or 0) .. "/" .. (o.numRequired or 0)
      end
    end
  end
end
-- the first objective of this unit not done yet: kill (true/false), progress
function QM.Objective(unit)
  local T = Enum and Enum.TooltipDataLineType
  if not (C_TooltipInfo and C_TooltipInfo.GetUnit and T) then return lootObjective(unit) end
  local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
  if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return lootObjective(unit) end
  local mine = Q.Get("qQuestMarksMine")
  local other = false
  for _, line in ipairs(data.lines) do
    if TooltipUtil and TooltipUtil.SurfaceArgs and line.leftText == nil then pcall(TooltipUtil.SurfaceArgs, line) end
    local text = Q.Plain(line.leftText)
    if T.QuestTitle and line.type == T.QuestTitle then other = false
    elseif T.QuestPlayer and line.type == T.QuestPlayer then other = not GL.IsMe(text) end
    if line.type == T.QuestObjective and not (mine and other) and type(text) == "string" then
      local have, need = text:match("(%d+)%s*/%s*(%d+)")
      have, need = tonumber(have), tonumber(need)
      if have and need and have < need then
        local kill = kinds[norm(text)]
        if kill == nil then
          local low = text:lower()
          kill = (low:find("slain", 1, true) or low:find("killed", 1, true)) and true or false
        end
        return kill, have .. "/" .. need
      end
    end
  end
  return lootObjective(unit)
end

local function markFor(plate)
  local m = GL.Own(plate).questMark
  if m then return m end
  m = CreateFrame("Frame", nil, plate); m:SetSize(20, 20); m:SetFrameLevel((plate:GetFrameLevel() or 1) + 30)
  m.icon = m:CreateTexture(nil, "OVERLAY"); m.icon:SetAllPoints()
  m.text = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); m.text:SetPoint("LEFT", m, "RIGHT", 2, 0)
  local font = m.text:GetFont(); if font then m.text:SetFont(font, 10, "OUTLINE") end
  m:Hide()
  GL.Own(plate).questMark = m
  return m
end
local function setIcon(tex, kill)
  local atlas = kill and KILL_ATLAS or LOOT_ATLAS
  if tex.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then tex:SetAtlas(atlas)
  else tex:SetTexture(kill and KILL_TEX or LOOT_TEX) end
end
function QM.Update(unit)
  local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
  if not plate then return end
  local kill, progress
  if on() and not (IsInInstance and IsInInstance()) then kill, progress = QM.Objective(unit) end
  if kill == nil then if GL.Own(plate).questMark then GL.Own(plate).questMark:Hide() end return end
  local m = markFor(plate)
  m:ClearAllPoints()
  local bar = plate.UnitFrame and (plate.UnitFrame.healthBar or plate.UnitFrame.HealthBar)
  if not (bar and pcall(m.SetPoint, m, "LEFT", bar, "RIGHT", 4, 0)) then m:SetPoint("CENTER", plate, "CENTER", 70, 0) end
  setIcon(m.icon, kill); m.text:SetText(progress); m:Show()
  m.kill, m.progress = kill, progress
end
function QM.UpdateAll()
  if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
  if on() then QM.ReadLog() end
  for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
    local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    if unit then QM.Update(unit) elseif GL.Own(plate).questMark then GL.Own(plate).questMark:Hide() end
  end
end
GL:On("NAME_PLATE_UNIT_ADDED", function(unit) if on() and not GL.Inside() then QM.Update(unit) end end)
GL:On("NAME_PLATE_UNIT_REMOVED", function(unit)
  local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
  if plate and GL.Own(plate).questMark then GL.Own(plate).questMark:Hide() end
end)
local pending
local function soon()
  if not on() or pending or GL.Inside() then return end -- (no marks in a dungeon: read again on the way out)
  pending = true
  C_Timer.After(0.3, function() pending = false; QM.UpdateAll() end)
end
GL:On("QUEST_LOG_UPDATE", soon)
GL:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(2, soon) end)
Q.OnChange("qQuestMarks", QM.UpdateAll)
Q.OnChange("qQuestMarksMine", QM.UpdateAll)
GL:On("READY", function() if on() then C_Timer.After(2, QM.UpdateAll) end end)
