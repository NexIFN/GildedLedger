-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Quest glow: the node glow's looks on quest things in the world, with the progress on its banner.
--   * Quest objects in front of you (a crate, a plant, a pile to pick up): through the game's soft targeting for
--     interaction, the same way the node glow works (NodeGlow.lua).
--   * Corpses that still hold a quest item you need.
--   * Quest mobs you still need to kill or loot: on their nameplates (enemy nameplates must be on).
-- What counts: the game's quest objectives (its unit tooltip data, as for quest marks) and, with Questie, which
-- objects and mobs give the items. Inside instances the game hides that data, so no glow there.
local _, GL = ...
local QG = { want = {}, objects = {} }
GL.QuestGlow = QG
GL.defaults.questGlow = false      -- objects and corpses in front of you
GL.defaults.questGlowMobs = true   -- quest mobs' nameplates too (while quest glow is on)
QG.COLOR = { 1, 0.82, 0.3 }

local function plain(v) if GL.QoL and GL.QoL.Plain then return GL.QoL.Plain(v) end return v end -- never fall back to a hidden value
local function norm(t) return (t:lower():gsub("[%d%p%s]", "")) end
local function on() return GL.settings and GL.settings.questGlow end

-- ---------------------------------------------------------------- what your quests still need
-- QG.want: objective names not done ("Candle") -> { quest title, progress "2/8" }
-- QG.objects: object names that give what you still need -> the same
function QG.Build()
  wipe(QG.want); wipe(QG.objects)
  if GL.QuestMarks and GL.QuestMarks.ReadLog then pcall(GL.QuestMarks.ReadLog) end
  local L = C_QuestLog
  if not (L and L.GetNumQuestLogEntries and L.GetInfo and L.GetQuestObjectives) then return end
  local Src = GL.GearSources
  local questie = Src and Src.Available and Src:Available()
  for i = 1, L.GetNumQuestLogEntries() or 0 do
    local info = L.GetInfo(i)
    local qid = info and not info.isHeader and info.questID
    if qid and not (L.IsComplete and L.IsComplete(qid)) then
      local title = plain(info.title) or ""
      local open = {}
      for _, o in ipairs(L.GetQuestObjectives(qid) or {}) do
        local text = plain(o.text)
        if type(text) == "string" and not o.finished then
          local name = text:match("^(.-):%s*%d+%s*/%s*%d+") or text:gsub("%s*%d+%s*/%s*%d+%s*$", "")
          local e = { quest = title, progress = (o.numRequired or 0) > 0 and ((o.numFulfilled or 0) .. "/" .. o.numRequired) or nil,
                      text = text, type = o.type }
          if name ~= "" then QG.want[norm(name)] = e; open[#open + 1] = { name = name, e = e } end
        end
      end
      -- the objective an object or item belongs to: the one that names it, else the first one not done
      local function objectiveFor(name)
        if name then
          local n = norm(name)
          for _, o in ipairs(open) do if norm(o.name) == n or o.e.text:lower():find(name:lower(), 1, true) then return o.e end end
          return nil
        end
        return open[1] and open[1].e
      end
      if #open > 0 then
        -- an object with an item's name gives that item, often ("Food Crate")
        for _, o in ipairs(open) do if o.e.type ~= "monster" then QG.objects[norm(o.name)] = o.e end end
        if questie then
          local obj = Src.Get("Quest", qid, "objectives")
          if type(obj) == "table" then
            -- objects to use or open
            for _, it in ipairs(type(obj[2]) == "table" and obj[2] or {}) do
              local oid = type(it) == "table" and it[1] or it
              local oname = type(oid) == "number" and Src.Get("Object", oid, "name")
              if type(oname) == "string" then
                local e = objectiveFor(type(it) == "table" and type(it[2]) == "string" and it[2] or oname) or objectiveFor(nil)
                if e then QG.objects[norm(oname)] = e end
              end
            end
            -- items, and the objects they come from
            for _, it in ipairs(type(obj[3]) == "table" and obj[3] or {}) do
              local itemId = type(it) == "table" and it[1] or it
              local iname = type(itemId) == "number" and C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemId)
              local e = iname and objectiveFor(iname)
              if e or not iname then
                e = e or objectiveFor(nil)
                local objs = type(itemId) == "number" and Src.Get("Item", itemId, "objectDrops")
                for _, oid in ipairs(type(objs) == "table" and objs or {}) do
                  local oname = Src.Get("Object", oid, "name")
                  if type(oname) == "string" and e then QG.objects[norm(oname)] = e end
                end
              end
            end
          end
        end
      end
    end
  end
  QG.builtAt = GetTime()
