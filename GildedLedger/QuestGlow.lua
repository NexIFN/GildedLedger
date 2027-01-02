-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Quest glow: a small animated marker (QuestFX.lua) over quest things in the world, with your progress.
--   * Quest objects in front of you (a crate, a plant, a pile to pick up): through the game's soft targeting for
--     interaction (NodeGlow.lua).
--   * Corpses that still hold a quest item you need.
--   * Quest mobs you still need to kill or loot: on their nameplates (enemy nameplates must be on).
-- What counts: the game's quest objectives (its unit tooltip data, as for quest marks) and, with Questie, which
-- objects and mobs give the items. Inside instances the game hides that data, so no glow there.
local _, GL = ...
local QG = { want = {}, objects = {}, ids = {} }
GL.QuestGlow = QG
GL.defaults.questGlow = false      -- objects and corpses in front of you
GL.defaults.questGlowMobs = true   -- quest mobs' nameplates too (while quest glow is on)
GL.defaults.questGlowStyle = "arrow"
GL.defaults.questGlowColor = "gold"   -- QuestFX.lua: COLORS
GL.defaults.questGlowSize = 1
GL.defaults.questGlowLabel = true     -- its name and your progress
GL.defaults.questGlowSound = false

local function plain(v) if GL.QoL and GL.QoL.Plain then return GL.QoL.Plain(v) end return v end -- never fall back to a hidden value
local function norm(t) return (t:lower():gsub("[%d%p%s]", "")) end
local function on() return GL.settings and GL.settings.questGlow end

