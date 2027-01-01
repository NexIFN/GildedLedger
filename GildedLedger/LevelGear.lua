-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gear by level (2.101.0): the best gear for any class and spec at any level, and how to get it. Every item of WoW Forever
-- that you can get by then is scored with the spec's weights for that level. What only drops from creatures all over the
-- world can't be planned: it is kept apart as an auction house tip. Raids, PvP ranks and the auction house can be counted in.
local _, GL = ...
local Gear = GL.Gear
local LG = {}
GL.LevelGear = LG
GL.defaults.lgWorld = false
GL.defaults.lgRaid = false
GL.defaults.lgPvp = false

LG.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local ID = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
LG.SLOTS = { "Head", "Neck", "Shoulders", "Back", "Chest", "Wrists", "Hands", "Waist", "Legs", "Feet", "Ring 1", "Ring 2",
  "Trinket 1", "Trinket 2", "Main hand", "Off hand", "Ranged" }
local POOL = { INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_CLOAK = 4, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5, INVTYPE_WRIST = 6,
  INVTYPE_HAND = 7, INVTYPE_WAIST = 8, INVTYPE_LEGS = 9, INVTYPE_FEET = 10, INVTYPE_FINGER = 11, INVTYPE_TRINKET = 13,
  INVTYPE_RANGED = 17, INVTYPE_RANGEDRIGHT = 17, INVTYPE_THROWN = 17, INVTYPE_RELIC = 17 }
LG.WINDOW = 24 -- older gear isn't looked at any more (rings, necks and trinkets: always)
LG.KEEP = 7
LG.LUCK = 1.5 -- a dungeon drop rarer than this (percent), or only from its trash, is luck: a tip, not a plan
-- what a spec fights with: 2 two-handers only, S a shield, D daggers in both hands. The rest: whatever scores best.
local HANDS = { ["WARRIOR:Arms"] = "2", ["PALADIN:Retribution"] = "2", ["WARRIOR:Protection"] = "S", ["PALADIN:Protection"] = "S", ["ROGUE:Assassination"] = "D" }
local DUALFROM = { WARRIOR = 20, HUNTER = 20, ROGUE = 10 } -- the level a class learns to use two weapons

function LG.Specs(class) Gear.UseSpecs(); return Gear.Roles[class] or {} end

-- every item by the level a side can get it from: { [level] = { id ... } }. Read once per side, straight from the text.
local index = {}
local function levels(faction)
  if index[faction] then return index[faction] end
  local fac = faction == "Alliance" and "A" or "H"
  local out, n = {}, 0
  for L = 0, 60 do out[L] = {} end
  for id, raw in pairs(GL.ITEMDB or {}) do
    local ilvl, req, info = raw:match("^[^|]*|[^|]*|[^|]*|[^|]*|(%d*)|(%d*)|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|m|([^|]*)")
    if info then
      local best
      -- (some gear has no level of its own, the old dungeon sets for one: about its item level then)
      local own = (tonumber(req) or 0) > 1 and 0 or math.min(60, math.max(0, (tonumber(ilvl) or 0) - 5))
      for part in info:gmatch("[^;]+") do
        local k = part:sub(1, 1)
        local lv
        if k == "q" then
          local f, l = part:match("^q~%d+~(%a)~(%d+)")
          if f == "B" or f == fac then lv = tonumber(l) end
        elseif k == "d" then if part:sub(-2) ~= "~" .. fac then lv = tonumber(part:match("^d~[^~]*~[^~]*~(%d+)")) end
        elseif k == "v" then local f = part:match("^v~[^~]*~[^~]*~(%a)"); if f == "B" or f == fac then lv = own end
        elseif k == "r" then local f = part:match("~(%a)$"); if f == "B" or f == fac then lv = own end
        elseif k == "p" then local f = part:match("^p~(%a)"); if f == "B" or f == fac then lv = own end
        else lv = own end
        if lv and (not best or lv < best) then best = lv end
      end
      if best then
        local L = math.max(tonumber(req) or 0, best)
        if L <= 60 then table.insert(out[L], id) end
      end
    end
    n = n + 1
    if n % 40 == 0 then GL.Yield() end
  end
  index[faction] = out
  return out
