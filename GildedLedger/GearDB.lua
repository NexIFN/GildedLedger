-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The gear planner's own item database (2.52.0): Data\ItemDB.lua holds every classic piece of gear with its stats,
-- effects, who may wear it, random suffixes and where it comes from. With it the planner ranks items the game hasn't
-- sent yet by their real stats (not a guess from item level), counts on-hit and on-use effects, scores random
-- "of the Bear" items by their rolls, and works without Questie. What the game itself says about an item always wins:
-- WoW Forever changed some items, and its own stats replace these as they arrive.
local _, GL = ...
local Gear = GL.Gear
local DB = {}
GL.ItemDB = DB

local INV = { [1] = "INVTYPE_HEAD", [2] = "INVTYPE_NECK", [3] = "INVTYPE_SHOULDER", [5] = "INVTYPE_CHEST", [6] = "INVTYPE_WAIST",
  [7] = "INVTYPE_LEGS", [8] = "INVTYPE_FEET", [9] = "INVTYPE_WRIST", [10] = "INVTYPE_HAND", [11] = "INVTYPE_FINGER",
  [12] = "INVTYPE_TRINKET", [13] = "INVTYPE_WEAPON", [14] = "INVTYPE_SHIELD", [15] = "INVTYPE_RANGED", [16] = "INVTYPE_CLOAK",
  [17] = "INVTYPE_2HWEAPON", [20] = "INVTYPE_ROBE", [21] = "INVTYPE_WEAPONMAINHAND", [22] = "INVTYPE_WEAPONOFFHAND",
  [23] = "INVTYPE_HOLDABLE", [25] = "INVTYPE_THROWN", [26] = "INVTYPE_RANGEDRIGHT", [28] = "INVTYPE_RELIC" }
DB.INV = INV

