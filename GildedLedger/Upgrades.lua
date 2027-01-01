-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Upgrades in tooltips: any piece of gear you can wear is scored with the stat weights of your role (the one picked on
-- Gear > Best in slot) and compared with what you wear in that slot: "+12% for Damage". Rings and trinkets are compared
-- with the weaker of the two you wear. (Helpers > "Upgrade in item tooltips")
local _, GL = ...
local U = {}
GL.Upgrades = U
local Gear = GL.Gear

-- the role you picked on Gear > Best in slot; else your spec from your talents; else (no talents yet) Geared Forever's
-- leveling weights
function U.Role()
  Gear.UseSpecs()
  local class = Gear.PlayerClass()
  local roles = Gear.Roles[class] or {}
  local i = GL.db and GL.db.gearRole and GL.db.gearRole[class] or Gear.MySpec(class)
  if not i and GL.GEAR_WEIGHTS and GL.GEAR_WEIGHTS[class] then return { "Leveling", { gf = class } }, class end
  return roles[i or 1] or roles[1], class
end

local function slotFor(loc)
  for _, s in ipairs(Gear.Slots) do if s[3][loc] then return s end end
end

-- link -> its score, the score of what you wear there (0: nothing), the role's name, the required level; nil when it
-- isn't gear you can wear or has no stats that count
function U.Compare(link)
  if type(link) ~= "string" then return nil end
  local id = tonumber(link:match("item:(%d+)"))
  if not id then return nil end
  local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local loc = fn and select(4, fn(id))
  local slot = loc and slotFor(loc)
  if not slot then return nil end
  local role, class = U.Role()
  local level = UnitLevel and UnitLevel("player") or 1
  if not role or not Gear.CanUse(class, level, id) then return nil end
  -- (2.102.0) Pawn's own answer when it has one
  local pw = GL.PawnLink and GL.PawnLink.Compare(link)
  if pw then
    for _, sid in ipairs(slot[2]) do if GetInventoryItemLink and GetInventoryItemLink("player", sid) == link then return nil end end
    local need = GL.ItemFull and select(5, GL.ItemFull(id))
    if pw.empty then return pw.new, 0, pw.label, need, nil, pw end
    local cur = pw.cur and pw.cur > 0 and pw.cur or pw.new
    return pw.held and cur or cur * (1 + pw.pct), cur, pw.label, need, nil, pw
  end
  local wt = role[2].gf and { gf = role[2].gf, spec = role[2].spec, level = level } or role[2]
  -- (2.52.0: effects, random rolls and armor fit count, as on the Best in slot page)
  local score = Gear.ItemScore(id, link, wt, level, class)
  if score <= 0 then return nil end
  local setGain, setCount = Gear.SetGain(id, wt)
  score = score + (setGain or 0)
  local worn
  for _, sid in ipairs(slot[2]) do
    local wl = GetInventoryItemLink and GetInventoryItemLink("player", sid)
    if wl and wl:match("item:(%d+)") == tostring(id) and wl == link then return nil end -- the piece you're wearing
    local ws = wl and Gear.ItemScore(tonumber(wl:match("item:(%d+)")), wl, wt, level, class) or 0
    if worn == nil or ws < worn then worn = ws end
  end
  local req = GL.ItemFull and select(5, GL.ItemFull(id))
  return score, worn or 0, role[1], req, (setGain or 0) > 0 and setCount or nil
end

-- the tooltip line: { left, right }
function U.Line(link)
  local score, worn, role, req, set = U.Compare(link)
  if not score then return nil end
  local later = (req and UnitLevel and req > UnitLevel("player") and ("  |cffb39e7d(level %d)|r"):format(req) or "")
    .. (set and ("  |cff73e68c(set bonus at %d)|r"):format(set) or "")
  if worn <= 0 then return { "Upgrade", ("|cff73e68cempty slot|r for %s%s"):format(role, later) } end
  local pct = math.floor((score - worn) / worn * 100 + 0.5)
  if pct == 0 then return { "Upgrade", ("same as yours for %s"):format(role) } end
  return { pct > 0 and "Upgrade" or "Downgrade", ("%s%+d%%|r for %s%s"):format(pct > 0 and "|cff73e68c" or "|cfff26b6b", pct, role, later) }
end

GL.MarketInfo.extraLines[#GL.MarketInfo.extraLines + 1] = function(id, link, lines)
  if not (GL.QoL and GL.QoL.Get("qTipUpgrade")) then return end
  local l = U.Line(link or select(2, GL.ItemInfo(id)))
  if l then lines[#lines + 1] = l end
end
