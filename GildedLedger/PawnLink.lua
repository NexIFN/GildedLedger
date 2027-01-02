-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Pawn (2.102.0): when the addon Pawn is installed, upgrades are judged with it: its "% better", the item it compares
-- with, and the stat weights of the scale you have switched on (your own scale too). It is only asked, through the
-- functions it offers other addons; none of its code or numbers are in here. Without Pawn, Gilded Ledger's own weights.
local _, GL = ...
local Gear = GL.Gear
local P = { sig = "" }
GL.PawnLink = P
GL.defaults.usePawn = true

local function fn(name) local f = rawget(_G, name); return type(f) == "function" and f or nil end
function P.Installed() return fn("PawnGetItemData") ~= nil and fn("PawnIsItemAnUpgrade") ~= nil and fn("PawnGetAllScalesEx") ~= nil end
function P.On()
  if not GL.settings or GL.settings.usePawn == false or not P.Installed() then return false end
  local ready = fn("PawnIsReady")
  return not ready or ready() and true or false
end

-- which of our specs a Pawn scale is for: by the number Pawn gives its own scales ("Classic":ROGUE2), else by its name
local DRUID = { "Balance", "Feral (Cat)", "Feral (Bear)", "Restoration" }
local function specOf(s, class)
  Gear.UseSpecs()
  local roles = Gear.Roles[class] or {}
  local c, n = tostring(s.Name):match(":(%u+)(%d)$")
  n = tonumber(n)
  if s.IsProvider and c == class and n then
    local want = class == "DRUID" and DRUID[n] or class ~= "DRUID" and roles[n] and roles[n][1]
    for _, r in ipairs(roles) do if r[1] == want then return want end end
  end
  local label = tostring(s.LocalizedName or s.Name):lower()
  for _, r in ipairs(roles) do if label:find(r[1]:lower(), 1, true) then return r[1] end end
end