end
LG.Levels = levels

local RACES = { Alliance = 77, Horde = 178 }
local function bits(mask, with)
  if not mask or mask <= 0 or mask >= 2048 then return true end
  for b = 0, 7 do local p = 2 ^ b; if mask % (p * 2) >= p and with % (p * 2) >= p then return true end end
  return false
end
local function classBit(mask, id) if not mask or mask <= 0 or mask >= 2048 then return true end local p = 2 ^ (id - 1); return mask % (p * 2) >= p end
-- can this class wear it at this level?
function LG.CanWear(rec, class, level, faction)
  if not rec.inv or not classBit(rec.cmask, ID[class]) or not bits(rec.rmask, RACES[faction] or 255) then return false end
  local rule = Gear.Rule(class)
  if rec.class == 2 then return rule[1][rec.sub] == true end
  if rec.class ~= 4 then return false end
  if rec.sub == 6 then return rule[4] == true end
  if rec.sub and rec.sub >= 7 then return class == (rec.sub == 7 and "PALADIN" or rec.sub == 8 and "DRUID" or rec.sub == 9 and "SHAMAN") end
  if rec.inv == "INVTYPE_CLOAK" or (rec.sub or 0) == 0 or rec.sub > 4 then return true end
  return rec.sub <= (level >= 40 and rule[3] or rule[2])
end

