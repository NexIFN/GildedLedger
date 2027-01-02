-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Buff players: a small icon on screen (and a list behind it) that finds the players around you (your group, your target, and anyone with a friendly
-- nameplate showing), works out the best buff you have for each of them, and one button that casts it.
-- Blizzard lets an addon cast only from a real click or key press, one spell per press - so the button always
-- aims at the NEXT player who needs something: click it (or press its key, Key Bindings > AddOns) and it moves on.
-- Once nobody is missing a buff it goes round again and gives everyone a fresh one (a setting), then stops.
-- The icon shows the next buff, who gets it, and how many are left; right-click it for the list and settings.
--   Priest: Power Word: Fortitude on everyone, Divine Spirit on mana users.
--   Mage: Arcane Intellect on mana users.     Druid: Mark of the Wild on everyone.
--   Paladin: one blessing each - Might for rage and energy users, Wisdom for mana users, then Kings, Light, Sanctuary
--     (whichever you know, and not one another paladin already gave).
-- The rank fits the player: a buff can't go on someone more than 10 levels below the rank's level.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local Actions = GL.Actions
local BF = {}
GL.Buffer = BF

_G["BINDING_NAME_CLICK GildedLedgerBuffButton:LeftButton"] = "Buff the next nearby player"
GL.defaults.buffStrangers = true -- players outside your group, from friendly nameplates
GL.defaults.buffSkipPvP = true   -- buffing a PvP-flagged player flags you
GL.defaults.buffKingsFirst = false
GL.defaults.buffFresh = true      -- 2.72.0: once nobody is missing one, recast the buffs people already have so their time starts over

local function combat() return InCombatLockdown and InCombatLockdown() end
local function myClass() return UnitClass and select(2, UnitClass("player")) end
local plain = function(v) return GL.QoL and GL.QoL.Plain and GL.QoL.Plain(v) or v end

-- name, the rank levels, who wants it ("all" or "mana"), and the group versions that count as having it
BF.SPELLS = {
  ["Power Word: Fortitude"] = { ranks = { 1, 12, 24, 36, 48, 60 }, also = { "Prayer of Fortitude" } },
  ["Divine Spirit"] = { ranks = { 30, 40, 50, 60 }, also = { "Prayer of Spirit" } },
  ["Arcane Intellect"] = { ranks = { 1, 14, 28, 42, 56 }, also = { "Arcane Brilliance" } },
  ["Mark of the Wild"] = { ranks = { 1, 10, 20, 30, 40, 50, 60 }, also = { "Gift of the Wild" } },
  ["Blessing of Might"] = { ranks = { 4, 12, 22, 32, 42, 52, 60 }, blessing = true },
  ["Blessing of Wisdom"] = { ranks = { 14, 24, 34, 44, 54, 60 }, blessing = true },
  ["Blessing of Kings"] = { ranks = { 20 }, blessing = true },
  ["Blessing of Light"] = { ranks = { 40, 50, 60 }, blessing = true },
  ["Blessing of Sanctuary"] = { ranks = { 30, 40, 50, 60 }, blessing = true },
}
BF.CLASS = {
  PRIEST = { { "Power Word: Fortitude", "all" }, { "Divine Spirit", "mana" } },
  MAGE = { { "Arcane Intellect", "mana" } },
  DRUID = { { "Mark of the Wild", "all" } },
  PALADIN = "blessing",
}
BF.SHORT = { ["Power Word: Fortitude"] = "Fortitude", ["Divine Spirit"] = "Spirit", ["Arcane Intellect"] = "Intellect",
  ["Mark of the Wild"] = "Mark of the Wild", ["Blessing of Might"] = "Might", ["Blessing of Wisdom"] = "Wisdom",
  ["Blessing of Kings"] = "Kings", ["Blessing of Light"] = "Light", ["Blessing of Sanctuary"] = "Sanctuary" }
BF.REFRESH = 120        -- recast a buff with less than this many seconds left
BF.REFRESH_BLESSING = 30 -- (blessings last 5 minutes)
-- "fresh": given in the last few minutes; anything older gets recast when buffFresh is on
BF.FULL, BF.FULL_BLESSING = 1800, 300
BF.FRESH, BF.FRESH_BLESSING = 180, 60
BF.given, BF.skip = {}, {} -- guid..spell -> when you last cast it on them / until when it's set aside (the game refused it)

