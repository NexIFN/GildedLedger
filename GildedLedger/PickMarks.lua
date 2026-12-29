-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Pickpocket marks (rogues): a badge on the nameplate of every mob you've picked, with a countdown to when its
-- pockets refill (the game doesn't say: a set time, 10 minutes unless you change it). Optionally a coin on mobs
-- you can pick now, and a cross on kinds of mob that have no pockets (learned from the game's "no pockets" error).
-- Addons can only put things over a mob on its nameplate, so enemy nameplates must be on.
-- In the open world a mark stays with the mob (by its GUID) even when it leaves view. Inside instances the game
-- hides which mob is which (nameplate GUIDs are secret), so there the mark sits on the nameplate itself and lasts
-- while that nameplate stays up. Optionally, a raid icon on the mob you just picked: the game draws those over the
-- mob's head everywhere, dungeons included (your group sees them too).
local _, GL = ...
local PM = { picked = {}, plates = {} }
GL.PickMarks = PM
GL.defaults.pickMarks = true        -- badges on picked mobs (rogues only)
GL.defaults.pickRefill = 10         -- minutes until a picked mob counts as full again
GL.defaults.pickReady = false       -- a coin on mobs you can pick now, a cross on ones with no pockets
GL.defaults.pickRaidIcon = false    -- a raid icon on the mob you just picked
local PICK_POCKET = 921
-- a short log of what happened, to copy if marks don't show (Tools > Rogue > Log)
PM.log = {}
local function log(fmt, ...)
  local ok, line = pcall(string.format, fmt, ...)
  PM.log[#PM.log + 1] = ((date and date("%H:%M:%S")) or "") .. "  " .. (ok and line or fmt)
  if #PM.log > 60 then table.remove(PM.log, 1) end
end
PM.Log = log

local function isSecret(v)
  if issecretvalue and issecretvalue(v) then return true end
  if type(v) == "string" and not pcall(function() return v == "" end) then return true end
  return false
end
-- a yes/no from the game: true, false, or nil when it's hidden from addons
local function yes(fn, ...)
  if not fn then return nil end
  local ok, v = pcall(fn, ...)
  if not ok or v == nil or isSecret(v) then return nil end
  local ok2, b = pcall(function() return v and true or false end)
  return ok2 and b or nil
end
local function plain(v) if v == nil or isSecret(v) then return nil end return v end
local function call(fn, ...) if not fn then return nil end local ok, a = pcall(fn, ...); if ok then return plain(a) end end
local pickName
local function isPick(spellID)
  local id = plain(spellID)
  if id == nil then return false end
  if id == PICK_POCKET then return true end
  if not pickName then
    local n = C_Spell and C_Spell.GetSpellName and plain(C_Spell.GetSpellName(PICK_POCKET))
    if not n and GetSpellInfo then n = plain((GetSpellInfo(PICK_POCKET))) end
    pickName = n or "Pick Pocket"
  end
  local n = C_Spell and C_Spell.GetSpellName and plain(C_Spell.GetSpellName(id))
  if not n and GetSpellInfo then n = plain((GetSpellInfo(id))) end
  return n == pickName
end
PM.IsPick = isPick
local function rogue() return UnitClass and select(2, UnitClass("player")) == "ROGUE" end
local function on() return GL.settings and GL.settings.pickMarks ~= false and rogue() end
local function refill() return math.max(1, tonumber(GL.settings and GL.settings.pickRefill) or 10) * 60 end
local function guidOf(unit) local g = call(UnitGUID, unit); return type(g) == "string" and g or nil end
local function npcId(guid) local id = guid and guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)"); return tonumber(id) end
local function noPockets() GL.db.pickNoPockets = GL.db.pickNoPockets or {}; return GL.db.pickNoPockets end
local function plateOf(unit)
  local NP = rawget(_G, "C_NamePlate")
  local ok, p = pcall(NP and NP.GetNamePlateForUnit or error, unit)
  return ok and p or nil
end

-- ---------------------------------------------------------------- remembering picks
-- when: GetTime() of the pick. Open world: by GUID; inside instances (GUID secret): on the nameplate itself.
function PM.Remember(unit, when)
  when = when or GetTime()
  local g = guidOf(unit)
  if g then PM.picked[g] = when end
  local plate = plateOf(unit)
  if plate then PM.plates[plate] = { t = when, guid = g } end
  PM.UpdateUnit(unit)
  if GL.settings.pickRaidIcon and SetRaidTarget then
    -- the next free icon, round and round (1 star ... 8 skull)
    PM.icon = (PM.icon or 0) % 8 + 1
    pcall(SetRaidTarget, unit, PM.icon)
  end
end
-- when this unit was picked (or nil)
function PM.When(unit)
  local g = guidOf(unit)
  if g and PM.picked[g] then return PM.picked[g] end
  local plate = plateOf(unit)
  local e = plate and PM.plates[plate]
  if e and (not e.guid or e.guid == g) then return e.t end
end
-- the unit you meant: the cast's target name matched against your mouseover, target and soft target
local sent = { name = nil, t = 0 }
local function intended()
  local want = sent.name
  local first
  for _, u in ipairs({ "mouseover", "target", "softenemy" }) do
    -- "exists" can come back hidden: then a name or a nameplate is enough
    local exists = yes(UnitExists, u)
    if exists ~= false and (exists or call(UnitName, u) or plateOf(u)) then
      local n = call(UnitName, u)
      if want and n and n == want then return u end
      first = first or u
    end
  end
  return first
end

-- ---------------------------------------------------------------- the badge on a nameplate
local CHECK, CROSS = "Interface\\RaidFrame\\ReadyCheck-Ready", "Interface\\RaidFrame\\ReadyCheck-NotReady"
local COIN = "Interface\\Icons\\INV_Misc_Bag_11"
local function badge(plate)
  local b = GL.Own(plate).pickMark
  if b then return b end
  b = CreateFrame("Frame", nil, plate); b:SetSize(18, 18)
  b:SetFrameLevel(((plate.GetFrameLevel and plate:GetFrameLevel()) or 1) + 31)
  b.icon = b:CreateTexture(nil, "OVERLAY"); b.icon:SetAllPoints()
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.text:SetPoint("RIGHT", b, "LEFT", -2, 0)
  local font = b.text.GetFont and b.text:GetFont(); if font then b.text:SetFont(font, 10, "OUTLINE") end
  b:Hide()
  GL.Own(plate).pickMark = b
  return b
end
local function place(b, plate)
  b:ClearAllPoints()
  local uf = plate.UnitFrame
  local bar = type(uf) == "table" and (uf.healthBar or uf.HealthBar) or nil
  if type(bar) ~= "table" then bar = nil end
  if not (bar and pcall(b.SetPoint, b, "RIGHT", bar, "LEFT", -4, 0)) then b:SetPoint("CENTER", plate, "CENTER", -70, 0) end
end
local function fmt(s) s = math.max(0, math.floor(s)); return ("%d:%02d"):format(math.floor(s / 60), s % 60) end
-- what to show for a unit: "picked" (+ seconds left), "ready", "none", or nil
function PM.State(unit)
  -- hidden answers count as "don't know", not "no"
  if yes(UnitCanAttack, "player", unit) == false then return nil end
  if yes(UnitIsDead, unit) then return nil end
  local when = PM.When(unit)
  if when then
    local left = refill() - (GetTime() - when)
    if left > 0 then return "picked", left end
  end
  if not GL.settings.pickReady then return nil end
  local id = npcId(guidOf(unit))
  if id and noPockets()[id] then return "none" end
  local kind = call(UnitCreatureType, unit)
  if kind and kind ~= "Humanoid" then return nil end
  if yes(UnitAffectingCombat, unit) then return nil end
  return "ready"
end
function PM.UpdateUnit(unit)
  local plate = plateOf(unit)
  if not plate then return end
  local st, left
  if on() then st, left = PM.State(unit) end
  if not st then if GL.Own(plate).pickMark then GL.Own(plate).pickMark:Hide() end return end
  local b = badge(plate)
  place(b, plate)
  b.unit, b.state = unit, st
  if st == "picked" then
    b.icon:SetTexture(CHECK); b.icon:SetVertexColor(1, 1, 1)
    b.text:SetText(fmt(left)); b.text:SetTextColor(0.55, 0.95, 0.55)
  elseif st == "ready" then
    b.icon:SetTexture(COIN); b.icon:SetVertexColor(1, 0.9, 0.5); b.text:SetText("")
  else
    b.icon:SetTexture(CROSS); b.icon:SetVertexColor(1, 1, 1); b.text:SetText("")
  end
  b:Show()
end
function PM.LogText()
  local NP = rawget(_G, "C_NamePlate")
  local plates = NP and NP.GetNamePlates and NP.GetNamePlates() or {}
  local head = ("Pickpocket marks: %s. Rogue: %s. Nameplates showing now: %d. Marked mobs: %d by GUID, %d on nameplates. Refill: %d min.\n\n")
    :format(GL.settings.pickMarks ~= false and "on" or "off", rogue() and "yes" or "no", #plates,
      (function() local n = 0 for _ in pairs(PM.picked) do n = n + 1 end return n end)(),
      (function() local n = 0 for _ in pairs(PM.plates) do n = n + 1 end return n end)(), (GL.settings.pickRefill or 10))
  return head .. (#PM.log > 0 and table.concat(PM.log, "\n") or "Nothing yet - pick a pocket, then look again.")
end
function PM.UpdateAll()
  -- nothing picked and no coins wanted: nothing to draw (2.84.0)
  if not GL.settings.pickReady and not next(PM.picked) and not next(PM.plates) then
    if not PM.idle then PM.idle = true else return end
  else PM.idle = nil end
  local NP = rawget(_G, "C_NamePlate")
  for _, plate in ipairs(NP and NP.GetNamePlates and NP.GetNamePlates() or {}) do
    local unit = plate.namePlateUnitToken or (type(plate.UnitFrame) == "table" and plate.UnitFrame.unit)
    if unit then PM.UpdateUnit(unit) elseif GL.Own(plate).pickMark then GL.Own(plate).pickMark:Hide() end
  end
end
-- forget picks long refilled
function PM.Prune()
  local now = GetTime()
  for g, t in pairs(PM.picked) do if now - t > refill() + 300 then PM.picked[g] = nil end end
end

-- ---------------------------------------------------------------- events
GL.Register("UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UI_ERROR_MESSAGE", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
  "LOOT_OPENED", "LOOT_READY")
GL:On("UNIT_SPELLCAST_SENT", function(unit, target, _, spellID)
  if unit ~= "player" or not rogue() then return end
  if isPick(spellID) then
    sent.name, sent.t, sent.done = plain(target), GetTime(), false
    -- the unit now: the target may change before the pick lands
    sent.unit = intended()
    sent.plate = sent.unit and plateOf(sent.unit)
    log("Pick Pocket cast on %s (unit %s, nameplate %s)", tostring(sent.name or "?"), tostring(sent.unit or "none"), sent.plate and "yes" or "no")
  end
end)
local function picked(how)
  if sent.done or GetTime() - sent.t > 4 or not on() then return end
  sent.done = true
  local u = intended() or sent.unit
  if u then
    PM.Remember(u)
    local plate = plateOf(u)
    log("picked (%s): %s - mark %s", how, u, plate and "on its nameplate" or "waiting: no nameplate (enemy nameplates on? V)")
  elseif sent.plate then
    PM.plates[sent.plate] = { t = GetTime() }
    log("picked (%s): unit gone, mark on the nameplate it had", how)
  else
    log("picked (%s): couldn't tell which mob", how)
  end
end
GL:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
  if unit ~= "player" or not isPick(spellID) then return end
  picked("cast succeeded")
end)
-- the pick's loot window: also counts (in case the cast event doesn't come)
GL:On("LOOT_OPENED", function() if GetTime() - sent.t < 2 then picked("loot window") end end)
GL:On("LOOT_READY", function() if GetTime() - sent.t < 2 then picked("loot ready") end end)
-- "already picked": it was picked earlier (by you, or before you came) - count it from now
-- "no pockets": remember that kind of mob
local function errorName(message)
  for _, g in ipairs({ "ERR_ALREADY_PICKPOCKETED", "SPELL_FAILED_TARGET_NO_POCKETS" }) do
    if rawget(_G, g) and rawget(_G, g) == message then return g end
  end
  if type(message) == "string" then
    if message:find("already had its pockets picked", 1, true) then return "ERR_ALREADY_PICKPOCKETED" end
    if message:find("No pockets to pick", 1, true) then return "SPELL_FAILED_TARGET_NO_POCKETS" end
  end
end
GL:On("UI_ERROR_MESSAGE", function(_, message)
  if not on() or GetTime() - sent.t > 3 then return end
  local which = errorName(plain(message))
  if not which then return end
  sent.done = true
  log("game says: %s", which == "ERR_ALREADY_PICKPOCKETED" and "already picked" or "no pockets")
  local u = intended()
  if not u then return end
  if which == "ERR_ALREADY_PICKPOCKETED" then
    if not PM.When(u) then PM.Remember(u) end
  else
    local id = npcId(guidOf(u))
    if id then noPockets()[id] = true end
    PM.UpdateUnit(u)
  end
end)
GL:On("NAME_PLATE_UNIT_ADDED", function(unit) if on() then PM.UpdateUnit(unit) end end)
GL:On("NAME_PLATE_UNIT_REMOVED", function(unit)
  local plate = plateOf(unit)
  if not plate then return end
  if GL.Own(plate).pickMark then GL.Own(plate).pickMark:Hide() end
  -- the game will reuse this nameplate for another mob: a mark that's only on the plate (instances) goes with it
  local e = PM.plates[plate]
  if e then PM.plates[plate] = nil end
end)
-- the countdowns tick, and marks turn back into coins when the pockets refill
local ticker
GL:On("READY", function()
  if ticker then return end
  ticker = CreateFrame("Frame", nil, UIParent)
  local all = GL.Timed("(pickpocket marks)", PM.UpdateAll)
  local t, prune = 0, 0
  ticker:SetScript("OnUpdate", function(_, e)
    t = t + e
    if t < 0.5 or t < 2 and InCombatLockdown and InCombatLockdown() then return end -- (no pockets to pick in a fight)
    prune = prune + t; t = 0
    if not on() then return end
    local ok, err = pcall(all)
    if not ok and GL.LogError then GL.LogError("pick marks: " .. tostring(err)) end
    if prune > 60 then prune = 0; PM.Prune() end
  end)
end)

function PM.CycleRefill()
  local steps = { 5, 8, 10, 12, 15 }
  local cur, nxt = GL.settings.pickRefill or 10, steps[1]
  for i, v in ipairs(steps) do if v == cur then nxt = steps[i % #steps + 1] end end
  GL.settings.pickRefill = nxt
  PM.UpdateAll()
end
