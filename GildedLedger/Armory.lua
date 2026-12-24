-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Armory: item sets for your class with their bonuses and where each piece comes from (Data\Armory.lua), every
-- reputation's rewards with what your standing allows and its quartermasters, and cheap upgrades - Bind on Equip gear
-- on the auction house that beats what you wear (Data\BoeItems.lua).
local _, GL = ...
local AR = {}
GL.Armory = AR

local GROUP = { raid = 1, dungeon = 2, world = 3, crafted = 4, pvp = 5 }
AR.GROUP_NAME = { raid = "Raid sets", dungeon = "Dungeon sets", world = "World sets", crafted = "Crafted sets", pvp = "PvP sets" }
local function side() return UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A" end

local function worn()
  local w = {}
  for slot = 1, 19 do local id = GetInventoryItemID and GetInventoryItemID("player", slot); if id then w[id] = true end end
  return w
end
function AR.Has(id, w) return (w and w[id]) or GL.Owned(id) > 0 end

-- the sets your class can wear (not the ones Forever doesn't have yet)
function AR.Sets()
  local _, class = UnitClass("player")
  local w = worn()
  local out = {}
  for _, s in ipairs(GL.ARMORY_SETS or {}) do
    local mine = not s.cls
    for _, c in ipairs(s.cls or {}) do if c == class then mine = true end end
    if mine and s.st ~= 0 and (not s.side or s.side == side()) then
      local have = 0
      for _, it in ipairs(s.i or {}) do if AR.Has(it[1], w) then have = have + 1 end end
      out[#out + 1] = { set = s, have = have, of = #(s.i or {}) }
    end
  end
  table.sort(out, function(a, b)
    local ga, gb = GROUP[a.set.g] or 9, GROUP[b.set.g] or 9
    if ga ~= gb then return ga < gb end
    if (a.set.lv or 0) ~= (b.set.lv or 0) then return (a.set.lv or 0) > (b.set.lv or 0) end
    return a.set.n < b.set.n
  end)
  return out
end

AR.STANDING = { [4] = "Friendly", [5] = "Honored", [6] = "Revered", [7] = "Exalted", [8] = "Exalted" }
function AR.Standing(faction)
  if not GetFactionInfoByID then return nil end
  local ok, name, _, standing = pcall(GetFactionInfoByID, faction)
  if ok and name then return standing end
end
-- the reputations on your side with rewards
function AR.Reps()
  local out = {}
  for _, f in ipairs(GL.ARMORY_REPUTATION or {}) do
    if f.st ~= 0 and (not f.side or f.side == side()) then
      local st = AR.Standing(f.id)
      local can = 0
      for _, it in ipairs(f.i or {}) do if st and st >= (it[6] or 4) then can = can + 1 end end
      out[#out + 1] = { rep = f, standing = st, can = can }
    end
  end
  table.sort(out, function(a, b) return a.rep.n < b.rep.n end)
  return out
end
function AR.Vendors(f)
  local pts = {}
  for _, v in ipairs(f.v or {}) do if v[3] and v[4] then pts[#pts + 1] = { map = v[3], x = v[4] / 100, y = v[5] / 100, label = v[2] } end end
  return pts
end

-- Bind on Equip gear on the auction house that is an upgrade for you, best gain first:
-- { id, price, pct (better than what you wear, 100 for an empty slot), req, line }
function AR.Cheap(limit)
  local list = GL.BOE_ITEMS or {}
  local level = UnitLevel and UnitLevel("player") or 1
  local out = {}
  for i = 1, #list - 1, 2 do
    local id, req = list[i], list[i + 1]
    if req <= level + 2 and req >= level - 12 then
      local price = GL.AuctionPrice and GL.AuctionPrice(id)
      if price then
        local link = select(2, GL.ItemInfo(id))
        if not link then GL.Load(id)
        else
          local score, wornScore = GL.Upgrades.Compare(link)
          if score and score > (wornScore or 0) then
            local pct = wornScore and wornScore > 0 and math.floor((score - wornScore) / wornScore * 100 + 0.5) or 100
            if pct >= 3 then out[#out + 1] = { id = id, price = price, pct = pct, req = req, link = link } end
          end
        end
      end
    end
  end
  -- most gain for the gold: percent per gold, then the bigger gain
  table.sort(out, function(a, b)
    local ea, eb = a.pct / math.max(1, a.price / 10000), b.pct / math.max(1, b.price / 10000)
    if math.abs(ea - eb) > 1e-9 then return ea > eb end
    return a.pct > b.pct
  end)
  for i = #out, (limit or 60) + 1, -1 do out[i] = nil end
  return out
end