-- ------------------------------------------------------------------ what you can cast
-- the highest rank of a spell in your spellbook: a number, 0 when you don't have it, true when you have it but the
-- spellbook shows no ranks
local rankCache = {}
GL.Register("SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "LEARNED_SPELL_IN_SKILL_LINE") -- (the second is older clients)
GL:On("SPELLS_CHANGED", function() rankCache = {} end)
GL:On("LEARNED_SPELL_IN_TAB", function() rankCache = {} end)
GL:On("LEARNED_SPELL_IN_SKILL_LINE", function() rankCache = {} end)
function BF.Rank(name)
  if rankCache[name] == nil then rankCache[name] = BF.ReadRank(name) end
  return rankCache[name]
end
function BF.ClearRanks() rankCache = {} end
function BF.ReadRank(name)
  return GL.SpellRank(name)
end
-- the spell to cast on a player of this level: "Name(Rank N)", or the plain name; nil when they're too low for it
function BF.CastName(name, level)
  local have = BF.Rank(name)
  if have == 0 then return nil end
  if have == true then return name end
  -- (2.98.2) your best rank goes by the plain name, which the game always takes; only a lower one needs its number
  local function say(r) return r >= have and name or ("%s(Rank %d)"):format(name, r) end
  local ranks = BF.SPELLS[name] and BF.SPELLS[name].ranks or {}
  if not level or level <= 0 then return say(have) end -- (level unknown: the best)
  for r = math.min(have, #ranks > 0 and #ranks or have), 1, -1 do
    if not ranks[r] or ranks[r] <= level + 10 then return say(r) end
  end
end

-- ------------------------------------------------------------------ a player's buffs
-- { [name] = { left = seconds or math.huge, mine = bool } }
-- (2.84.0) kept per player until the game says their buffs changed (UNIT_AURA): reading everyone's again every second came to
-- 5,000 questions to the game in one go in a busy town. New faces are read a dozen at a time.
local auraOf, unitGuid, reads = {}, {}, 0
BF.READS = 12
function BF.AurasOf(unit, guid)
  local now = GetTime()
  local c = guid and auraOf[guid]
  if not c or now - c.t > 30 or now < c.t then
    if guid and unit ~= "player" and reads >= BF.READS then return c and c.a or nil end
    reads = reads + 1
    c = { t = now, a = BF.Auras(unit) }
    if guid then auraOf[guid] = c end
  end
  for _, a in pairs(c.a) do a.left = a.expires and a.expires - now or math.huge end
  return c.a
end
function BF.ForgetAuras() wipe(auraOf); wipe(unitGuid) end
GL.Register("UNIT_AURA")
GL:On("UNIT_AURA", function(unit) local g = unitGuid[unit]; if g then auraOf[g] = nil end end)
function BF.Auras(unit)
  local out = {}
  for i = 1, 40 do
    local name, expires, source, full
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
      local a = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
      if not a then break end
      name, expires, source, full = plain(a.name), plain(a.expirationTime), plain(a.sourceUnit), plain(a.duration)
    elseif UnitBuff then
      local n, _, _, _, d, e, src = UnitBuff(unit, i)
      if not n then break end
      name, expires, source, full = plain(n), plain(e), plain(src), plain(d)
    else break end
    if name then
      local left = (expires and expires > 0) and (expires - GetTime()) or math.huge
      local mine = source == "player"
      local had = out[name]
      if not had or left > had.left then out[name] = { left = left, expires = left < math.huge and expires or nil, full = full and full > 0 and full or nil, mine = mine or (had and had.mine) } end
    end
  end
  return out
end
local function has(auras, name, refresh)
  local names = { name }
  for _, n in ipairs(BF.SPELLS[name] and BF.SPELLS[name].also or {}) do names[#names + 1] = n end
  if BF.SPELLS[name] and BF.SPELLS[name].blessing then names[#names + 1] = "Greater " .. name end
  for _, n in ipairs(names) do
    local a = auras[n]
    if a and a.left > refresh then return true end
  end
  return false
end
local function usesMana(unit)
  local p = UnitPowerType and UnitPowerType(unit)
  if p == nil then
    local cls = select(2, UnitClass(unit))
    return cls ~= "WARRIOR" and cls ~= "ROGUE"
  end
  return p == 0
end

-- what this player should get from you, best first: { spell names }
function BF.Wanted(unit, auras)
  local plan = BF.CLASS[myClass() or ""]
  local out = {}
  if plan == "blessing" then
    -- one blessing per player from each paladin: yours is there (and not running out) - nothing to do
    for n, a in pairs(auras) do
      if a.mine and n:find("Blessing of") and a.left > BF.REFRESH_BLESSING then return out end
    end
    local mana = usesMana(unit)
    local order = mana and { "Blessing of Wisdom", "Blessing of Kings", "Blessing of Light", "Blessing of Sanctuary", "Blessing of Might" }
      or { "Blessing of Might", "Blessing of Kings", "Blessing of Sanctuary", "Blessing of Light" }
    if GL.settings.buffKingsFirst then table.insert(order, 1, "Blessing of Kings") end
    for _, n in ipairs(order) do
      local other = auras[n] or auras["Greater " .. n]
      if BF.Rank(n) ~= 0 and not (other and not other.mine) then out[1] = n; return out end
    end
    return out
  end
  for _, s in ipairs(plan or {}) do
    local name, who = s[1], s[2]
    if (who == "all" or usesMana(unit)) and BF.Rank(name) ~= 0 and not has(auras, name, BF.REFRESH) then out[#out + 1] = name end
  end
  return out
end
-- buffs of yours they already have, but not freshly given: worth casting again so the time starts over
function BF.TopUp(unit, auras, guid)
  local out = {}
  if GL.settings.buffFresh == false then return out end
  local plan = BF.CLASS[myClass() or ""]
  local function check(name, full, fresh)
    local a = auras[name]
    if not a or BF.Rank(name) == 0 then return end
    local key, now = (guid or "") .. name, GetTime()
    if BF.given[key] and now - BF.given[key] < fresh then return end
    if BF.skip[key] and now < BF.skip[key] then return end
    if a.left == math.huge or a.left < (a.full or full) - fresh then out[#out + 1] = name end
  end
  if plan == "blessing" then -- the blessing you gave them, never a different one
    for n, a in pairs(auras) do if a.mine and BF.SPELLS[n] and BF.SPELLS[n].blessing then check(n, BF.FULL_BLESSING, BF.FRESH_BLESSING) break end end
    return out
  end
  for _, s in ipairs(plan or {}) do
    local group = false -- the longer group version is on them: a single cast can't replace it
    for _, n in ipairs(BF.SPELLS[s[1]].also or {}) do group = group or auras[n] ~= nil end
    if not group and (s[2] == "all" or usesMana(unit)) then check(s[1], BF.FULL, BF.FRESH) end
  end
  return out
end
function BF.CanBuffOthers()
  local plan = BF.CLASS[myClass() or ""]
  if plan == "blessing" then
    for n, s in pairs(BF.SPELLS) do if s.blessing and BF.Rank(n) ~= 0 then return true end end
    return false
  end
  for _, s in ipairs(plan or {}) do if BF.Rank(s[1]) ~= 0 then return true end end
  return false
end

-- ------------------------------------------------------------------ who's around
local function inRange(spell, unit)
  local r
  if C_Spell and C_Spell.IsSpellInRange then r = C_Spell.IsSpellInRange(spell, unit)
  elseif IsSpellInRange then r = IsSpellInRange(spell, unit) end
  if r == nil and CheckInteractDistance and not (InCombatLockdown and InCombatLockdown()) then r = CheckInteractDistance(unit, 4) end -- (refused in a fight)
  return r == true or r == 1
end
-- every player you could buff: { unit, guid, name, class, level, group, pvp }
function BF.Players()
  local units = { "player" }
  if IsInRaid and IsInRaid() then for i = 1, 40 do units[#units + 1] = "raid" .. i end
  else for i = 1, 4 do units[#units + 1] = "party" .. i end end
  units[#units + 1] = "target" -- (not "mouseover": by the time you click, the mouse is over the button)
  if GL.settings.buffStrangers ~= false then for i = 1, 40 do units[#units + 1] = "nameplate" .. i end end
  local seen, out = {}, {}
  for _, u in ipairs(units) do
    local guid = UnitExists(u) and plain(UnitGUID(u))
    if guid and not seen[guid] and UnitIsPlayer(u) and (u == "player" or (UnitCanAssist and UnitCanAssist("player", u)))
      and not (UnitIsDeadOrGhost and UnitIsDeadOrGhost(u)) and (not UnitIsConnected or UnitIsConnected(u)) then
      seen[guid] = true
      local _, cls = UnitClass(u)
      local first, last = UnitName(u)
      first, last = plain(first), plain(last)
      out[#out + 1] = { unit = u, guid = guid, name = first or "?", surname = type(last) == "string" and last ~= "" and last or nil, class = cls, level = UnitLevel(u),
        group = u == "player" or u:find("^party") or u:find("^raid") or (UnitInParty and UnitInParty(u)) or (UnitInRaid and UnitInRaid(u)) and true,
        pvp = UnitIsPVP and UnitIsPVP(u) and not UnitIsPVP("player") }
    end
  end
  return out
end

BF.pending = {} -- guid..spell -> time a cast on them went through (their aura may not show yet)
-- the plan: every player with what they get and why not
function BF.Plan()
  local list = {}
  reads = 0
  wipe(unitGuid)
  local players = BF.Players()
  if #players > 80 or not BF.swept or GetTime() - BF.swept > 120 then -- (people who left)
    BF.swept = GetTime()
    local here = {}
    for _, p in ipairs(players) do here[p.guid] = true end
    for g in pairs(auraOf) do if not here[g] then auraOf[g] = nil end end
  end
  for _, p in ipairs(players) do
    unitGuid[p.unit] = p.guid
    local auras = BF.AurasOf(p.unit, p.guid)
    if auras then -- (else: their turn comes in a second)
    local want = BF.Wanted(p.unit, auras)
    if #want == 0 then want = BF.TopUp(p.unit, auras, p.guid); p.top = #want > 0 end
    local left = {}
    local tooLow, later = false, false
    for _, n in ipairs(want) do
      local t = BF.pending[p.guid .. n]
      local off = BF.skip[p.guid .. n]
      if off and GetTime() < off and p.unit ~= "target" then later = true
      elseif not (t and GetTime() - t < 4) then
        if BF.CastName(n, p.level) then left[#left + 1] = n else tooLow = true end
      end
    end
    p.want = left
    if #left == 0 and tooLow and not p.top then p.state = "low"; p.want = want
    elseif #left == 0 and later and not p.top then p.state = "later"; p.want = want
    elseif #left == 0 then p.state = "done"
    elseif p.pvp and GL.settings.buffSkipPvP ~= false then p.state = "pvp"
    else
      p.cast = BF.CastName(left[1], p.level)
      if not p.cast then p.state = "low"
      elseif p.unit ~= "player" and not inRange(left[1], p.unit) then p.state = "range"
      else p.state = "ready" end
    end
    list[#list + 1] = p
    end
  end
  local ORDER = { ready = 1, range = 2, pvp = 3, later = 4, low = 5, done = 6 }
  table.sort(list, function(a, b)
    if ORDER[a.state] ~= ORDER[b.state] then return ORDER[a.state] < ORDER[b.state] end
    if (a.top and 1 or 0) ~= (b.top and 1 or 0) then return not a.top end -- missing a buff comes before a fresh one
    if (a.unit == "player") ~= (b.unit == "player") then return a.unit == "player" end -- yourself first
    if (a.group and 1 or 0) ~= (b.group and 1 or 0) then return a.group and true or false end
    return a.name < b.name
  end)
  return list
end

-- ------------------------------------------------------------------ the window
local CLASS_HEX = function(cls)
  local c = RAID_CLASS_COLORS and cls and RAID_CLASS_COLORS[cls]
  return c and ("ff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) or "ffffffff"
end
local STATE = { done = "|cff73e68call set|r", pvp = "|cfffab84dPvP - skipped|r", low = "|cfff26b6btoo low level|r",
  range = "|cffb39e7dout of range|r", later = "|cffb39e7dtried, later|r" }

-- the plan and the next cast, for the icon and the list
function BF:Compute()
  local list = self.CanBuffOthers() and self.Plan() or {}
  local need, ready = 0, 0
  self.top = 0
  for _, d in ipairs(list) do
    if d.state ~= "done" and not d.top then need = need + 1 end
    if d.state == "ready" and d.top then self.top = self.top + 1 end
    if d.state == "ready" then ready = ready + #d.want end
  end
  -- the next one: the player you picked, else the first ready
  local nxt
  for _, d in ipairs(list) do if d.state == "ready" and d.guid == self.choice then nxt = d end end
  if not nxt then self.choice = nil; for _, d in ipairs(list) do if d.state == "ready" then nxt = d; break end end end
  self.list, self.target, self.need, self.ready = list, nxt, need, ready
  return list, nxt, need, ready
end
local function spellIcon(name)
  return name and ((C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(name)) or (GetSpellTexture and GetSpellTexture(name)))
end
BF.SpellIcon = spellIcon
-- the macro for the next cast.
-- (2.98.2) WoW Forever doesn't cast at a nameplate ("[@nameplate3]" does nothing, and nothing says so), which is how everyone
-- outside your group was aimed at. They're targeted by name instead, as the game's own right-click menu does it, buffed, and
-- your own target comes back. The name goes in both spellings; the game skips the one it doesn't know.
function BF.Macro(nxt)
  if not nxt then return "" end
  if not nxt.unit:find("^nameplate") then return ("/cast [@%s] %s"):format(nxt.unit, nxt.cast) end
  local name, out = nxt.name, {}
  local first, last = name:match("^([^%s%-]+)[%s%-]+(.+)$")
  if not first then first, last = name, nxt.surname end
  if last then out[1], out[2] = "/targetexact " .. first .. "-" .. last, "/targetexact " .. first .. " " .. last
  else out[1] = "/targetexact " .. first end
  out[#out + 1] = "/cast [@target,help,nodead] " .. nxt.cast
  out[#out + 1] = UnitExists and UnitExists("target") and "/targetlasttarget" or "/cleartarget"
  return table.concat(out, "\n")
end
-- just before the click: the button is aimed again, so a target you picked a moment ago is given back
function BF.Aim(b)
  if combat() then return end
  local macro = BF.Macro(BF.target)
  if b.glMacro ~= macro then b.glMacro = macro; b:SetAttribute(b == BF.icon and "*macrotext1" or "macrotext", macro) end
end

-- everything: work out the next cast, aim the icon at it, and paint the list if it's open
function BF:Refresh()
  if combat() then
    if self.icon then self.icon.Paint(true) end
    if self.panel and self.panel:IsShown() then self.panel.status:SetText("|cfffab84dIn combat: buffing waits until it ends.|r"); self.panel.wait:Show() end
    return
  end
  local show = GL.settings.buffIcon ~= false and self.CanBuffOthers()
  if not show and not (self.panel and self.panel:IsShown()) then
    if self.icon then self.icon:Hide() end
    return
  end
  self:Compute()
  if show then self:Icon():Show(); BF.Aim(self.icon); self.icon.Paint()
  elseif self.icon then self.icon:Hide() end
  self:Paint()
end
function BF:Update() return self:Refresh() end

function BF:Paint()
  local p = self.panel
  if not p or not p:IsShown() then return end
  p.wait:Hide()
  local list, nxt, need, ready = self.list or {}, self.target, self.need or 0, self.ready or 0
  for i, r in ipairs(p.rows) do
    local d = list[i]
    r.d = d
    r:SetShown(d ~= nil)
    if d then
      r.icon:SetTexture(spellIcon(d.want[1]) or "Interface\\RaidFrame\\ReadyCheck-Ready")
      r.name:SetText(("|c%s%s|r  |cffb39e7d%s%s|r"):format(CLASS_HEX(d.class), d.name, (d.level or 0) > 0 and d.level or "??",
        d.group and "" or "  nearby"))
      local what = {}
      for _, n in ipairs(d.want) do what[#what + 1] = BF.SHORT[n] or n end
      r.info:SetText(d.state == "ready" and ((d.top and "|cff8cc8ff%s again|r" or "|cff73e68c%s|r"):format(table.concat(what, ", "))) or STATE[d.state] or "")
    end
  end
  p.more:SetText(#list > #p.rows and ("and %d more"):format(#list - #p.rows) or "")
  p.sub:SetText(#list == 0 and "Nobody around yet" or ("%d player%s around, %d need%s a buff%s"):format(#list, #list == 1 and "" or "s",
    need, need == 1 and "s" or "", (self.top or 0) > 0 and (", %d can get a fresh one"):format(self.top) or ""))
  if not self.CanBuffOthers() then
    Actions.Aim(p, nil, "Your class has no buffs for others")
    p.status:SetText("Priests, mages, druids and paladins can buff other players.")
  elseif nxt then
    p.action.glMacro = BF.Macro(nxt)
    Actions.Aim(p, p.action.glMacro, ("%s: %s  (%d left)"):format(BF.SHORT[nxt.want[1]] or nxt.want[1], nxt.name, ready))
    p.status:SetText(BF.note and GetTime() - BF.noteAt < 12 and BF.note or "The small buff icon does the same, and stays on screen.")
  else
    Actions.Aim(p, nil, need > 0 and "Nobody in range needs a buff" or (GL.settings.buffFresh ~= false and "Everyone has a fresh buff" or "Everyone around is buffed"))
    p.status:SetText("")
  end
  local key = BF.PlatesCVar()
  local plates = key and GetCVar(key)
  local platesOff = GL.settings.buffStrangers ~= false and plates ~= nil and tostring(plates) ~= "1"
  p.foot:SetText(platesOff and "Others only show with the game's friendly nameplates on." or "Click a player to buff them next.")
end

-- ------------------------------------------------------------------ the icon: on screen all the time
GL.defaults.buffIcon = true
-- Forever splits friendly nameplates into players and NPCs; only the players' are wanted (NPCs stay clear to click)
function BF.PlatesCVar()
  for _, k in ipairs({ "nameplateShowFriendlyPlayers", "nameplateShowFriends" }) do if GetCVar and GetCVar(k) ~= nil then return k end end
end
-- 2.86.0: the addon no longer switches nameplates. If they were left on, say once where the game's switch is.
GL:On("READY", function()
  if GL.db.platesNote then return end
  GL.db.platesNote = true
  local key = BF.PlatesCVar()
  local function isOn(k) return k and GetCVar and tostring((GetCVar(k))) == "1" end
  if isOn(key) or isOn("nameplateShowFriendlyNpcs") then
    GL:Print("Friendly nameplates are on. Gilded Ledger no longer has a switch for them; to change it, open the game's Options and search for nameplates.")
  end
end)
function BF:Icon()
  if self.icon then return self.icon end
  local b = CreateFrame("Button", "GildedLedgerBuffButton", UIParent, "SecureActionButtonTemplate")
  b:SetSize(42, 42); b:SetFrameStrata("MEDIUM"); b:SetClampedToScreen(true)
  b:SetMovable(true); b:RegisterForDrag("LeftButton")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetAttribute("*type1", "macro"); b:SetAttribute("*macrotext1", "") -- left button, whatever else is held (a key like Shift-B)
  b:SetAttribute("useOnKeyDown", false) -- it acts on release: without this a key bound to it did nothing
  b.border = b:CreateTexture(nil, "BACKGROUND"); b.border:SetPoint("TOPLEFT", -3, 3); b.border:SetPoint("BOTTOMRIGHT", 3, -3)
  b.border:SetColorTexture(0.85, 0.68, 0.3, 0.9)
  b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints(); b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.15)
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge"); b.count:SetPoint("BOTTOMRIGHT", -1, 2)
  b.who = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.who:SetPoint("TOP", b, "BOTTOM", 0, -5); b.who:SetWidth(120); b.who:SetJustifyH("CENTER")
  local pos = GL.settings.buffIconPos
  if pos then b:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else b:SetPoint("CENTER", UIParent, "CENTER", -300, -160) end
  b:SetScript("OnDragStart", function(self) if IsShiftKeyDown and IsShiftKeyDown() and not combat() then self:StartMoving() end end)
  b:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    GL.settings.buffIconPos = { point, rel, x, y }
  end)
  b:HookScript("PreClick", function(self, mouse) if mouse ~= "RightButton" then BF.Press(self) end end)
  b:HookScript("PostClick", function(_, mouse)
    if mouse == "RightButton" then BF:Toggle() return end
    BF.Tried()
    C_Timer.After(0.3, function() BF:Refresh() end)
  end)
  function b.Paint(inCombat)
    local t = BF.target
    b.tex:SetTexture(spellIcon(t and t.want[1]) or "Interface\\Icons\\Spell_Holy_WordFortitude")
    b.tex:SetDesaturated(not t or inCombat)
    b.tex:SetAlpha((t and not inCombat) and 1 or 0.55)
    if t and t.top then b.border:SetColorTexture(0.40, 0.70, 1, 0.9) -- blue: everyone has one, this is a fresh one
    else b.border:SetColorTexture(t and 0.35 or 0.5, t and 0.85 or 0.45, t and 0.4 or 0.35, 0.9) end
    b.count:SetText((BF.ready or 0) > 0 and BF.ready or "")
    b.who:SetText(inCombat and "|cfffab84din combat|r" or (t and t.name) or "")
    if GameTooltip:IsOwned(b) then b:GetScript("OnEnter")(b) end
  end
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local t = BF.target
    GameTooltip:AddLine("Buff players", 1, 0.82, 0)
    if t then
      GameTooltip:AddLine(("Next: %s on %s"):format(t.cast, t.name), 1, 1, 1)
      if t.top then GameTooltip:AddLine("Nobody is missing one: this starts their time over.", 0.55, 0.78, 1, true) end
      GameTooltip:AddLine(("%d buff%s ready to cast around you"):format(BF.ready or 0, (BF.ready or 0) == 1 and "" or "s"), 0.8, 0.8, 0.8)
    else
      GameTooltip:AddLine((BF.need or 0) > 0 and "Nobody in range needs a buff." or GL.settings.buffFresh ~= false and "Everyone around has a fresh buff." or "Everyone around is buffed.", 1, 1, 1)
    end
    GameTooltip:AddLine("Click: cast it.  Right-click: the list and settings.  Shift-drag: move.", 0.6, 0.6, 0.6, true)
    local key = GetBindingKey and GetBindingKey("CLICK GildedLedgerBuffButton:LeftButton")
    GameTooltip:AddLine(key and ("Key: " .. key) or "Set a key under Key Bindings > AddOns to cast without clicking.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:Hide()
  self.icon = b
  return b
end
function BF.ToggleIcon()
  GL.settings.buffIcon = GL.settings.buffIcon == false
  if combat() then GL:Print("The buff icon changes when combat ends."); BF.waiting = true; return end
  if GL.settings.buffIcon and not BF.CanBuffOthers() then GL:Print("Your class has no buffs to give others, so the buff icon stays hidden.") end
  BF:Refresh()
  GL:Print("Buff icon: " .. (GL.settings.buffIcon and "on" or "off"))
end
-- keeping it current: once a second out of combat (players come and go, buffs run out)
local ticker = CreateFrame("Frame")
local refresh = GL.Timed("(buff icon)", function() BF:Refresh() end)
ticker:SetScript("OnUpdate", function(self, dt)
  self.t = (self.t or 0) + dt
  if self.t < 1 then return end
  self.t = 0
  if GL.settings and (GL.settings.buffIcon ~= false or (BF.panel and BF.panel:IsShown())) then refresh() end
end)
BF.ticker = ticker

function BF:Show()
  if not self.panel and combat() then return GL:Print("You're in combat; the buff window opens when it ends.") end
  if not self.panel then
    local p = Actions.Popup("buff", "Buff players", "Spell_Holy_WordFortitude", "GildedLedgerBuffListButton", 470)
    for _, r in ipairs(p.rows) do
      r:SetScript("OnClick", function(row) if row.d and not combat() then BF.choice = row.d.guid; BF:Update() end end)
      r:SetScript("OnEnter", function(row)
        local d = row.d
        if not d then return end
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:AddLine(d.name, 1, 0.82, 0)
        if #d.want == 0 then GameTooltip:AddLine("Has everything you can give.", 1, 1, 1) end
        for _, n in ipairs(d.want) do GameTooltip:AddLine(BF.CastName(n, d.level) or (n .. "  (too low for any rank)"), 1, 1, 1) end
        if d.state == "pvp" then GameTooltip:AddLine("Flagged for PvP: buffing them would flag you too.", 0.98, 0.72, 0.3, true) end
        GameTooltip:AddLine("Click to buff them next.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
      end)
    end
    p.strangers = kit.check(p, "Players outside my group too", "buffStrangers", function() BF:Update() end)
    p.strangers:SetWidth(300); p.strangers:SetPoint("TOPLEFT", 16, -288)
    p.pvp = kit.check(p, "Skip PvP-flagged players", "buffSkipPvP", function() BF:Update() end)
    p.pvp:SetWidth(300); p.pvp:SetPoint("TOPLEFT", 16, -308)
    p.fresh = kit.check(p, "Fresh buffs for people who have one already", "buffFresh", function() BF:Update() end)
    p.fresh:SetWidth(300); p.fresh:SetPoint("TOPLEFT", 16, -328)
    local me = select(2, UnitClass("player"))
    if me == "PALADIN" then
      p.kings = kit.check(p, "Kings first when I know it", "buffKingsFirst", function() BF:Update() end)
      p.kings:SetWidth(300); p.kings:SetPoint("TOPLEFT", 16, -348)
    end
    p.action:HookScript("PreClick", function(self) BF.Press(self) end)
    p.action:HookScript("PostClick", function() BF.Tried(); C_Timer.After(0.3, function() BF:Update() end) end)
    self.panel = p
  end
  self.panel:Show()
  self.panel.wait:SetShown(combat() and true or false)
  self:Update()
end
function BF:Toggle() if self.panel and self.panel:IsShown() then self.panel:Hide() else self:Show() end end

-- 2.98.4: the last presses and what the game made of each, for /gl buff report (no names: the text gets pasted around)
BF.log = {}
function BF.Note(t, now)
  table.insert(BF.log, 1, { t = now, cast = t and t.cast, unit = t and t.unit:gsub("%d+$", ""), level = t and t.level, two = t and (t.surname or t.name:find("[%s%-]")) and true,
    top = t and t.top, choice = t and BF.choice == t.guid, fight = combat() and true, had = UnitExists and UnitExists("target") and true })
  BF.log[9] = nil
end
local function lastPress(within) local l = BF.log[1]; return l and GetTime() - l.t < within and l or nil end
GL.Register("UNIT_SPELLCAST_SENT", "PLAYER_TARGET_CHANGED", "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED")
GL:On("UNIT_SPELLCAST_SENT", function(unit) local l = unit == "player" and lastPress(1.5); if l then l.sent = true end end)
GL:On("PLAYER_TARGET_CHANGED", function() local l = lastPress(1); if l then l.moved = (l.moved or 0) + 1 end end)
local function refused(_, what) local l = lastPress(1); if l then l.blocked = tostring(plain(what) or "?") end end
GL:On("ADDON_ACTION_FORBIDDEN", refused)
GL:On("ADDON_ACTION_BLOCKED", refused)
function BF.Report()
  local plan = BF.CLASS[myClass() or ""]
  local out = {}
  if not plan then return out end
  out[1] = ("Buffing others: %s, level %s"):format(myClass(), tostring((UnitLevel and UnitLevel("player")) or "?"))
  local known = {}
  for name in pairs(BF.SPELLS) do local r = BF.Rank(name); if r ~= 0 then known[#known + 1] = name .. (r == true and " (no ranks shown)" or " rank " .. r) end end
  table.sort(known)
  out[#out + 1] = "  can cast: " .. (#known > 0 and table.concat(known, ", ") or "nothing found in the spellbook")
  local key = BF.PlatesCVar()
  out[#out + 1] = ("  icon %s, outside the group %s, skip PvP %s, friendly nameplates %s, act on key down %s"):format(GL.settings.buffIcon ~= false and "on" or "off",
    GL.settings.buffStrangers ~= false and "on" or "off", GL.settings.buffSkipPvP ~= false and "on" or "off", tostring((key and GetCVar(key)) or "?"), tostring((GetCVar and GetCVar("ActionButtonUseKeyDown")) or "?"))
  local n = {}
  for _, p in ipairs(BF.list or {}) do local k = (p.group and "group " or "others ") .. p.state .. (p.top and " (fresh)" or ""); n[k] = (n[k] or 0) + 1 end
  local around = {}
  for k, c in pairs(n) do around[#around + 1] = k .. " " .. c end
  table.sort(around)
  out[#out + 1] = "  around you: " .. (#around > 0 and table.concat(around, ", ") or "nobody")
  if #BF.log == 0 then out[#out + 1] = "  the button hasn't been pressed yet" end
  for _, l in ipairs(BF.log) do
    out[#out + 1] = ("  %ds ago: %s on %s%s%s -> %s"):format(GetTime() - l.t, l.cast or "nothing to cast", l.unit or "nobody", l.level and (" level " .. l.level) or "",
      (l.two and ", two names" or "") .. (l.top and ", fresh" or "") .. (l.had and ", had a target" or "") .. (l.fight and ", in combat" or ""),
      (l.done and "cast" or l.sent and "sent, didn't finish" or "no cast") .. ((l.moved or 0) > 0 and (", target changed %dx"):format(l.moved) or "")
        .. (l.blocked and (", blocked: " .. l.blocked) or "") .. (l.err and (", game says: " .. l.err) or ""))
  end
  return out
end
function BF.ShowReport()
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local lines = BF.Report()
  table.insert(lines, 1, "Gilded Ledger " .. tostring(meta and meta("GildedLedger", "Version") or "?"))
  if not lines[2] then lines[2] = "This class has no buffs for others." end
  GL.Diag:Show(table.concat(lines, "\n"), "Gilded Ledger buff report")
end

-- the game wouldn't take a fresh one (someone's stronger rank is on them, or they're out of sight): move on to the next player
-- instead of offering the same one forever
local function setAside(seconds)
  local t = BF.target
  if not (t and t.want and t.want[1]) then return end
  BF.skip[t.guid .. t.want[1]] = GetTime() + seconds
  if BF.choice == t.guid then BF.choice = nil end
  BF.tries = nil
  C_Timer.After(0.1, function() BF:Refresh() end)
end
local function tell(text)
  BF.note, BF.noteAt = text, GetTime()
  if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(text, 1, 0.72, 0.3) end
end
-- a press. Nothing cast after two spread-out ones at somebody outside your group (three for anyone else): say so and move on.
-- (noted before the click: the game may answer while it's still going through. The list's button answers press and release.)
function BF.Press(b)
  local now = GetTime()
  BF.Aim(b)
  if not BF.pressed or now - BF.pressed > 0.3 then BF.Note(BF.target, now) end
  BF.pressed = now
end
function BF.Tried()
  local t, now = BF.target, GetTime()
  if not (t and t.want and t.want[1]) then BF.tries = nil return end
  local key, r = t.guid .. t.want[1], BF.tries
  if not r or r.key ~= key then BF.tries = { key = key, n = 1, t = now } return end
  if now - r.t < 1.6 then return end -- (still on the global cooldown)
  r.n, r.t = r.n + 1, now
  local far = t.unit:find("^nameplate")
  if r.n < (far and 2 or 3) then return end
  C_Timer.After(0.6, function() -- (this press may still land)
    if BF.tries ~= r then return end
    tell(far and ("Couldn't buff %s from here. Click them first, then the buff button."):format(t.name) or ("The game won't buff %s right now."):format(t.name))
    BF.target = t; setAside(60)
  end)
end
GL.Register("UI_ERROR_MESSAGE")
GL:On("UI_ERROR_MESSAGE", function(_, message)
  message = plain(message)
  local l = lastPress(2)
  if l and type(message) == "string" and not l.err then l.err = message end
  if type(message) ~= "string" or not BF.pressed or GetTime() - BF.pressed > 2 then return end
  if message == rawget(_G, "SPELL_FAILED_AURA_BOUNCED") or message:lower():find("more powerful", 1, true) then setAside(300)
  elseif message == rawget(_G, "SPELL_FAILED_LINE_OF_SIGHT") then setAside(15) end
end)

-- a cast went through: that player has it, even before their buff shows
GL.Register("UNIT_SPELLCAST_SUCCEEDED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED")
GL:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
  if unit ~= "player" then return end
  local l = lastPress(4)
  if l then l.done = true end
  if not BF.target then return end
  local name = spellID and ((C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or (GetSpellInfo and GetSpellInfo(spellID)))
  local t = BF.target
  if name and t.want and t.want[1] == name then
    BF.pending[t.guid .. name] = GetTime()
    BF.given[t.guid .. name] = GetTime()
    auraOf[t.guid] = nil -- (read theirs again)
    BF.tries = nil
    if BF.choice == t.guid and #t.want <= 1 then BF.choice = nil end
  end
end)
GL:On("PLAYER_REGEN_DISABLED", function() BF:Refresh() end)
GL:On("PLAYER_REGEN_ENABLED", function() BF.waiting = nil; wipe(auraOf); BF:Refresh() end) -- (others' buffs aren't followed in a fight)
GL:On("READY", function() C_Timer.After(2, function() BF:Refresh() end) end)
