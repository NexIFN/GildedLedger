-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- How gear variants are filed (item level, random suffix, bonus IDs), from an item link.
-- (This file once held the "full list" scan, C_AuctionHouse.ReplicateItems. It froze the game for seconds as the
-- list arrived, so since 2.24 scans are page by page only; the variant keys stay for the sell window.)
local _, GL = ...
local FS = { token = 0 }
GL.FullScan = FS
local function itemLevel(link)
  local fn = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
  return fn and fn(link) or 0
end

-- Gear is filed per variant: item level, random suffix, and any bonus IDs ("of the Eagle" on some clients).
function FS.Variant(link, id)
  local s = type(link) == "string" and link:match("item:[%-%d:]+")
  if not s then return end
  local f = {}
  for v in (s .. ":"):gmatch("([^:]*):") do f[#f + 1] = v end
  local suffix = tonumber(f[8]) or 0
  local bonuses = {}
  for i = 1, tonumber(f[14]) or 0 do bonuses[#bonuses + 1] = f[14 + i] or "" end
  local ilvl = itemLevel(link) or 0
  local base = { itemID = id, itemLevel = ilvl, itemSuffix = suffix, battlePetSpeciesID = 0 }
  if #bonuses == 0 then return GL.Key(base), base end
  -- the auction house's item keys don't carry bonus IDs, so this one is looked up by name when bought
  base.needsKey = true
  return GL.Key(base) .. ":b" .. table.concat(bonuses, "."), base
end

