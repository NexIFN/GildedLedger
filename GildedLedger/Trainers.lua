-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Trainers: finds the nearest trainer who can teach you the next rank of a profession, and sends the arrow there.
-- Trainers are found two ways, both read in the game:
--   1. Questie's database (when installed): every NPC whose title names the profession, on your side.
--   2. What you've seen: each trainer whose window you open is remembered, with the ranks it offered.
-- A trainer you've seen is certain. A trainer whose title names the rank ("Artisan Alchemist") is near
-- certain. A plain "<Alchemy Trainer>" always teaches Apprentice and Journeyman, but may not teach Expert or
-- Artisan; those are shown last and marked "may not teach it".
local _, GL = ...
local T = { state = "idle" }
GL.Trainers = T
local Nav = GL.Nav

T.RANKS = { "Apprentice", "Journeyman", "Expert", "Artisan" }
-- what each rank asks of you (character level, current skill)
T.REQ = { { level = 5, skill = 0 }, { level = 10, skill = 50 }, { level = 20, skill = 125 }, { level = 35, skill = 200 } }

-- words in a trainer's title that mean this profession (English titles), and words that mean it isn't one
local WORDS = {
  Alchemy = { "alchem" }, Blacksmithing = { "blacksmith" }, Enchanting = { "enchant" }, Engineering = { "engineer" },
  Leatherworking = { "leatherwork" }, Tailoring = { "tailor" }, Cooking = { "cook", "chef" },
  ["First Aid"] = { "first aid", "physician", "surgeon" }, Mining = { "mining", "miner" }, Herbalism = { "herbalis" },
  Skinning = { "skinn" }, Fishing = { "fishing", "fisherman" },
}
local NOT = { "suppl", "vendor", "goods", "recipe", "gnom", "goblin", "armorsmith", "weaponsmith", "swordsmith", "axesmith",
  "hammersmith", "dragonscale", "elemental", "tribal", "mooncloth", "shadoweave", "spellfire", "apprentice to" }

local function profOf(title)
  local t = title and title:lower()
  if not t then return nil end
  for _, bad in ipairs(NOT) do if t:find(bad, 1, true) then return nil end end
  for prof, words in pairs(WORDS) do
    for _, w in ipairs(words) do if t:find(w, 1, true) then return prof end end
  end
end

-- the rank a title names: 4 artisan (or master), 3 expert, 2 journeyman, 1 apprentice, 0 just "trainer"
local function tierOf(title)
  local t = (title or ""):lower()
  if t:find("artisan", 1, true) or t:find("master", 1, true) then return 4 end
  if t:find("expert", 1, true) then return 3 end
  if t:find("journeyman", 1, true) then return 2 end
  if t:find("apprentice", 1, true) then return 1 end
  return 0
