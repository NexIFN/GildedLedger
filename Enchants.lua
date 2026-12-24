-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Enchants for your gear: for every slot, the enchants, armor kits, scopes, spurs, arcanums and shoulder enchants that
-- fit what you wear (Data\Enchants.lua), ranked with the stat weights of your spec (Data\GearWeights.lua), with what you
-- have on it now and how to get each one. Effects without plain stats (Crusader, Fiery Weapon ...) are listed, not scored.
local _, GL = ...
local EN = {}
GL.Enchants = EN
local Gear = GL.Gear

local INV = { INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_BODY = 4, INVTYPE_CHEST = 5, INVTYPE_WAIST = 6,
  INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_FINGER = 11, INVTYPE_TRINKET = 12,
  INVTYPE_WEAPON = 13, INVTYPE_SHIELD = 14, INVTYPE_RANGED = 15, INVTYPE_CLOAK = 16, INVTYPE_2HWEAPON = 17, INVTYPE_ROBE = 20,
  INVTYPE_WEAPONMAINHAND = 21, INVTYPE_WEAPONOFFHAND = 22, INVTYPE_HOLDABLE = 23, INVTYPE_THROWN = 25, INVTYPE_RANGEDRIGHT = 26 }
-- { label, inventory slot, item class and inventory type to assume when the slot is empty }
EN.SLOTS = {
  { "Head", 1, 4, 1 }, { "Neck", 2, 4, 2 }, { "Shoulder", 3, 4, 3 }, { "Back", 15, 4, 16 }, { "Chest", 5, 4, 5 },
  { "Wrist", 9, 4, 9 }, { "Hands", 10, 4, 10 }, { "Legs", 7, 4, 7 }, { "Feet", 8, 4, 8 },
  { "Main hand", 16, 2, 13 }, { "Off hand", 17, 4, 14 }, { "Ranged", 18, 2, 15 },
}

local function band(a, b)
  if bit and bit.band then return bit.band(a, b) end
  local r, p = 0, 1
  while a > 0 and b > 0 do
    if a % 2 == 1 and b % 2 == 1 then r = r + p end
    a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
  end
  return r
end
-- does an option fit an item (class, inventory type, subclass)?
function EN.Fits(opt, class, inv, sub)
  if opt.c and class and opt.c ~= class then return false end
  if opt.t and opt.t ~= 0 and inv and band(opt.t, 2 ^ inv) == 0 then return false end
  if opt.m and opt.m ~= 0 then
    if sub then
      if band(opt.m, 2 ^ sub) == 0 then return false end
    elseif class == 4 and band(opt.m, 31) == 0 then return false end -- an empty armor slot: not shield-only ones
  end
  return true
end

local function knows(spell)
  if not spell then return false end
  if IsPlayerSpell and IsPlayerSpell(spell) then return true end
  return IsSpellKnown and IsSpellKnown(spell) or false
end
-- how to get an option: text, and whether you can do it yourself
function EN.HowTo(o)
  if o.src then return o.src, false end
  if knows(o.s) then return "You can make it" .. (o.i and "" or " (enchant it yourself)"), true end
  local price = o.i and GL.AuctionPrice and GL.AuctionPrice(o.i)
  local who = ("%s %d"):format(o.p or "Crafted", o.req or 1)
  if price then return ("%s, or the auction house for %s"):format(who, GL.Money(price, true)), false end
  if o.p == "Enchanting" then return ("Ask an enchanter (%s)"):format(who), false end
  return who, false
end

-- the item in a slot: id, class, inventory type, subclass, enchant ID on it
function EN.Worn(slot)
  local id = GetInventoryItemID and GetInventoryItemID("player", slot[2])
  local link = GetInventoryItemLink and GetInventoryItemLink("player", slot[2])
  local ench = link and tonumber(link:match("item:%d+:(%d+)"))
  if ench == 0 then ench = nil end
  if not id then return nil, slot[3], slot[4], nil, nil end
  local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local _, _, _, loc, _, class, sub
  if fn then _, _, _, loc, _, class, sub = fn(id) end
  return id, class or slot[3], INV[loc or ""] or slot[4], sub, ench, link
end

-- every slot: { slot, item, current = { id, text, score }, options = { { opt, score, text, special } } best first }
function EN.Plan(role)
  role = role or (GL.Upgrades and GL.Upgrades.Role())
  local weights = role and role[2]
  local out = {}
  for _, slot in ipairs(EN.SLOTS) do
    local id, class, inv, sub, ench, link = EN.Worn(slot)
    -- an empty off hand: nothing to plan unless you carry a shield or an off-hand item
    if not (slot[1] == "Off hand" and not id) then
      local opts, seen = {}, {}
      for _, o in ipairs(GL.ENCHANT_OPTIONS or {}) do
        if o.st ~= 0 and EN.Fits(o, class, inv, sub) and not seen[o.n] then
          seen[o.n] = true
          local e = GL.ENCHANTS and GL.ENCHANTS[o.e]
          if e then
            local score = weights and Gear.ScoreStats(e[2], weights) or 0
            opts[#opts + 1] = { opt = o, score = score, text = e[1], special = e[3] == true }
          end
        end
      end
      table.sort(opts, function(a, b)
        if a.special ~= b.special then return not a.special end
        if a.score ~= b.score then return a.score > b.score end
        return (a.opt.req or 0) < (b.opt.req or 0)
      end)
      local cur
      if ench then
        local e = GL.ENCHANTS and GL.ENCHANTS[ench]
        cur = { id = ench, text = e and e[1] or ("enchant " .. ench), score = e and weights and Gear.ScoreStats(e[2], weights) or 0 }
      end
      out[#out + 1] = { slot = slot, item = id, link = link, current = cur, options = opts }
    end
  end
  return out
end

-- Up next: slots with nothing on them that you could enchant yourself
GL:On("READY", function()
  if not (GL.Agenda and GL.Agenda.sources) then return end
  table.insert(GL.Agenda.sources, function()
    local n = 0
    for _, r in ipairs(EN.Plan()) do
      local best = r.options[1]
      if r.item and not r.current and best and best.score > 0 and select(2, EN.HowTo(best.opt)) then n = n + 1 end
    end
    if n <= 0 then return nil end
    return { icon = "Interface\\Icons\\Trade_Engraving", text = ("%d slot%s you can enchant yourself"):format(n, n == 1 and "" or "s"),
      sub = "Nothing on them yet. See Gear > Enchants.", go = function() GL.UI:Show("enchants") end, prio = 40 }
  end)
end)
