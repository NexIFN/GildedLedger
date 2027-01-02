-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Buff reminders (2.103.0): a small row of icons, only for what's missing or running out. Click one to cast, drink, eat or apply
-- it; for a buff only someone in your group can give, the click asks them. On a ready check it also shows what the group lacks.
--   You: your class's own buffs, forms, pets, poisons and weapon imbues, stones and oils.
--   Food and elixirs: the best you carry of each kind for your spec (flasks only in dungeons and raids).
--   From your group: Fortitude, Intellect, Mark of the Wild, a blessing - when somebody there can cast it.
-- The game allows one cast per click and locks these buttons in a fight, so the row goes away for the fight and comes back after.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local Q, UI, Gear, BF = GL.QoL, GL.UI, GL.Gear, GL.Buffer
local kit = UI.kit
local C, text, icon = kit.C, kit.text, kit.icon
local R = { later = {}, buttons = {}, heads = {}, shown = {} }
GL.Remind = R

GL.defaults.remind = true
GL.defaults.remindClass, GL.defaults.remindFood, GL.defaults.remindAsk, GL.defaults.remindGroup = true, true, true, true
GL.defaults.remindWorld, GL.defaults.remindDungeon, GL.defaults.remindCity, GL.defaults.remindReady = true, true, true, true
GL.defaults.remindLow = 120   -- seconds left when a buff starts to show
GL.defaults.remindSize = "medium"
GL.defaults.remindLock = false -- locked: dragging does nothing

local function on(k) return GL.settings and GL.settings[k] ~= false end
local function combat() return InCombatLockdown and InCombatLockdown() end
local function myClass() return UnitClass and select(2, UnitClass("player")) end
local function plain(v) return Q.Plain(v) end
local function known(name) local r = BF.Rank(name); return r ~= 0 and r ~= nil end
local function level() return UnitLevel and UnitLevel("player") or 1 end
-- per character: never = what you never want to see, pick = the one you use of several (poison per hand, aspect, armor...)
function R.Mine()
  GL.db.remind = GL.db.remind or {}
  local m = GL.MyEntry(GL.db.remind, function() return {} end)
  m.never, m.pick = m.never or {}, m.pick or {}
  return m
end

-- ------------------------------------------------------------------ what you have on you
-- by name and by spell: { left, full, mine }. Second answer: true when the game won't say (then nothing is called missing).
function R.Auras()
  local names, ids, hidden = {}, {}, false
  local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  for i = 1, 40 do
    local a
    if get then
      local ok, x = pcall(get, "player", i, "HELPFUL")
      if not ok then hidden = true; break end
      a = x
    elseif UnitBuff then
      local n, _, _, _, d, e, src, _, _, sid = UnitBuff("player", i)
      a = n and { name = n, duration = d, expirationTime = e, sourceUnit = src, spellId = sid }
    end
    if not a then break end
    local n, e = plain(a.name), plain(a.expirationTime)
    if n == nil then hidden = true
    else
      local full = plain(a.duration)
      local x = { left = e and e > 0 and e - GetTime() or math.huge, full = full and full > 0 and full or nil, mine = plain(a.sourceUnit) == "player" }
      if not names[n] or x.left > names[n].left then names[n] = x end
      local id = plain(a.spellId)
      if id then ids[id] = x end
    end
  end
  return names, hidden, ids
end
-- how long before the end it starts to show: short buffs (5 to 10 minutes) only in their last half minute
local function low(a) return math.min(GL.settings.remindLow or 120, a and a.full and a.full <= 600 and 30 or 1e9) end
local function fine(a) return a ~= nil and a.left > low(a) end

-- ------------------------------------------------------------------ your bags
local bagsDirty, carried = true, {}
function R.Bags()
  if not bagsDirty then return carried end
  bagsDirty = false
  carried = {}
  local slots = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
  local idOf = C_Container and C_Container.GetContainerItemID or GetContainerItemID
  if not (slots and idOf) then return carried end
  for bag = 0, NUM_BAG_SLOTS or 4 do
    for s = 1, slots(bag) or 0 do
      local id = plain(idOf(bag, s))
      if id then carried[id] = true end
    end
  end
  return carried
end
function R.BagsChanged() bagsDirty = true end
local function count(id) local fn = C_Item and C_Item.GetItemCount or GetItemCount; return fn and fn(id) or 1 end
local function use(id) return "/use " .. GL.ItemName(id) end

