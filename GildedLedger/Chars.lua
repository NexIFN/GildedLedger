-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Every character you log in with: level, class, gold, bags, rest and professions, kept so the Alts page
-- (and the Home page's gold chart) can show them all. Updated as things change, and on logout.
local _, GL = ...
local Chars = {}
GL.Chars = Chars

function Chars.Key()
  if GL.db and GL.db.chars then GL.MyEntry(GL.db.chars) end
  return GL.CharKey()
end
function Chars:All() GL.db.chars = GL.db.chars or {}; return GL.db.chars end
function Chars:Me()
  local all, key = self:All(), self.Key()
  all[key] = all[key] or { days = {} }
  return all[key], key
end

local function bags()
  local C = C_Container or {}
  local slots = C.GetContainerNumSlots or GetContainerNumSlots
  local free = C.GetContainerNumFreeSlots or GetContainerNumFreeSlots
  local total, open = 0, 0
  if not slots then return nil end
  for _, b in ipairs(GL.QoL.CarriedBags()) do
    local n = slots(b) or 0
    total = total + n
    if free then open = open + (select(1, free(b)) or 0) end
  end
  return open, total
end

local PROF_ICON = { Alchemy = "Trade_Alchemy", Blacksmithing = "Trade_BlackSmithing", Enchanting = "Trade_Engraving",
  Engineering = "Trade_Engineering", Leatherworking = "INV_Misc_ArmorKit_17", Tailoring = "Trade_Tailoring", Mining = "Trade_Mining",
  Herbalism = "Spell_Nature_NatureTouchGrow", Skinning = "INV_Misc_Pelt_Wolf_01", Fishing = "Trade_Fishing",
  Cooking = "INV_Misc_Food_15", ["First Aid"] = "Spell_Holy_SealOfSacrifice", Jewelcrafting = "INV_Misc_Gem_01" }
Chars.PROF_ICON = PROF_ICON

function Chars.Professions()
  local out = {}
  if not (GetProfessions and GetProfessionInfo) then return out end
  local list = { GetProfessions() }
  for i = 1, 6 do
    if list[i] then
      local name, icon, rank, max = GetProfessionInfo(list[i])
      if name then out[#out + 1] = { name = name, rank = rank or 0, max = max or 0, icon = icon } end
    end
  end
  return out
end

-- equipped gear's average durability, 0-100 (nil when nothing has durability)
function Chars.Durability()
  if not GetInventoryItemDurability then return nil end
  local have, max = 0, 0
  for slot = 1, 18 do
    local cur, top = GetInventoryItemDurability(slot)
    if cur and top and top > 0 then have, max = have + cur, max + top end
  end
  return max > 0 and math.floor(have / max * 100 + 0.5) or nil
end

local function today() return date("%Y-%m-%d") end

function Chars:Update()
  if not GL.db then return end
  local c = self:Me()
  c.name, c.realm = GL.CharName(), GetRealmName and GetRealmName()
  c.level = UnitLevel and UnitLevel("player") or c.level
  if UnitClass then c.class, c.classFile = UnitClass("player") end
  if UnitRace then c.race = UnitRace("player") end
  c.faction = UnitFactionGroup and UnitFactionGroup("player") or c.faction
  c.zone = (GetRealZoneText and GetRealZoneText()) or c.zone
  c.gold = GetMoney and GetMoney() or c.gold
  if UnitXP then c.xp, c.xpMax = UnitXP("player"), UnitXPMax("player") end
  c.rested = GetXPExhaustion and GetXPExhaustion() or 0
  c.resting = IsResting and IsResting() or false
  c.free, c.slots = bags()
  local profs = self.Professions()
  if #profs > 0 then c.profs = profs end
  c.seen = time()
  c.days = c.days or {}
  if (c.gold or 0) > 0 then for d, g in pairs(c.days) do if g == 0 then c.days[d] = nil end end end -- (left by that)
  c.days[today()] = c.gold
  -- two weeks of daily gold is plenty
  local keep = {}
  for d in pairs(c.days) do keep[#keep + 1] = d end
  table.sort(keep)
  for i = 1, #keep - 14 do c.days[keep[i]] = nil end
end

-- Rest builds while you're away: 5% of a level per 8 hours in an inn or city, a quarter of that outside;
-- at most 150%. Returns percent and whether it is an estimate (another character).
function Chars.RestedPercent(c, mine)
  if not (c.xpMax and c.xpMax > 0) then return nil end
  local pct = (c.rested or 0) / c.xpMax * 100
  if mine or not c.seen then return math.min(pct, 150), false end
  local hours = (time() - c.seen) / 3600
  pct = pct + hours / 8 * 5 * (c.resting and 1 or 0.25)
  return math.min(pct, 150), true
end

-- what the crafting materials a character holds (bags and bank) are worth now
function Chars.MaterialsWorth(key)
  local inv = GL.db.inv and GL.db.inv[key]
  if not inv then return nil end
  local total = 0
  for id, n in pairs(inv.counts or {}) do
    local p = GL.AuctionPrice(id) or (select(5, GL.ItemInfo(id)))
    if p then total = total + p * n end
  end
  return total
end

-- gold at the end of each of the last n days (today last), carrying the last known value forward
function Chars.GoldDays(c, n)
  local out = {}
  local days = c.days or {}
  -- the value before the window starts, so the first day has something to compare with
  local start = time() - (n - 1) * 86400
  local first = date("%Y-%m-%d", start)
  local before
  for d, v in pairs(days) do if d < first and (not before or d > before[1]) then before = { d, v } end end
  local last = before and before[2]
  local prev = last
  for i = n - 1, 0, -1 do
    local t = time() - i * 86400
    local d = date("%Y-%m-%d", t)
    local v = days[d] or last
    out[#out + 1] = { day = tonumber(date("%d", t)), gold = v, change = (v and prev) and (v - prev) or 0, today = i == 0 }
    prev, last = v or prev, v or last
  end
  return out
end

function Chars:Forget(key) if key ~= self.Key() then self:All()[key] = nil end end

local pending
local function soon()
  if pending or not GL.db then return end
  pending = true
  C_Timer.After(1, function() pending = false; Chars:Update(); GL:Fire("CHARS_CHANGED") end)
end
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_MONEY", "BAG_UPDATE_DELAYED", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP",
                     "ZONE_CHANGED_NEW_AREA", "SKILL_LINES_CHANGED", "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING", "TRADE_SKILL_LIST_UPDATE" }) do
  GL:On(e, soon)
end
GL:On("READY", soon)
-- (nothing is read at logout: on a real quit the character has already left the world and the game answers 0 gold and 0 XP,
-- which is what an alt then showed until 2.93.0)
