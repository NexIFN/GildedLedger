-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Best gear for a level: ranks what you can actually get, from recipes, auction scans and what you have seen in game.
local _, GL = ...
local Gear = {}
GL.Gear = Gear

Gear.Slots = {
  { "Head", { 1 }, { INVTYPE_HEAD = true } }, { "Neck", { 2 }, { INVTYPE_NECK = true } },
  { "Shoulders", { 3 }, { INVTYPE_SHOULDER = true } }, { "Back", { 15 }, { INVTYPE_CLOAK = true } },
  { "Chest", { 5 }, { INVTYPE_CHEST = true, INVTYPE_ROBE = true } }, { "Wrists", { 9 }, { INVTYPE_WRIST = true } },
  { "Hands", { 10 }, { INVTYPE_HAND = true } }, { "Waist", { 6 }, { INVTYPE_WAIST = true } },
  { "Legs", { 7 }, { INVTYPE_LEGS = true } }, { "Feet", { 8 }, { INVTYPE_FEET = true } },
  { "Rings", { 11, 12 }, { INVTYPE_FINGER = true } }, { "Trinkets", { 13, 14 }, { INVTYPE_TRINKET = true } },
  { "Main hand", { 16 }, { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_2HWEAPON = true } },
  { "Off hand", { 17 }, { INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_WEAPON = true } },
  { "Ranged", { 18 }, { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true, INVTYPE_RELIC = true } },
}
local WEARABLE = {}
for _, s in ipairs(Gear.Slots) do for loc in pairs(s[3]) do WEARABLE[loc] = true end end
Gear.Wearable = WEARABLE

-- Rough stat values per role. They rank items sensibly while leveling; they are not a simulation.
local function w(str, agi, sta, int, spi, ap, sp, heal, dps, armor, crit, hit)
  return { STRENGTH = str, AGILITY = agi, STAMINA = sta, INTELLECT = int, SPIRIT = spi, ATTACK_POWER = ap, SPELL_POWER = sp,
           HEALING = heal, DPS = dps, ARMOR = armor, CRIT = crit, HIT = hit }
end
Gear.Roles = {
  WARRIOR = { { "Damage", w(2, 1.2, 1, 0, 0.3, 1, 0, 0, 6, 0.02, 14, 12) }, { "Tank", w(1.2, 1.2, 2, 0, 0.2, 0.4, 0, 0, 3, 0.12, 4, 8) } },
  PALADIN = { { "Retribution", w(2, 0.8, 1, 0.5, 0.4, 1, 0.4, 0, 5, 0.02, 12, 10) }, { "Protection", w(1, 0.6, 2, 0.7, 0.3, 0.3, 0.6, 0, 2, 0.12, 3, 6) },
              { "Holy", w(0, 0, 0.8, 2, 1, 0, 0.8, 1.2, 0, 0.01, 10, 0) } },
  HUNTER = { { "Damage", w(0.2, 2.2, 1, 0.6, 0.4, 1, 0, 0, 5, 0.02, 14, 12) } },
  ROGUE = { { "Damage", w(1, 2, 1, 0, 0.2, 1, 0, 0, 6, 0.02, 14, 12) } },
  PRIEST = { { "Healing", w(0, 0, 0.8, 1.5, 2, 0, 0.5, 1.2, 0.5, 0.01, 6, 0) }, { "Shadow", w(0, 0, 1.2, 1.2, 1.6, 0, 1.4, 0, 1, 0.01, 6, 10) } },
  SHAMAN = { { "Melee", w(2, 1.4, 1, 0.6, 0.4, 1, 0.3, 0, 5, 0.02, 12, 10) }, { "Caster", w(0, 0, 1, 1.6, 0.8, 0, 1.4, 0, 0.3, 0.02, 10, 10) },
             { "Healing", w(0, 0, 0.8, 1.6, 1.2, 0, 0.5, 1.2, 0.3, 0.02, 8, 0) } },
  MAGE = { { "Damage", w(0, 0, 1, 1.6, 1.2, 0, 1.5, 0, 0.5, 0.01, 8, 12) } },
  WARLOCK = { { "Damage", w(0, 0, 1.6, 1.2, 0.8, 0, 1.5, 0, 0.5, 0.01, 8, 12) } },
  DRUID = { { "Feral", w(2, 1.6, 1.4, 0.5, 0.5, 1, 0, 0, 0.5, 0.04, 12, 10) }, { "Balance", w(0, 0, 1, 1.5, 1, 0, 1.5, 0, 0, 0.02, 8, 10) },
            { "Restoration", w(0, 0, 0.8, 1.5, 1.8, 0, 0.5, 1.2, 0, 0.02, 6, 0) } },
}