end

-- ---------------------------------------------------------------- what's in front of you
local function guidKind(unit)
  local ok, g = pcall(UnitGUID, unit)
  g = ok and plain(g)
  return type(g) == "string" and g:match("^(%a+)") or nil
end
-- a quest thing: { kind = "quest", name, progress, quest } or nil
function QG.Classify(unit, known, knownKind)
  if not on() or (IsInInstance and IsInInstance()) then return nil end
  local okN, name = pcall(UnitName, unit)
  name = okN and plain(name) or nil
  if (type(name) ~= "string" or name == "") and known then name = known end -- (hidden by the game; its id said)
  if type(name) ~= "string" or name == "" then return nil end
  local kind = guidKind(unit) or knownKind
  local QM = GL.QuestMarks
  if kind == "GameObject" then
    local e = QG.objects[norm(name)]
    if e then return { kind = "quest", name = name, progress = e.progress, quest = e.quest } end
    -- the game's own tooltip says it's for a quest
    if QM and QM.Objective then
      local ok, kill, progress = pcall(QM.Objective, unit)
      if ok and kill ~= nil then return { kind = "quest", name = name, progress = progress } end
    end
    return nil
  end
  if kind == "Creature" or kind == "Vehicle" then
    local okD, dead = pcall(UnitIsDead, unit)
    dead = okD and plain(dead)
    if dead then
      -- a corpse with your quest item still in it
      if GL.settings.questGlowCorpses == false then return nil end
      if CanLootUnit then
        local okL, has = pcall(CanLootUnit, plain(UnitGUID(unit)))
        if okL and plain(has) == false then return nil end
      end
      if QM and QM.Objective then
        local ok, kill, progress = pcall(QM.Objective, unit)
        if ok and kill == false then return { kind = "quest", name = name, progress = progress, loot = true } end
      end
      return nil
    end
    -- alive: a mob your quests need
    if QM and QM.Objective then
      local ok, kill, progress = pcall(QM.Objective, unit)
      if ok and kill ~= nil then return { kind = "quest", name = name, progress = progress, kill = kill, mob = true } end
    end
  end
  return nil
end

-- ---------------------------------------------------------------- quest mobs: the glow on their nameplates
local NG
local function mobsOn() return on() and GL.settings.questGlowMobs ~= false end
local function plateOf(unit)
  local NP = rawget(_G, "C_NamePlate")
  return NP and NP.GetNamePlateForUnit and NP.GetNamePlateForUnit(unit)
end
local function fxFor(plate)
  NG = NG or GL.NodeGlow
  local style, scale = GL.settings.nodeGlowStyle or "pillar", (GL.settings.nodeGlowSize or 1) * 0.75
  style = NG.RENAMED[style] or style
  local m = GL.Own(plate).questGlow
  if not m then
    m = CreateFrame("Frame", nil, plate); m:SetSize(1, 1)
    m:SetFrameLevel((plate.GetFrameLevel and plate:GetFrameLevel() or 1) + 2)
    m.banner = NG.Banner(m)
    GL.Own(plate).questGlow = m
  end
  if not m.fx or m.fx.style ~= style or m.scale ~= scale then
    if m.fx then m.fx:Stop(); m.fx:Hide() end
    m.fx = NG.Build(m, style, NG.BASE * scale)
    m.fx.style = style; m.scale = scale
    m.fx:SetPoint("CENTER", m, "CENTER")
    m.banner:ClearAllPoints(); m.banner:SetPoint("TOP", m, "CENTER", 0, -NG.BASE * scale * 0.55)
  end
  return m