-- a dungeon inside the other side's city is no way to get something
local CITY = { ["Hall of Thanes"] = "Alliance", ["The Stockade"] = "Alliance", ["Ragefire Chasm"] = "Horde", ["Ruins of Lordaeron"] = "Horde" }
-- the ways a class of a side has by a level; second: true when it's only a tip (a world or lucky drop, or a craft for the crafter alone)
function LG.Ways(rec, class, level, faction, opt)
  local out, world, own1, luck = {}, false, nil, nil
  local own = (rec.req or 0) > 1 and 0 or math.min(60, math.max(0, (rec.ilvl or 0) - 5))
  for _, s in ipairs(GL.ItemDB.ForeverSources(rec, faction, true)) do
    local place = s.dungeon or s.questDungeon
    if (s.from or own) <= level and not s.needsProf and (not s.cmask or classBit(s.cmask, ID[class])) and (not CITY[place or ""] or CITY[place] == faction) then
      if s.world then world = true
      elseif s.own and not (opt.profs and opt.profs[s.prof]) then own1 = own1 or s -- (only the crafter can wear it)
      elseif s.dungeon and not s.raid and not opt.world and (s.chance and s.chance < LG.LUCK or not s.chance and not s.npcName) then luck = luck or s
      elseif s.raid then if opt.raid then out[#out + 1] = s end
      elseif s.kind == "PvP" or s.pvp then if opt.pvp then out[#out + 1] = s end
      else out[#out + 1] = s end
    end
  end
  local only = #out == 0 and (world or own1 ~= nil or luck ~= nil)
  if #out == 0 and luck then return { luck }, true end
  if #out == 0 and own1 and not (world and opt.world) then return { own1 }, true end
  if world and (opt.world or only) then out[#out + 1] = { kind = "Drop", world = true, who = "creatures all over (world drop)", db = true } end
  return out, only
end

local NORM = { [0] = 2.4, [4] = 2.4, [7] = 2.4, [13] = 2.4, [15] = 1.7, [1] = 3.3, [5] = 3.3, [6] = 3.3, [8] = 3.3, [10] = 3.3 }
-- the score of an item, its best roll when it has random stats, and what a weapon counts in the off hand. any: you can
-- choose the roll (the auction house); a drop counts with what its rolls give on average.
function LG.Score(rec, weights, W, level, class, any)
  local s = Gear.ScoreDB(rec, weights, level)
  local roll
  local r, name, _, _, mean = Gear.BestRoll(rec.id, W)
  if r and r > 0 then s, roll = s + (any and r or mean), name end
  local dps, off = rec.stats.dps, nil
  if rec.class == 2 and dps then
    local mw = Gear.DpsWeight(W, rec.sub)
    off = s + dps * (Gear.DpsWeight(W, rec.sub, true) - mw)
    if W.spdmh and NORM[rec.sub] and rec.stats.speed then s = s + dps * mw * W.spdmh / 100 * (rec.stats.speed - NORM[rec.sub]) end
  end
  local fit = Gear.Fit(class, level, rec.inv, rec.class, rec.sub)
  return s * fit, roll, off
end

local function keep(list, e, max)
  local n = #list
  if n >= max and e.score <= list[n].score then return end
  local at = n + 1
  while at > 1 and (list[at - 1].score < e.score or list[at - 1].score == e.score and list[at - 1].id > e.id) do at = at - 1 end
  table.insert(list, at, e)
  if #list > max then list[#list] = nil end
end

-- the lists for a class, spec, level and side: { [slot] = { pick, more = { ... }, ah = world drop that beats it } }.
-- Yields: call it inside GL.Run.
function LG.Compute(class, spec, level, faction, opt)
  local role = LG.Specs(class)[spec] or LG.Specs(class)[1]
  local weights = role[2]
  local W = Gear.WeightsFor(weights, level) or {}
  local hands = HANDS[class .. ":" .. tostring(role[1])]
  local dual = level >= (DUALFROM[class] or 99)
  local idx = levels(faction)
  local lists, ah = {}, {}
  for _, k in ipairs({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 17, "two", "main", "off" }) do lists[k], ah[k] = {}, {} end
  local n = 0
  for L = level, 0, -1 do
    local old = L < level - LG.WINDOW
    for _, id in ipairs(idx[L]) do
      local inv = GL.ItemDB.INV[tonumber(GL.ITEMDB[id]:match("^(%d+)")) or 0]
      if inv and (not old or inv == "INVTYPE_FINGER" or inv == "INVTYPE_NECK" or inv == "INVTYPE_TRINKET" or inv == "INVTYPE_RELIC") then
        local rec = GL.ItemDB.Read(id)
        if rec and LG.CanWear(rec, class, level, faction) then
          local ways, world = LG.Ways(rec, class, level, faction, opt)
          if #ways > 0 then
            local score, roll, off = LG.Score(rec, weights, W, level, class, ways[1].world)
            if score > 0 then
              local e = { id = id, name = rec.name .. (roll and (ways[1].world and (" " .. roll) or " (random)") or ""), quality = rec.quality, ilvl = rec.ilvl, req = rec.req, from = L, score = score,
                ways = ways, roll = roll, inv = rec.inv, unique = rec.unique, effect = rec.unscored or nil }
              local t = world and (not opt.world or ways[1].own) and ah or lists
              if rec.class == 2 and not POOL[inv] then
                if inv == "INVTYPE_2HWEAPON" then if hands ~= "S" and hands ~= "D" then keep(t.two, e, LG.KEEP) end
                elseif hands ~= "2" and (hands ~= "D" or rec.sub == 15) then
                  if inv ~= "INVTYPE_WEAPONOFFHAND" then keep(t.main, e, LG.KEEP) end
                  if dual and hands ~= "S" and inv ~= "INVTYPE_WEAPONMAINHAND" and (off or 0) > 0 then
                    local o = {}; for k, v in pairs(e) do o[k] = v end
                    o.score = off; keep(t.off, o, LG.KEEP)
                  end
                end
              elseif inv == "INVTYPE_SHIELD" or inv == "INVTYPE_HOLDABLE" then
                if hands ~= "2" and hands ~= "D" and (hands ~= "S" or inv == "INVTYPE_SHIELD") then keep(t.off, e, LG.KEEP) end
              elseif POOL[inv] then keep(t[POOL[inv]], e, LG.KEEP) end
            end
          end
        end
      end
      n = n + 1
      if n % 8 == 0 then GL.Yield() end
    end
  end
  local out = {}
  local function slot(i, list, tip, skip)
    local s = { more = {} }
    for _, e in ipairs(list) do
      if e ~= skip then if not s.pick then s.pick = e else s.more[#s.more + 1] = e end end
    end
    for _, e in ipairs(tip or {}) do if not s.ah and (not s.pick or e.score > s.pick.score) then s.ah = e end end
    out[i] = s
    return s
  end
  for i = 1, 10 do slot(i, lists[i], ah[i]) end
  local r = slot(11, lists[11], ah[11]); slot(12, lists[11], ah[11], r.pick)
  local t = slot(13, lists[13], ah[13]); slot(14, lists[13], ah[13], t.pick)
  slot(17, lists[17], ah[17])
  -- hands: the best pair against the best two-hander
  local m, o
  for _, a in ipairs(lists.main) do
    for _, b in ipairs(lists.off) do
      if a.id ~= b.id or not a.unique and (a.ways[1].kind == "Crafted" or a.ways[1].kind == "Vendor") then
        if not m or a.score + b.score > m.score + (o and o.score or 0) then m, o = a, b end
      end
    end
  end
  m = m or lists.main[1]; o = o or lists.off[1]
  local two = lists.two[1]
  local pair = m and m.score + (o and o.score or 0) or 0
  if two and two.score > pair then
    out[15] = { pick = two, more = {}, ah = ah.two[1] and ah.two[1].score > two.score and ah.two[1] or nil, two = true, other = m and { m, o } or nil }
    for k = 2, #lists.two do out[15].more[#out[15].more + 1] = lists.two[k] end
    out[16] = { more = {}, both = true }
  else
    local a = slot(15, lists.main, ah.main); local b = slot(16, lists.off, ah.off)
    for _, x in ipairs({ { a, m, lists.main }, { b, o, lists.off } }) do
      if x[2] and x[1].pick ~= x[2] then
        x[1].pick, x[1].more = x[2], {}
        for _, e in ipairs(x[3]) do if e ~= x[2] then table.insert(x[1].more, e) end end
      end
    end
    a.other = two and { two } or nil
  end
  return out
end

-- ask for the lists; they come later through LEVELGEAR_READY, or straight away when they are there
local cache, order = {}, {}
local function key(class, spec, level, faction)
  local s = GL.settings
  return table.concat({ class, spec, level, faction, s.lgWorld and "w" or "", s.lgRaid and "r" or "", s.lgPvp and "p" or "", class == Gear.PlayerClass() and GL.PawnLink and (GL.PawnLink.WeightsFor(class, (LG.Specs(class)[spec] or {})[1]) and GL.PawnLink.sig) or "" }, ":")
end
function LG.Get(class, spec, level, faction)
  local k = key(class, spec, level, faction)
  if cache[k] then return cache[k] end
  LG.want = k
  local profs
  if class == Gear.PlayerClass() and GL.SkillByName then
    for _, p in ipairs({ "Blacksmithing", "Tailoring", "Leatherworking", "Engineering", "Enchanting", "Alchemy" }) do
      if (GL.SkillByName(p) or 0) > 0 then profs = profs or {}; profs[p] = true end
    end
  end
  local opt = { profs = profs, world = GL.settings.lgWorld, raid = GL.settings.lgRaid, pvp = GL.settings.lgPvp }
  GL.Run("levelgear", function()
    local out = LG.Compute(class, spec, level, faction, opt)
    cache[k] = out; order[#order + 1] = k
    if #order > 12 then cache[table.remove(order, 1)] = nil end
    if LG.want == k then LG.want = nil end
    GL:Fire("LEVELGEAR_READY", k)
  end)
  return cache[k] -- (nil unless it was done at once)
end
function LG.Forget() cache, order = {}, {} end
GL.Focus("levelgear", function() local UI = GL.UI; return UI and UI.frame and UI.frame:IsShown() and UI.current == "levelgear" end)
