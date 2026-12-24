-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Where a crafting reagent comes from: the nearest vendor that sells it on your side, the mobs that drop it, the node it's
-- gathered from, where it's fished, skinned or disenchanted. A tooltip line on every reagent ("Get it"), and GoTo for the
-- Shopping List's vendor items. Data\ReagentSources.lua and Data\VendorReagents.lua (OneForAll / QuestieDB Forever and
-- Wowhead Forever, GPL-3).
local _, GL = ...
local RG = {}
GL.Reagents = RG
local Q = GL.QoL
GL.defaults.qTipSource = true

local function side() return UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A" end
local function mapName(m) local i = m and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m); return i and i.name or nil end

-- vendors on your side that sell an item: { { name, point } }
function RG.Vendors(id)
  local out, seen = {}, {}
  local src = GL.REAGENT_SOURCES and GL.REAGENT_SOURCES[id]
  local function add(name, map, x, y, sides)
    if not name or seen[name] then return end
    if sides and sides ~= "" and sides ~= "AH" and not tostring(sides):find(side(), 1, true) then return end
    seen[name] = true
    out[#out + 1] = { name = name, point = { map = map, x = x / 100, y = y / 100, label = name } }
  end
  for _, npc in ipairs(src and src.v or {}) do
    local v = GL.REAGENT_VENDORS and GL.REAGENT_VENDORS[npc]
    if v then add(v[1], v[2], v[3], v[4], v[5]) end
  end
  for _, npc in ipairs(GL.VENDOR_REAGENTS and GL.VENDOR_REAGENTS[id] or {}) do
    local v = GL.REAGENT_VENDOR_NPCS and GL.REAGENT_VENDOR_NPCS[npc]
    if v then add(v[1], v[3], v[4], v[5], v[2]) end
  end
  return out
end
function RG.NearestVendor(id)
  local list = RG.Vendors(id)
  if #list == 0 then return nil end
  local pts = {}
  for _, v in ipairs(list) do pts[#pts + 1] = v.point end
  local p, d = GL.Nav.Nearest(pts)
  return p, d, #list
end
function RG.GoVendor(id)
  local p = RG.NearestVendor(id)
  if not p then GL:Print("I don't know a vendor for that."); return end
  GL.Collect.GoTo(p.label, { p }, "Buy " .. GL.ItemName(id))
end

-- one short line on where to get it, or nil
function RG.Line(id)
  local src = GL.REAGENT_SOURCES and GL.REAGENT_SOURCES[id]
  local p, _, n = RG.NearestVendor(id)
  if p then
    return ("Vendor: %s%s%s"):format(p.label, mapName(p.map) and (" (" .. mapName(p.map) .. ")") or "", n > 1 and (" |cffb39e7d+%d more|r"):format(n - 1) or "")
  end
  if not src then return nil end
  if src.o then return "Gathered: " .. src.o end
  if src.c then return ("Made from %s"):format(src.c[2] or "other items") end
  if src.d and #src.d > 0 then
    local names = {}
    for i, npc in ipairs(src.d) do
      local m = GL.REAGENT_MOBS and GL.REAGENT_MOBS[npc]
      if m and #names < 2 then names[#names + 1] = m[1] .. (mapName(m[2]) and (" (" .. mapName(m[2]) .. ")") or "") end
      if i > 8 then break end
    end
    local more = (src.dn or #src.d) - #names
    return "Drops: " .. table.concat(names, ", ") .. (more > 0 and (" |cffb39e7d+%d more|r"):format(more) or "")
  end
  if src.sk then return ("Skinned from %d kinds of creature"):format(#src.sk) end
  if src.f then return "Fished: " .. src.f end
  if src.de then return ("Disenchanted from items of level %d-%d"):format(src.de[1], src.de[2]) end
  if src.ci then return "Found in containers" end
end

-- Where to farm it: the spots of the nodes it's gathered from and of the creatures that drop it (nearest first
-- is up to the arrow). { points, what = "Copper Vein" / "Kobold Vermin and 3 more" }
function RG.FarmPoints(id)
  local src = GL.REAGENT_SOURCES and GL.REAGENT_SOURCES[id]
  local points, what = {}, nil
  if not src then return points end
  for _, z in ipairs(src.oz or {}) do
    if z[1] and z[2] then points[#points + 1] = { map = z[1], x = z[2] / 100, y = z[3] / 100, label = src.o } end
  end
  if #points > 0 then what = src.o end
  local mobs = 0
  for _, npc in ipairs(src.d or {}) do
    local m = GL.REAGENT_MOBS and GL.REAGENT_MOBS[npc]
    if m and m[2] and not m[6] then -- (not inside an instance)
      points[#points + 1] = { map = m[2], x = m[3] / 100, y = m[4] / 100, label = m[1] }
      mobs = mobs + 1
      what = what or m[1]
    end
  end
  if mobs > 1 and what and not src.o then what = ("%s and %d more"):format(what, mobs - 1) end
  return points, what
end

-- Can you gather it yourself? the node and the profession, when your skill is enough
function RG.Gatherable(id)
  local src = GL.REAGENT_SOURCES and GL.REAGENT_SOURCES[id]
  local node = src and src.o
  local G = GL.Gather
  local prof = node and G and G.ProfOf(node)
  if not prof then return nil end
  local skill = G.Skill(prof)
  local need = G.Need(node)
  if skill and (not need or need <= skill) then return node, prof end
  return nil, prof, need
end

-- the arrow to the nearest place to get it: a vendor that sells it, else where it's gathered or dropped
function RG.Go(id)
  local name = GL.ItemName(id)
  if RG.NearestVendor(id) then RG.GoVendor(id); return true end
  local points, what = RG.FarmPoints(id)
  if #points == 0 then GL:Print(("I don't know where %s is found; it may only be on the auction house."):format(name)); return false end
  GL.Collect.GoTo(what or name, points, "Get " .. name)
  return true
end

GL.MarketInfo.extraLines[#GL.MarketInfo.extraLines + 1] = function(id, _, lines)
  if not Q.Get("qTipSource") then return end
  local l = RG.Line(id)
  if l then lines[#lines + 1] = { "Get it", l } end
end