-- ---------------------------------------------------------------- what your quests still need
-- QG.want: objective names not done ("Candle") -> { quest title, progress "2/8" }
-- QG.objects: object names that give what you still need -> the same
function QG.Build()
  wipe(QG.want); wipe(QG.objects); wipe(QG.ids)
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
                if e then QG.objects[norm(oname)] = e; QG.ids[oid] = e end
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
                  if type(oname) == "string" and e then QG.objects[norm(oname)] = e; QG.ids[oid] = e end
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
-- (2.108.0) The game itself knows more than names do: a quest object can be called anything (a "Pile of Leaves" that holds
-- a satchel). It's a quest's when the cursor the game would show over it is the quest one, or when the quest log says so.
-- (The cursor idea is from MelloUI's Loot Sparkles, MIT; see CREDITS.txt.)
local probe, cursors
local function cursorNames()
  if cursors then return cursors end
  cursors = {}
  for _, n in ipairs({ "Quest", "QuestRepeatable", "QuestTurnIn", "QuestInteract" }) do
    for _, pre in ipairs({ "", "Unable" }) do
      local ok, id = pcall(GetFileIDFromPath or error, "Interface\\Cursor\\" .. pre .. n)
      if ok and id then cursors[id] = (pre .. n):lower() end
    end
  end
  return cursors
end
-- the name of the cursor the game would show over it, as far as it can be read: "quest", "unablequest", "file 123", nil
function QG.Cursor(unit)
  if not SetUnitCursorTexture then return nil end
  if not probe then probe = UIParent:CreateTexture(nil, "BACKGROUND"); probe:Hide() end
  local ok, has = pcall(SetUnitCursorTexture, probe, unit, nil, true)
  if not ok or not plain(has) then return nil end
  local okA, atlas = pcall(function() return (probe:GetAtlas()) end)
  atlas = okA and plain(atlas)
  if type(atlas) == "string" and atlas ~= "" then return atlas:lower() end
  local okT, file = pcall(function() return (probe:GetTexture()) end)
  file = okT and plain(file)
  if type(file) == "string" then return file:lower() end
  return type(file) == "number" and (cursorNames()[file] or "file " .. file) or nil
end
-- does the game say it's for one of your quests? yes/no, and how it said so
function QG.GameSays(unit)
  local c = QG.Cursor(unit)
  if c and c:find("quest", 1, true) then return true, "cursor" end
  local ok, yes = pcall(C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest or error, unit)
  if ok and plain(yes) == true then return true, "quest log" end
  return false
end
-- objects that gave you a quest item before: known by id from then on, on every character
function QG.Learned() GL.db.questObjects = GL.db.questObjects or {}; return GL.db.questObjects end
function QG.Learn()
  if not (GetNumLootItems and GetLootSlotInfo and GetLootSourceInfo) then return end
  for slot = 1, GetNumLootItems() or 0 do
    local _, item, _, _, _, _, isQuest = GetLootSlotInfo(slot)
    item, isQuest = plain(item), plain(isQuest)
    if isQuest and type(item) == "string" and item ~= "" then
      local guid = plain((GetLootSourceInfo(slot)))
      local id = type(guid) == "string" and tonumber(guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
      if id then QG.Learned()[id] = item end
    end
  end
end
GL.Register("LOOT_READY", "LOOT_OPENED")
GL:On("LOOT_READY", function() QG.Learn() end)
GL:On("LOOT_OPENED", function() QG.Learn() end)
-- a quest object by its id: what Questie lists, and what you've looted before (only while you still need it)
local function byId(unit)
  local ok, g = pcall(UnitGUID, unit)
  g = ok and plain(g)
  local id = type(g) == "string" and tonumber(g:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
  if not id then return nil end
  local item = QG.Learned()[id]
  return QG.ids[id] or item and QG.want[norm(item)] or nil
end

-- a quest thing: { kind = "quest", name, progress, quest } or nil
function QG.Classify(unit, known, knownKind)
  if not on() or (IsInInstance and IsInInstance()) then return nil end
  local okN, name = pcall(UnitName, unit)
  name = okN and plain(name) or nil
  if (type(name) ~= "string" or name == "") and known then name = known end -- (hidden by the game; its id said)
  local kind = guidKind(unit) or knownKind
  if not kind and UnitIsGameObject then local ok, yes = pcall(UnitIsGameObject, unit); if ok and plain(yes) == true then kind = "GameObject" end end
  if type(name) ~= "string" or name == "" then
    if kind ~= "GameObject" then return nil end
    name = "Quest object" -- (the game can hide what it's called, and still say it's for a quest)
  end
  local QM = GL.QuestMarks
  if kind == "GameObject" then
    local e = QG.objects[norm(name)] or byId(unit)
    if e then return { kind = "quest", name = name, progress = e.progress, quest = e.quest } end
    -- the game's own tooltip says it's for a quest
    if QM and QM.Objective then
      local ok, kill, progress = pcall(QM.Objective, unit)
      if ok and kill ~= nil then return { kind = "quest", name = name, progress = progress } end
    end
    if QG.GameSays(unit) then return { kind = "quest", name = name } end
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
local function mobsOn() return on() and GL.settings.questGlowMobs ~= false end
local function plateOf(unit)
  local NP = rawget(_G, "C_NamePlate")
  return NP and NP.GetNamePlateForUnit and NP.GetNamePlateForUnit(unit)
end
-- the glow on a mob's nameplate, made again when the look or size changes
local function fxFor(plate)
  local FX, own = GL.QuestFX, GL.Own(plate)
  local style, scale = FX.Known(GL.settings.questGlowStyle), (GL.settings.questGlowSize or 1) * 0.72
  local f = own.questGlow
  if not f or f.style ~= style or f.scale ~= scale then
    if f then f:Stop() end
    f = FX.Build(plate, style, scale)
    f:SetFrameLevel((plate.GetFrameLevel and plate:GetFrameLevel() or 1) + 2)
    f:SetPoint("CENTER", plate, "CENTER", 0, f.look.center and 0 or 22) -- (over the name and health bar)
    own.questGlow = f
  end
  return f
end
local function hideOn(plate)
  local f = plate and GL.Own(plate).questGlow
  if f then f:Stop() end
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
  local f = fxFor(plate)
  f:Tint(GL.QuestFX.Color(GL.settings.questGlowColor))
  f:SetLabel("", GL.settings.questGlowLabel ~= false and (info.progress or info.kill == false and "Loot it") or "") -- (its name is on the nameplate)
  f:Play()
  f.info = info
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
-- the look, size or anything else about it changed
function QG.Changed()
  if on() then QG.UpdateAllMobs() end
  if GL.NodeGlow then GL.NodeGlow.Update() end
end
function QG.Toggle(v, quiet)
  if v == nil then v = not GL.settings.questGlow end
  GL.settings.questGlow = v and true or false
  QG.Refresh()
  if not quiet then GL:Print(v and "Quest glow on: things to pick up, corpses with your quest item and quest mobs are marked. /gl glow picks the look." or "Quest glow off; your game settings are back as they were.") end
  GL:Fire("QUEST_GLOW")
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
    GL.QoL.OnChange("questGlow", function() QG.Refresh(); GL:Fire("QUEST_GLOW") end)
    GL.QoL.OnChange("questGlowMobs", function() QG.UpdateAllMobs() end)
  end
end)
