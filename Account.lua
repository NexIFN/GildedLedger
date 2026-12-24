-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Everything your characters own, kept when you play each of them: every item in the bags and the bank, what they wear,
-- and their reputations. Item tooltips then show who has how many ("Your characters: Flint 12 (bank 8), Mule 40"), the
-- Alts page shows each character's reputations and gear, and the search box finds an item on any character.
-- (After OneForAll's Characters.lua: the bank is read only while it is open - its slots can read empty after it closed.)
local _, GL = ...
local AC = {}
GL.Account = AC
local Q = GL.QoL

local function store()
  GL.db.account = GL.db.account or {}
  return GL.MyEntry(GL.db.account, function() return { bags = {}, bank = {}, gear = {}, rep = {} } end)
end
AC.Mine = store


local function readBags(list)
  local out = {}
  for _, bag in ipairs(list) do
    for slot = 1, Q.NumSlots(bag) do
      local link, count, _, _, _, id = Q.Slot(bag, slot)
      id = id or (link and tonumber(tostring(link):match("item:(%d+)")))
      if id then out[id] = (out[id] or 0) + (count or 1) end
    end
  end
  return out
end

function AC.ReadBags()
  local list = Q.CarriedBags()
  local s = store()
  s.bags = readBags(list)
  s.faction = UnitFactionGroup and UnitFactionGroup("player") or s.faction
  s.class = select(2, UnitClass("player"))
end
function AC.ReadBank()
  store().bank = readBags(Q.BankBags())
  store().bankAt = time()
end
function AC.ReadGear()
  local g = {}
  for slot = 1, 19 do
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    if link then g[slot] = link:match("|H(item:[^|]+)|h") or link end
  end
  store().gear = g
end
function AC.ReadRep()
  if not (GetNumFactions and GetFactionInfo) then return end
  local out = {}
  for i = 1, GetNumFactions() or 0 do
    local name, _, standing, barMin, barMax, value, _, _, isHeader, _, hasRep = GetFactionInfo(i)
    if name and (not isHeader or hasRep) and standing then
      out[#out + 1] = { n = name, st = standing, v = (value or 0) - (barMin or 0), m = (barMax or 0) - (barMin or 0) }
    end
  end
  if #out > 0 then store().rep = out end
end

-- who owns an item: { { name, bags, bank, class, me } ... }, total
function AC.Owners(id)
  local out, total = {}, 0
  local me = GL.CharKey()
  local side = UnitFactionGroup and UnitFactionGroup("player")
  for key, s in pairs(GL.db.account or {}) do
    local bags, bank = s.bags and s.bags[id] or 0, s.bank and s.bank[id] or 0
    if key == me then bags = math.max(0, (GL.Owned(id) or 0) - bank) end
    if bags + bank > 0 and (not s.faction or not side or s.faction == side) then
      local c = GL.db.chars and GL.db.chars[key]
      out[#out + 1] = { name = (c and c.name) or tostring(key):match("^[^-]+") or "?", bags = bags, bank = bank,
        class = s.class or (c and c.classFile), me = key == me }
      total = total + bags + bank
    end
  end
  table.sort(out, function(a, b) if a.me ~= b.me then return a.me end return a.bags + a.bank > b.bags + b.bank end)
  return out, total
end

-- the tooltip line
table.insert(GL.MarketInfo.extraLines, function(id, _, lines)
  if not Q.Get("qTipOwners") or not id then return end
  local owners, total = AC.Owners(id)
  if #owners == 0 or (#owners == 1 and owners[1].me and owners[1].bank == 0) then return end
  local parts = {}
  for i, o in ipairs(owners) do
    if i > 4 then parts[#parts + 1] = ("+%d more"):format(#owners - 4); break end
    local c = o.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[o.class]
    local name = c and c.colorStr and ("|c%s%s|r"):format(c.colorStr, o.name) or o.name
    parts[#parts + 1] = ("%s %d%s"):format(name, o.bags + o.bank, o.bank > 0 and (" |cffb39e7d(bank %d)|r"):format(o.bank) or "")
  end
  lines[#lines + 1] = { ("Owned (%d)"):format(total), table.concat(parts, ", ") }
end)

-- when things change: bags after a short pause, the bank while it is open, gear and reputation as they change
local pending
local function soon()
  if pending then return end
  pending = true
  C_Timer.After(2, function()
    pending = false
    pcall(AC.ReadBags)
    if AC.bankOpen then pcall(AC.ReadBank) end
  end)
end
GL.Register("BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "UPDATE_FACTION")
GL:On("BAG_UPDATE_DELAYED", soon)
GL:On("BANKFRAME_OPENED", function() AC.bankOpen = true; pcall(AC.ReadBank) end)
GL:On("PLAYERBANKSLOTS_CHANGED", function() if AC.bankOpen then soon() end end)
GL:On("BANKFRAME_CLOSED", function() AC.bankOpen = false end)
GL:On("PLAYER_EQUIPMENT_CHANGED", function() pcall(AC.ReadGear) end)
GL:On("UPDATE_FACTION", function() C_Timer.After(1, function() pcall(AC.ReadRep) end) end)
GL:On("READY", function() C_Timer.After(5, function() pcall(AC.ReadBags); pcall(AC.ReadGear); pcall(AC.ReadRep) end) end)

-- standing names
AC.STANDING = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