-- ------------------------------------------------------------------ you: spells
-- { key, { spells, the best first }, also = the group versions }: any one of them will do
R.CLASS = {
  PRIEST = { { "fort", { "Power Word: Fortitude" }, also = { "Prayer of Fortitude" } }, { "spirit", { "Divine Spirit" }, also = { "Prayer of Spirit" } },
    { "inner", { "Inner Fire" } }, { "form", { "Shadowform" } } },
  MAGE = { { "int", { "Arcane Intellect" }, also = { "Arcane Brilliance" } }, { "armor", { "Mage Armor", "Ice Armor", "Frost Armor" } } },
  WARLOCK = { { "armor", { "Demon Armor", "Demon Skin" } } },
  DRUID = { { "mark", { "Mark of the Wild" }, also = { "Gift of the Wild" } }, { "thorns", { "Thorns" } } },
  PALADIN = { { "aura", { "Devotion Aura", "Retribution Aura", "Concentration Aura", "Shadow Resistance Aura", "Frost Resistance Aura", "Fire Resistance Aura" } } },
  HUNTER = { { "aspect", { "Aspect of the Hawk", "Aspect of the Monkey", "Aspect of the Beast", "Aspect of the Wild", "Aspect of the Cheetah", "Aspect of the Pack" } },
    { "trueshot", { "Trueshot Aura" } } },
  SHAMAN = { { "shield", { "Lightning Shield", "Water Shield" } } },
}
local IMBUES = { "Windfury Weapon", "Flametongue Weapon", "Rockbiter Weapon", "Frostbrand Weapon" }
local DEMONS = { Imp = "Summon Imp", Voidwalker = "Summon Voidwalker", Succubus = "Summon Succubus", Incubus = "Summon Incubus", Felhunter = "Summon Felhunter" }
local DEMON_ORDER = { "Summon Felhunter", "Summon Succubus", "Summon Incubus", "Summon Voidwalker", "Summon Imp" }
local SACRIFICED = { "Burning Wish", "Fel Stamina", "Touch of Shadow", "Fel Energy" }
local HEALTHSTONES = { 5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013 }
local function spellIcon(name) return (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(name)) or (GetSpellTexture and GetSpellTexture(name)) or nil end
local function cast(name) return "/cast [@player] " .. name end
local function choose(key, list) -- the one you last used, else the first you know; and all you know
  local have = {}
  for _, n in ipairs(list) do if known(n) then have[#have + 1] = n end end
  local pick = R.Mine().pick[key]
  for _, n in ipairs(have) do if n == pick then return n, have end end
  return have[1], have
end
local function missing(out, key, name, a, more)
  local e = { key = key, group = 1, name = name, icon = spellIcon(name), left = a and a.left < math.huge and a.left or nil, macro = cast(name), act = "Click to cast it" }
  for k, v in pairs(more or {}) do e[k] = v end
  out[#out + 1] = e
end
function R.Spells(out, names)
  local class, mine = myClass(), R.Mine()
  for _, s in ipairs(R.CLASS[class or ""] or {}) do
    local pick, have = choose(s[1], s[2])
    if pick then
      local good, best = false, nil
      for _, list in ipairs({ s[2], s.also or {} }) do
        for _, n in ipairs(list) do
          local a = names[n]
          if a then
            if fine(a) then good = true end
            if not best or a.left > best.left then best = a end
            if a.mine and #have > 1 and fine(a) then mine.pick[s[1]] = n; pick = n end -- (what you use is what you get offered)
          end
        end
      end
      if not good then missing(out, s[1], pick, best, #have > 1 and { choices = have } or nil) end
    end
  end
  if class == "PALADIN" then
    local a = {}
    for n, x in pairs(names) do a[n] = x end
    local want = BF.Wanted("player", a)[1]
    if want then missing(out, "blessing", want, names[want] and names[want].mine and names[want] or nil) end
    local role = GL.Upgrades and GL.Upgrades.Role and GL.Upgrades.Role()
    if role and tostring(role[1]):find("Prot") and known("Righteous Fury") and not fine(names["Righteous Fury"]) then missing(out, "fury", "Righteous Fury", names["Righteous Fury"]) end
  elseif class == "HUNTER" and known("Call Pet") and not known("Lone Wolf") then
    local has = UnitExists and UnitExists("pet")
    if has and UnitIsDead and UnitIsDead("pet") then
      if known("Revive Pet") then missing(out, "pet", "Revive Pet", nil, { macro = "/cast Revive Pet", label = "Pet", why = "Your pet is dead." }) end
    elseif not has then missing(out, "pet", "Call Pet", nil, { macro = "/cast Call Pet", label = "Pet", why = "Your pet isn't with you." }) end
  elseif class == "WARLOCK" then
    local has = UnitExists and UnitExists("pet") and not (UnitIsDead and UnitIsDead("pet"))
    local shards = count(6265)
    if has then
      local spell = DEMONS[plain(UnitCreatureFamily and UnitCreatureFamily("pet")) or ""]
      if spell then mine.pick.demon = spell end
    else
      local gave = false
      for _, n in ipairs(SACRIFICED) do gave = gave or names[n] ~= nil end
      local pick, have = choose("demon", DEMON_ORDER)
      if pick and shards == 0 then pick = known("Summon Imp") and "Summon Imp" or nil end
      if pick and not gave then missing(out, "pet", pick, nil, { macro = "/cast " .. pick, label = "Demon", why = "No demon with you.", choices = have, pickKey = "demon" }) end
    end
    if shards > 0 and known("Create Healthstone") then
      local got = false
      for _, id in ipairs(HEALTHSTONES) do got = got or R.Bags()[id] ~= nil end
      if not got then missing(out, "healthstone", "Create Healthstone", nil, { macro = "/cast Create Healthstone", label = "Stone", why = "You have no healthstone." }) end
    end
  end
  -- the ones you typed in yourself
  for name, before in pairs(GL.Screen.BuffList()) do
    local a = names[name]
    if (known(name) or C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)) and not (a and a.left > before) then missing(out, "own:" .. name, name, a) end
  end
end

-- ------------------------------------------------------------------ you: weapons
local BLADES, BLUNTS = { [0] = true, [1] = true, [6] = true, [7] = true, [8] = true, [15] = true }, { [4] = true, [5] = true, [10] = true, [13] = true }
local function weights()
  local role = GL.Upgrades and GL.Upgrades.Role and GL.Upgrades.Role()
  if not role then return nil end
  local ok, W = pcall(Gear.WeightsFor, role[2], level())
  return ok and W or (type(role[2]) == "table" and role[2]) or nil
end
local function usable(id, it)
  local need = GL.ItemFull and select(5, GL.ItemFull(id)) -- (the game's own word, once it has loaded the item)
  return (type(need) == "number" and need > 0 and need or it[2]) <= level()
end
-- "Instant Poison III" -> "Instant Poison"
local function base(name) return (tostring(name):gsub("%s+[IVX]+$", "")) end
-- what you could put on a weapon, one of each sort: { { id, sort, level } }, the first is the default
function R.WeaponItems(sub, W)
  local class, best, out = myClass(), {}, {}
  local caster = W and (W.sp or 0) + (W.heal or 0) > 1.5 * (W.ap or 0)
  for id in pairs(R.Bags()) do
    local it = GL.BUFF_ITEMS[id]
    if it and usable(id, it) then
      local k, sort = it[1], nil
      if k == "poison" and class == "ROGUE" then sort = base(GL.ItemName(id))
      elseif class == "ROGUE" and level() >= 20 then sort = nil -- (poisons: a stone would only be in their way)
      elseif k == "blade" and BLADES[sub] and not caster and class ~= "HUNTER" then sort = "stone"
      elseif k == "blunt" and BLUNTS[sub] and not caster and class ~= "HUNTER" then sort = "stone"
      elseif k == "melee" and not caster and class ~= "HUNTER" then sort = "crit stone"
      elseif (k == "wizard" or k == "manaoil") and caster then sort = k
      elseif k == "lock" and class == "WARLOCK" then sort = base(GL.ItemName(id)):match("(%S+)$")
      elseif k == "imbue" then sort = GL.ItemName(id) end
      if sort and (not best[sort] or it[2] > best[sort].level) then best[sort] = { id = id, sort = sort, level = it[2], kind = k } end
    end
  end
  for _, b in pairs(best) do out[#out + 1] = b end
  local function rank(b)
    if b.sort == "Instant Poison" then return 1 elseif b.sort == "Deadly Poison" then return 2 elseif b.kind == "imbue" then return 9 end
    return b.kind == "manaoil" and W and (W.mp5 or 0) > (W.sp or 0) and 3 or 4
  end
  table.sort(out, function(x, y) local a, b = rank(x), rank(y); if a ~= b then return a < b end; return x.sort < y.sort end)
  return out
end
-- the poison a weapon's tooltip names (so the one you use on each hand is the one you're offered); false: none there
local function poisonOn(slot)
  if not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem) then return nil end
  local ok, d = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
  if not ok or type(d) ~= "table" or type(d.lines) ~= "table" or #d.lines == 0 then return nil end
  for _, l in ipairs(d.lines) do
    local t = plain(l.leftText)
    if t == nil then return nil end
    for _, p in ipairs({ "Instant Poison", "Deadly Poison", "Crippling Poison", "Mind-numbing Poison", "Mind-Numbing Poison", "Wound Poison" }) do
      if t:find(p, 1, true) then return p end
    end
  end
  return false
end
function R.Weapons(out)
  if not GetWeaponEnchantInfo then return end
  local ok, e = pcall(function() return { GetWeaponEnchantInfo() } end)
  if not ok or (e[1] ~= nil and plain(e[1]) == nil) then return end
  local class, mine, W = myClass(), R.Mine(), weights()
  for _, h in ipairs({ { "mh", 16, 1, "Main hand" }, { "oh", 17, 5, "Off hand" } }) do
    local key, slot = h[1], h[2]
    local id = GetInventoryItemID and plain(GetInventoryItemID("player", slot))
    local cls, sub = nil, nil
    if id then cls, sub = GL.ItemClass(id) end
    if cls == 2 and sub ~= 20 then -- (not a fishing pole)
      local has, left = e[h[3]], plain(e[h[3] + 1])
      left = has and type(left) == "number" and left / 1000 or nil
      local rogue = class == "ROGUE"
      if rogue and has then
        local p = poisonOn(slot)
        if p then if not left or left > low() then mine.pick[key] = p end elseif p == false then has, left = false, nil end -- (only a stone on it)
      end
      if not has or (left and left <= low()) then
        local spell, have = nil, nil
        if class == "SHAMAN" and key == "mh" then spell, have = choose("imbue", IMBUES) end
        if spell then missing(out, key, spell, nil, { left = left, macro = "/cast " .. spell, label = "Weapon", choices = have, pickKey = "imbue", why = "Your weapon has no imbue on it." })
        elseif class ~= "SHAMAN" then
          local list = R.WeaponItems(sub, W)
          local pick
          for _, x in ipairs(list) do if x.sort == mine.pick[key] then pick = x end end
          pick = pick or list[1]
          if pick then
            local n, names = count(pick.id), {}
            for _, x in ipairs(list) do names[#names + 1] = x.sort end
            out[#out + 1] = { key = key, group = 1, name = GL.ItemName(pick.id), item = pick.id, left = left, label = h[4], act = "Click to apply it",
              why = ("Nothing on your %s weapon. %d in your bags."):format(h[4]:lower():gsub(" ", "-"), n), macro = use(pick.id) .. "\n/use " .. slot,
              choices = #names > 1 and names or nil, pickKey = key, picked = pick.sort }
          elseif rogue and mine.pick[key] and not has then
            out[#out + 1] = { key = key, group = 1, name = mine.pick[key], icon = "Interface\\Icons\\Ability_Rogue_DualWeild", label = h[4], why = "None left in your bags.", act = "Time to restock" }
          end
        end
      end
    end
  end
end

-- ------------------------------------------------------------------ food and elixirs
local EATING = { Food = true, ["Nutritious Food"] = true, ["Food & Drink"] = true, Refreshment = true }
local byBuff
local function groupOfBuff(id)
  if not byBuff then byBuff = {}; for _, it in pairs(GL.BUFF_ITEMS) do if it[3] > 0 and it[1] ~= "food" then byBuff[it[3]] = it[4] end end end
  return byBuff[id]
end
local function worth(it, W)
  local s = 0
  for k, v in pairs(it[5] or {}) do
    if k == "wd" then s = s + v * (W.dpsmelee or 0) / 2.4
    elseif k == "critp" then s = s + v * math.max(W.crit or 0, W.scrit or 0) -- (per percent)
    elseif k == "hp" then s = s + v * (W.hp or (W.sta or 0) / 10)
    elseif k == "mana" then s = s + v * (W.mana or (W.int or 0) / 15) elseif W[k] then s = s + Gear.KeyScore(W, k, v) end
  end
  return s
end
-- the best you carry of each kind: { [kind] = { id, score, it } }
function R.Best(W, flasks)
  local best, top = {}, 0
  for id in pairs(R.Bags()) do
    local it = GL.BUFF_ITEMS[id]
    local k = it and it[1]
    if (k == "food" or k == "elixir" or k == "scroll" or (k == "flask" and flasks)) and usable(id, it) then
      local s = W and worth(it, W) or 0
      if k == "food" and s <= 0 then s = 0.001 end
      local b = best[it[4]]
      if s > 0 and (not b or s > b.score or (s == b.score and id > b.id)) then best[it[4]] = { id = id, score = s, it = it } end
      if k ~= "food" and k ~= "flask" then top = math.max(top, s) end
    end
  end
  -- (a spirit scroll isn't worth a rogue's click)
  for g, b in pairs(best) do if b.it[1] ~= "food" and b.it[1] ~= "flask" and b.score < top * 0.25 then best[g] = nil end end
  return best
end
function R.Consumables(out, names, ids, inside)
  local on_ = {}
  for id, a in pairs(ids) do local g = groupOfBuff(id); if g and (not on_[g] or a.left > on_[g].left) then on_[g] = a end end
  on_.food = names["Well Fed"]
  for n in pairs(EATING) do if names[n] then on_.food = { left = math.huge } end end
  for g, b in pairs(R.Best(weights(), inside)) do
    local a = on_[g] or names[GL.ItemName(b.id)]
    if not fine(a) then
      local k, n = b.it[1], count(b.id)
      out[#out + 1] = { key = "item:" .. g, group = 2, name = GL.ItemName(b.id), item = b.id, left = a and a.left < math.huge and a.left or nil, macro = use(b.id),
        why = ("%d in your bags%s."):format(n, k == "food" and ", the best food you carry for your spec" or ""),
        act = k == "food" and "Click to eat" or k == "scroll" and "Click to read it" or "Click to drink", order = k == "food" and 1 or k == "flask" and 2 or k == "elixir" and 3 or 4 }
    end
  end
end

-- ------------------------------------------------------------------ your group
-- what a class gives everyone: { class, spell, who wants it, names that count }
R.GIVES = {
  { "PRIEST", "Power Word: Fortitude", "all", { "Power Word: Fortitude", "Prayer of Fortitude" }, "Fortitude" },
  { "MAGE", "Arcane Intellect", "mana", { "Arcane Intellect", "Arcane Brilliance" }, "Intellect" },
  { "DRUID", "Mark of the Wild", "all", { "Mark of the Wild", "Gift of the Wild" }, "Mark of the Wild" },
  { "PALADIN", "Blessing of Kings", "all", "blessing", "a blessing" },
}
local GIVE_ICON = { ["Power Word: Fortitude"] = "Spell_Holy_WordFortitude", ["Arcane Intellect"] = "Spell_Holy_MagicalSentry",
  ["Mark of the Wild"] = "Spell_Nature_Regeneration", ["Blessing of Kings"] = "Spell_Magic_MageArmor" }
local NO_MANA = { WARRIOR = true, ROGUE = true }
local function hasGift(g, names)
  if g[4] == "blessing" then
    for n, a in pairs(names) do if n:find("Blessing of ", 1, true) and not n:find("Protection") and not n:find("Freedom") and not n:find("Sacrifice") then return a end end
    return nil
  end
  local best
  for _, n in ipairs(g[4]) do if names[n] and (not best or names[n].left > best.left) then best = names[n] end end
  return best
end
local function units()
  local out = {}
  if IsInRaid and IsInRaid() then for i = 1, GetNumGroupMembers and GetNumGroupMembers() or 0 do if not UnitIsUnit("raid" .. i, "player") then out[#out + 1] = "raid" .. i end end
  else for i = 1, 4 do if UnitExists and UnitExists("party" .. i) then out[#out + 1] = "party" .. i end end end
  return out
end
local function name(u) return u == "player" and GL.CharName() or plain(UnitName(u)) or "?" end
local function here(u) return (not UnitIsConnected or UnitIsConnected(u)) and not (UnitIsDeadOrGhost and UnitIsDeadOrGhost(u)) and (not UnitIsVisible or UnitIsVisible(u)) end
function R.Ask(out, names)
  local class = myClass()
  local list = units()
  if #list == 0 then return end
  for _, g in ipairs(R.GIVES) do
    if class ~= g[1] and (g[3] == "all" or not NO_MANA[class]) and not fine(hasGift(g, names)) then
      for _, u in ipairs(list) do
        if select(2, UnitClass(u)) == g[1] and here(u) then
          local a, who = hasGift(g, names), name(u)
          out[#out + 1] = { key = "ask:" .. g[1], group = 3, name = g[5] == "a blessing" and "Blessing" or g[5], icon = "Interface\\Icons\\" .. GIVE_ICON[g[2]], left = a and a.left < math.huge and a.left or nil,
            label = who:match("^%S+"), why = ("%s can give you this."):format(who), act = "Click to ask in chat", say = ("%s, could I get %s please?"):format(who, g[5]), order = 1 }
          break
        end
      end
    end
  end
end
-- on a ready check: who lacks what (read once every few seconds at most)
local groupAt, groupList = -100, {}
function R.Group(out, names, inside)
  local now = GetTime()
  if now - groupAt > 6 or now < groupAt then
    groupAt, groupList = now, {}
    local list = units()
    if #list > 0 then
      local seen, far = { { name("player"), myClass(), names } }, 0
      local casters = { [myClass() or ""] = true }
      for _, u in ipairs(list) do
        local cls = select(2, UnitClass(u))
        if here(u) then casters[cls or ""] = true; seen[#seen + 1] = { name(u), cls, BF.Auras(u) } else far = far + 1 end
      end
      local function add(key, title, tex, lack)
        if #lack == 0 then return end
        groupList[#groupList + 1] = { key = key, group = 4, name = title, icon = "Interface\\Icons\\" .. tex, label = #lack .. " missing", people = lack, far = far,
          why = table.concat(lack, ", ", 1, math.min(#lack, 10)) .. (#lack > 10 and (" and %d more"):format(#lack - 10) or "") .. (far > 0 and (". %d too far to see."):format(far) or "."),
          act = "Click to tell the group", say = ("Missing %s: %s"):format(title, table.concat(lack, ", ", 1, math.min(#lack, 8)) .. (#lack > 8 and (" and %d more"):format(#lack - 8) or "")) }
      end
      for _, g in ipairs(R.GIVES) do
        if casters[g[1]] then
          local lack = {}
          for _, p in ipairs(seen) do if (g[3] == "all" or not NO_MANA[p[2] or ""]) and not hasGift(g, p[3]) then lack[#lack + 1] = p[1]:match("^%S+") end end
          add("group:" .. g[1], g[5] == "a blessing" and "a blessing" or g[5], GIVE_ICON[g[2]], lack)
        end
      end
      if inside then
        local lack = {}
        for _, p in ipairs(seen) do if not p[3]["Well Fed"] then lack[#lack + 1] = p[1]:match("^%S+") end end
        add("group:food", "buff food", "INV_Misc_Food_15", lack)
      end
    end
  end
  for _, e in ipairs(groupList) do out[#out + 1] = e end
end

-- ------------------------------------------------------------------ the whole list
function R.Inside() local i, t = false, nil; if IsInInstance then i, t = IsInInstance() end; return i and t ~= "none" end
function R.Ready() return R.readyUntil ~= nil and GetTime() < R.readyUntil end
function R.Quiet()
  if not on("remind") or not myClass() then return true end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") or UnitOnTaxi and UnitOnTaxi("player") then return true end
  if R.Ready() and on("remindReady") then return false end
  if IsMounted and IsMounted() then return true end -- (a cast would throw you off)
  if R.Inside() then return not on("remindDungeon") end
  if IsResting and IsResting() then return not on("remindCity") end
  return not on("remindWorld")
end
function R.List()
  local out = {}
  if R.Quiet() then return out end
  local names, hidden, ids = R.Auras()
  if hidden then return out end -- (the game keeps your buffs to itself right now: nothing is called missing)
  local inside = R.Inside()
  if on("remindClass") then R.Spells(out, names); R.Weapons(out) end
  if on("remindFood") then R.Consumables(out, names, ids, inside or R.Ready()) end
  if on("remindAsk") then R.Ask(out, names) end
  if on("remindGroup") and R.Ready() then R.Group(out, names, inside) end
  local never = R.Mine().never
  local keep = {}
  for i, e in ipairs(out) do if not never[e.key] and not R.later[e.key] then e.n = i; keep[#keep + 1] = e end end
  table.sort(keep, function(a, b)
    if a.group ~= b.group then return a.group < b.group end
    if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
    if a.group == 2 then return a.name < b.name end
    return a.n < b.n
  end)
  -- when the next one of these runs low
  local soon
  for _, a in pairs(names) do if a.left < math.huge and a.left > low(a) then local t = a.left - low(a); if not soon or t < soon then soon = t end end end
  R.soon = soon
  return keep
end

-- ------------------------------------------------------------------ the icons
local GROUPS = { { "You", { 1, 0.71, 0.61 } }, { "Food and elixirs", { 1, 0.83, 0.42 } }, { "From your group", { 0.56, 0.78, 1 } }, { "Your group", { 0.8, 0.7, 1 } } }
local RED, GOLD, BLUE, VIOLET = { 1, 0.56, 0.48 }, { 1, 0.83, 0.42 }, { 0.56, 0.78, 1 }, { 0.8, 0.7, 1 }
local SIZES = { small = 32, medium = 40, large = 52 }
local function clock(s) return s >= 3600 and ("%dh"):format(s / 3600) or ("%d:%02d"):format(math.floor(s / 60), math.floor(s % 60)) end
local function place()
  local p = GL.settings.remindPos
  R.row:ClearAllPoints()
  if p then R.row:SetPoint("TOP", UIParent, "CENTER", p[1], p[2]) else R.row:SetPoint("TOP", UIParent, "TOP", 0, -150) end
end
function R.ResetPlace() GL.settings.remindPos = nil; if R.row and not combat() then place() end end
-- drag any icon, or the grip at the left end
function R.Drag()
  if combat() or GL.settings.remindLock or not R.row then return end
  R.moving = true
  GameTooltip:Hide()
  R.row:StartMoving()
end
function R.Drop()
  if not R.moving then return end
  R.moving = false
  R.row:StopMovingOrSizing()
  local x, top, ux, uy = R.row:GetCenter(), R.row:GetTop(), UIParent:GetCenter()
  if x and top and ux then GL.settings.remindPos = { x - ux, top - uy }; if not combat() then place() end end
  if R.testUntil then R.Hold(12) end
end
local function row()
  if R.row then return R.row end
  local r = CreateFrame("Frame", "GildedLedgerRemind", UIParent, "SecureHandlerStateTemplate")
  r:SetSize(40, 60); r:SetFrameStrata("MEDIUM"); r:SetClampedToScreen(true); r:SetMovable(true)
  r:EnableMouse(false) -- (only the icons themselves take clicks: nothing invisible in the way)
  R.row = r
  if RegisterStateDriver then RegisterStateDriver(r, "visibility", "[combat] hide; show") end
  place()
  -- the grip: three short lines left of the icons, brighter under the mouse
  local g = CreateFrame("Frame", nil, r); g:SetSize(16, 40); g:SetPoint("TOPRIGHT", r, "TOPLEFT", 4, -20); g:EnableMouse(true); g:RegisterForDrag("LeftButton")
  g.lines = {}
  for i = 1, 3 do local l = kit.tex(g, C.gold, "ARTWORK"); l:SetSize(8, 2); l:SetPoint("CENTER", 0, (2 - i) * 6); g.lines[i] = l end
  g:SetAlpha(0.45)
  g:SetScript("OnEnter", function(self)
    self:SetAlpha(1)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine("Buff reminders", 1, 0.82, 0); GameTooltip:AddLine("Drag to move. Right-click to lock it in place.", 1, 1, 1); GameTooltip:Show()
  end)
  g:SetScript("OnLeave", function(self) self:SetAlpha(0.45); GameTooltip:Hide() end)
  g:SetScript("OnDragStart", function() R.Drag() end); g:SetScript("OnDragStop", function() R.Drop() end)
  g:SetScript("OnMouseUp", function(_, mouse)
    if mouse ~= "RightButton" or R.moving then return end
    GL.settings.remindLock = true; GameTooltip:Hide(); R.Changed()
    GL:Print("Buff reminders are locked in place. Settings > Buff reminders unlocks them.")
  end)
  R.grip = g
  r:SetScript("OnUpdate", function(self, dt)
    self.t = (self.t or 0) + dt
    if self.t < 0.5 then return end
    self.t = 0
    for _, b in ipairs(R.buttons) do
      local e = b.e
      if e and e.ends and b:IsShown() then local l = e.ends - GetTime(); b.label:SetText(l > 0 and clock(l) or "Gone") end
    end
  end)
  return r
end
local function tip(b)
  local e = b.e
  if not e then return end
  GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
  GameTooltip:AddLine(e.name, 1, 0.82, 0)
  if e.why then GameTooltip:AddLine(e.why, 1, 1, 1, true) end
  if e.left then GameTooltip:AddLine("Runs out soon.", 1, 0.83, 0.42) end
  GameTooltip:AddLine(e.act or "", 0.5, 0.9, 0.6)
  if e.choices and #e.choices > 1 then GameTooltip:AddLine("Shift-click: another one (" .. table.concat(e.choices, ", ") .. ")", 0.7, 0.66, 0.58, true) end
  GameTooltip:AddLine("Right-click: not now.  Shift-right-click: never.", 0.7, 0.66, 0.58)
  if not GL.settings.remindLock then GameTooltip:AddLine("Drag to move the row.", 0.7, 0.66, 0.58) end
  GameTooltip:Show()
end
R.Tip = tip
function R.Say(words)
  local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
  if not send then return end
  local instance = LE_PARTY_CATEGORY_INSTANCE or 2
  local where = IsInGroup and IsInGroup(instance) and "INSTANCE_CHAT" or IsInRaid and IsInRaid() and "RAID" or "PARTY"
  if IsInGroup and not IsInGroup() then return end
  pcall(send, words, where)
end
local asked = {}
local function clicked(b, mouse)
  local e = b.e
  if not e or combat() then return end
  local shift = IsShiftKeyDown and IsShiftKeyDown()
  if mouse == "RightButton" then
    if shift then
      R.Mine().never[e.key] = e.name
      GL:Print(("No more reminders for %s. Settings > Buff reminders > \"Hidden reminders\" brings it back."):format(e.name))
    else R.later[e.key] = true end
    GameTooltip:Hide(); R.Check(); return
  end
  if shift then
    if e.choices and #e.choices > 1 and not b.dragged then
      local now = e.picked or e.name
      for i, n in ipairs(e.choices) do if n == now then R.Mine().pick[e.pickKey or e.key] = e.choices[i % #e.choices + 1]; break end end
      R.Check()
      if b.e and b:IsShown() then tip(b) end
    end
    return
  end
  if e.test then GL:Print("This one is only an example."); return end
  if e.say then
    if asked[e.key] and GetTime() - asked[e.key] < 30 then GL:Print("Already asked a moment ago."); return end
    asked[e.key] = GetTime()
    R.Say(e.say)
  end
  R.Soon(1)
end
local function button(i)
  local b = R.buttons[i]
  if b then return b end
  b = CreateFrame("Button", "GildedLedgerRemindButton" .. i, row(), "SecureActionButtonTemplate")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:RegisterForDrag("LeftButton")
  b:SetAttribute("useOnKeyDown", false)
  b.icon = icon(b, 40); b.icon:SetPoint("TOPLEFT")
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.15)
  b.label = text(b, 11, C.text, "CENTER"); b.label:SetPoint("TOP", b, "BOTTOM", 0, -4); b.label:SetWidth(70)
  b.num = text(b, 12, C.text, "RIGHT"); b.num:SetPoint("BOTTOMRIGHT", -3, 3)
  b:SetScript("OnEnter", tip); b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:HookScript("PostClick", clicked)
  b:SetScript("OnDragStart", function(self) self.dragged = true; R.Drag() end)
  b:SetScript("OnDragStop", function(self) R.Drop(); C_Timer.After(0.1, function() self.dragged = false end) end)
  b:Hide()
  R.buttons[i] = b
  return b
end
R.MAX = 12
function R.Render(list)
  if combat() then R.waiting = true; return end
  if #list == 0 and not R.row then return end
  local r, size = row(), SIZES[GL.settings.remindSize] or 40
  local step, x, heads, last = math.max(size + 10, 58), 0, 0, nil
  local n, pad = math.min(#list, R.MAX), (math.max(size + 10, 58) - size) / 2
  local wide = 0 -- (a group is as wide as its icons or its heading, whichever is more)
  for i = 1, n do
    local e, b = list[i], button(i)
    if last ~= e.group then
      if last then x = math.max(x, wide) + 14 end
      heads = heads + 1
      local h = R.heads[heads]
      if not h then h = text(r, 12, C.text); h:SetShadowOffset(1, -1); R.heads[heads] = h end
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", x + pad, 0); h:SetText(GROUPS[e.group][1]); h:SetTextColor(unpack(GROUPS[e.group][2])); h:Show()
      local w = h:GetStringWidth()
      wide = x + pad + (type(w) == "number" and w or 0) + 4
    end
    last = e.group
    e.ends = e.left and GetTime() + e.left or nil
    b.e = e
    b:SetSize(size, size); b.icon:SetSize(size, size)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", r, "TOPLEFT", x + pad, -20)
    b.icon:SetTexture(e.item and GL.ItemIcon(e.item) or e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    local col = e.group == 3 and BLUE or e.group == 4 and VIOLET or e.left and GOLD or RED
    if b.icon.ring then b.icon.ring:SetVertexColor(unpack(col)) end
    b.label:SetWidth(step + 6); b.label:SetText(e.left and clock(e.left) or e.label or "Missing"); b.label:SetTextColor(unpack(col))
    b.num:SetText(e.item and not e.test and count(e.item) > 1 and count(e.item) or "")
    local macro = not e.test and e.macro or nil
    if b.glMacro ~= (macro or "") then
      b.glMacro = macro or ""
      b:SetAttribute("type1", macro and "macro" or nil); b:SetAttribute("macrotext1", macro)
    end
    b:Show()
    x = x + step
  end
  for i = n + 1, #R.buttons do R.buttons[i]:Hide(); R.buttons[i].e = nil end
  for i = heads + 1, #R.heads do R.heads[i]:Hide() end
  r:SetSize(math.max(40, x, wide), size + 40)
  R.grip:SetHeight(size); R.grip:SetShown(n > 0 and not GL.settings.remindLock)
  R.shown = list
end

-- ------------------------------------------------------------------ when to look
local function check()
  if combat() then R.waiting = true; return end
  R.waiting = false
  if R.moving or R.testUntil and GetTime() < R.testUntil then return end
  R.testUntil = nil
  R.soon = nil
  R.Render(R.List())
  if R.soon then
    local token = {}
    R.token = token
    C_Timer.After(R.soon + 0.3, function() if R.token == token then R.Check() end end)
  end
end
R.Check = GL.Timed("buff reminders", check)
local pending
function R.Soon(wait)
  if pending then return end
  pending = true
  C_Timer.After(wait or 0.5, function() pending = false; R.Check() end)
end
local function soon() if on("remind") then R.Soon() end end
GL.Register("BAG_UPDATE_DELAYED", "GROUP_ROSTER_UPDATE", "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "UNIT_INVENTORY_CHANGED", "UNIT_PET", "PLAYER_MOUNT_DISPLAY_CHANGED",
  "READY_CHECK", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_UPDATE_RESTING", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_CONTROL_GAINED", "PLAYER_LEVEL_UP")
GL:On("UNIT_AURA", function(u) if u == "player" then soon() end end)
GL:On("UNIT_INVENTORY_CHANGED", function(u) if u == "player" then soon() end end)
GL:On("UNIT_PET", function(u) if u == "player" then soon() end end)
GL:On("BAG_UPDATE_DELAYED", function() bagsDirty = true; soon() end)
for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
  "PLAYER_UPDATE_RESTING", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_CONTROL_GAINED", "PLAYER_LEVEL_UP" }) do GL:On(e, soon) end
GL:On("READY_CHECK", function()
  if not on("remind") or not on("remindReady") then return end
  R.readyUntil = GetTime() + 35
  R.later, groupAt = {}, -100 -- ("not now" is over: this is the moment)
  R.Check()
  C_Timer.After(36, R.Check)
end)
-- weapons and group mates in reach say nothing when they change: a look now and then
local function tick()
  C_Timer.After(20, tick)
  if on("remind") and not combat() then R.Soon() end
end
GL:On("READY", function() C_Timer.After(5, function() R.Check(); tick() end) end)

-- ------------------------------------------------------------------ an example, for the settings
function R.Hold(seconds) R.testUntil = GetTime() + seconds; C_Timer.After(seconds + 0.5, R.Check) end
function R.Move()
  if combat() then GL:Print("Not in a fight."); return end
  GL.settings.remindLock = false
  R.Test(); R.Hold(30)
  GL:Print("Drag the row where you want it. It stays there.")
end
function R.Test()
  if combat() then GL:Print("Not in a fight."); return end
  local function e(group, n, tex, label, left, why, act) return { key = "test" .. n, group = group, name = n, icon = "Interface\\Icons\\" .. tex, label = label, left = left, why = why, act = act, test = true } end
  R.Render({
    e(1, "Instant Poison", "Ability_Poisons", "Off hand", nil, "Nothing on your off-hand weapon.", "Click to apply it"),
    e(2, "Grilled Squid", "INV_Misc_Fish_13", nil, 100, "The best food you carry for your spec.", "Click to eat"),
    e(2, "Elixir of the Mongoose", "INV_Potion_32", nil, nil, "3 in your bags.", "Click to drink"),
    e(3, "Mark of the Wild", "Spell_Nature_Regeneration", "Lyra", nil, "Lyra can give you this.", "Click to ask in chat"),
    e(4, "Fortitude", "Spell_Holy_WordFortitude", "2 missing", nil, "Thorgal, Nimue. (Shows on a ready check.)", "Click to tell the group"),
  })
  R.Hold(12)
end
function R.Hidden()
  local n = 0
  for _ in pairs(R.Mine().never) do n = n + 1 end
  for _ in pairs(R.later) do n = n + 1 end
  return n
end
function R.ShowAll() wipe(R.Mine().never); wipe(R.later); R.Check() end
function R.Changed() if not (combat()) then R.testUntil = nil; R.Check() end end
