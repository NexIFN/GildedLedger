-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Buff players: a small icon on screen (and a list behind it) that finds the players around you (your group, your target, and anyone with a friendly
-- nameplate showing), works out the best buff you have for each of them, and one button that casts it.
-- Blizzard lets an addon cast only from a real click or key press, one spell per press - so the button always
-- aims at the NEXT player who needs something: click it (or press its key, Key Bindings > AddOns) and it moves on.
-- The icon shows the next buff, who gets it, and how many are left; right-click it for the list and settings.
--   Priest: Power Word: Fortitude on everyone, Divine Spirit on mana users.
--   Mage: Arcane Intellect on mana users.     Druid: Mark of the Wild on everyone.
--   Paladin: one blessing each - Might for rage and energy users, Wisdom for mana users, then Kings, Light, Sanctuary
--     (whichever you know, and not one another paladin already gave).
-- The rank fits the player: a buff can't go on someone more than 10 levels below the rank's level.
local _, GL = ...
local UI = GL.UI
local kit = UI.kit
local button = kit.button
local Actions = GL.Actions
local BF = {}
GL.Buffer = BF

_G["BINDING_NAME_CLICK GildedLedgerBuffButton:LeftButton"] = "Buff the next nearby player"
GL.defaults.buffStrangers = true -- players outside your group, from friendly nameplates
GL.defaults.buffSkipPvP = true   -- buffing a PvP-flagged player flags you
GL.defaults.buffKingsFirst = false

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

-- ------------------------------------------------------------------ what you can cast
-- the highest rank of a spell in your spellbook: a number, 0 when you don't have it, true when you have it but the
-- spellbook shows no ranks
local rankCache = {}
GL.Register("SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB")
GL:On("SPELLS_CHANGED", function() rankCache = {} end)
GL:On("LEARNED_SPELL_IN_TAB", function() rankCache = {} end)
function BF.Rank(name)
  if rankCache[name] == nil then rankCache[name] = BF.ReadRank(name) end
  return rankCache[name]
end
function BF.ClearRanks() rankCache = {} end
function BF.ReadRank(name)
  local best = 0
  local tabs = GetNumSpellTabs and GetNumSpellTabs() or 0
  local book = BOOKTYPE_SPELL or "spell"
  for t = 1, tabs do
    local _, _, off, num = GetSpellTabInfo(t)
    for i = (off or 0) + 1, (off or 0) + (num or 0) do
      local n, sub = GetSpellBookItemName(i, book)
      if n == name then
        local r = tonumber(tostring(sub or ""):match("(%d+)"))
        if not r then return true end
        if r > best then best = r end
      end
    end
  end
  if best > 0 then return best end
  local known = (C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)) or (GetSpellInfo and GetSpellInfo(name))
  return known and true or 0
