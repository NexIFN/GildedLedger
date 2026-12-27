-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Class training: which spells and ranks your class trainer has for you now and at the next levels, the weapon skills
-- you can still learn and who teaches them, and (warlocks) the demon grimoires you lack and who sells them.
-- Data from OneForAll (GPL-3): Data\TrainerSpells.lua (the Forever client's SkillLineAbility / SpellLevels),
-- Data\WeaponTrainers.lua, Data\WarlockGrimoires.lua (QuestieDB Forever and the client).
local _, GL = ...
local TN = {}
GL.Training = TN

local function known(id, pet)
  if not id then return false end
  if IsSpellKnown then
    local ok, v = pcall(IsSpellKnown, id, pet)
    if ok and v then return true end
  end
  if not pet and IsPlayerSpell then local ok, v = pcall(IsPlayerSpell, id); if ok and v then return true end end
  return false
end
TN.Known = known

local function raceOK(mask)
  if not mask or mask == 0 then return true end
  local rid = UnitRace and select(3, UnitRace("player"))
  if not rid then return true end
  return math.floor(mask / 2 ^ (rid - 1)) % 2 == 1
end

-- { level, id, name, rank, icon, quest, talent, known, now, rankOf } for your class, in level order
function TN.Spells()
  local classID = UnitClass and select(3, UnitClass("player"))
  local list = classID and GL.TRAINER_SPELLS and GL.TRAINER_SPELLS[classID] or {}
  local level = UnitLevel and UnitLevel("player") or 1
  -- the highest rank you know of each spell (a higher rank makes the lower ones moot)
  local top = {}
  for _, s in ipairs(list) do if known(s[2]) then top[s[3]] = math.max(top[s[3]] or 0, s[4] or 0) end end
  local out = {}
  for _, s in ipairs(list) do
    if raceOK(s[5]) then
      local name, rank = s[3], s[4] or 0
      local have = known(s[2]) or (top[name] and rank > 0 and top[name] >= rank)
      -- talent spells: later ranks only once you have the talent
      local talentOK = not s[6] or top[name] ~= nil
      if talentOK then
        out[#out + 1] = { level = s[1], id = s[2], name = name, rank = rank, icon = s[7], quest = s[8], talent = s[6],
          known = have, now = not have and s[1] <= level }
      end
    end
  end
  return out
end
function TN.Ready()
  local n = 0
  for _, s in ipairs(TN.Spells()) do if s.now and not s.quest then n = n + 1 end end
  return n
end

local function side() return UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A" end
local function point(t) return { map = t.map, x = t.x / 100, y = t.y / 100, zone = t.city } end

-- weapon skills your class can learn and you don't have: { sub, name, icon, spell, trainers = { {name, city, point} } }
function TN.Weapons()
  local class = GL.Gear.PlayerClass()
  local can = GL.Gear.Weapons(class)
  local out = {}
  for sub, spell in pairs(GL.WEAPON_SKILL_SPELL or {}) do
    if can[sub] and not known(spell) then
      local who = {}
      for _, t in ipairs(GL.WEAPON_TRAINERS or {}) do
        if t.side == side() then
          for _, s in ipairs(t.skills) do if s == sub then who[#who + 1] = { name = t.name, city = t.city, point = point(t) } end end
        end
      end
      if #who > 0 then
        out[#out + 1] = { sub = sub, name = GL.WEAPON_SKILL_NAME[sub] or ("Weapon " .. sub), spell = spell,
          icon = "Interface\\Icons\\" .. (GL.WEAPON_SKILL_ICON[sub] or "INV_Misc_QuestionMark"), trainers = who,
          cost = sub == 6 and 10000 or 1000, level = sub == 6 and 20 or 1 }
      end
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- the weapon skills you have, lowest first: { { name, rank, max } }
local LINES = { 43, 44, 45, 46, 54, 55, 95, 136, 160, 162, 172, 173, 176, 226, 228, 229, 473 }
function TN.Skills()
  local out = {}
  for _, id in ipairs(LINES) do
    local rank, max, name = GL.SkillLine(id)
    if rank and rank > 0 and name and (max or 0) > 1 then out[#out + 1] = { id = id, name = name, rank = rank, max = max } end
  end
  table.sort(out, function(a, b) local x, y = a.rank / a.max, b.rank / b.max; if x ~= y then return x < y end return a.name < b.name end)
  return out
end

-- warlock grimoires you lack: { item, spell, name, rank, demon, lvl, cost, sellers = { {name, city, point} }, now }
function TN.Grimoires()
  local _, class = UnitClass("player")
  if class ~= "WARLOCK" then return {} end
  local level = UnitLevel and UnitLevel("player") or 1
  local out = {}
  for _, g in ipairs(GL.WARLOCK_GRIMOIRES or {}) do
    if not known(g.spell, true) and not (GL.Owned and GL.Owned(g.item) > 0) then
      local sellers = {}
      for _, i in ipairs(g.v) do
        local t = GL.DEMON_TRAINERS[i]
        if t and t.side == side() then sellers[#sellers + 1] = { name = t.name, city = t.city, point = point(t) } end
      end
      out[#out + 1] = { item = g.item, spell = g.spell, name = g.name, rank = g.rank, demon = g.demon, lvl = g.lvl, cost = g.cost,
        sellers = sellers, now = g.lvl <= level }
    end
  end
  return out
end

-- arrow to the nearest of some { name, point }
function TN.GoNearest(list, label)
  local pts = {}
  for _, w in ipairs(list or {}) do local p = w.point; p.label = w.name; pts[#pts + 1] = p end
  local p = GL.Nav.Nearest(pts)
  if not p then GL:Print("I don't know where that is."); return end
  GL.Collect.GoTo(p.label or label, { p }, label)
end

-- on Home's Up next
GL:On("READY", function()
  table.insert(GL.Agenda.sources, function()
    local n = TN.Ready()
    if n <= 0 then return nil end
    return { icon = "Interface\\Icons\\INV_Misc_Book_07", text = ("%d spell%s to train"):format(n, n == 1 and "" or "s"),
      sub = "New spells and ranks at your class trainer.", go = function() GL.UI:Show("training") end, prio = 85 }
  end)
  table.insert(GL.Agenda.sources, function()
    local n = 0
    for _, g in ipairs(TN.Grimoires()) do if g.now and #g.sellers > 0 then n = n + 1 end end
    if n <= 0 then return nil end
    return { icon = "Interface\\Icons\\INV_Misc_Book_06", text = ("%d demon grimoire%s to buy"):format(n, n == 1 and "" or "s"),
      sub = "Your demons' new spells.", go = function() GL.UI:Show("training") end, prio = 55 }
  end)
end)

-- ------------------------------------------------------------------ class quests (Data\ClassQuests.lua)
-- each milestone of your class (Defensive Stance, Tame Beast, the totems, the warlock pets ...): done, or the next
-- quest to do with its giver. A milestone is done when one of its last quests for your race is done.
local function bitOn(mask, n)
  if not mask or mask == 0 or not n then return true end
  return math.floor(mask / 2 ^ (n - 1)) % 2 == 1
end
local function parse(s)
  local f = {}
  for v in (tostring(s) .. "|"):gmatch("([^|]*)|") do f[#f + 1] = v end
  local q = { name = f[1], req = tonumber(f[2]) or 1, race = tonumber(f[3]) or 0, giver = f[6] ~= "" and f[6] or nil,
    point = tonumber(f[7]) and { map = tonumber(f[7]), x = (tonumber(f[8]) or 0) / 100, y = (tonumber(f[9]) or 0) / 100 } or nil }
  q.oneOf, q.allOf = {}, {}
  for id in (f[4] or ""):gmatch("%d+") do q.oneOf[#q.oneOf + 1] = tonumber(id) end
  for id in (f[5] or ""):gmatch("%d+") do q.allOf[#q.allOf + 1] = tonumber(id) end
  return q
end
function TN.ClassQuests()
  local CQ = GL.CLASS_QUESTS
  local _, class = UnitClass("player")
  local race = UnitRace and select(3, UnitRace("player"))
  local level = UnitLevel and UnitLevel("player") or 1
  local done = GL.World and GL.World.Done or function() return false end
  local out = {}
  for _, m in ipairs(CQ and CQ.milestones[class] or {}) do
    local ids, q, isPre = {}, {}, {}
    for id in m[4]:gmatch("%d+") do
      id = tonumber(id)
      local p = CQ.quests[id] and parse(CQ.quests[id])
      if p and bitOn(p.race, race) then ids[#ids + 1] = id; q[id] = p end
    end
    for _, id in ipairs(ids) do
      for _, pre in ipairs(q[id].oneOf) do isPre[pre] = true end
      for _, pre in ipairs(q[id].allOf) do isPre[pre] = true end
    end
    local finished = false
    for _, id in ipairs(ids) do if not isPre[id] and done(id) then finished = true end end
    local nextQ
    if not finished then
      -- a quest you can take now: its quests before are done; one that continues something you did comes first
      local best, bestScore
      for _, id in ipairs(ids) do
        local p = q[id]
        if not done(id) then
          local ok, cont = true, false
          for _, pre in ipairs(p.allOf) do if not done(pre) then ok = false end end
          if #p.oneOf > 0 then
            local any = false
            for _, pre in ipairs(p.oneOf) do if done(pre) then any = true end end
            ok, cont = ok and any, any
          end
          if ok then
            local score = (cont and 0 or 10) + (p.giver and 0 or 5)
            if not best or score < bestScore then best, bestScore = id, score end
          end
        end
      end
      if best then nextQ = { id = best, name = q[best].name, giver = q[best].giver, point = q[best].point, req = q[best].req } end
    end
    out[#out + 1] = { name = m[1], level = m[2], icon = "Interface\\Icons\\" .. m[3], done = finished, next = nextQ, now = m[2] <= level }
  end
  return out
end
GL:On("READY", function()
  table.insert(GL.Agenda.sources, function()
    for _, m in ipairs(TN.ClassQuests()) do
      if m.now and not m.done and m.next then
        return { icon = m.icon, text = "Class quest: " .. m.name, sub = "Next: " .. m.next.name .. (m.next.giver and (", from " .. m.next.giver) or ""),
          go = function() GL.UI:Show("training") end, prio = 70 }
      end
    end
  end)
end)
