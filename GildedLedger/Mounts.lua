-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Mounts: which ones you have (they're account-wide), what riding you have, what you can afford now with your home
-- city discount, and the arrow to the vendor or trainer. The list is Data/Mounts.lua.
local _, GL = ...
local MT = {}
GL.Mounts = MT

-- "Horn of the Brown Wolf" / "Reins of the Spectral Bear" / "Summon Felsteed" -> "brown wolf"
function MT.Norm(name)
  name = tostring(name or ""):lower()
  for _, pre in ipairs({ "reins of the ", "reins of ", "horn of the ", "whistle of the ", "summon ", "bridle of the ", "black war steed bridle" }) do
    if name:sub(1, #pre) == pre then name = name:sub(#pre + 1) end
  end
  return (name:gsub("'", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- the names of every mount this account has, normalized: { [norm] = true }, and how they were read
function MT.Owned()
  local now = GetTime and GetTime() or 0
  if MT.cache and now - MT.cacheAt < 5 then return MT.cache, MT.how end
  local out, how = {}, nil
  local J = C_MountJournal
  if J and J.GetMountIDs and J.GetMountInfoByID then
    local ok, ids = pcall(J.GetMountIDs)
    if ok and type(ids) == "table" then
      how = "journal"
      for _, id in ipairs(ids) do
        local ok2, name, _, _, _, _, _, _, _, _, _, collected = pcall(J.GetMountInfoByID, id)
        if ok2 and collected and type(name) == "string" then out[MT.Norm(name)] = true end
      end
    end
  end
  if not how and GetNumCompanions and GetCompanionInfo then
    local ok, n = pcall(GetNumCompanions, "MOUNT")
    if ok and type(n) == "number" then
      how = "companions"
      for i = 1, n do
        local ok2, _, name = pcall(GetCompanionInfo, "MOUNT", i)
        if ok2 and type(name) == "string" then out[MT.Norm(name)] = true end
      end
    end
  end
  MT.cache, MT.cacheAt, MT.how = out, now, how
  return out, how
end
function MT.Has(m)
  local owned = MT.Owned()
  -- exact names only: "Swift Brown Wolf" must not count as owned because you have a "Brown Wolf"
  if owned[MT.Norm(m.n)] == true then return true end
  for _, n in ipairs(m.aka or {}) do if owned[MT.Norm(n)] then return true end end
  return false
end
-- 2.50.0: what each mount looks like, from the game's own mount journal: its model, icon and the game's
-- description. Matched by name; { [norm] = { id, display, icon, spell, text, source } }, built once.
function MT.Looks()
  if MT.looks then return MT.looks end
  local out = {}
  local J = C_MountJournal
  if J and J.GetMountIDs and J.GetMountInfoByID then
    local ok, ids = pcall(J.GetMountIDs)
    if ok and type(ids) == "table" then
      for _, id in ipairs(ids) do
        local ok2, name, spell, icon = pcall(J.GetMountInfoByID, id)
        if ok2 and type(name) == "string" then
          local e = { id = id, spell = spell, icon = icon }
          if J.GetMountInfoExtraByID then
            local ok3, display, desc, source = pcall(J.GetMountInfoExtraByID, id)
            if ok3 then e.display, e.text, e.source = display, desc, source end
          end
          -- mounts with several looks give no single display: take the first of them
          if (not e.display or e.display == 0) and J.GetMountAllCreatureDisplayInfoByID then
            local ok4, all = pcall(J.GetMountAllCreatureDisplayInfoByID, id)
            local first = ok4 and type(all) == "table" and all[1]
            if type(first) == "table" then e.display = first.creatureDisplayID end
          end
          out[MT.Norm(name)] = e
        end
      end
    end
  end
  MT.looks = out
  return out
end
function MT.Look(m)
  if not m then return nil end
  local looks = MT.Looks()
  local l = looks[MT.Norm(m.n)]
  for _, n in ipairs(m.aka or {}) do l = l or looks[MT.Norm(n)] end
  return l
end
GL.Register("COMPANION_LEARNED", "NEW_MOUNT_ADDED")
GL:On("COMPANION_LEARNED", function() MT.cache = nil end)
GL:On("NEW_MOUNT_ADDED", function() MT.cache = nil; MT.looks = nil end)

-- riding skill: 0, 75 (Apprentice) or 150 (Journeyman)
function MT.Riding()
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local ok, name, header, _, rank = pcall(GetSkillLineInfo, i)
      if ok and not header and type(name) == "string" and name == "Riding" and type(rank) == "number" then return rank end
    end
  end
  local known = function(n)
    if C_Spell and C_Spell.GetSpellInfo then local ok, i = pcall(C_Spell.GetSpellInfo, n); return ok and i ~= nil end
    return GetSpellInfo and GetSpellInfo(n) ~= nil
  end
  if known("Journeyman Riding") then return 150 end
  if known("Apprentice Riding") then return 75 end
  return 0
end

function MT.Race()
  if not UnitRace then return nil end
  local _, race = UnitRace("player") -- (not "UnitRace and UnitRace()": that keeps only the first value)
  if race == "Undead" then race = "Scourge" end
  return race
end
function MT.Side()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Horde" and "H" or f == "Alliance" and "A" or "B"
end

-- 10% off at Honored with your home city (standing 6 or better)
function MT.Discount()
  local r = GL.MOUNT_RACES[MT.Race() or ""]
  if not (r and r.faction) then return 1, nil end
  local get = (C_Reputation and C_Reputation.GetFactionDataByID) or nil
  local standing
  if get then
    local ok, d = pcall(get, r.faction)
    standing = ok and type(d) == "table" and d.reaction or nil
  elseif GetFactionInfoByID then
    local ok, _, _, s = pcall(GetFactionInfoByID, r.faction)
    standing = ok and s or nil
  end
  if type(standing) == "number" and standing >= 6 then return 0.9, r.city end
  return 1, r.city
end

-- What the next riding step costs you and whether you can get it now.
function MT.NextRiding()
  local skill, level = MT.Riding(), UnitLevel and UnitLevel("player") or 1
  local mult = MT.Discount()
  local step = skill < 75 and GL.RIDING[1] or skill < 150 and GL.RIDING[2] or nil
  if not step then return nil end
  local cost = math.floor(step.cost * mult * 10000 + 0.5)
  if step.lvl == 60 then cost = cost + math.floor(200 * mult * 10000 + 0.5) end -- and a swift mount to ride with it
  local money = GetMoney and GetMoney() or 0
  return { step = step, cost = cost, money = money, short = math.max(0, cost - money), levelOk = level >= step.lvl, level = level }
end

-- one mount for you: is it for your side, owned, can you get it now, the price after your discount
function MT.State(m)
  local side, level, skill = MT.Side(), UnitLevel and UnitLevel("player") or 1, MT.Riding()
  local s = { m = m, owned = MT.Has(m) }
  s.mine = m.side == "B" or m.side == side
  if m.class then s.mine = s.mine and select(2, UnitClass("player")) == m.class end
  if m.class and m.race then s.mine = s.mine and MT.Race() == m.race end
  local mult = MT.Discount()
  s.price = m.cost and math.floor(m.cost * mult * 10000 + 0.5) or nil
  local needSkill = m.lvl >= 60 and 150 or m.lvl >= 40 and 75 or 0
  if m.cat == "later" then s.why = "not in the game yet"
  elseif level < m.lvl then s.why = ("level %d"):format(m.lvl)
  elseif skill < needSkill and m.cat ~= "class" then s.why = needSkill >= 150 and "needs Journeyman Riding" or "needs Apprentice Riding"
  elseif m.cat == "racial" and m.race and m.race ~= MT.Race() then s.why = "Exalted with its race's city"
  elseif s.price and (GetMoney and GetMoney() or 0) < s.price then s.why = ("%s short"):format(GL.Money(s.price - GetMoney(), true))
  elseif m.rep or m.cur or m.need then s.why = nil; s.ask = m.need or m.cur
  end
  s.ready = not s.owned and not s.why and m.cat ~= "later"
  s.points = MT.Points(m)
  return s
end

function MT.Points(m)
  if not (m.zone and m.x and m.y) then return nil end
  local map = GL.Nav and GL.Nav.MapByName and GL.Nav.MapByName(m.zone)
  if not map then return nil end
  return { { map = map, x = m.x / 100, y = m.y / 100, label = m.who or m.n } }
end
function MT.GoTo(m)
  local pts = MT.Points(m)
  if not pts then GL:Print(("No exact spot for %s; %s."):format(m.n, MT.Where(m) or "see the page")); return false end
  GL.db.trip = { name = m.who or m.n, title = "mount", points = pts, text = ("%s - %s"):format(m.who or m.n, m.n) }
  GL.settings.arrow = true
  GL:Fire("TRIP_CHANGED")
  GL:Print(("Heading to %s for %s."):format(m.who or m.zone, m.n))
  return true
end
function MT.GoTrainer()
  local r = GL.MOUNT_RACES[MT.Race() or ""]
  if not r then return false end
  return MT.GoTo({ n = "riding training", who = r.trainer, zone = r.zone, x = r.x, y = r.y })
end

function MT.Where(m)
  local parts = {}
  if m.who then parts[#parts + 1] = m.who end
  if m.where then parts[#parts + 1] = m.where end
  if m.zone and not (m.where and m.where:find(m.zone, 1, true)) then parts[#parts + 1] = m.zone end
  return #parts > 0 and table.concat(parts, ", ") or nil
end
function MT.CostText(m, s)
  if s and s.price then return GL.Money(s.price, true) end
  return m.cur or ""
end

-- the list for one category, for your side unless all = true
function MT.List(cat, all)
  local out = {}
  for _, m in ipairs(GL.MOUNTS) do
    if not cat or m.cat == cat then
      local s = MT.State(m)
      if all or s.mine then out[#out + 1] = s end
    end
  end
  table.sort(out, function(a, b)
    if a.owned ~= b.owned then return b.owned end
    if a.ready ~= b.ready then return a.ready end
    if a.m.lvl ~= b.m.lvl then return a.m.lvl < b.m.lvl end
    return a.m.n < b.m.n
  end)
  return out
end

-- how many you have of those for you
function MT.Count()
  local have, total = 0, 0
  for _, m in ipairs(GL.MOUNTS) do
    local s = MT.State(m)
    if s.mine and m.cat ~= "later" and m.cat ~= "shop" then total = total + 1; if s.owned then have = have + 1 end end
  end
  return have, total
end

-- one line for the assistant and the page: where you stand with riding
function MT.Summary()
  local r = MT.NextRiding()
  local have, total = MT.Count()
  local lines = {}
  if not r then lines[#lines + 1] = "You have Journeyman Riding (100% speed), the fastest there is."
  else
    local what = r.step.lvl == 60 and (r.step.name .. " and a swift mount") or r.step.name
    if not r.levelOk then
      lines[#lines + 1] = ("Next: %s at level %d - %s (you're level %d)."):format(what, r.step.lvl, GL.Money(r.cost, true), r.level)
    elseif r.short > 0 then
      lines[#lines + 1] = ("Next: %s - %s; you're %s short."):format(what, GL.Money(r.cost, true), GL.Money(r.short, true))
    else
      lines[#lines + 1] = ("You can get %s now - %s."):format(what, GL.Money(r.cost, true))
    end
  end
  local _, city = MT.Discount()
  if city and MT.Discount() < 1 then lines[#lines + 1] = ("Honored with %s: 10%% off riding and mounts."):format(city)
  elseif city then lines[#lines + 1] = ("Honored with %s takes 10%% off riding and mounts."):format(city) end
  lines[#lines + 1] = ("You have %d of the %d mounts open to you."):format(have, total)
  return lines
end
