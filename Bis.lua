-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The WoW Forever BiS lists (Data\BisLists.lua: per class, spec and list - pre-raid and Tier 1 - the pick of each slot and
-- its alternatives): a line in item tooltips ("BiS: Fury pre-raid", "#3 for Arms T1"), the guide's enchant per slot for
-- the Enchants page. Helpers: "BiS lists in item tooltips" (qTipBis).
local _, GL = ...
local B = {}
GL.Bis = B
GL.defaults.qTipBis = true

-- Geared Forever's spec names (the gear roles) -> the lists' names
local SPEC = { ["Feral (Cat)"] = "Feral DPS", ["Feral (Bear)"] = "Feral Tank" }
function B.ListSpec(spec) return SPEC[spec] or spec end
local LIST = { preraid = "pre-raid", t1 = "T1" }
B.LIST = LIST

local index = {}
-- item -> { { spec, list, slot, rank } } for a class (rank 1 = the pick)
function B.Index(class)
  if index[class] then return index[class] end
  local out = {}
  for spec, lists in pairs(GL.BIS_LISTS and GL.BIS_LISTS[class] or {}) do
    for list, slots in pairs(lists) do
      for slot, ids in pairs(slots) do
        for i, id in ipairs(ids) do
          local item = math.abs(id)
          out[item] = out[item] or {}
          table.insert(out[item], { spec = spec, list = list, slot = slot, rank = id < 0 and 1 or i })
        end
      end
    end
  end
  index[class] = out
  return out
end
-- the tooltip line for an item: your spec's entry first, then others of your class
function B.Line(id)
  local _, class = UnitClass("player")
  local hits = B.Index(class)[id]
  if not hits then return nil end
  local role = GL.Upgrades and GL.Upgrades.Role()
  local mine = role and B.ListSpec(role[1])
  table.sort(hits, function(a, b)
    if (a.spec == mine) ~= (b.spec == mine) then return a.spec == mine end
    if a.rank ~= b.rank then return a.rank < b.rank end
    return a.list > b.list
  end)
  local parts, seen = {}, {}
  for _, h in ipairs(hits) do
    local key = h.spec .. h.list
    if not seen[key] and #parts < 2 then
      seen[key] = true
      parts[#parts + 1] = (h.rank == 1 and "|cff73e68cBiS|r %s %s" or "#" .. h.rank .. " for %s %s"):format(h.spec, LIST[h.list] or h.list)
    end
  end
  return { "BiS list", table.concat(parts, ", ") }
end
GL.MarketInfo.extraLines[#GL.MarketInfo.extraLines + 1] = function(id, link, lines)
  if not (GL.QoL and GL.QoL.Get("qTipBis")) or not id then return end
  local l = B.Line(id)
  if l then lines[#lines + 1] = l end
end

-- the guide's enchant for a slot of your spec: option (Data\Enchants.lua) or { n = name }
local SLOTKEY = { Head = "head", Neck = "neck", Shoulder = "shoulder", Back = "back", Chest = "chest", Wrist = "wrist", Hands = "hands",
  Legs = "legs", Feet = "feet", ["Main hand"] = "weapon", ["Off hand"] = "offhand", Ranged = "ranged" }
function B.EnchantPick(slotLabel, spec, list)
  local _, class = UnitClass("player")
  local E = GL.BIS_ENCHANTS and GL.BIS_ENCHANTS[class]
  local s = E and E[B.ListSpec(spec or "")]
  local l = s and (s[list or "preraid"] or s.preraid)
  local pick = l and l[SLOTKEY[slotLabel] or ""]
  if not pick then return nil end
  for _, o in ipairs(GL.ENCHANT_OPTIONS or {}) do if o.e == pick[1] and (o.s == pick[2] or not o.s) then return o end end
  for _, o in ipairs(GL.ENCHANT_OPTIONS or {}) do if o.e == pick[1] then return o end end
  local e = GL.ENCHANTS and GL.ENCHANTS[pick[1]]
  return e and { n = e[1], e = pick[1] } or nil
end