end
-- the spell to cast on a player of this level: "Name(Rank N)", or the plain name; nil when they're too low for it
function BF.CastName(name, level)
  local have = BF.Rank(name)
  if have == 0 then return nil end
  if have == true then return name end
  local ranks = BF.SPELLS[name] and BF.SPELLS[name].ranks or {}
  if not level or level <= 0 then return ("%s(Rank %d)"):format(name, have) end -- (level unknown: the best)
  for r = math.min(have, #ranks > 0 and #ranks or have), 1, -1 do
    if not ranks[r] or ranks[r] <= level + 10 then return ("%s(Rank %d)"):format(name, r) end
  end
end

-- ------------------------------------------------------------------ a player's buffs
-- { [name] = { left = seconds or math.huge, mine = bool } }
function BF.Auras(unit)
  local out = {}
  for i = 1, 40 do
    local name, expires, source
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
      local a = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
      if not a then break end
      name, expires, source = plain(a.name), plain(a.expirationTime), plain(a.sourceUnit)
    elseif UnitBuff then
      local n, _, _, _, _, e, src = UnitBuff(unit, i)
      if not n then break end
      name, expires, source = plain(n), plain(e), plain(src)
    else break end
    if name then
      local left = (expires and expires > 0) and (expires - GetTime()) or math.huge
      local mine = source == "player"
      local had = out[name]
      if not had or left > had.left then out[name] = { left = left, mine = mine or (had and had.mine) } end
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
  if r == nil and CheckInteractDistance then r = CheckInteractDistance(unit, 4) end
  return r == true or r == 1
end
-- every player you could buff: { unit, guid, name, class, level, group, pvp }
function BF.Players()
  local units = { "player" }
  if IsInRaid and IsInRaid() then for i = 1, 40 do units[#units + 1] = "raid" .. i end
  else for i = 1, 4 do units[#units + 1] = "party" .. i end end
  units[#units + 1] = "target"; units[#units + 1] = "mouseover"
  if GL.settings.buffStrangers ~= false then for i = 1, 40 do units[#units + 1] = "nameplate" .. i end end
  local seen, out = {}, {}
  for _, u in ipairs(units) do
    local guid = UnitExists(u) and plain(UnitGUID(u))
    if guid and not seen[guid] and UnitIsPlayer(u) and (u == "player" or (UnitCanAssist and UnitCanAssist("player", u)))
      and not (UnitIsDeadOrGhost and UnitIsDeadOrGhost(u)) and (not UnitIsConnected or UnitIsConnected(u)) then
      seen[guid] = true
      local _, cls = UnitClass(u)
      out[#out + 1] = { unit = u, guid = guid, name = plain(UnitName(u)) or "?", class = cls, level = UnitLevel(u),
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
  for _, p in ipairs(BF.Players()) do
    local auras = BF.Auras(p.unit)
    local want = BF.Wanted(p.unit, auras)
    local left = {}
    local tooLow = false
    for _, n in ipairs(want) do
      local t = BF.pending[p.guid .. n]
      if not (t and GetTime() - t < 4) then
        if BF.CastName(n, p.level) then left[#left + 1] = n else tooLow = true end
      end
    end
    p.want = left
    if #left == 0 and tooLow then p.state = "low"; p.want = want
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
  local ORDER = { ready = 1, range = 2, pvp = 3, low = 4, done = 5 }
  table.sort(list, function(a, b)
    if ORDER[a.state] ~= ORDER[b.state] then return ORDER[a.state] < ORDER[b.state] end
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
  range = "|cffb39e7dout of range|r" }

-- the plan and the next cast, for the icon and the list
function BF:Compute()
  local list = self.CanBuffOthers() and self.Plan() or {}
  local need, ready = 0, 0
  for _, d in ipairs(list) do
    if d.state ~= "done" then need = need + 1 end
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
-- the macro for the next cast: left click only, and not with Shift held (Shift-drag moves the icon)
function BF.Macro(nxt)
  if not nxt then return "" end
  return ("/cast [@%s,nomod,btn:1] %s"):format(nxt.unit, nxt.cast)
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
  if show then self:Icon():Show(); self.icon:SetAttribute("macrotext", BF.Macro(self.target)); self.icon.Paint()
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
      r.info:SetText(d.state == "ready" and ("|cff73e68c%s|r"):format(table.concat(what, ", ")) or STATE[d.state] or "")
    end
  end
  p.more:SetText(#list > #p.rows and ("and %d more"):format(#list - #p.rows) or "")
  p.sub:SetText(#list == 0 and "Nobody around yet" or ("%d player%s around, %d need%s a buff"):format(#list, #list == 1 and "" or "s",
    need, need == 1 and "s" or ""))
  if not self.CanBuffOthers() then
    Actions.Aim(p, nil, "Your class has no buffs for others")
    p.status:SetText("Priests, mages, druids and paladins can buff other players.")
  elseif nxt then
    Actions.Aim(p, ("/cast [@%s] %s"):format(nxt.unit, nxt.cast), ("%s: %s  (%d left)"):format(BF.SHORT[nxt.want[1]] or nxt.want[1], nxt.name, ready))
    p.status:SetText("The small buff icon does the same, and stays on screen.")
  else
    Actions.Aim(p, nil, need > 0 and "Nobody in range needs a buff" or "Everyone around is buffed")
    p.status:SetText("")
  end
  local plates = GetCVar and GetCVar("nameplateShowFriends")
  local platesOff = GL.settings.buffStrangers ~= false and plates ~= nil and tostring(plates) ~= "1"
  p.plates:SetShown(platesOff)
  p.foot:SetText(platesOff and "Players outside your group show when friendly nameplates are on." or "Click a player to buff them next.")
end

-- ------------------------------------------------------------------ the icon: on screen all the time
GL.defaults.buffIcon = true
function BF:Icon()
  if self.icon then return self.icon end
  local b = CreateFrame("Button", "GildedLedgerBuffButton", UIParent, "SecureActionButtonTemplate")
  b:SetSize(42, 42); b:SetFrameStrata("MEDIUM"); b:SetClampedToScreen(true)
  b:SetMovable(true); b:RegisterForDrag("LeftButton")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetAttribute("type", "macro"); b:SetAttribute("macrotext", "")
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
  b:HookScript("PostClick", function(_, mouse)
    if mouse == "RightButton" then BF:Toggle() return end
    C_Timer.After(0.3, function() BF:Refresh() end)
  end)
  function b.Paint(inCombat)
    local t = BF.target
    b.tex:SetTexture(spellIcon(t and t.want[1]) or "Interface\\Icons\\Spell_Holy_WordFortitude")
    b.tex:SetDesaturated(not t or inCombat)
    b.tex:SetAlpha((t and not inCombat) and 1 or 0.55)
    b.border:SetColorTexture(t and 0.35 or 0.5, t and 0.85 or 0.45, t and 0.4 or 0.35, 0.9)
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
      GameTooltip:AddLine(("%d buff%s ready to cast around you"):format(BF.ready or 0, (BF.ready or 0) == 1 and "" or "s"), 0.8, 0.8, 0.8)
    else
      GameTooltip:AddLine((BF.need or 0) > 0 and "Nobody in range needs a buff." or "Everyone around is buffed.", 1, 1, 1)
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
ticker:SetScript("OnUpdate", function(self, dt)
  self.t = (self.t or 0) + dt
  if self.t < 1 then return end
  self.t = 0
  if GL.settings and (GL.settings.buffIcon ~= false or (BF.panel and BF.panel:IsShown())) then BF:Refresh() end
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
    p.strangers:SetWidth(300); p.strangers:SetPoint("TOPLEFT", 16, -294)
    p.pvp = kit.check(p, "Skip PvP-flagged players", "buffSkipPvP", function() BF:Update() end)
    p.pvp:SetWidth(300); p.pvp:SetPoint("TOPLEFT", 16, -316)
    local me = select(2, UnitClass("player"))
    if me == "PALADIN" then
      p.kings = kit.check(p, "Kings first when I know it", "buffKingsFirst", function() BF:Update() end)
      p.kings:SetWidth(300); p.kings:SetPoint("TOPLEFT", 16, -338)
    end
    p.plates = button(p, "Show friendly nameplates", 180, 22, function()
      if combat() then return end
      if C_CVar and C_CVar.SetCVar then C_CVar.SetCVar("nameplateShowFriends", "1") elseif SetCVar then SetCVar("nameplateShowFriends", "1") end
      -- the plates are only for finding players; keep them from taking clicks meant for NPCs and objects (2.62.0)
      if GL.NodeGlow and GL.NodeGlow.ClickThrough then GL.NodeGlow.ClickThrough("buff", true) end
      BF:Update()
    end)
    p.plates:SetPoint("TOPLEFT", 16, -362); p.plates:Hide()
    p.action:HookScript("PostClick", function() C_Timer.After(0.3, function() BF:Update() end) end)
    self.panel = p
  end
  self.panel:Show()
  self.panel.wait:SetShown(combat() and true or false)
  self:Update()
end
function BF:Toggle() if self.panel and self.panel:IsShown() then self.panel:Hide() else self:Show() end end

-- a cast went through: that player has it, even before their buff shows
GL.Register("UNIT_SPELLCAST_SUCCEEDED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED")
GL:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
  if unit ~= "player" or not BF.target then return end
  local name = spellID and ((C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or (GetSpellInfo and GetSpellInfo(spellID)))
  local t = BF.target
  if name and t.want and t.want[1] == name then
    BF.pending[t.guid .. name] = GetTime()
    if BF.choice == t.guid and #t.want <= 1 then BF.choice = nil end
  end
end)
GL:On("PLAYER_REGEN_DISABLED", function() BF:Refresh() end)
GL:On("PLAYER_REGEN_ENABLED", function() BF.waiting = nil; BF:Refresh() end)
GL:On("READY", function() C_Timer.After(2, function() BF:Refresh() end) end)
