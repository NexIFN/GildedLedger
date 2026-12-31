-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Tools > Macros (2.100.0): macros for everyone and for each class (Data\Macros.lua), what each does, the text to copy or
-- change, and one button that makes it and puts it on your mouse for the action bar.
local _, GL = ...
local MC = {}
GL.Macros = MC
local function plain(v) if issecretvalue and issecretvalue(v) then return nil end return v end
GL.defaults.macroOwn = true -- for this character only (30 of those; the others are shared by all, 120)
MC.MAX, MC.NAME = 255, 16
MC.ORDER = { "ALL", "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
MC.CLASSID = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
MC.LABEL = { ALL = "Everyone", WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest", SHAMAN = "Shaman",
  MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }

function MC.Class() return UnitClass and select(2, UnitClass("player")) or nil end

-- the spells a macro casts, in order, each once ("[mod:shift] Cleave; Heroic Strike" -> both)
function MC.Spells(body)
  local out, seen = {}, {}
  for line in (body .. "\n"):gmatch("(.-)\n") do
    local rest = line:match("^/cast%s+(.+)$")
    if rest then
      for part in (rest .. ";"):gmatch("(.-);") do
        local name = part:gsub("%b[]", ""):gsub("^%s*!?", ""):gsub("%s+$", "")
        if name ~= "" and not seen[name] then seen[name] = true; out[#out + 1] = name end
      end
    end
  end
  return out
end

-- lowest level and icon of each trainer spell of a class, and which spells you have (read once each time the page opens)
local info = {}
function MC.Info(class)
  if info[class] then return info[class] end
  local t = {}
  for _, s in ipairs(GL.TRAINER_SPELLS and GL.TRAINER_SPELLS[MC.CLASSID[class] or 0] or {}) do
    local e = t[s[3]]
    if not e or s[1] < e.level then t[s[3]] = { level = s[1], icon = s[7], id = s[2] } end
  end
  info[class] = t
  return t
end
local have
function MC.Forget() have = nil end
function MC.Known()
  if have then return have end
  have = {}
  local B = C_SpellBook
  if not (B and B.GetNumSpellBookSkillLines and B.GetSpellBookItemName) then return have end
  local FUTURE = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell or 2
  local BANK = Enum and Enum.SpellBookSpellBank or { Player = 0, Pet = 1 }
  local function read(i, bank)
    local ok, name = pcall(B.GetSpellBookItemName, i, bank)
    name = ok and plain(name) or nil
    if type(name) ~= "string" then return end
    if B.GetSpellBookItemType then
      local okT, kind = pcall(B.GetSpellBookItemType, i, bank)
      if okT and kind == FUTURE then return end
    end
    have[name] = true
  end
  for l = 1, B.GetNumSpellBookSkillLines() or 0 do
    local ok, line = pcall(B.GetSpellBookSkillLineInfo, l)
    if ok and line then for i = (line.itemIndexOffset or 0) + 1, (line.itemIndexOffset or 0) + (line.numSpellBookItems or 0) do read(i, BANK.Player) end end
  end
  if B.HasPetSpells then
    local ok, n = pcall(B.HasPetSpells)
    if ok and type(n) == "number" then for i = 1, n do read(i, BANK.Pet) end end
  end
  return have
end
GL:On("SPELLS_CHANGED", MC.Forget)

-- what's still missing of a macro's spells for you: nil when it isn't your class's or nothing can be read
local ALWAYS = { ["Shoot"] = true, ["Auto Shot"] = true, ["Spell Lock"] = true, ["Seduction"] = true, ["Battle Stance"] = true } -- (from a weapon or a demon that may not be out)
function MC.Missing(class, body)
  if class ~= MC.Class() then return nil end
  local known = MC.Known()
  if not next(known) then return nil end
  local out = {}
  for _, s in ipairs(MC.Spells(body)) do if not known[s] and not ALWAYS[s] then out[#out + 1] = s end end
  return out
end
-- the levels the spells come at, for the line under the title
function MC.Needs(class, body)
  local t, out = MC.Info(class), {}
  for _, s in ipairs(MC.Spells(body)) do
    local e = t[s]
    out[#out + 1] = e and ("%s (%d)"):format(s, e.level) or ALWAYS[s] and s or class ~= "ALL" and (s .. " (talent)") or s
  end
  return table.concat(out, ", ")
end
function MC.Icon(class, m)
  if m[5] then return "Interface\\Icons\\" .. m[5] end
  local shown = m[4]:match("^#showtooltip%s+([^\n%[]+)")
  local t = MC.Info(class)
  local list = MC.Spells(m[4])
  if shown then table.insert(list, 1, (shown:gsub("%s+$", ""))) end
  for i = 1, #list do
    local s = list[i]
    if t[s] and t[s].icon and t[s].icon ~= 0 then return t[s].icon end
    local ok, tex = pcall(C_Spell and C_Spell.GetSpellTexture or function() end, s)
    if ok and tex then return tex end
  end
  return MC.ITEMICON[m[1]] or "Interface\\Icons\\INV_Misc_QuestionMark"
end
MC.ITEMICON = { ["GL Trinkets"] = "Interface\\Icons\\INV_Jewelry_Talisman_07", ["GL Health"] = "Interface\\Icons\\INV_Potion_54", ["GL Mana"] = "Interface\\Icons\\INV_Potion_76",
  ["GL Bandage"] = "Interface\\Icons\\INV_Misc_Bandage_12", ["GL Auto Shot"] = "Interface\\Icons\\INV_Weapon_Bow_07", ["GL Wand"] = "Interface\\Icons\\INV_Wand_01",
  ["GL Spell Lock"] = "Interface\\Icons\\Spell_Shadow_MindRot", ["GL Seduce"] = "Interface\\Icons\\Spell_Shadow_MindSteal" }

local function same(a, b) return (a or ""):gsub("%s+$", "") == (b or ""):gsub("%s+$", "") end
-- every macro you have: name -> list of { index, text }
function MC.Mine()
  local out = {}
  if not (GetNumMacros and GetMacroInfo) then return out end
  local general, own = GetNumMacros()
  local base = Constants and Constants.MacroConsts and Constants.MacroConsts.MAX_ACCOUNT_MACROS or 120
  for i = 1, (general or 0) + (own or 0) do
    local index = i <= general and i or base + i - general
    local name, _, body = GetMacroInfo(index)
    if name then out[name] = out[name] or {}; table.insert(out[name], { index = index, body = body or "" }) end
  end
  return out
end
function MC.Find(name, body, mine)
  mine = mine or MC.Mine()
  for i = 1, 9 do
    for _, m in ipairs(mine[i == 1 and name or MC.Numbered(name, i)] or {}) do if same(m.body, body) then return m.index end end
  end
end
function MC.Numbered(name, i) return name:sub(1, MC.NAME - 2) .. " " .. i end

-- makes the macro (or finds the one you already have) and puts it on the mouse. Returns true, and what to say.
function MC.Make(m, body)
  if InCombatLockdown and InCombatLockdown() then return false, "The game doesn't allow making macros in a fight. Try again after it." end
  if not (CreateMacro and GetNumMacros) then return false, "This game version doesn't let addons make macros. Use Copy instead." end
  body = body or m[4]
  if #body > MC.MAX then return false, ("Too long: %d of %d letters."):format(#body, MC.MAX) end
  local mine = MC.Mine()
  local function hold(index) if PickupMacro then pcall(PickupMacro, index) end end
  local there = MC.Find(m[1], body, mine)
  if there then hold(there) return true, "You have this one already. It's on your mouse: click an action bar slot." end
  -- a macro of yours with this name but another text is never touched
  local name = m[1]
  for i = 2, 9 do if not mine[name] then break end name = MC.Numbered(m[1], i) end
  if mine[name] then return false, "You have nine macros with this name. Delete one in /macro first." end
  local limits = Constants and Constants.MacroConsts or {}
  local general, own = GetNumMacros()
  local char = GL.settings.macroOwn and true or false
  local full = function(c) if c then return (own or 0) >= (limits.MAX_CHARACTER_MACROS or 30) end return (general or 0) >= (limits.MAX_ACCOUNT_MACROS or 120) end
  local moved
  if full(char) then
    if full(not char) then return false, "Your macro list is full. Delete one in /macro first." end
    char, moved = not char, true
  end
  local ok, index = pcall(CreateMacro, name, m[5] or 134400, body, char)
  if not ok or not index then return false, "The game refused to make it. Use Copy, then paste it in /macro." end
  if type(index) ~= "number" or index < 1 then index = MC.Find(m[1], body) end
  if index then hold(index) end
  return true, ("Made \"%s\"%s. It's on your mouse: click an action bar slot."):format(name,
    moved and (char and ", for this character (the shared list is full)" or ", for all characters (this character's list is full)") or "")
end