-- Geared Forever's stat weights (Data\GearWeights.lua): one profile per talent tree, below 60 a curve over the levels.
-- When they are there they replace the rough roles above; a role then is { spec name, { gf = class, spec = name } }.
-- (the data files load after this one, so this runs once they are there)
function Gear.UseSpecs()
  if Gear.specsOn or not GL.GEAR_WEIGHTS then return end
  Gear.specsOn = true
  for class, c in pairs(GL.GEAR_WEIGHTS) do
    local roles = {}
    for _, sp in ipairs(c.specs) do roles[#roles + 1] = { sp.name, { gf = class, spec = sp.name } } end
    if #roles > 0 then Gear.Roles[class] = roles end
  end
end
GL:On("READY", Gear.UseSpecs)
local gfCache = {}
-- the weights of a spec at a level (short keys: str, agi, crit ...); "Leveling" when you have no talents yet
function Gear.SpecWeights(class, spec, level)
  local c = GL.GEAR_WEIGHTS and GL.GEAR_WEIGHTS[class]
  if not c then return nil end
  local own = GL.PawnLink and GL.PawnLink.WeightsFor(class, spec) -- (2.102.0: your Pawn scale, for your own spec)
  if own then return own end
  level = math.max(1, math.min(60, math.floor(level or 60)))
  local key = class .. ":" .. tostring(spec) .. ":" .. level
  if gfCache[key] then return gfCache[key] end
  local prof
  for _, sp in ipairs(c.specs) do if sp.name == spec then prof = sp end end
  prof = prof or c.specs[1]
  local curve = c.curves[spec and prof.curve or "Leveling"] or c.curves.Leveling or {}
  local frames = {}
  for _, f in ipairs(curve) do frames[#frames + 1] = f end
  frames[#frames + 1] = { 60, prof.raid }
  local out
  if level <= frames[1][1] then out = frames[1][2]
  else
    for i = 1, #frames - 1 do
      local a, b = frames[i], frames[i + 1]
      if level >= a[1] and level <= b[1] then
        local t = (level - a[1]) / math.max(1, b[1] - a[1])
        out = {}
        for k, v in pairs(a[2]) do out[k] = v + ((b[2][k] or 0) - v) * t end
        for k, v in pairs(b[2]) do if a[2][k] == nil then out[k] = v * t end end
        break
      end
    end
  end
  gfCache[key] = out or prof.raid
  return gfCache[key]
end
-- your spec from your talents: the tree with the most points (learned, else planned); nil without points
function Gear.MySpec(class)
  local c = GL.GEAR_WEIGHTS and GL.GEAR_WEIGHTS[class]
  if not c then return nil end
  local best, bestN = nil, 0
  if class == Gear.PlayerClass() then best = GL.MainTree() end
  if not best and GL.Talents and GL.Talents.Plan then
    local T = GL.Talents
    local ok, lay = pcall(T.Load, T.MyClass and T.MyClass())
    if ok and lay and lay.trees then
      local plan = T.Plan(T.MyClass())
      for i = 1, #lay.trees do local n = T.Spent(plan, i, lay); if n > bestN then best, bestN = i, n end end
    end
  end
  return best
end
-- stat key from GetItemStats (or PCT_<key> for "+1%" bonuses) -> score per point, for Geared Forever weights
local function gfValue(W, key, val)
  local pct = key:match("^PCT_(.+)$")
  local short = GL.GEAR_STAT_KEYS[pct or key]
  if not short then return 0 end
  local w = W[short] or 0
  if not pct and GL.GEAR_RATING[short] then w = w / GL.GEAR_RATING[short] end
  return val * w
end
Gear.StatValue = gfValue
function Gear.WeightsFor(weights, level)
  if weights and weights.gf then return Gear.SpecWeights(weights.gf, weights.spec, level or weights.level or Gear.level or (UnitLevel and UnitLevel("player")) or 60) end
end

-- weapon subclass: 0 axe, 1 2H axe, 2 bow, 3 gun, 4 mace, 5 2H mace, 6 polearm, 7 sword, 8 2H sword, 10 staff, 13 fist, 15 dagger, 16 thrown, 18 crossbow, 19 wand
local function set(...) local t = {}; for i = 1, select("#", ...) do t[select(i, ...)] = true end; return t end
local CLASSES = { -- weapons, best armor type (1 cloth, 2 leather, 3 mail, 4 plate) before/after 40, shields
  WARRIOR = { set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18), 3, 4, true },
  PALADIN = { set(0, 1, 4, 5, 6, 7, 8), 3, 4, true },
  HUNTER = { set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18), 2, 3 },
  ROGUE = { set(2, 3, 4, 7, 13, 15, 16, 18), 2, 2 },
  PRIEST = { set(4, 10, 15, 19), 1, 1 },
  SHAMAN = { set(0, 1, 4, 5, 10, 13, 15), 2, 3, true },
  MAGE = { set(7, 10, 15, 19), 1, 1 },
  WARLOCK = { set(7, 10, 15, 19), 1, 1 },
  DRUID = { set(4, 5, 10, 13, 15), 2, 2 },
}

function Gear.PlayerClass() local _, c = UnitClass("player"); return CLASSES[c] and c or "WARRIOR" end
function Gear.Rule(class) return CLASSES[class] end
function Gear.Weapons(class) local r = CLASSES[class]; return r and r[1] or {} end

-- what kind of item an id is never changes: asked once per id
local instCache = {}
local function instant(id)
  local c = instCache[id]
  if c then return c[1], c[2], c[3], c[4] end
  local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not fn then return end
  local _, _, _, loc, icon, class, sub = fn(id)
  if loc then instCache[id] = { loc, class, sub, icon } end
  return loc, class, sub, icon
end
Gear.Instant = instant
function Gear.ForgetInstant() instCache = {} end

function Gear.CanUse(class, level, id)
  local loc, itemClass, sub = instant(id)
  if not loc and GL.ItemDB then
    local rec = GL.ItemDB.Get(id)
    if rec then loc, itemClass, sub = rec.inv, rec.class, rec.sub end
  end
  if not loc or not WEARABLE[loc] then return false end
  -- some gear is for one class or race only (class sets, a race's quest reward)
  local DB = GL.ItemDB
  local rec = DB and DB.Get(id)
  if rec then
    local classId, raceId = DB.Me()
    if not DB.Allowed(rec, classId, raceId) then return false end
  end
  local rule = CLASSES[class]
  if itemClass == 2 then return rule[1][sub] == true end
  if itemClass == 4 then
    if sub == 6 then return rule[4] == true end
    if sub == 7 or sub == 8 or sub == 9 then return class == (sub == 7 and "PALADIN" or sub == 8 and "DRUID" or "SHAMAN") end -- (relics)
    if loc == "INVTYPE_CLOAK" or sub == 0 or sub > 4 then return true end
    return sub <= (level >= 40 and rule[3] or rule[2])
  end
  return true
end

local STAT_KEYS = {
  STRENGTH = "ITEM_MOD_STRENGTH_SHORT", AGILITY = "ITEM_MOD_AGILITY_SHORT", STAMINA = "ITEM_MOD_STAMINA_SHORT",
  INTELLECT = "ITEM_MOD_INTELLECT_SHORT", SPIRIT = "ITEM_MOD_SPIRIT_SHORT", ATTACK_POWER = "ITEM_MOD_ATTACK_POWER_SHORT",
  SPELL_POWER = "ITEM_MOD_SPELL_POWER_SHORT", HEALING = "ITEM_MOD_SPELL_HEALING_DONE_SHORT", DPS = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT",
  ARMOR = "RESISTANCE0_NAME", CRIT = "ITEM_MOD_CRIT_RATING_SHORT", HIT = "ITEM_MOD_HIT_RATING_SHORT",
}

local statCache = {}
function Gear.Score(link, weights)
  local fn = (C_Item and C_Item.GetItemStats) or GetItemStats
  local stats = statCache[link]
  if not stats then
    stats = fn and fn(link)
    if stats and next(stats) then statCache[link] = stats end
  end
  if not stats then return 0 end
  local total = 0
  local W = Gear.WeightsFor(weights)
  if W then
    for key, val in pairs(stats) do
      if type(val) == "number" and key ~= "ITEM_MOD_DAMAGE_PER_SECOND_SHORT" then total = total + gfValue(W, key, val) end
    end
    -- a weapon's damage per second counts with the weight of its kind (2.52.0: Geared Forever's "dps" is the ranged
    -- weapon's, "dpsmelee" the melee one's - a hunter's sword no longer counts like a bow)
    local dps = stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT
    if dps then
      local _, _, sub = instant(link)
      total = total + dps * Gear.DpsWeight(W, sub)
    end
    return total
  end
  for name, key in pairs(STAT_KEYS) do total = total + (stats[key] or 0) * (weights[name] or 0) end
  return total
end
-- what one point of weapon damage per second is worth, by weapon kind
local RANGEDSUB = { [2] = true, [3] = true, [16] = true, [18] = true }
function Gear.DpsWeight(W, sub, offhand)
  if sub == 19 then return W.dpswand or W.dps or 0 end
  if RANGEDSUB[sub] then return W.dpsranged or W.dps or 0 end
  -- (2.101.0: at most 0.4 of the main hand. WoWSims' numbers for WoW Forever are 0.2 to 0.4; it was up to 0.8)
  if offhand then return math.min(W.dpsoh or 0, 0.4 * (W.dpsmelee or W.dps or 0)) end
  return W.dpsmelee or W.dps or 0
end
-- a weapon's damage per second and kind, from the game or the database
function Gear.ItemDps(id, link)
  local _, _, sub = instant(id)
  if link then
    local st = statCache[link]
    if not st then
      local fn = (C_Item and C_Item.GetItemStats) or GetItemStats
      local ok, r = pcall(fn, link)
      st = ok and r or nil
    end
    local d = st and st.ITEM_MOD_DAMAGE_PER_SECOND_SHORT
    if d then return d, sub end
  end
  local rec = GL.ItemDB and GL.ItemDB.Get(id)
  return rec and rec.stats.dps or 0, sub or (rec and rec.sub)
end
-- the score of a table of stats (enchants, set bonuses) for a role's weights
function Gear.ScoreStats(stats, weights, level)
  local W = Gear.WeightsFor(weights, level)
  local total = 0
  for key, val in pairs(stats or {}) do
    if W then
      if key == "WEAPON_DAMAGE" then total = total + val / 2.6 * (W.dpsmelee or W.dps or 0)
      else total = total + gfValue(W, key, val) end
    else
      for name, k in pairs(STAT_KEYS) do if k == key then total = total + val * (weights[name] or 0) end end
    end
  end
  return total
end
-- item sets (Data\ItemSets.lua): the bonus you would gain by wearing this piece too, and "2/5"-style counts
function Gear.SetGain(id, weights, level)
  local S = GL.ITEM_SETS
  local set = S and S.items and S.items[id]
  if not set then return 0 end
  local worn, has = 0, false
  for slot = 1, 19 do
    local wid = GetInventoryItemID and GetInventoryItemID("player", slot)
    if wid and S.items[wid] == set then worn = worn + 1; if wid == id then has = true end end
  end
  if has then return 0, worn end
  local gain = 0
  for _, b in ipairs(S.bonus[set] or {}) do
    if b[1] == worn + 1 then gain = gain + Gear.ScoreStats(b[2], weights, level) end
  end
  return gain, worn + 1
end

-- ---------------------------------------------------------------- remembering where gear was seen
local function remember(link, source)
  if not link then return end
  local id = tonumber(tostring(link):match("item:(%d+)"))
  if not id then return end
  local loc = instant(id)
  if not loc or not WEARABLE[loc] then return end
  GL.db.gear = GL.db.gear or {}
  GL.db.gear[id] = GL.db.gear[id] or {}
  if not GL.db.gear[id][source.kind .. ":" .. (source.who or "")] then Gear.dirty = true end
  source.zone = (GetRealZoneText and GetRealZoneText()) or ""
  source.faction = (UnitFactionGroup and UnitFactionGroup("player")) or nil
  source.link = link
  GL.db.gear[id][source.kind .. ":" .. (source.who or "")] = source
end
Gear.Remember = remember

GL:On("MERCHANT_SHOW", function()
  if not (GetMerchantNumItems and GetMerchantItemLink) then return end
  local who = (UnitName and GL.QoL.Plain(UnitName("npc"))) or "a vendor"
  for i = 1, GetMerchantNumItems() do
    local info = GL.MerchantInfo(i)
    remember(GetMerchantItemLink(i), { kind = "Vendor", who = who, price = info and info.price })
  end
end)

local function readQuest()
  if not (GetQuestItemLink and GetNumQuestChoices) then return end
  local quest = (GetTitleText and GetTitleText()) or "a quest"
  local giver = UnitName and GL.QoL.Plain(UnitName("npc"))
  for _, t in ipairs({ { "choice", GetNumQuestChoices() }, { "reward", GetNumQuestRewards() } }) do
    for i = 1, t[2] or 0 do
      remember(GetQuestItemLink(t[1], i), { kind = "Quest", who = quest, giver = giver, pick = t[1] == "choice" })
    end
  end
end
GL:On("QUEST_DETAIL", readQuest)
GL:On("QUEST_COMPLETE", readQuest)

GL:On("LOOT_OPENED", function()
  if not (GetNumLootItems and GetLootSlotLink) then return end
  for i = 1, GetNumLootItems() do
    -- (in a dungeon the game can hide these from addons: a hidden one is simply not used)
    local P = GL.QoL.Plain
    local guid = GetLootSourceInfo and P(GetLootSourceInfo(i))
    local mine = guid and UnitGUID and P(UnitGUID("target")) == guid
    remember(GetLootSlotLink(i), { kind = "Drop", who = mine and P(UnitName("target")) or "a chest or creature here" })
  end
end)

-- ---------------------------------------------------------------- the list of everything obtainable
function Gear:Candidates()
  local out = {}
  -- random-suffix versions ("of the Monkey") get their own row; everything else is one row per item
  local function entry(id, link)
    local suffix = link and tostring(link):match("item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:(%-?%d+)")
    if suffix == "0" then suffix = nil end
    local key = suffix and (id .. ":" .. suffix) or id
    out[key] = out[key] or { id = id, link = suffix and link or nil, sources = {} }
    return out[key]
  end
  for n, r in ipairs(GL.Profit:All()) do
    if n % 50 == 0 then GL.Yield() end -- (2.98.4) with the listing below it held one frame for 12.7 ms in the game
    local loc = instant(r.item)
    if loc and WEARABLE[loc] then table.insert(entry(r.item).sources, { kind = "Crafted", recipe = r }) end
  end
  -- listed first: a scan adds items while this job pauses, and walking a table that grows is not safe
  local market = GL.ListOf(GL:Market().items, true)
  for _, e in ipairs(market) do
    -- every item: in the game 50 of them (with their auction prices, TSM's too) took 17 ms
    GL.Yield()
    local loc = instant(e.itemID)
    if loc and WEARABLE[loc] then
      table.insert(entry(e.itemID, e.link).sources, { kind = "Auction", price = GL.AuctionPrice(e.itemID) or e.min, entry = e })
    end
  end
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  for id, list in pairs(GL.db.gear or {}) do
    for _, s in pairs(list) do
      if not s.faction or s.faction == faction then
        table.insert(entry(id, s.link).sources, s)
      end
    end
  end
  -- quest rewards, drops and vendors from Questie's database (when installed), near the level being looked at
  if GL.GearSources and GL.GearSources:Available() then
    for id, it in pairs(GL.GearSources:Near(self.level or (UnitLevel and UnitLevel("player")) or 60, self.ahead)) do
      local e = entry(id)
      local seen = {}
      for _, s in ipairs(e.sources) do seen[s.kind] = true end
      for _, s in ipairs(it.sources) do if not seen[s.kind] then table.insert(e.sources, s) end end
    end
  end
  -- 2.52.0: every classic piece of gear near this level from the planner's own database, with where it comes from
  -- (Questie's details win where it has them: it knows the quest chain and the spawn points)
  local DB = GL.ItemDB
  if DB and GL.ITEMDB and not Gear.noDB then
    local lvl = self.level or (UnitLevel and UnitLevel("player")) or 60
    local idx = DB.ByReq()
    for req = math.max(0, lvl - 20), lvl + (self.ahead or 0) do
      for _, id in ipairs(idx[req] or {}) do
        local rec = DB.Get(id)
        local srcs = DB.Sources(rec, faction)
        if #srcs > 0 then
          local e = entry(id)
          local seen = {}
          for _, s in ipairs(e.sources) do seen[s.kind .. (s.world and "w" or "")] = true end
          for _, s in ipairs(srcs) do if not seen[s.kind .. (s.world and "w" or "")] then table.insert(e.sources, s) end end
        end
      end
      GL.Yield()
    end
  end
  return out
end

local ORDER = { Quest = 1, Drop = 2, Vendor = 3, Auction = 4, Crafted = 5, Reputation = 6, PvP = 7 }

-- A small picture for each way to get an item, shown on its row
local CRAFT_ICON = { Blacksmithing = "Trade_BlackSmithing", Tailoring = "Trade_Tailoring", Leatherworking = "INV_Misc_ArmorKit_17",
                     Engineering = "Trade_Engineering", Enchanting = "Trade_Engraving", Alchemy = "Trade_Alchemy" }
function Gear.SourceIcon(s)
  if s.kind == "Quest" then return "quest", "Interface\\GossipFrame\\AvailableQuestIcon", "Quest reward" end
  if s.kind == "Vendor" then return "vendor", "Interface\\GossipFrame\\VendorGossipIcon", "Sold by a vendor" end
  if s.kind == "Auction" then return "auction", "Interface\\Icons\\INV_Misc_Coin_01", "On the auction house" end
  if s.kind == "Crafted" then
    local prof = s.recipe and s.recipe.prof
    return "craft", "Interface\\Icons\\" .. (CRAFT_ICON[prof] or "Trade_BlackSmithing"), (prof or "Crafted") .. " craft"
  end
  if s.kind == "Reputation" then return "rep", "Interface\\Icons\\INV_Shirt_GuildTabard_01", "Reputation reward" end
  if s.kind == "PvP" then return "pvp", "Interface\\Icons\\INV_BannerPVP_02", "PvP reward" end
  if s.world then return "world", "Interface\\Icons\\INV_Misc_Bag_10", "World drop" end
  if Gear.DungeonDrop(s) then return "dungeon", "Interface\\Icons\\INV_Misc_Head_Dragon_01", "Dungeon boss drop" end
  return "drop", "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", "Drops from a creature"
end
Gear.ORDER = ORDER

function Gear.Describe(s)
  if s.kind == "Auction" then return "Auction house, from " .. GL.Money(s.price, true) end
  if s.kind == "Crafted" and not s.recipe then return s.prof .. (s.skill > 0 and (" " .. s.skill) or "") .. " craft" .. (s.own and " (only the crafter can wear it)" or "") end
  if s.kind == "Reputation" then return s.stand .. " with " .. s.who end
  if s.kind == "PvP" then return s.rank and "PvP rank reward" or "PvP reward" end
  if s.kind == "Crafted" then return s.recipe.prof .. (s.recipe.skill > 0 and (" " .. s.recipe.skill) or "") .. " craft" end
  local zone = (s.zone and s.zone ~= "" and not tostring(s.who):find(s.zone, 1, true)) and (", " .. s.zone) or ""
  if s.kind == "Quest" then return "Quest: " .. s.who .. zone end
  if s.kind == "Vendor" then return (s.pvp and "PvP vendor " or "Sold by ") .. s.who .. zone .. (s.price and s.price > 0 and (" for " .. GL.Money(s.price, true)) or s.who == "Pix Xizzix" and " for Reals" or "") end
  if s.world then return "World drop: rare, from many creatures" end
  return "Dropped by " .. s.who .. zone
end

-- What it would cost to get it now, if gold can get it.
function Gear.Cost(sources)
  local best
  for _, s in ipairs(sources) do
    local c
    if s.kind == "Auction" or s.kind == "Vendor" then c = s.price
    elseif s.kind == "Crafted" and s.recipe then c = GL.Profit:Cost(s.recipe) end
    if c and (not best or c < best) then best = c end
  end
  return best
end

Gear.dirty = true
GL:On("ITEM_LOADED", function() if Gear.dirty ~= true and Gear.dirty ~= "prices" then Gear.dirty = "items" end end) -- only items arrived: may wait a moment
-- during a scan prices change every few seconds: the gear page catches up at most every 30 seconds (and fully at the end)
GL:On("DATA_CHANGED", function()
  if GL.Scanner and GL.Scanner.state ~= "idle" then
    if Gear.dirty ~= true then Gear.dirty = "prices" end
  else Gear.dirty = true end
end)
GL:On("RECIPES_CHANGED", function() Gear.dirty = true end)
GL:On("PLAYER_EQUIPMENT_CHANGED", function() Gear.dirty = true end)

-- Play-style filters (Best in Slot > Filters)
local function dungeonDrop(s) return s.kind == "Drop" and (s.dungeon or s.zoneId and GL.Nav and GL.Nav.IsDungeon(s.zoneId)) and true end
Gear.DungeonDrop = dungeonDrop
function Gear.Allowed(s)
  local set = GL.settings
  if set.gearDungeonOnly and not dungeonDrop(s) then return false end
  if set.gearNoDungeon and dungeonDrop(s) then return false end
  if set.gearBuyable and not (s.kind == "Vendor" or s.kind == "Auction" or s.kind == "Crafted") then return false end
  if set.gearZone then
    local here = GetRealZoneText and GetRealZoneText()
    if s.kind == "Auction" or s.kind == "Crafted" then return true end
    if not here or s.zone ~= here then return false end
  end
  return true
end
function Gear.FilterKey()
  local set = GL.settings
  return (set.gearDungeonOnly and "d" or "") .. (set.gearNoDungeon and "n" or "") .. (set.gearBuyable and "b" or "")
    .. (set.gearZone and ("z" .. tostring(GetRealZoneText and GetRealZoneText())) or "")
end

-- with no known items to compare against, a rough score per item level for these weights
function Gear.DefaultPerLevel(weights)
  local top = 0
  local W = Gear.WeightsFor(weights)
  if W then
    for _, k in ipairs({ "str", "agi", "int", "sp", "heal", "sta" }) do if (W[k] or 0) > top then top = W[k] end end
    return 0.45 * math.max(top, 0.5)
  end
  for name, w in pairs(weights) do if name ~= "ARMOR" and name ~= "DPS" and w > top then top = w end end
  return 0.45 * math.max(top, 0.5)
end

-- slot index -> ranked list; also how many items are still loading from the server
-- The Quest tab: quest rewards and dungeon drops, including gear up to AHEAD levels above you
Gear.AHEAD = 3
local function questTab(s) return s.kind == "Quest" or (s.kind == "Drop" and Gear.DungeonDrop(s)) end
Gear.QuestTab = questTab

Gear.ASK_TOP = 15
-- one item's score for a role: the game's stats when it has sent them, else the planner's database; on-hit and on-use
-- effects counted, random suffixes by their rolls, and a little less for armor below your best kind
function Gear.ItemScore(id, link, weights, level, class)
  local DB = GL.ItemDB
  local rec = DB and DB.Get(id)
  local score, source = 0, nil
  local suffix = link and tostring(link):match("item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:(%-?%d+)")
  if suffix == "0" or suffix == "" then suffix = nil end
  local live = link and Gear.Score(link, weights) or 0
  if rec and rec.random and not suffix then
    -- a drop: what its rolls give on average (the base item has no stats of its own but damage or armor)
    local avg = Gear.SuffixScore(rec, weights, level)
    if avg then score, source = avg, "suffix"
    else score, source = Gear.ScoreDB(rec, weights, level) + Gear.RandomGuess(rec, weights, level), "estimate" end
  elseif live > 0 then
    score, source = live, "game"
    if rec then
      local W = Gear.WeightsFor(weights, level)
      if W then score = score + Gear.EffectScore(rec.fx, W, level, rec) end
    end
  elseif rec then
    score, source = Gear.ScoreDB(rec, weights, level), "db"
  end
  if class and score > 0 then
    local loc, itemClass, sub = instant(id)
    if not loc and rec then loc, itemClass, sub = rec.inv, rec.class, rec.sub end
    score = score * Gear.Fit(class, level, loc, itemClass, sub)
  end
  return score, source, rec
end

function Gear:Rank(class, level, role, kind)
  self.level = level
  local ahead = Gear.AHEAD -- gear coming up in the next few levels is listed too
  self.ahead = ahead
  Gear.UseSpecs()
  local weights = (Gear.Roles[class][role] or Gear.Roles[class][1])[2]
  local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local lists, loading = {}, 0
  for i = 1, #self.Slots do lists[i] = {} end
  local all = {}
  for _, c in pairs(self:Candidates()) do all[#all + 1] = c end
  -- what happened to the items, step by step (/gl diagnose shows it)
  local funnel = { kind = kind, level = level, candidates = 0, usable = 0, loaded = 0, estimated = 0, scored = 0, tooHigh = 0, noStats = 0, db = 0 }
  self.funnel = funnel
  local estimate = {}   -- items neither the game nor the database knows the stats of: scored by item level for now
  local ratios = {}     -- score per item level of the items we do know, to put the others on the same scale
  local OH = 14
  local Wl = Gear.WeightsFor(weights, level)
  local function add(item, loc)
    for i, slot in ipairs(self.Slots) do
      if slot[3][loc] and (i ~= OH or Gear.OffHandOK(class, loc)) then
        local it = item
        -- a weapon in the off hand hits for less: its damage counts with the off-hand weight
        if i == OH and Wl and (loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONOFFHAND") and item.score then
          local dps, sub = Gear.ItemDps(item.id, item.link)
          if dps > 0 then
            it = {}
            for k, v in pairs(item) do it[k] = v end
            it.score = item.score + dps * (Gear.DpsWeight(Wl, sub, true) - Gear.DpsWeight(Wl, sub))
          end
        end
        table.insert(lists[i], it)
      end
    end
  end
  local Src = GL.GearSources
  local DB = GL.ItemDB
  for _, c in ipairs(all) do
    GL.Yield()
    local sources = {}
    for _, s in ipairs(c.sources) do
      local fits = kind == "All" or (kind == "Quest" and questTab(s)) or (kind ~= "Quest" and s.kind == kind)
      if fits and Gear.Allowed(s) then sources[#sources + 1] = s end
    end
    if #sources > 0 then funnel.candidates = funnel.candidates + 1 end
    if #sources > 0 and Gear.CanUse(class, level + ahead, c.id) then
      funnel.usable = funnel.usable + 1
      table.sort(sources, function(a, b) return ORDER[a.kind] < ORDER[b.kind] end)
      local rec = DB and DB.Get(c.id)
      local loc = instant(c.id) or (rec and rec.inv)
      local name, link, quality, ilvl, minLevel = getInfo(c.link or c.id)
      local qdb = Src and Src.items and Src.items[c.id]
      if not name and rec and not rec.live then
        -- the game hasn't sent it yet, but the database knows its stats: ranked for real straight away
        if (rec.req or 0) <= level + ahead then
          local score, how = Gear.ItemScore(c.id, nil, weights, level, class)
          if score > 0 then
            funnel.db = funnel.db + 1
            if rec.ilvl > 0 then ratios[#ratios + 1] = score / rec.ilvl end
            add({ id = c.id, name = rec.name or ("Item " .. c.id), link = nil, quality = rec.quality, minLevel = rec.req, ilvl = rec.ilvl,
              score = score, sources = sources, soon = rec.req > level or nil, fromDB = true, random = rec.random or nil,
              estimated = how == "estimate" or nil, inv = rec.inv }, loc)
          end
        else funnel.tooHigh = funnel.tooHigh + 1 end
      elseif not name then
        -- with Questie's guess it can wait: only the ones that could make a top 10 are asked for (below)
        if not (qdb and qdb.name) then GL.Load(c.id); if GL.waiting[c.id] then loading = loading + 1 end end
        -- not loaded yet: Questie knows its name and item level; required level is about item level - 5
        if qdb and qdb.name and qdb.ilvl and qdb.ilvl > 0 then
          local req = (qdb.req and qdb.req > 0) and qdb.req or math.max(1, qdb.ilvl - 5)
          if req <= level + ahead then
            estimate[#estimate + 1] = { loc = loc, item = { id = c.id, name = qdb.name, link = nil, quality = 2, minLevel = req, ilvl = qdb.ilvl,
              sources = sources, estimated = true, soon = req > level or nil, inv = loc } }
          else funnel.tooHigh = funnel.tooHigh + 1 end
        end
      elseif (minLevel or 0) <= level + ahead then
        funnel.loaded = funnel.loaded + 1
        local score, how = Gear.ItemScore(c.id, c.link or link, weights, level, class)
        if score > 0 then
          funnel.scored = funnel.scored + 1
          if ilvl and ilvl > 0 and how ~= "estimate" then ratios[#ratios + 1] = score / ilvl end
          add({ id = c.id, link = c.link or link, name = (c.link and c.link:match("%[(.-)%]")) or name,
                quality = quality or 1, minLevel = minLevel or 0, ilvl = ilvl, score = score, sources = sources,
                soon = (minLevel or 0) > level or nil, random = rec and rec.random and not c.link or nil,
                estimated = how == "estimate" or nil, inv = loc }, loc)
        elseif ilvl and ilvl > 0 and (qdb or rec) then
          -- the game gave no stats for it (some clients don't for items you haven't seen): judge it by item level
          funnel.noStats = funnel.noStats + 1
          estimate[#estimate + 1] = { loc = loc, item = { id = c.id, link = link, name = name, quality = quality or 1, minLevel = minLevel or 0,
            ilvl = ilvl, sources = sources, estimated = true, soon = (minLevel or 0) > level or nil, inv = loc } }
        end
      else funnel.tooHigh = funnel.tooHigh + 1 end
    end
  end
  -- estimated items: item level times the typical score per item level of what we do know
  table.sort(ratios)
  local per = ratios[math.ceil(#ratios / 2)] or Gear.DefaultPerLevel(weights)
  for _, e in ipairs(estimate) do
    local q = e.item.quality or 2
    e.item.score = e.item.ilvl * per * (q >= 3 and 1.15 or q <= 1 and 0.6 or 1)
    funnel.estimated = funnel.estimated + 1
    add(e.item, e.loc)
  end
  local counted = {}
  for i, slot in ipairs(self.Slots) do
    -- compare with what is worn; for rings and trinkets, the weaker of the two
    local worn, wornLink
    for _, inv in ipairs(slot[2]) do
      local link = GetInventoryItemLink and GetInventoryItemLink("player", inv)
      local id = link and tonumber(tostring(link):match("item:(%d+)"))
      local score = link and Gear.ItemScore(id, link, weights, level, class) or 0
      if not worn or score < worn then worn, wornLink = score, link end
    end
    lists[i].worn, lists[i].wornLink = worn or 0, wornLink
  end
  -- 2.52.0: a one-hander is only half of what goes in your hands. Main hand items are ranked with the best off hand
  -- (shield, held item or second weapon) you could carry with them; a two-hander stands alone.
  local MH = 13
  local function top(list)
    local best
    for _, it in ipairs(list) do if not it.soon and (not best or it.score > best.score) then best = it end end
    return best
  end
  local bestOH = top(lists[OH])
  local secondOH
  for _, it in ipairs(lists[OH]) do
    if not it.soon and bestOH and it.id ~= bestOH.id and (not secondOH or it.score > secondOH.score) then secondOH = it end
  end
  local function twoHand(it) return it.inv == "INVTYPE_2HWEAPON" end
  for _, it in ipairs(lists[MH]) do
    it.solo = it.solo or it.score
    -- (the same weapon can't be in both hands unless you get two: then the next best off hand)
    local oh = bestOH and bestOH.id == it.id and secondOH or bestOH
    if not twoHand(it) and oh then it.score, it.withOH = it.solo + oh.score, oh end
  end
  do
    local mhLink = GetInventoryItemLink and GetInventoryItemLink("player", 16)
    local mhLoc = mhLink and instant(tonumber(tostring(mhLink):match("item:(%d+)")) or 0)
    lists[MH].wornSolo = lists[MH].worn
    if mhLoc ~= "INVTYPE_2HWEAPON" then
      -- worn: your main hand plus what you hold in the other hand now (or the best off hand, for a two-hander's slot)
      lists[MH].worn = (lists[MH].worn or 0) + (lists[OH].worn or 0)
    end
  end
  for i in ipairs(self.Slots) do
    GL.Sort(lists[i], function(a, b)
      if a.score ~= b.score then return a.score > b.score end
      return a.id < b.id
    end)
    -- ask the server for items near the top first (for their exact WoW Forever stats); the rest only if they climb up
    for k = 1, math.min(#lists[i], Gear.ASK_TOP) do
      local it = lists[i][k]
      if not it.link then
        GL.Load(it.id)
        if it.estimated and GL.waiting[it.id] and not counted[it.id] then counted[it.id] = true; loading = loading + 1 end
      end
    end
  end
  local mhTop = lists[MH][1]
  lists[OH].twoHander = mhTop and twoHand(mhTop) and not mhTop.soon or nil
  return lists, loading
end