-- "a|b||c" -> { "a", "b", "", "c" }
local function split(s, sep)
  local out, i = {}, 1
  while true do
    local j = s:find(sep, i, true)
    if not j then out[#out + 1] = s:sub(i); return out end
    out[#out + 1] = s:sub(i, j - 1)
    i = j + 1
  end
end
DB.Split = split

local cache = {}
function DB.Get(id)
  id = tonumber(id)
  if not id or Gear.noDB then return nil end
  local c = cache[id]
  if c ~= nil then return c or nil end
  local raw = GL.ITEMDB and GL.ITEMDB[id]
  if not raw then cache[id] = false; return nil end
  local f = split(raw, "|")
  local rec = { id = id, inv = INV[tonumber(f[1])], class = tonumber(f[2]), sub = tonumber(f[3]), quality = tonumber(f[4]) or 1,
    ilvl = tonumber(f[5]) or 0, req = tonumber(f[6]) or 0, stats = {}, set = tonumber(f[8]) or 0,
    cmask = tonumber(f[9]) or -1, rmask = tonumber(f[10]) or -1, flags = f[11] or "", src = f[12] or "", sinfo = f[13] or "",
    fx = {}, suffixes = {}, name = f[16] }
  for k, v in (f[7] or ""):gmatch("(%w+)=([%d%.]+)") do rec.stats[k] = tonumber(v) end
  for code in (f[14] or ""):gmatch("%S+") do rec.fx[#rec.fx + 1] = split(code, ":") end
  for sid, ch in (f[15] or ""):gmatch("(%d+)=([%d%.]+)") do rec.suffixes[#rec.suffixes + 1] = { tonumber(sid), tonumber(ch) } end
  rec.unique = rec.flags:find("u", 1, true) ~= nil
  rec.random = rec.flags:find("r", 1, true) ~= nil and #rec.suffixes > 0
  rec.unscored = rec.flags:find("x", 1, true) ~= nil
  if rec.flags:find("n", 1, true) then
    -- gear new in WoW Forever that nobody has read yet: what it is comes from the game (no asking the server), its stats
    -- once the game has sent the item
    rec.live = true
    local loc, class, sub = Gear.Instant(id)
    if not loc or loc == "" or loc == "INVTYPE_NON_EQUIP_IGNORE" then return rec end
    rec.inv, rec.class, rec.sub = loc, class, sub
  end
  cache[id] = rec
  return rec
end
function DB.Forget() cache = {} end
-- one item read without keeping it (for lists that go through all of them)
function DB.Read(id)
  local had = cache[id]
  local rec = DB.Get(id)
  if had == nil then cache[id] = nil end
  return rec
end

-- may this character wear it? (the class and race the item is limited to)
local function bit(mask, n, all)
  -- (masks with newer bits set are read as "everyone": better to show an item than to hide one wrongly)
  if not mask or mask <= 0 or mask >= 2048 or mask % (all + 1) == all then return true end
  local b = 2 ^ (n - 1)
  return mask % (b * 2) >= b
end
function DB.Allowed(rec, classId, raceId)
  if not rec then return true end
  if classId and not bit(rec.cmask, classId, 1535) then return false end
  -- races past the original eight (WoW Forever's Skyborne) aren't in the old masks: they may wear it
  if raceId and raceId <= 8 and not bit(rec.rmask, raceId, 255) then return false end
  return true
end
function DB.Me()
  local classId = UnitClass and select(3, UnitClass("player"))
  local raceId = UnitRace and select(3, UnitRace("player"))
  return tonumber(classId), tonumber(raceId)
end

-- items by the level they need: built once, in pieces
local byReq
function DB.ByReq()
  if byReq then return byReq end
  local out = {}
  local n = 0
  for id, raw in pairs(GL.ITEMDB or {}) do
    local req = tonumber(raw:match("^[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|(%d+)")) or 0
    out[req] = out[req] or {}
    table.insert(out[req], id)
    n = n + 1
    if n % 400 == 0 then GL.Yield() end
  end
  byReq = out
  return out
end

-- ---------------------------------------------------------------- where it comes from
-- 2.101.0: read again for WoW Forever, with the level you can get it from and a place on the map (see Data\\ItemDB.lua)
local STAND = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local function num(v) return tonumber(v) end
local function some(v) return v ~= nil and v ~= "" and v or nil end
-- all: also crafts, for lists that don't add the recipes themselves
function DB.ForeverSources(rec, faction, all)
  local out = {}
  local fac = faction == "Alliance" and "A" or faction == "Horde" and "H" or nil
  local function ok(f) return f == "B" or not fac or f == fac end
  local questie = GL.GearSources and GL.GearSources:Available()
  for _, part in ipairs(split(rec.sinfo, ";")) do
    local f = split(part, "~")
    local k, s = f[1], nil
    if k == "q" and ok(f[3]) and f[7] ~= "Y" then
      s = { kind = "Quest", who = f[5], qid = num(f[2]), quest = questie and num(f[2]) or nil, from = num(f[4]), zone = some(f[6]),
        questDungeon = (f[7] == "D" or f[7] == "R") and f[6] or nil, raid = f[7] == "R" or nil, needsProf = f[7] == "P" or nil, cmask = num(f[8]), giver = some(f[9]), place = some(f[10]),
        chain = num(f[11]), first = some(f[12]) }
    elseif k == "d" and (not fac or f[9] ~= fac) then -- (one friendly to your side can't be killed for it)
      local fl = f[6]
      local inside = (fl == "D" or fl == "R") and f[3] or nil
      s = { kind = "Drop", who = some(f[2]) or ("creatures in " .. (some(f[3]) or "one zone")), npcName = some(f[2]), npc = num(f[7]), zone = some(f[3]),
        dungeon = inside, raid = fl == "R" or nil, elite = fl == "E" or nil, rare = fl == "A" or nil, from = num(f[4]),
        chance = (num(f[5]) or 0) > 0 and num(f[5]) or nil, boss = inside and some(f[2]) and true or nil, place = some(f[8]) }
    elseif k == "w" then s = { kind = "Drop", world = true, who = "creatures all over (world drop)" }
    elseif k == "v" and ok(f[4]) then s = { kind = "Vendor", who = f[2], npcName = f[2], zone = some(f[3]), npc = num(f[5]), place = some(f[6]), pvp = f[7] == "1" or nil }
    elseif k == "r" and ok(f[4]) then s = { kind = "Reputation", who = f[2], stand = STAND[num(f[3]) or 0] or "?", pvp = (f[2] == "The Defilers" or f[2] == "The League of Arathor") or nil,
        raid = f[2] == "The Watchers" and (num(f[3]) or 0) >= 6 or nil } -- (earned in the Barrow Deeps)
    elseif k == "p" and ok(f[2]) then s = { kind = "PvP", who = f[3] == "1" and "PvP rank" or "PvP", rank = f[3] == "1" or nil }
    elseif k == "c" and all then s = { kind = "Crafted", prof = f[2], skill = num(f[3]) or 0, own = f[4] == "1" or nil } end
    if s then s.db = true; out[#out + 1] = s end
  end
  return out
end
-- a source's place as a point for the arrow and the map; a dungeon's is its entrance
function DB.Point(s)
  local Nav = GL.Nav
  if not (s and Nav and Nav.MapByName) then return nil end
  local info = GL.DUNGEON_INFO and s.dungeon and GL.DUNGEON_INFO[s.dungeon]
  if info and info.mapX then
    local map = Nav.MapByName(info.mapZone)
    return map and { map = map, x = info.mapX / 100, y = info.mapY / 100, label = s.dungeon } or nil
  end
  local zone, x, y = tostring(s.place or ""):match("^(.-)@([%d%.]+),([%d%.]+)$")
  local map = zone and Nav.MapByName(zone)
  return map and { map = map, x = tonumber(x) / 100, y = tonumber(y) / 100, label = s.giver or s.npcName } or nil
end

local function areaName(id)
  id = tonumber(id)
  if not id or id == 0 then return nil end
  if C_Map and C_Map.GetAreaInfo then
    local ok, name = pcall(C_Map.GetAreaInfo, id)
    if ok and type(name) == "string" and name ~= "" then return name end
  end
  local Src = GL.GearSources
  return Src and Src.AreaName and Src.AreaName(id) or nil
end
DB.AreaName = areaName
function DB.Sources(rec, faction)
  local out = {}
  if not rec then return out end
  if rec.src == "m" then return DB.ForeverSources(rec, faction) end
  local fac = faction == "Alliance" and "A" or faction == "Horde" and "H" or nil
  local function ok(f) return f == "B" or not fac or f == fac end
  local questie = GL.GearSources and GL.GearSources:Available()
  if rec.src == "q" then
    for _, q in ipairs(split(rec.sinfo, ";")) do
      local qid, f, name = q:match("^(%d+)=(%a)=(.*)$")
      if qid and ok(f) then
        out[#out + 1] = { kind = "Quest", who = name ~= "" and name or ("Quest " .. qid), qid = tonumber(qid),
          quest = questie and tonumber(qid) or nil, db = true }
      end
    end
  elseif rec.src == "v" then
    local name, f, cost = rec.sinfo:match("^(.-)=(%a)=(%d+)$")
    if name and ok(f) then out[#out + 1] = { kind = "Vendor", who = name, price = tonumber(cost), db = true } end
  elseif rec.src == "b" then
    local name, zone, chance = rec.sinfo:match("^(.-)=(%d+)=([%d%.]+)$")
    if name then
      out[#out + 1] = { kind = "Drop", who = name, npcName = name, zoneId = tonumber(zone), zone = areaName(zone),
        chance = (tonumber(chance) or 0) * 100, boss = true, db = true }
    end
  elseif rec.src == "d" then
    local name, dungeon, chance = rec.sinfo:match("^(.-)=(.-)=([%d%.]+)$")
    if dungeon then
      chance = (tonumber(chance) or 0) * 100
      out[#out + 1] = { kind = "Drop", who = name ~= "" and name or ("creatures in " .. dungeon), npcName = name ~= "" and name or nil,
        zone = dungeon, dungeon = dungeon, chance = chance > 0 and chance or nil, boss = name ~= "" or nil, db = true }
    end
  elseif rec.src == "w" then
    local _, chance = rec.sinfo:match("^(%d+)=([%d%.]+)$")
    out[#out + 1] = { kind = "Drop", world = true, chance = (tonumber(chance) or 0) * 100, db = true }
  elseif rec.src == "z" then
    local zone, chance = rec.sinfo:match("^(%d+)=([%d%.]+)$")
    local name = areaName(zone)
    out[#out + 1] = { kind = "Drop", who = "creatures in " .. (name or "one zone"), zoneId = tonumber(zone), zone = name,
      chance = (tonumber(chance) or 0) * 100, db = true }
  end
  return out
end

-- ---------------------------------------------------------------- scoring from the database
-- the old rough roles (without Geared Forever's weights) use long names
local LONG = { str = "STRENGTH", agi = "AGILITY", sta = "STAMINA", int = "INTELLECT", spi = "SPIRIT", ap = "ATTACK_POWER",
  sp = "SPELL_POWER", heal = "HEALING", dps = "DPS", armor = "ARMOR", crit = "CRIT", hit = "HIT" }
function Gear.KeyScore(W, k, v)
  if k == "blockval" then k = "bv" end
  local w = W[k] or 0
  local r = GL.GEAR_RATING and GL.GEAR_RATING[k]
  if r then w = w / r end
  return v * w
end

-- what an effect is worth: on-hit damage and buffs by how often they happen, on-use buffs by how long they last
-- against their cooldown. Rough on purpose (no fight is simulated), but a proc is no longer worth nothing.
function Gear.EffectScore(fx, W, level, rec)
  local total = 0
  local lvl = math.max(1, math.min(60, level or 60))
  for _, e in ipairs(fx or {}) do
    local kind = e[1]
    if kind == "hd" then
      -- damage on hit: about one proc a minute unless the item says
      local avg, ppm = tonumber(e[2]) or 0, tonumber(e[3]) or 0
      local dps = avg * (ppm > 0 and ppm or 1) / 60
      local apw = W.ap or 0
      if apw > 0 then total = total + dps * 14 * apw * 0.8 end
    elseif kind == "pb" or kind == "ub" then
      local k, n, dur, rate = e[2], tonumber(e[3]) or 0, tonumber(e[4]) or 0, tonumber(e[5]) or 0
      local up
      if kind == "pb" then up = math.min(1, dur * (rate > 0 and rate or 1) / 60)
      else up = dur > 0 and math.min(1, dur / math.max(rate, dur)) * 0.8 or 0 end
      if k == "hastepct" then total = total + n * up * (W.haste or 0)
      else total = total + Gear.KeyScore(W, k, n * up) end
    elseif kind == "um" then
      local n, cd = tonumber(e[2]) or 0, math.max(30, tonumber(e[3]) or 120)
      total = total + n / cd * 5 * 0.8 * (W.mp5 or 0)
    elseif kind == "uh" then
      local n, cd = tonumber(e[2]) or 0, math.max(30, tonumber(e[3]) or 120)
      total = total + n / cd * 5 * 0.5 * (W.hp5 or 0)
    elseif kind == "xa" then
      -- an extra attack now and then: worth a little attack power, more as you level
      total = total + 30 * lvl / 60 * (W.ap or 0)
    end
  end
  return total
end

function Gear.ScoreDB(rec, weights, level)
  if not rec then return 0 end
  local W = Gear.WeightsFor(weights, level)
  local total = 0
  if W then
    for k, v in pairs(rec.stats) do
      if k == "dps" then
        total = total + v * Gear.DpsWeight(W, rec.class == 2 and rec.sub or nil)
      elseif k ~= "speed" then
        total = total + Gear.KeyScore(W, k, v)
      end
    end
    total = total + Gear.EffectScore(rec.fx, W, level, rec)
    return total
  end
  for k, v in pairs(rec.stats) do
    local long = LONG[k]
    if long then total = total + v * (weights[long] or 0) end
  end
  return total
end

-- ---------------------------------------------------------------- random suffixes
-- The game works out a suffix's stats itself, once it has the item: score every roll this item can have, and rank it
-- by what a drop gives on average (an auction you can pick the roll of is scored as it is).
local sufCache = {}
function Gear.SuffixLink(id, sid) return ("item:%d:0:0:0:0:0:%d:0:0"):format(id, sid) end
function Gear.SuffixScore(rec, weights, level)
  if not (rec and rec.random) then return nil end
  local key = rec.id .. ":" .. tostring(weights and (weights.spec or weights[1]) or "") .. ":" .. tostring(level) .. (GL.PawnLink and GL.PawnLink.sig or "")
  local c = sufCache[key]
  if c and c.complete then return c.avg, c.best, c.bestSid, true end
  local fn = (C_Item and C_Item.GetItemStats) or GetItemStats
  if not fn then return nil end
  local sum, wsum, best, bestSid, missing = 0, 0, nil, nil, 0
  for _, s in ipairs(rec.suffixes) do
    local link = Gear.SuffixLink(rec.id, s[1])
    local ok, stats = pcall(fn, link)
    if ok and stats and next(stats) then
      local sc = Gear.Score(link, weights)
      sum, wsum = sum + sc * s[2], wsum + s[2]
      if not best or sc > best then best, bestSid = sc, s[1] end
    else missing = missing + 1 end
  end
  if wsum <= 0 then
    if GL.Load then GL.Load(rec.id) end
    return nil
  end
  local avg = sum / wsum
  sufCache[key] = { avg = avg, best = best, bestSid = bestSid, complete = missing == 0 }
  return avg, best, bestSid, missing == 0
end
-- before the game can work the rolls out: the stat points a suffix of this item level and slot usually brings, as the
-- two main stats this role wants most (the kind of roll you'd keep), at 80% for the odds of getting it
local BUDGET = { INVTYPE_HEAD = 0.4, INVTYPE_CHEST = 0.4, INVTYPE_ROBE = 0.4, INVTYPE_LEGS = 0.4, INVTYPE_2HWEAPON = 0.4,
  INVTYPE_SHOULDER = 0.3, INVTYPE_HAND = 0.3, INVTYPE_WAIST = 0.3, INVTYPE_FEET = 0.3 }
-- 2.101.0: the real rolls of an item (Data\\Suffixes.lua): the best one for these weights, its name and its stats
local sufStats = {}
function Gear.BestRoll(id, W)
  local pts, group = tostring(GL.SUFFIX_ITEM and GL.SUFFIX_ITEM[id] or ""):match("^(%d+) (%d+)$")
  local list = group and GL.SUFFIX_GROUP[tonumber(group)]
  if not (list and W) then return nil end
  local best, name, stats
  local sum, n = 0, 0
  for sid in list:gmatch("%d+") do
    local s = sufStats[sid]
    if not s then
      local n, raw = GL.SUFFIX[tonumber(sid)]:match("^(.-)|(.*)$")
      s = { n, {} }
      for k, v in raw:gmatch("(%w+)=(%d+)") do s[2][k] = tonumber(v) end
      sufStats[sid] = s
    end
    local sc = 0
    for k, v in pairs(s[2]) do sc = sc + Gear.KeyScore(W, k, math.floor(pts * v / 10000)) end
    sum, n = sum + sc, n + 1
    if not best or sc > best then best, name, stats = sc, s[1], s[2] end
  end
  return best, name, stats, tonumber(pts), n > 0 and sum / n or 0 -- (last: what a roll gives on average)
end
function Gear.RandomGuess(rec, weights, level)
  local W = Gear.WeightsFor(weights, level)
  if not (rec and W) then return 0 end
  local real = Gear.BestRoll(rec.id, W)
  if real then return real * 0.8 end
  local points = rec.ilvl * (BUDGET[rec.inv] or 0.22) * (rec.quality >= 3 and 1.2 or 1)
  local best = {}
  for _, k in ipairs({ "str", "agi", "sta", "int", "spi" }) do best[#best + 1] = W[k] or 0 end
  table.sort(best, function(a, b) return a > b end)
  return points / 2 * (best[1] + best[2]) * 0.8
end

function Gear.SuffixName(id, sid)
  local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local name = getInfo and getInfo(Gear.SuffixLink(id, sid))
  local base = DB.Get(id)
  if type(name) == "string" and base and base.name and name:sub(1, #base.name) == base.name then
    return name:sub(#base.name + 2)
  end
  return name
end
GL:On("ITEM_LOADED", function() sufCache = {} end)

-- ---------------------------------------------------------------- wearing it well
-- Below your class's best armor (a hunter in leather after 40) an item counts a little less: you can wear it, but the
-- armor you give up matters, and the real upgrades are in your own kind.
Gear.ARMOR_FIT = 0.85
local BEST = { WARRIOR = { 3, 4 }, PALADIN = { 3, 4 }, HUNTER = { 2, 3 }, SHAMAN = { 2, 3 }, ROGUE = { 2, 2 }, DRUID = { 2, 2 },
  PRIEST = { 1, 1 }, MAGE = { 1, 1 }, WARLOCK = { 1, 1 } }
function Gear.Fit(class, level, loc, itemClass, sub)
  if itemClass ~= 4 or loc == "INVTYPE_CLOAK" or not sub or sub < 1 or sub > 4 then return 1 end
  local b = BEST[class]
  if not b then return 1 end
  local best = (level or 60) >= 40 and b[2] or b[1]
  return sub < best and Gear.ARMOR_FIT or 1
end
-- who can hold a weapon in the off hand
Gear.DUAL = { WARRIOR = true, ROGUE = true, HUNTER = true }
function Gear.OffHandOK(class, loc)
  if loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONOFFHAND" then return Gear.DUAL[class] == true end
  return true
end

-- ---------------------------------------------------------------- the stats of an item, side by side with another
local LABEL = { str = "Strength", agi = "Agility", sta = "Stamina", int = "Intellect", spi = "Spirit", ap = "Attack Power",
  rap = "Ranged Attack Power", fap = "Feral Attack Power", sp = "Spell Power", heal = "Healing", crit = "Crit rating",
  hit = "Hit rating", haste = "Haste rating", scrit = "Spell crit rating", shit = "Spell hit rating", shaste = "Spell haste rating",
  mp5 = "Mana per 5 sec", hp5 = "Health per 5 sec", def = "Defense", dodge = "Dodge rating", parry = "Parry rating",
  block = "Block rating", bv = "Block value", blockval = "Block value", armor = "Armor", dps = "Damage per second",
  fire = "Fire damage", frost = "Frost damage", shadow = "Shadow damage", arcane = "Arcane damage", nature = "Nature damage",
  holy = "Holy damage", spen = "Spell penetration", arpen = "Armor penetration", exp = "Expertise", wskill = "Weapon skill" }
Gear.STAT_LABEL = LABEL
-- the game's stat names -> our short ones
local function shortStats(link)
  local fn = (C_Item and C_Item.GetItemStats) or GetItemStats
  local ok, stats = pcall(fn, link)
  if not (ok and stats) then return nil end
  local out = {}
  for key, v in pairs(stats) do
    local short = GL.GEAR_STAT_KEYS and GL.GEAR_STAT_KEYS[key]
    if key == "RESISTANCE0_NAME" then short = "armor" end
    if short and type(v) == "number" then out[short] = (out[short] or 0) + v end
  end
  return next(out) and out or nil
end
function Gear.StatsOf(id, link)
  local live = link and shortStats(link)
  if live then return live, true end
  local rec = DB.Get(id)
  if rec then
    local out = {}
    for k, v in pairs(rec.stats) do if k ~= "speed" then out[k == "blockval" and "bv" or k] = v end end
    return out, false
  end
  return nil
end
-- { { label, new, old, diff } ... } for the stats either item has, biggest changes first
function Gear.Compare(newId, newLink, oldId, oldLink)
  local a = Gear.StatsOf(newId, newLink) or {}
  local b = (oldId or oldLink) and Gear.StatsOf(oldId, oldLink) or {}
  local rows, seen = {}, {}
  local function add(k)
    if seen[k] or not LABEL[k] then return end
    seen[k] = true
    local n, o = a[k] or 0, b[k] or 0
    if n ~= 0 or o ~= 0 then rows[#rows + 1] = { label = LABEL[k], key = k, new = n, old = o, diff = n - o } end
  end
  for k in pairs(a) do add(k) end
  for k in pairs(b) do add(k) end
  table.sort(rows, function(x, y)
    if (x.key == "armor") ~= (y.key == "armor") then return y.key == "armor" end
    return math.abs(x.diff) > math.abs(y.diff)
  end)
  return rows
end
-- a short description of an item's effects, for tooltips and the detail
function Gear.EffectText(rec)
  if not rec then return nil end
  local parts = {}
  for _, e in ipairs(rec.fx) do
    if e[1] == "hd" then parts[#parts + 1] = "on hit: about " .. e[2] .. " damage"
    elseif e[1] == "pb" then parts[#parts + 1] = ("on hit: +%s %s for %ss"):format(e[3], e[2] == "hastepct" and "% attack speed" or (LABEL[e[2]] or e[2]), e[4])
    elseif e[1] == "ub" then parts[#parts + 1] = ("use: +%s %s for %ss"):format(e[3], e[2] == "hastepct" and "% attack speed" or (LABEL[e[2]] or e[2]), e[4])
    elseif e[1] == "um" then parts[#parts + 1] = "use: restores about " .. e[2] .. " mana"
    elseif e[1] == "uh" then parts[#parts + 1] = "use: heals about " .. e[2]
    elseif e[1] == "xa" then parts[#parts + 1] = "on hit: an extra attack now and then" end
  end
  if rec.unscored then parts[#parts + 1] = "|cff8a7a62and an effect that isn't counted|r" end
  return #parts > 0 and table.concat(parts, ", ") or nil
end