-- the scale to use: { name, label, spec }. Of several switched on: the one for your spec, else one you made, else the first
local held, heldAt = nil, -100
local function scale()
  if not P.On() then return nil end
  local now = GetTime()
  if now - heldAt < (held and 15 or 3) then return held or nil end -- (a change in Pawn shows within 15 seconds)
  heldAt, held = now, false
  local ok, list = pcall(PawnGetAllScalesEx)
  if not ok or type(list) ~= "table" then return nil end
  local class = Gear.PlayerClass()
  local i = GL.db and GL.db.gearRole and GL.db.gearRole[class] or Gear.MySpec(class)
  local mine = i and Gear.Roles[class] and Gear.Roles[class][i] and Gear.Roles[class][i][1]
  local best, rank = nil, 0
  for _, s in ipairs(list) do
    if s.IsVisible then
      local spec = specOf(s, class)
      local r = (mine and spec == mine) and 3 or not s.IsProvider and 2 or 1
      if r > rank then best, rank = { name = s.Name, label = (tostring(s.LocalizedName or s.Name):gsub("^.-: ", "")), spec = spec, own = not s.IsProvider }, r end
    end
  end
  if best then
    local okv, v = pcall(PawnGetAllStatValues, best.name)
    if okv and type(v) == "table" then
      best.values = v
      local n, sum = 0, 0
      for k, x in pairs(v) do if type(x) == "number" and x > -1000 then n = n + 1; sum = sum + x * (#k + k:byte(1)) end end
      local sig = ("%s:%d:%.4f"):format(best.name, n, sum)
      if sig ~= P.sig then
        P.sig, P.weights = sig, nil
        if GL.LevelGear then GL.LevelGear.Forget() end
      end
      held = best
    end
  end
  if not held and P.sig ~= "" then P.sig, P.weights = "", nil end
  return held or nil
end
-- (timed for /gl cpu when Pawn is really asked)
function P.Scale()
  local clock, at = debugprofilestop, heldAt
  local t0 = clock and clock()
  local s = scale()
  if t0 and heldAt ~= at and GL.CpuCharge then GL.CpuCharge(GL.cpu.events, "asking Pawn", clock() - t0) end
  return s
end
function P.Forget() heldAt = -100 end

-- the scale's weights under our own names (hit, crit and so on per percent, as both sides count them)
local function convert(v)
  local function g(k) local x = v[k]; return type(x) == "number" and x > -1000 and x or 0 end
  local melee = g("MeleeDps") + g("Dps")
  local swing = g("MeleeMinDamage") + g("MeleeMaxDamage") -- (a weapon's size: at a usual speed of 2.4, a part of its dps)
  local w = { str = g("Strength"), agi = g("Agility"), sta = g("Stamina"), int = g("Intellect"), spi = g("Spirit"),
    ap = g("Ap"), rap = g("Rap"), fap = g("FeralAp"), hit = g("HitRating"), crit = g("CritRating"), haste = g("HasteRating"),
    shit = g("SpellHitRating"), scrit = g("SpellCritRating"), shaste = g("SpellHasteRating"),
    exp = g("ExpertiseRating") / 4, arpen = g("ArmorPenetration"), sp = g("SpellPower") + g("SpellDamage"), heal = g("Healing"),
    arcane = g("ArcaneSpellDamage"), fire = g("FireSpellDamage"), frost = g("FrostSpellDamage"), holy = g("HolySpellDamage"),
    nature = g("NatureSpellDamage"), shadow = g("ShadowSpellDamage"), spen = g("SpellPenetration"), mp5 = g("Mp5"), hp5 = g("Hp5"),
    mana = g("Mana"), hp = g("Health"), def = g("DefenseRating"), block = g("BlockRating"), bv = g("BlockValue"),
    dodge = g("DodgeRating"), parry = g("ParryRating"), armor = g("Armor"),
    dpsmelee = melee + swing * 2.4, dpsranged = g("RangedDps") + g("Dps"), dpswand = g("RangedDps") + g("Dps") }
  w.dps = w.dpsranged
  w.dpsoh = v.OffHandDps and g("OffHandDps") or 0.4 * w.dpsmelee
  if swing > 0 and w.dpsmelee > 0 then w.spdmh = 100 * swing / w.dpsmelee end
  for k, x in pairs(w) do if x == 0 and k ~= "dpsmelee" and k ~= "dps" and k ~= "dpsranged" and k ~= "dpswand" then w[k] = nil end end
  return w
end
P.Convert = convert
-- for the gear pages: the weights for a spec of your own class, when the scale is for it. nil: ours.
function P.WeightsFor(class, spec)
  if not P.On() or class ~= Gear.PlayerClass() then return nil end
  local s = P.Scale()
  if not s then return nil end
  local fits
  if s.spec then fits = spec == nil or spec == s.spec
  else -- (a scale of your own, without a spec in its name: it's for the spec you play)
    local i = GL.db and GL.db.gearRole and GL.db.gearRole[class] or Gear.MySpec(class)
    local r = i and Gear.Roles[class] and Gear.Roles[class][i]
    fits = spec == nil or not r or r[1] == spec
  end
  if not fits then return nil end
  P.weights = P.weights or convert(s.values)
  return P.weights, s.label
end

-- Pawn's word on an item: { pct, up, empty, old = the link it's compared with, new, cur = the two scores, label }; nil when it
-- has none (no Pawn, a trinket, or the game hasn't loaded the item yet)
function P.Compare(link)
  local s = P.Scale()
  if not s or type(link) ~= "string" or not link:find("item:", 1, true) then return nil end
  local ok, item = pcall(PawnGetItemData, link)
  if not ok or type(item) ~= "table" or not item.Link or item.InvType == "INVTYPE_TRINKET" then return nil end
  local function value(it)
    local okv, _, plain = pcall(PawnGetSingleValueFromItem, it, s.name)
    return okv and type(plain) == "number" and plain or 0
  end
  local okn, new = pcall(value, item)
  if not okn or not new or new <= 0 then return nil end
  local out = { label = s.label, new = new, scale = s.name }
  -- what you wear there: the weaker of two
  local slots
  for _, sl in ipairs(Gear.Slots) do if not slots and sl[3][item.InvType or ""] then slots = sl[2] end end
  for _, sid in ipairs(slots or {}) do
    local oki, worn = pcall(PawnGetItemDataForInventorySlot, sid, true)
    local wl = GetInventoryItemLink and GetInventoryItemLink("player", sid)
    if wl and not (oki and worn) then return nil end -- (not loaded yet)
    local v = oki and worn and value(worn) or 0
    if wl and (out.cur == nil or v < out.cur) then out.cur, out.old = v, wl end
  end
  local oku, ups = pcall(PawnIsItemAnUpgrade, item)
  for _, u in ipairs(oku and type(ups) == "table" and ups or {}) do
    if u.ScaleName == s.name and type(u.PercentUpgrade) == "number" then
      out.up, out.pct = true, u.PercentUpgrade
      if u.ExistingItemLink then out.old = u.ExistingItemLink
      else out.empty, out.old, out.cur = true, nil, nil end
      if out.pct >= (rawget(_G, "PawnBigUpgradeThreshold") or 100) then out.empty = true end
      return out
    end
  end
  if out.cur and out.cur > 0 then out.pct = (new - out.cur) / out.cur
  else out.pct = 0 end
  -- better by the numbers, yet Pawn doesn't call it an upgrade: another kind of weapon, lighter armor, or something better in your bags
  if out.pct > 0.005 then out.held = true end
  return out
end
GL:On("PLAYER_EQUIPMENT_CHANGED", P.Forget)
