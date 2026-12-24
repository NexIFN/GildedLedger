-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Hunter pets: families, their abilities and where to tame them (Data\HunterPets.lua, HunterPetTames.lua), which
-- ranks you have learned already (Data\HunterPetSpells.lua: the Beast Training spells) and the pet trainers
-- (Data\PetTrainers.lua).
local _, GL = ...
local PT = {}
GL.Pets = PT

local function point(t) return t and t.mapID and t.x and { map = t.mapID, x = t.x / 100, y = t.y / 100 } or nil end
PT.Point = point

local function lvNum(s) return tonumber(tostring(s or ""):match("%d+")) or 0 end
-- every beast of a family you can tame, lowest level first
function PT.Tames(family)
  local out, seen = {}, {}
  local function add(t, rare)
    if t and t.npcID and not seen[t.npcID] then
      seen[t.npcID] = true
      out[#out + 1] = { name = t.name, level = t.level, zone = t.zone, npc = t.npcID, point = point(t), rare = rare, why = t.why, speed = t.speed }
    end
  end
  for _, f in ipairs(GL.PET_FAMILIES or {}) do if f.name == family then for _, t in ipairs(f.tames or {}) do add(t) end end end
  for _, r in ipairs(GL.PET_RARES or {}) do if r.family == family then add(r, true) end end
  for _, t in ipairs(GL.PET_TAMES_EXTRA and GL.PET_TAMES_EXTRA[family] or {}) do add(t) end
  table.sort(out, function(a, b) if lvNum(a.level) ~= lvNum(b.level) then return lvNum(a.level) < lvNum(b.level) end return a.name < b.name end)
  return out
end
function PT.Family(name) for _, f in ipairs(GL.PET_FAMILIES or {}) do if f.name == name then return f end end end
function PT.Ability(name) for _, a in ipairs(GL.PET_ABILITIES or {}) do if a.name == name then return a end end end

-- the highest rank of each ability you (the hunter) have learned: Beast Training spells you know
local function known(spell)
  if IsPlayerSpell and IsPlayerSpell(spell) then return true end
  return IsSpellKnown and IsSpellKnown(spell) or false
end
function PT.Known()
  local out = {}
  for spell, a in pairs(GL.PET_TEACH_SPELLS or {}) do
    if known(spell) and (out[a[1]] or 0) < a[2] then out[a[1]] = a[2] end
  end
  return out
end
-- the beasts that teach a rank: the reference's, and the extra ones
function PT.Teachers(ability, rank)
  local out, seen = {}, {}
  local a = PT.Ability(ability)
  local r = a and a.ranks and a.ranks[rank]
  local function add(t)
    if t and not seen[t.npcID or t.name] then
      seen[t.npcID or t.name] = true
      out[#out + 1] = { name = t.name, level = t.level, zone = t.zone, family = t.family, npc = t.npcID, point = point(t) }
    end
  end
  for _, t in ipairs(r and r.learnFrom or {}) do add(t) end
  local ex = GL.PET_TEACHERS_EXTRA and GL.PET_TEACHERS_EXTRA[ability]
  for _, t in ipairs(ex and ex[rank] or {}) do add(t) end
  table.sort(out, function(x, y) return lvNum(x.level) < lvNum(y.level) end)
  return out
end
-- pet trainers on your side, nearest first when we know where you are
function PT.Trainers()
  local side = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A"
  local out = {}
  for _, t in ipairs(GL.PET_TRAINERS or {}) do
    if t.side:find(side, 1, true) then out[#out + 1] = { name = t.name, city = t.city, npc = t.npc, point = { map = t.map, x = t.x / 100, y = t.y / 100 } } end
  end
  return out
end
function PT.GoTrainer()
  local list = PT.Trainers()
  local pts = {}
  for _, t in ipairs(list) do t.point.label = t.name .. ", " .. t.city; pts[#pts + 1] = t.point end
  if #pts == 0 then GL:Print("No pet trainer known for your side."); return end
  GL.Collect.GoTo("the nearest pet trainer", pts, "Pet trainer")
end
-- abilities with a rank you could learn at your level and haven't yet: { name, rank, level }
function PT.Ready()
  local _, class = UnitClass("player")
  if class ~= "HUNTER" then return {} end
  local me = UnitLevel and UnitLevel("player") or 1
  local have = PT.Known()
  local out = {}
  for _, a in ipairs(GL.PET_ABILITIES or {}) do
    local nextRank = a.ranks and a.ranks[(have[a.name] or 0) + 1]
    if nextRank and (have[a.name] or 0) > 0 and nextRank.level <= me then
      out[#out + 1] = { name = a.name, rank = nextRank.rank, level = nextRank.level, trainer = a.source == "trainer" }
    end
  end
  return out
end