end
T.TierOf, T.ProfOf = tierOf, profOf
T.PROFS = {}
for prof in pairs(WORDS) do T.PROFS[#T.PROFS + 1] = prof end
table.sort(T.PROFS)

local function mySide()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end

-- the next rank after a skill cap: nil cap (not learned) -> Apprentice
function T.NextTier(cap)
  if not cap or cap <= 0 then return 1 end
  if cap < 150 then return cap < 75 and 1 or 2 end
  if cap < 225 then return 3 end
  if cap < 300 then return 4 end
  return nil
end

-- ---------------------------------------------------------------- reading Questie's NPCs
local function lib() return GL.GearSources and GL.GearSources.Lib and GL.GearSources.Lib() end
local TRAINER_FLAG = 16

function T:Available()
  local L = lib()
  return L and L.Npc and type(L.Npc.GetAllIds) == "function" and type(L.Npc.Get) == "function" or false
end

-- every profession trainer on your side, read once a session in the background
function T:Build(done)
  if self.state == "ready" then if done then done() end; return end
  if done then self.waiters = self.waiters or {}; table.insert(self.waiters, done) end
  if self.state == "building" then return end
  local function finish()
    local w = self.waiters or {}
    self.waiters = nil
    for _, fn in ipairs(w) do fn() end
  end
  if not self:Available() then self.state, self.list = "ready", {}; self.noDB = true; finish(); return end
  self.state = "building"
  local get = GL.GearSources.Get
  GL.Run("trainers", function()
    local ok, ids = pcall(lib().Npc.GetAllIds, true)
    local list, side = {}, mySide()
    if ok and type(ids) == "table" then
      for id in pairs(ids) do
        GL.Yield()
        local title = get("Npc", id, "subName")
        local prof = title and profOf(title)
        if prof then
          local flags = get("Npc", id, "npcFlags")
          local trainer = type(flags) ~= "number" or not bit or bit.band(flags, TRAINER_FLAG) ~= 0
          local friend = get("Npc", id, "friendlyToFaction")
          local ours = not side or not friend or tostring(friend):find(side, 1, true)
          if trainer and ours then
            list[#list + 1] = { id = id, prof = prof, name = get("Npc", id, "name") or "?", title = title, tier = tierOf(title) }
          end
        end
      end
    else
      self.noDB = true
    end
    self.list, self.state = list, "ready"
    finish()
  end)
end

-- ---------------------------------------------------------------- trainers you've visited
local function seen() GL.db.trainers = GL.db.trainers or {}; return GL.db.trainers end

local function npcId(unit)
  local guid = UnitGUID and GL.QoL.Plain(UnitGUID(unit))
  if not guid then return nil end
  local kind, id = guid:match("^(%a+)%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)")
  if kind ~= "Creature" then return nil end
  return tonumber(id)
end

-- When a trainer's window opens, note who it is, where it stands and the profession ranks it offers.
function T:Learn()
  local id = npcId("npc")
  if not id or not GetNumTrainerServices then return end
  local best, prof = 0, nil
  local recipes = {}
  for i = 1, GetNumTrainerServices() or 0 do
    local name, sub = GetTrainerServiceInfo(i)
    if name and WORDS[name] then
      local tier = tierOf(sub)
      if tier > best then best, prof = tier, name end
    elseif name then
      -- a recipe: the skill it needs and its fee, for the cheapest leveling plan
      local skillName, level = nil, nil
      if GetTrainerServiceSkillReq then skillName, level = GetTrainerServiceSkillReq(i) end
      local fee = GetTrainerServiceCost and GetTrainerServiceCost(i) or 0
      recipes[#recipes + 1] = { name = name, prof = skillName and WORDS[skillName] and skillName or nil, skill = level, fee = fee }
    end
  end
  for _, r in ipairs(recipes) do
    local p = r.prof or prof
    if p and GL.Planner.NoteTrainerRecipe then GL.Planner:NoteTrainerRecipe(p, r.name, r.skill, r.fee, id) end
  end
  if not prof then return end
  local map, x, y = Nav.Player()
  local t = seen()[id] or {}
  t.name, t.prof = GL.QoL.Plain(UnitName("npc")) or t.name, prof
  t.max = math.max(t.max or 0, best)
  if map then t.map, t.x, t.y = map, x, y end
  t.when = time()
  seen()[id] = t
  -- arriving at the trainer you were heading for ends the trip
  local trip = GL.db.trip
  if trip and trip.npc == id then T:Stop(true) end
end

-- ---------------------------------------------------------------- finding the nearest
-- how sure we are that a trainer teaches this rank: 3 seen it, 2 its title says so, 1 any trainer
-- teaches the first two ranks, 0 might not
local function sureness(t, tier)
  local s = seen()[t.id]
  if s and (s.max or 0) >= tier then return 3 end
  if t.tier >= tier then return 2 end
  if tier <= 2 and (t.tier == 0 or t.tier >= tier) then return 1 end
  if t.tier == 0 then return 0 end
  return nil -- its title names a lower rank
end
T.Sureness = sureness

local function pointsFor(t)
  if t.point then return { t.point } end
  local s = seen()[t.id]
  if s and s.map then return { { map = s.map, x = s.x, y = s.y, label = t.name } } end
  return Nav.Points("npc", t.id, t.name)
end

-- Trainers for a profession's rank, the best first: { trainer, point, distance, far, sure }
function T:Find(prof, tier)
  local out, have = {}, {}
  local function add(t)
    if have[t.id] or t.prof ~= prof then return end
    local sure = sureness(t, tier)
    if not sure then return end
    local points = pointsFor(t)
    if #points == 0 then return end
    local p, d = Nav.Nearest(points)
    if not p then return end
    have[t.id] = true
    local _, _, far = Nav.Measure(p)
    out[#out + 1] = { trainer = t, point = p, distance = d, far = far or d == nil, sure = sure }
  end
  for _, t in ipairs(self.list or {}) do add(t) end
  -- OneForAll's trainer list (Data\ProfessionTrainers.lua): works without Questie, and has the new Forever trainers
  local side = mySide()
  local letter = side and (tostring(side):find("H") and "H" or "A")
  for _, e in ipairs(GL.PROFESSION_TRAINERS and GL.PROFESSION_TRAINERS[prof] or {}) do
    if not letter or tostring(e[4]):find(letter, 1, true) then
      add({ id = e[1] ~= 0 and e[1] or ("x:" .. e[2]), prof = prof, name = e[2], title = e[3], tier = tierOf(e[3]),
        point = { map = e[5], x = e[6] / 100, y = e[7] / 100, label = e[2] } })
    end
  end
  for id, s in pairs(seen()) do
    if s.prof == prof then add({ id = id, prof = prof, name = s.name or "?", title = (s.max and s.max > 0 and T.RANKS[s.max] or "") .. " trainer", tier = 0 }) end
  end
  -- certain ones before guesses; then the nearest; ones on another continent last
  table.sort(out, function(a, b)
    local sa, sb = math.min(a.sure, 2), math.min(b.sure, 2)
    if a.far ~= b.far then return not a.far end
    if (sa >= 1) ~= (sb >= 1) then return sa >= 1 end
    if not a.far and a.distance and b.distance and a.distance ~= b.distance then
      -- a sure trainer a little further beats a guess close by
      if sa ~= sb and math.abs(a.distance - b.distance) < 800 then return sa > sb end
      return a.distance < b.distance
    end
    if sa ~= sb then return sa > sb end
    return a.trainer.name < b.trainer.name
  end)
  return out
end

-- ---------------------------------------------------------------- the trip (the arrow points there)
function T:Go(found, prof, tier)
  if not found then return end
  local t = found.trainer
  GL.db.trip = {
    npc = t.id, name = t.name, title = t.title, prof = prof, tier = tier,
    points = pointsFor(t),
    text = ("Learn %s %s from %s"):format(T.RANKS[tier] or "", prof, t.name),
  }
  GL.settings.arrow = true
  GL:Fire("TRIP_CHANGED")
  local where = Nav.MapName(found.point)
  GL:Print(("Heading to %s <%s>%s."):format(t.name, t.title or "", where and (" in " .. where) or ""))
end

function T:Stop(arrived)
  if not GL.db.trip then return end
  GL.db.trip = nil
  if arrived then GL:Print("You found the trainer.") end
  GL:Fire("TRIP_CHANGED")
end

-- one call: find the nearest trainer for the next rank and go
function T:Route(prof, tier)
  self:Build(function()
    local list = self:Find(prof, tier)
    if #list == 0 then
      GL:Print(("No %s trainer found%s."):format(prof, self.noDB and " (install Questie to find trainers you haven't visited)" or ""))
      return
    end
    self:Go(list[1], prof, tier)
  end)
end

GL:On("TRAINER_SHOW", function() T:Learn() end)
GL:On("TRAINER_UPDATE", function() T:Learn() end)
