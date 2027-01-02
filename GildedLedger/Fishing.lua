-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Fishing. Put a fishing pole in your hands and:
--  * one key fishes: press it to cast (or to put on the lure this water needs), press it again when you hear the
--    splash to reel in - while the bobber is out the key becomes the game's Interact key, which reaches the bobber
--    through soft targeting. Double right-click on the world can cast too. Out of combat only; in combat the key is yours.
--  * the splash is the loudest thing you hear: sound effects up, music, ambience and dialog down, and sound keeps
--    playing when the game is in the background. Your volumes come back when the pole goes. (The game doesn't tell
--    addons when a fish bites - on purpose - so the game's own splash is the cue; the bar shows when bites usually come.)
--  * the fishing bar: Cast and Lure buttons, your skill against this water's, a timer for the cast with your usual bite
--    time marked, a "no bite, cast again" note, got-aways counted, and this session's catch with its worth.
-- Every catch is remembered by zone. Data\FishingGuide.lua has the zones, ranks, trainers, gear and route.
local _, GL = ...
local Q = GL.QoL
local FB = { session = nil }
GL.Fishing = FB
local D = GL.defaults
D.fishBar, D.fishSound, D.fishSoundMode = true, false, "focus"
D.fishOneKey, D.fishDouble, D.fishAutoLure, D.fishLureAlways, D.fishNoBite, D.fishSoft = true, false, true, false, true, true
GL.Register("UNIT_INVENTORY_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
  "UI_ERROR_MESSAGE", "PLAYER_REGEN_DISABLED", "SKILL_LINES_CHANGED", "UPDATE_BINDINGS", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA",
  "BAG_UPDATE_DELAYED", "LOOT_OPENED")
local now = function() return GetTime and GetTime() or time() end

-- ------------------------------------------------------------------ the pole, skill, lures
local POLE_SUBCLASS = 20
FB.SPELLS = { [7620] = true, [7731] = true, [7732] = true, [18248] = true, [7733] = true, [7734] = true, [131474] = true }
-- the lures in use, best first: { item, bonus } (kept for older callers; Data\FishingGuide.lua has the full list)
FB.LURES = { { 6533, 100 }, { 6532, 75 }, { 7307, 75 }, { 6811, 50 }, { 6530, 50 }, { 6529, 25 } }
function FB.PoleEquipped()
  local id = GetInventoryItemID and GetInventoryItemID("player", 16)
  if not id then return false end
  local classID, subID = GL.ItemClass(id)
  return classID == 2 and subID == POLE_SUBCLASS
end
function FB.Skill()
  if not (GetProfessions and GetProfessionInfo) then return nil end
  local _, _, _, fishing = GetProfessions()
  if fishing then
    local _, _, rank, max, _, _, _, mod = GetProfessionInfo(fishing)
    return Q.Plain(rank), Q.Plain(max), tonumber(Q.Plain(mod)) or 0
  end
end
function FB.SpellName()
  local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(7620)
  return n or (GetSpellInfo and GetSpellInfo(7620)) or "Fishing"
end
function FB.IsFishing(spellID)
  spellID = Q.Plain(spellID)
  if spellID and FB.SPELLS[spellID] then return true end
  local n = spellID and ((C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or (GetSpellInfo and GetSpellInfo(spellID)))
  return n ~= nil and n == FB.SpellName()
end
-- the lure on the pole now: seconds left, or nil
function FB.LureOn()
  if not GetWeaponEnchantInfo then return nil end
  local ok, has, ms = pcall(GetWeaponEnchantInfo)
  if ok and Q.Plain(has) then return (tonumber(Q.Plain(ms)) or 0) / 1000 end
  return nil -- (said out loud: tostring() of no answer at all is an error)
end
local function ready(id)
  local fn = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if not fn then return true end
  local ok, start, dur = pcall(fn, id)
  return not ok or (tonumber(start) or 0) == 0 or (tonumber(dur) or 0) <= 1.5
end
-- the lures you can use now: { item, bonus, free } (the hat must be worn and off cooldown)
function FB.Lures(skill)
  local out = {}
  for _, l in ipairs(GL.FISH and GL.FISH.LURES or {}) do
    local id, bonus, _, need = l[1], l[2], l[3], l[4] or 0
    local have
    if l.hat then have = GetInventoryItemID and GetInventoryItemID("player", 1) == id and ready(id)
    else have = GL.Owned(id) > 0 end
    if have and (skill == nil or skill >= need) then out[#out + 1] = { id, bonus, free = l.hat or id == 268880 } end
  end
  return out
end
-- the lure for this water: the free one first, then the cheapest that's enough, else the strongest. nil when no lure is
-- needed (your skill already reaches the water's sure-catch skill) unless "always" is on.
function FB.PickLure(skill, need, always)
  local list = FB.Lures(skill)
  if #list == 0 then return nil end
  if need and skill and skill >= need and not always then return nil, "enough" end
  table.sort(list, function(a, b) if (a.free and 1 or 0) ~= (b.free and 1 or 0) then return a.free end return a[2] < b[2] end)
  if need and skill then
    for _, l in ipairs(list) do if skill + l[2] >= need then return l[1], l[2] end end
  end
  local best
  for _, l in ipairs(list) do if not best or l[2] > best[2] or (l[2] == best[2] and l.free) then best = l end end
  return best[1], best[2]
end
function FB.BestLure() return FB.PickLure(FB.Skill(), nil, true) end

-- ------------------------------------------------------------------ the water you're at
-- tier (1-6), its { cast, sure, name } and how it was told, from the map id (any language), the subzone or the zone name
function FB.Zone()
  local F = GL.FISH
  if not F then return nil end
  local sub = Q.Plain(GetSubZoneText and GetSubZoneText())
  if sub and F.SUBZONES[sub] then return F.SUBZONES[sub], F.TIERS[F.SUBZONES[sub]], sub end
  local map = C_Map and C_Map.GetBestMapForUnit and Q.Plain(C_Map.GetBestMapForUnit("player"))
  local name = Q.Plain(GetRealZoneText and GetRealZoneText())
  for i, t in ipairs(F.TIERS) do
    for _, m in ipairs(t.maps) do if m == map then return i, t, name end end
  end
  for i, t in ipairs(F.TIERS) do
    for _, z in ipairs(t.zones) do if z == name then return i, t, name end end
  end
end
-- what your skill does here: "sure" (nothing gets away), "some" (some get away), "none" (nothing bites), with the numbers
function FB.Verdict(skill, lure)
  local _, t, where = FB.Zone()
  if not (t and skill) then return nil end
  local eff = skill + (lure or 0)
  local v = eff >= t.sure and "sure" or eff >= t.cast and "some" or "none"
  return v, t, where, eff
end
-- about how many catches from one skill to another
function FB.CatchesTo(from, to)
  local n = 0
  for _, r in ipairs(GL.FISH and GL.FISH.RATES or {}) do
    local a, b = math.max(from, r[1]), math.min(to, r[2])
    if b > a then n = n + (b - a) * r[3] end
  end
  return n
end
-- the next rank to learn: { rank, ready = true when you can learn it now }
function FB.NextRank(skill, max, level)
  if not (skill and max) then return nil end
  for _, r in ipairs(GL.FISH and GL.FISH.RANKS or {}) do
    if r.max > max then
      return { rank = r, ready = skill >= r.from and (level or 0) >= r.level, skill = skill >= r.from, level = (level or 0) >= r.level }
    end
  end
end
-- trainers on your side (both sides' when asked), nearest first if the map can say
function FB.Trainers(all)
  local side = UnitFactionGroup and UnitFactionGroup("player")
  local out = {}
  for _, t in ipairs(GL.FISH and GL.FISH.TRAINERS or {}) do
    if all or t[6] == "Both" or t[6] == side then
      local map = t[2] or (GL.Nav and GL.Nav.MapByName and GL.Nav.MapByName(t[5]))
      local p = map and { map = map, x = t[3] / 100, y = t[4] / 100, label = t[1] }
      local d = p and GL.Nav and GL.Nav.Measure and GL.Nav.Measure(p)
      out[#out + 1] = { name = t[1], zone = t[5], side = t[6], x = t[3], y = t[4], point = p, dist = d }
    end
  end
  table.sort(out, function(a, b)
    if a.dist and b.dist then return a.dist < b.dist end
    if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
    return a.zone < b.zone
  end)
  return out
end
function FB.GoTo(name, map, x, y, zone, what)
  map = map or (GL.Nav and GL.Nav.MapByName and GL.Nav.MapByName(zone))
  if not map then GL:Print(("%s is in %s at %.1f, %.1f."):format(name, zone or "?", x, y)); return false end
  GL.db.trip = { name = name, title = "fishing", points = { { map = map, x = x / 100, y = y / 100, label = name } }, text = what and (name .. " - " .. what) or name }
  GL.settings.arrow = true
  GL:Fire("TRIP_CHANGED")
  GL:Print(("Heading to %s%s."):format(name, zone and (" in " .. zone) or ""))
  return true
end
function FB.GoTrainer()
  local t = FB.Trainers()[1]
  if not t then return false end
  return FB.GoTo(t.name, t.point and t.point.map, t.x, t.y, t.zone, "fishing trainer")
end

-- ------------------------------------------------------------------ catches, bites, got-aways
function FB.Log()
  GL.db.fishing = GL.db.fishing or {}
  return GL.db.fishing
end
local function value(id, n)
  local p = GL.AuctionPrice(id) or GL.SellPrice(id)
  return p * n
end
function FB.Session()
  local s = FB.session
  if not s or time() - s.last > 1800 then
    s = { start = time(), last = time(), n = 0, worth = 0, items = {}, casts = 0, noBite = 0, away = 0, early = 0, skill0 = FB.Skill() }
    FB.session = s
  end
  return s
end
function FB.Catch(id, n)
  local zone = Q.Plain(GetRealZoneText and GetRealZoneText()) or "?"
  local log = FB.Log()
  log[zone] = log[zone] or {}
  log[zone][id] = (log[zone][id] or 0) + n
  local s = FB.Session()
  s.n, s.worth, s.last = s.n + n, s.worth + value(id, n), time()
  s.items[id] = (s.items[id] or 0) + n
  FB.Paint()
end
-- seconds from cast to bite, the last 30
function FB.Bites()
  GL.db.fishBites = GL.db.fishBites or {}
  return GL.db.fishBites
end
function FB.NoteBite(sec)
  if not sec or sec < 1 or sec > 31 then return end
  local b = FB.Bites()
  b[#b + 1] = math.floor(sec * 10 + 0.5) / 10
  while #b > 30 do table.remove(b, 1) end
end
function FB.BiteTime()
  local b = FB.Bites()
  if #b < 3 then return nil end
  local s = {}
  for i, v in ipairs(b) do s[i] = v end
  table.sort(s)
  return s[math.ceil(#s / 2)], s[math.max(1, math.floor(#s * 0.1 + 0.5))], #s
end
FB.cast = nil -- the cast in the water: { t0, dur, stopAt, looted }
function FB.CastStart(dur)
  local s = FB.Session()
  s.casts, s.last = s.casts + 1, time()
  FB.cast = { t0 = now(), dur = dur or 30 }
  FB.note = nil
  FB.ApplyKeys()
  FB.Paint()
end
function FB.CastStop()
  local c = FB.cast
  if not c then return end
  c.stopAt = now()
  local function settle()
    if FB.cast ~= c then return end
    FB.cast = nil
    local s = FB.Session()
    local spent = c.stopAt - c.t0
    if c.looted then FB.NoteBite(spent)
    elseif not c.away and spent >= c.dur - 1.5 then
      s.noBite = s.noBite + 1
      FB.note = "No bite that cast - cast again."
      if GL.settings.fishNoBite ~= false and PlaySound then
        local id = SOUNDKIT and (SOUNDKIT.TELL_MESSAGE or SOUNDKIT.RAID_WARNING) or 3081
        pcall(PlaySound, id)
      end
    end
    FB.Update()
  end
  if C_Timer and C_Timer.After then C_Timer.After(1.2, settle) else settle() end
end
GL:On("UNIT_SPELLCAST_CHANNEL_START", function(unit, _, spellID)
  if unit ~= "player" or not FB.IsFishing(spellID) then return end
  local dur
  if UnitChannelInfo then
    local _, _, _, st, en = UnitChannelInfo("player")
    st, en = tonumber(Q.Plain(st)), tonumber(Q.Plain(en))
    if st and en and en > st then dur = (en - st) / 1000 end
  end
  FB.CastStart(dur)
end)
GL:On("UNIT_SPELLCAST_CHANNEL_STOP", function(unit, _, spellID)
  if unit ~= "player" or not FB.cast then return end
  if spellID and not FB.IsFishing(spellID) then return end
  FB.CastStop()
end)
GL:On("LOOT_OPENED", function()
  if not (IsFishingLoot and IsFishingLoot()) then return end
  if FB.cast then FB.cast.looted = true end
  for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do
    local link = Q.Plain(GetLootSlotLink(slot))
    local id = link and tonumber(tostring(link):match("item:(%d+)"))
    if id then local _, _, n = GetLootSlotInfo(slot); FB.Catch(id, n or 1) end
  end
end)
-- "Your fish got away!" / "No fish are hooked."
GL:On("UI_ERROR_MESSAGE", function(a, b)
  local msg = Q.Plain(type(b) == "string" and b or a)
  if type(msg) ~= "string" then return end
  local away = rawget(_G, "ERR_FISH_ESCAPED") or "Your fish got away!"
  local early = rawget(_G, "ERR_FISH_NOT_HOOKED") or "No fish are hooked."
  local s = FB.Session()
  if msg == away then
    s.away = s.away + 1
    if FB.cast then FB.cast.away = true end
    local zone = Q.Plain(GetRealZoneText and GetRealZoneText()) or "?"
    GL.db.fishAway = GL.db.fishAway or {}
    GL.db.fishAway[zone] = (GL.db.fishAway[zone] or 0) + 1
    local _, t = FB.Zone()
    FB.note = t and ("One got away - this water wants %d for no escapes."):format(t.sure) or "One got away."
    FB.Paint()
  elseif msg == early then
    s.early = s.early + 1
    FB.note = "Too soon - wait for the splash."
    FB.Paint()
  end
end)

-- ------------------------------------------------------------------ one key
-- the button the key clicks: casts, or puts on the lure this water needs. While the bobber is out the key is the game's
-- Interact key instead (set as an override binding: only out of combat, so in combat the key does its usual thing).
_G["BINDING_NAME_CLICK GildedLedgerFishKey:LeftButton"] = "Fish: cast, lure, then reel in"
local keyBtn, dblBtn
local function clear(o) if ClearOverrideBindings then ClearOverrideBindings(o) end end
local function bind(o, k, what) if SetOverrideBinding then SetOverrideBinding(o, true, k, what) end end
local function bindClick(o, k, name) if SetOverrideBindingClick then SetOverrideBindingClick(o, true, k, name, "LeftButton") end end
local owner = CreateFrame("Frame", "GildedLedgerFishBindings", UIParent)
local dblOwner = CreateFrame("Frame", nil, UIParent)
local function secure(name, clicks)
  local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
  b:SetSize(1, 1); b:SetPoint("TOPLEFT", -10, 10)
  b:RegisterForClicks(unpack(clicks))
  b:SetAttribute("type", "spell"); b:SetAttribute("spell", FB.SpellName())
  return b
end
local function buildKeys()
  if keyBtn then return end
  keyBtn = secure("GildedLedgerFishKey", { "AnyUp", "AnyDown" })
  dblBtn = secure("GildedLedgerFishDouble", { "AnyUp" })
  dblBtn:SetAttribute("useOnKeyDown", false) -- (the double click's binding only sees the mouse button come up)
  dblBtn:SetScript("PostClick", function() if not InCombatLockdown() then clear(dblOwner) end end)
end
function FB.KeyButton() buildKeys(); return keyBtn, dblBtn end
FB.keyMode = nil
function FB.Keys()
  local keys, seen = {}, {}
  local function add(k) if k and k ~= "" and not seen[k] then seen[k] = true; keys[#keys + 1] = k end end
  add(GL.settings.fishKey)
  if GetBindingKey then for _, k in ipairs({ GetBindingKey("CLICK GildedLedgerFishKey:LeftButton") }) do add(k) end end
  return keys
end
function FB.KeyText()
  local k = FB.Keys()[1]
  if not k then return nil end
  return GetBindingText and GetBindingText(k, "KEY_") or k
end
-- what the key does next: "cast", "lure" or "reel"; sets the buttons (out of combat)
function FB.SetAction()
  if not keyBtn then return end
  local skill, _, mod = FB.Skill()
  local _, t = FB.Zone()
  local lure, bonus
  if GL.settings.fishAutoLure ~= false and not FB.LureOn() then
    lure, bonus = FB.PickLure(skill and (skill + (mod or 0)), t and t.sure, GL.settings.fishLureAlways)
  end
  for _, b in ipairs({ keyBtn, dblBtn }) do
    if lure then b:SetAttribute("type", "item"); b:SetAttribute("item", "item:" .. lure); b:SetAttribute("target-slot", 16)
    else b:SetAttribute("type", "spell"); b:SetAttribute("spell", FB.SpellName()); b:SetAttribute("item", nil) end
  end
  FB.next, FB.nextLure, FB.lureBonus = lure and "lure" or "cast", lure, bonus or FB.lureBonus
end
function FB.ApplyKeys()
  if InCombatLockdown and InCombatLockdown() then FB.waiting = true; return false end
  buildKeys()
  local want = GL.settings.fishOneKey ~= false and FB.PoleEquipped()
  local mode = want and (FB.cast and "reel" or "cast") or nil
  FB.SetAction()
  local keys = FB.Keys()
  clear(owner)
  FB.keyMode = mode
  if mode then
    for _, k in ipairs(keys) do
      if mode == "reel" then bind(owner, k, "INTERACTTARGET") else bindClick(owner, k, "GildedLedgerFishKey") end
    end
  end
  FB.keySig = table.concat(keys, " ")
  return true
end
-- double right-click on the world casts (or lures), like the old fishing addons
FB.lastRight = 0
function FB.WorldClick(btn)
  if btn ~= "RightButton" or not GL.settings.fishDouble or FB.cast then return end
  if (InCombatLockdown and InCombatLockdown()) or not FB.PoleEquipped() then return end
  if UnitExists and UnitExists("mouseover") then return end
  local t = now()
  if t - FB.lastRight < 0.4 then
    buildKeys(); FB.SetAction()
    bindClick(dblOwner, "BUTTON2", "GildedLedgerFishDouble")
    FB.armed = true
    if C_Timer and C_Timer.After then C_Timer.After(2, function() FB.armed = nil; if not InCombatLockdown() then clear(dblOwner) end end) end
    FB.lastRight = 0
  else FB.lastRight = t end
end
-- (2.67.0: the game world is only listened to once this is switched on)
function FB.HookWorld()
  if FB.worldHooked or not GL.settings.fishDouble or not (WorldFrame and WorldFrame.HookScript) then return end
  FB.worldHooked = true
  WorldFrame:HookScript("OnMouseDown", function(_, btn) FB.WorldClick(btn) end)
end
GL:On("READY", FB.HookWorld)
-- leaving: the sound and soft targeting settings go back (the next cast sets them again)
GL:On("PLAYER_LOGOUT", function() pcall(FB.Sound, false) end)
GL:On("PLAYER_REGEN_DISABLED", function()
  -- (combat is starting: the last moment the keys can be handed back)
  clear(owner); clear(dblOwner); FB.keyMode = nil; FB.waiting = true
end)
-- a key bound to "Gilded Ledger fishing" in the game's key bindings joins in (our own overrides don't change that list)
GL:On("UPDATE_BINDINGS", function()
  if FB.keyMode ~= "cast" or (InCombatLockdown and InCombatLockdown()) then return end
  if table.concat(FB.Keys(), " ") ~= FB.keySig then FB.ApplyKeys() end
end)

-- pick a key: the next key or side mouse button pressed (Escape cancels)
local picker
FB.MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
FB.MODS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, UNKNOWN = true }
function FB.KeyName(key)
  if FB.MODS[key] then return nil end
  local k = FB.MOUSE[key] or key
  local mods = ""
  if IsAltKeyDown and IsAltKeyDown() then mods = mods .. "ALT-" end
  if IsControlKeyDown and IsControlKeyDown() then mods = mods .. "CTRL-" end
  if IsShiftKeyDown and IsShiftKeyDown() then mods = mods .. "SHIFT-" end
  return mods .. k
end
function FB.SetKey(key)
  if InCombatLockdown and InCombatLockdown() then GL:Print("Set the fishing key out of combat."); return false end
  GL.settings.fishKey = key
  FB.ApplyKeys()
  GL:Print(key and ("Fishing key: %s - press it to cast, again on the splash to reel in. Only while you hold a pole."):format(FB.KeyText() or key)
    or "Fishing key cleared.")
  if GL.UI and GL.UI.RefreshFishing then GL.UI:RefreshFishing() end
  return true
end
function FB.PickKey()
  if not picker then
    picker = CreateFrame("Button", "GildedLedgerFishKeyPicker", UIParent, "BackdropTemplate")
    picker:SetAllPoints(UIParent); picker:SetFrameStrata("FULLSCREEN_DIALOG"); picker:EnableKeyboard(true)
    picker:RegisterForClicks("AnyUp")
    if picker.SetBackdrop then picker:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" }); picker:SetBackdropColor(0, 0, 0, 0.55) end
    picker.text = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge"); picker.text:SetPoint("CENTER")
    picker.text:SetText("Press the key (or side mouse button) for fishing.\nEscape cancels.")
    picker:SetScript("OnKeyDown", function(self, key)
      if key == "ESCAPE" then self:Hide(); return end
      local k = FB.KeyName(key)
      if k then self:Hide(); FB.SetKey(k) end
    end)
    picker:SetScript("OnClick", function(self, btn)
      local k = FB.MOUSE[btn] and FB.KeyName(btn)
      if k then self:Hide(); FB.SetKey(k) else self.text:SetText("Left and right click are for the game - use a key or a side button.\nEscape cancels.") end
    end)
  end
  picker:Show()
end

-- ------------------------------------------------------------------ sound and soft targeting while fishing
FB.SOUND = {
  focus = { Sound_SFXVolume = "1", Sound_MusicVolume = "0", Sound_AmbienceVolume = "0", Sound_DialogVolume = "0", Sound_EnableSoundWhenGameIsInBG = "1" },
  loud = { Sound_MasterVolume = "1", Sound_SFXVolume = "1", Sound_MusicVolume = "0", Sound_AmbienceVolume = "0", Sound_DialogVolume = "0", Sound_EnableSoundWhenGameIsInBG = "1" },
}
FB.SOFT = { SoftTargetInteract = "3", SoftTargetInteractArc = "2", SoftTargetInteractRange = "30", SoftTargetIconGameObject = "1" }
local function getCVar(k)
  if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(k) end
  return GetCVar and GetCVar(k)
end
local function setCVar(k, v)
  if C_CVar and C_CVar.SetCVar then return pcall(C_CVar.SetCVar, k, v) end
  return SetCVar and pcall(SetCVar, k, v)
end
function FB.SoundMode()
  local m = GL.settings.fishSoundMode
  if GL.settings.fishSound == true and (m == nil or m == "off") then m = "focus" end
  return FB.SOUND[m] and m or "off"
end
-- set a group of game settings, remembering the ones changed (saved, so a crash can't leave them)
local function push(key, want)
  if GL.db[key] then return end
  local was = {}
  for k, v in pairs(want) do
    local cur = getCVar(k)
    if cur ~= nil and tostring(cur) ~= v then
      -- soft targeting: only ever made wider, never narrower than you have it
      if not (key == "fishSoftWas" and tonumber(cur) and tonumber(cur) >= tonumber(v)) then was[k] = { tostring(cur), v }; setCVar(k, v) end
    end
  end
  GL.db[key] = was
end
local function pop(key)
  local was = GL.db[key]
  if not was then return end
  -- put back what we changed, unless something else changed it since
  for k, p in pairs(was) do if tostring(getCVar(k)) == p[2] then setCVar(k, p[1]) end end
  GL.db[key] = nil
end
function FB.Sound(on)
  if on and FB.SoundMode() ~= "off" then push("fishSoundWas", FB.SOUND[FB.SoundMode()]) else pop("fishSoundWas") end
  if on and GL.settings.fishSoft ~= false and GL.settings.fishOneKey ~= false then push("fishSoftWas", FB.SOFT) else pop("fishSoftWas") end
end

-- ------------------------------------------------------------------ the bar
local bar
local function secureButton(label, w, kind)
  local b = CreateFrame("Button", nil, bar, "SecureActionButtonTemplate,UIPanelButtonTemplate")
  b:SetSize(w, 22); b:SetText(label)
  b:RegisterForClicks("AnyUp", "AnyDown")
  b:SetAttribute("type", kind)
  return b
end
local function build()
  bar = CreateFrame("Frame", "GildedLedgerFishingBar", UIParent, "BackdropTemplate")
  bar:SetSize(320, 90); bar:SetFrameStrata("MEDIUM"); bar:SetClampedToScreen(true)
  bar:SetMovable(true); bar:EnableMouse(true); bar:RegisterForDrag("LeftButton")
  if bar.SetBackdrop then
    bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    bar:SetBackdropColor(0.04, 0.06, 0.09, 0.9); bar:SetBackdropBorderColor(0.4, 0.65, 0.85, 0.9)
  end
  bar:SetScript("OnDragStart", bar.StartMoving)
  bar:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local p, _, rp, x, y = self:GetPoint(); GL.db.fishPos = { p, rp, x, y } end)
  bar.cast = secureButton("Cast", 64, "spell"); bar.cast:SetPoint("TOPLEFT", 8, -8)
  bar.lure = secureButton("Lure", 84, "item"); bar.lure:SetPoint("LEFT", bar.cast, "RIGHT", 6, 0)
  bar.lure:SetAttribute("target-slot", 16)
  bar.skill = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); bar.skill:SetPoint("TOPRIGHT", -10, -8); bar.skill:SetJustifyH("RIGHT")
  bar.water = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); bar.water:SetPoint("TOPRIGHT", -10, -21); bar.water:SetJustifyH("RIGHT")
  -- the cast timer, with your usual bite time marked
  bar.track = bar:CreateTexture(nil, "ARTWORK"); bar.track:SetPoint("TOPLEFT", 10, -38); bar.track:SetSize(300, 8)
  bar.track:SetColorTexture(1, 1, 1, 0.08)
  bar.fill = bar:CreateTexture(nil, "OVERLAY"); bar.fill:SetPoint("LEFT", bar.track, "LEFT"); bar.fill:SetSize(1, 8)
  bar.fill:SetColorTexture(0.35, 0.7, 0.95, 0.85)
  bar.mark = bar:CreateTexture(nil, "OVERLAY", nil, 2); bar.mark:SetSize(2, 12); bar.mark:SetColorTexture(1, 0.82, 0.3, 1); bar.mark:Hide()
  bar.time = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); bar.time:SetPoint("TOPLEFT", 10, -49); bar.time:SetWidth(300); bar.time:SetJustifyH("LEFT")
  bar.line = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); bar.line:SetPoint("BOTTOMLEFT", 10, 8); bar.line:SetWidth(300); bar.line:SetJustifyH("LEFT")
  bar:SetScript("OnUpdate", function(self, dt)
    self.tick = (self.tick or 0) + dt
    if self.tick < 0.1 then return end
    self.tick = 0
    FB.PaintTimer()
  end)
  local pos = GL.db.fishPos
  if pos then bar:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 220) end
  bar:Hide()
end
FB.Bar = function() return bar end
function FB.PaintTimer()
  if not bar or not bar:IsShown() then return end
  local c = FB.cast
  local med = FB.BiteTime()
  if c then
    local spent = now() - c.t0
    local w = math.max(1, math.min(300, 300 * spent / c.dur))
    bar.fill:SetWidth(w)
    local late = med and spent > med + 4
    bar.fill:SetColorTexture(late and 0.95 or 0.35, late and 0.6 or 0.7, late and 0.3 or 0.95, 0.85)
    bar.time:SetText(("%.0fs of %.0fs%s"):format(spent, c.dur, med and ("  -  bites usually by %.0fs"):format(med) or "  -  listen for the splash"))
  else
    bar.fill:SetWidth(1)
    local s = FB.session
    bar.time:SetText(FB.note or (s and s.casts > 0 and "Line's out of the water." or ""))
  end
  if med and (c and c.dur or 30) > 0 then
    bar.mark:ClearAllPoints(); bar.mark:SetPoint("CENTER", bar.track, "LEFT", 300 * med / ((c and c.dur) or 30), 0); bar.mark:Show()
  else bar.mark:Hide() end
end
function FB.Paint()
  if not bar or not bar:IsShown() then return end
  local rank, max, mod = FB.Skill()
  local lure = FB.LureOn()
  bar.skill:SetText(rank and ("Fishing %d / %d%s"):format(rank, max or 300, (mod or 0) > 0 and (" (+%d)"):format(mod) or "") or "")
  local v, t = FB.Verdict(rank and (rank + (mod or 0)), lure and FB.lureBonus or 0)
  if v then
    local col = v == "sure" and "73e68c" or v == "some" and "fab84d" or "ff6060"
    bar.water:SetText(("|cff%s%s|r  (%d sure)"):format(col, v == "sure" and "nothing gets away" or v == "some" and "some get away" or ("needs " .. t.cast .. " to bite"), t.sure))
  else bar.water:SetText("") end
  local s = FB.session
  local key = FB.KeyText()
  if s and s.n > 0 then
    local hours = math.max((time() - s.start) / 3600, 1 / 60)
    local up = rank and s.skill0 and rank - s.skill0 or 0
    bar.line:SetText(("%d caught, %s (%s/h)%s%s"):format(s.n, GL.Money(s.worth, true), GL.Money(s.worth / hours, true),
      up > 0 and ("  +" .. up .. " skill") or "", s.away > 0 and ("  " .. s.away .. " got away") or ""))
  elseif key and GL.settings.fishOneKey ~= false then bar.line:SetText(("Press %s to cast, again on the splash to reel in."):format(key))
  else bar.line:SetText("Set a fishing key on the Fishing page for one-key fishing.") end
  FB.PaintTimer()
end
function FB.Update()
  if InCombatLockdown and InCombatLockdown() then FB.waiting = true; return end -- (secure buttons: only out of combat)
  FB.waiting = false
  local pole = FB.PoleEquipped()
  FB.ApplyKeys()
  FB.Sound(pole)
  if pole and GL.settings.fishBar ~= false then
    if not bar then build() end
    bar.cast:SetAttribute("spell", FB.SpellName())
    local skill, _, mod = FB.Skill()
    local lure, bonus = FB.PickLure(skill and (skill + (mod or 0)), nil, true)
    bar.lure:SetAttribute("item", lure and ("item:" .. lure) or nil)
    local on = FB.LureOn()
    bar.lure:SetText(on and ("Lure %d:%02d"):format(math.floor(on / 60), math.floor(on % 60)) or lure and ("Lure +" .. bonus) or "No lure")
    bar.lure:SetEnabled(lure ~= nil)
    bar:Show(); FB.Paint()
  elseif bar and bar:IsShown() then bar:Hide() end
  -- the lure runs out: look again then (to put the next one on)
  local on = pole and FB.LureOn()
  if on and on > 0 and C_Timer and C_Timer.After and not FB.lureTimer then
    FB.lureTimer = true
    C_Timer.After(math.min(on + 0.5, 600), function() FB.lureTimer = nil; FB.Update() end)
  end
end
GL:On("PLAYER_EQUIPMENT_CHANGED", function() FB.Update() end)
GL:On("UNIT_INVENTORY_CHANGED", function(unit) if unit == "player" and FB.PoleEquipped() then FB.Update() end end)
GL:On("BAG_UPDATE_DELAYED", function() if FB.PoleEquipped() then FB.Update() end end)
GL:On("SKILL_LINES_CHANGED", function() if bar and bar:IsShown() then FB.Paint() end end)
GL:On("ZONE_CHANGED", function() if FB.PoleEquipped() then FB.Update() end end)
GL:On("ZONE_CHANGED_NEW_AREA", function() if FB.PoleEquipped() then FB.Update() end end)
GL:On("PLAYER_REGEN_ENABLED", function() if FB.waiting then FB.Update() end end)
GL:On("READY", function()
  -- settings left changed by a crash come back first
  if not FB.PoleEquipped() then pop("fishSoundWas"); pop("fishSoftWas") end
  C_Timer.After(3, FB.Update)
end)
GL:On("PLAYER_LOGOUT", function() FB.Sound(false) end)

-- ------------------------------------------------------------------ /gl fish
function FB.Slash(arg)
  arg = (arg or ""):lower()
  local w, rest = arg:match("^(%S*)%s*(.-)$")
  if w == "key" then
    if rest == "off" or rest == "clear" then FB.SetKey(nil) elseif rest ~= "" then FB.SetKey(rest:upper()) else FB.PickKey() end
  elseif w == "double" then GL.settings.fishDouble = not GL.settings.fishDouble; FB.HookWorld(); GL:Print("Double right-click to cast: " .. (GL.settings.fishDouble and "on" or "off"))
  elseif w == "sound" then
    local order = { off = "focus", focus = "loud", loud = "off" }
    GL.settings.fishSoundMode = FB.SOUND[rest] and rest or rest == "off" and "off" or order[FB.SoundMode()]
    GL.settings.fishSound = GL.settings.fishSoundMode ~= "off"
    FB.Sound(false); FB.Update()
    GL:Print("Fishing sound: " .. FB.SoundMode())
  elseif w == "lure" then GL.settings.fishAutoLure = GL.settings.fishAutoLure == false; FB.Update(); GL:Print("Lure automatically: " .. (GL.settings.fishAutoLure and "on" or "off"))
  elseif w == "trainer" then FB.GoTrainer()
  else
    if GL.UI and GL.UI.Show then GL.UI:Show("fishing") end
    GL:Print("/gl fish key [KEY|off]  |  double  |  sound [off|focus|loud]  |  lure  |  trainer")
  end
end