end
local function hideOn(plate)
  local m = plate and GL.Own(plate).questGlow
  if m then m:Hide(); if m.fx then m.fx:Stop() end end
end
QG.shown = {}
function QG.UpdateMob(unit)
  local plate = plateOf(unit)
  if not plate then return end
  local info
  if mobsOn() then
    local okE, enemy = pcall(UnitCanAttack, "player", unit)
    if okE and plain(enemy) then info = QG.Classify(unit) end
    if info and not info.mob then info = nil end
  end
  if not info then hideOn(plate); QG.shown[unit] = nil; return end
  local m = fxFor(plate)
  m:ClearAllPoints()
  -- the nameplate floats over the mob; the glow goes a little below it, on the mob
  m:SetPoint("CENTER", plate, "CENTER", 0, -NG.BASE * m.scale * 0.3)
  m.fx:Tint(QG.COLOR); m.fx:Show(); m.fx:Play()
  if m.fx.style == "pillar" then -- (the pillar has its own two-line banner over it)
    m.banner:Hide()
    m.fx:SetLabel(info.name, NG.SubText(info), QG.COLOR, GL.settings.nodeGlowLabel ~= false)
  elseif GL.settings.nodeGlowLabel ~= false then
    m.banner:Set(NG.LabelText(info), QG.COLOR, GL.settings.nodeGlowBanner ~= false); m.banner:Show()
  else m.banner:Hide() end
  m:Show()
  m.info = info
  QG.shown[unit] = info
end
function QG.UpdateAllMobs()
  local NP = rawget(_G, "C_NamePlate")
  wipe(QG.shown)
  for _, plate in ipairs(NP and NP.GetNamePlates and NP.GetNamePlates() or {}) do
    local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    if unit then QG.UpdateMob(unit) else hideOn(plate) end
  end
end

function QG.Refresh()
  if on() then QG.Build() end
  QG.UpdateAllMobs()
  if GL.NodeGlow then GL.NodeGlow.Apply() end
end
function QG.Toggle(v)
  if v == nil then v = not GL.settings.questGlow end
  GL.settings.questGlow = v and true or false
  QG.Refresh()
  GL:Print(v and "Quest glow on: quest objects in front of you, corpses with your quest items and quest mobs glow. Turn it off in the glow window or on Tools."
    or "Quest glow off.")
  GL:Fire("NODE_GLOW")
end

GL.Register("NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "UNIT_FLAGS")
GL:On("NAME_PLATE_UNIT_ADDED", function(unit) if mobsOn() and not GL.Inside() then QG.UpdateMob(unit) end end)
GL:On("NAME_PLATE_UNIT_REMOVED", function(unit) if on() then hideOn(plateOf(unit)); QG.shown[unit] = nil end end)
-- a mob that died loses its glow (its corpse may get one through soft targeting)
GL:On("UNIT_FLAGS", function(unit) if QG.shown[unit] then QG.UpdateMob(unit) end end)
local pending
local function soon()
  if not on() or pending or GL.Inside() then return end -- (nothing glows for quests in a dungeon: read again on the way out)
  pending = true
  C_Timer.After(0.4, function() pending = false; QG.Refresh() end)
end
GL:On("QUEST_LOG_UPDATE", soon)
GL:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(2, soon) end)
GL:On("UNIT_QUEST_LOG_CHANGED", soon)
GL:On("READY", function()
  if on() then C_Timer.After(2, QG.Refresh) end
  if GL.QoL.OnChange then
    GL.QoL.OnChange("questGlow", function() QG.Refresh(); GL:Fire("NODE_GLOW") end)
    GL.QoL.OnChange("questGlowMobs", function() QG.UpdateAllMobs() end)
  end
end)
-- the look, size or name settings changed in the chooser: the mobs' glows follow
GL:On("NODE_GLOW", function() if on() then QG.UpdateAllMobs() end end)
