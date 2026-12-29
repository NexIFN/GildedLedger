-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Profession cooldowns (transmutes, Mooncloth, salt...) on every character: noted when you make one or a
-- profession window shows it, with a pop-up and a line in chat, on any character, when one is ready again.
local _, GL = ...
local CD = {}
GL.Cooldowns = CD
GL.defaults.cdAlerts = true

function CD.All() GL.db.cooldowns = GL.db.cooldowns or {}; return GL.db.cooldowns end
function CD.Mine() return GL.MyEntry(CD.All(), function() return {} end) end

-- note one: cd = seconds left (0 = ready)
local function note(id, name, cd, cast)
  local mine, now = CD.Mine(), time()
  local e = mine[id]
  if cd > 0 then
    mine[id] = { name = name or (e and e.name), ready = now + math.ceil(cd), told = false, cast = cast or (e and e.cast) or nil }
  elseif e and e.ready > now then e.ready = now end -- (ready early; one that was ready already keeps its time)
end
-- read the open profession window
function CD.Read()
  local T = rawget(_G, "C_TradeSkillUI")
  if not (T and T.GetAllRecipeIDs and T.GetRecipeCooldown and T.GetRecipeInfo) then return end
  if T.IsTradeSkillLinked and T.IsTradeSkillLinked() then return end
  for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
    local ok, cd = pcall(T.GetRecipeCooldown, id)
    if ok and type(cd) == "number" and (cd > 60 or CD.Mine()[id]) then
      local info = T.GetRecipeInfo(id)
      if info and info.learned then note(id, info.name, cd) end
    end
  end
end
GL:On("TRADE_SKILL_LIST_UPDATE", function() pcall(CD.Read) end)

-- 2.90.0: noted the moment you make one, window or not: the recipe's own spell cooldown, a second after the cast
local recipes
local function recipe(id)
  if not recipes then recipes = {}; for _, r in ipairs(GL.Profit and GL.Profit:All() or {}) do recipes[r.spell] = r end end
  return recipes[id]
end
function CD.Cast(id)
  local r = recipe(id)
  if not r then return end
  local plain = GL.QoL and GL.QoL.Plain or function(v) return v end
  local left
  local ok, c = pcall(function() return C_Spell and C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(id) end)
  if ok and type(c) == "table" then
    local start, dur = plain(c.startTime), plain(c.duration)
    if type(start) == "number" and type(dur) == "number" and dur > 60 then left = start + dur - GetTime() end
  end
  if left and left > 60 then
    -- (the ones that shared its last timer share this one too)
    local mine = CD.Mine()
    local was = mine[id] and mine[id].ready
    if was then for other, e in pairs(mine) do if other ~= id and other > 0 and math.abs(e.ready - was) <= 3 then note(other, e.name, left) end end end
    note(id, r.name, left, time())
  elseif CD.Mine()[id] then CD.Mine()[id].cast = time() end
  pcall(CD.Read)
end
GL.Register("UNIT_SPELLCAST_SUCCEEDED", "PLAYER_REGEN_ENABLED")
GL:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
  if unit ~= "player" then return end
  local id = GL.QoL and GL.QoL.Plain and GL.QoL.Plain(spellID) or spellID
  if type(id) == "number" and not (InCombatLockdown and InCombatLockdown()) and recipe(id) then C_Timer.After(1, function() CD.Cast(id) end) end
end)
-- the Salt Shaker is an item with a cooldown of its own
local SHAKER = 15846
function CD.Shaker()
  if GL.Owned(SHAKER) == 0 then return end
  local fn = C_Container and C_Container.GetItemCooldown or C_Item and C_Item.GetItemCooldown or rawget(_G, "GetItemCooldown")
  if not fn then return end
  local ok, start, dur = pcall(fn, SHAKER)
  if ok and type(start) == "number" and type(dur) == "number" and dur > 60 and start + dur - GetTime() > 60 then
    local left, e = start + dur - GetTime(), CD.Mine()[-SHAKER]
    if not e or math.abs(e.ready - (time() + left)) > 5 then note(-SHAKER, "Salt Shaker", left, time()) end
  end
end

-- what a recipe makes: its item (the Arcanite Bar of "Transmute: Arcanite")
function CD.Item(id)
  if id < 0 then return -id end
  local r = recipe(id)
  return r and r.item
end
-- every cooldown: { key, who, class, name, item, left (<= 0: ready), also (how many others share its timer) }
-- Transmutes share one timer: they come as one line, the one you made last standing for them.
function CD.Rows()
  local out, now = {}, time()
  for key, list in pairs(CD.All()) do
    local c = GL.db.chars and GL.db.chars[key]
    local es = {}
    for id, e in pairs(list) do es[#es + 1] = { id = id, e = e } end
    table.sort(es, function(a, b) if a.e.ready ~= b.e.ready then return a.e.ready < b.e.ready end return a.id < b.id end)
    local group
    for _, x in ipairs(es) do
      if group and x.e.ready - group.last <= 3 then
        group.also = group.also + 1; group.last = x.e.ready; table.insert(group.all, x.e)
        if (x.e.cast or 0) > (group.cast or 0) then group.id, group.name, group.cast = x.id, x.e.name, x.e.cast end
      else
        group = { key = key, who = c and c.name or tostring(key):match("^[^-]+") or "?", class = c and c.classFile, id = x.id, name = x.e.name or ("Recipe " .. x.id),
          left = x.e.ready - now, last = x.e.ready, cast = x.e.cast, also = 0, all = { x.e }, mine = key == GL.CharKey() }
        out[#out + 1] = group
      end
    end
  end
  for _, r in ipairs(out) do r.item = CD.Item(r.id) end
  table.sort(out, function(a, b) if a.left ~= b.left then return a.left < b.left end return a.name < b.name end)
  return out
end
function CD.Ready()
  local n = 0
  for _, r in ipairs(CD.Rows()) do if r.left <= 0 then n = n + 1 end end
  return n
end
function CD.Check()
  pcall(CD.Shaker)
  if GL.settings.cdAlerts == false then return end
  local new = {}
  for _, r in ipairs(CD.Rows()) do
    if r.left <= 0 then
      local told = true
      for _, e in ipairs(r.all) do if not e.told then told = false; e.told = true end end
      if not told then
        new[#new + 1] = r
        GL:Print(("Ready again: %s on %s."):format(r.name, r.who))
      end
    end
  end
  if #new > 0 then CD.Pop(new) end
end
GL:On("READY", function()
  C_Timer.After(15, CD.Check)
  if C_Timer.NewTicker then C_Timer.NewTicker(30, CD.Check) end
end)

-- ------------------------------------------------------------------ the pop-up
GL.defaults.cdPopup = true
local pop, waiting
local function busy()
  if InCombatLockdown and InCombatLockdown() then return true end
  local afk = UnitIsAFK and UnitIsAFK("player")
  if GL.QoL and GL.QoL.Plain then afk = GL.QoL.Plain(afk) end
  return afk == true
end
GL.defaults.cdSound = true
CD.STAY, CD.MAX = 8, 5 -- seconds it stays (it fades over the last one), and the most it lists
local ROW = 44
local function build()
  local kit, UI = GL.UI.kit, GL.UI
  local f = kit.box(UIParent, 340, 100, "window"); f:Hide()
  f:SetFrameStrata("DIALOG"); f:SetScale(1.15); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  local at = GL.settings.cdPopPos
  if at then f:SetPoint(at[1], UIParent, at[2], at[3], at[4]) else f:SetPoint("TOP", UIParent, "TOP", 0, -150) end
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local a, _, b, x, y = self:GetPoint(); GL.settings.cdPopPos = { a, b, x, y } end)
  f.title = kit.text(f, 16, kit.C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.title:SetPoint("TOPLEFT", 14, -12); f.title:SetWidth(270)
  f.close = kit.button(f, "x", 20, 18, function() f:Hide() end); f.close:SetPoint("TOPRIGHT", -10, -10)
  f.rows = {}
  for i = 1, CD.MAX do
    local r = CreateFrame("Frame", nil, f); r:SetSize(312, ROW - 4); r:SetPoint("TOPLEFT", 14, -36 - (i - 1) * ROW)
    r.icon = kit.icon(r, 32); r.icon:SetPoint("LEFT", 2, 0)
    UI.ItemHover(r, r.icon, function() return r.item end)
    r.name = kit.text(r, 14, kit.C.text); r.name:SetPoint("TOPLEFT", 44, -4); r.name:SetWidth(264)
    r.who = kit.text(r, 12, kit.C.muted); r.who:SetPoint("TOPLEFT", 44, -22); r.who:SetWidth(264)
    f.rows[i] = r
  end
  f.more = kit.text(f, 11, kit.C.muted)
  f.go = kit.button(f, "All cooldowns", 120, 22, function() f:Hide(); UI:Show("cooldowns") end); f.go:SetPoint("BOTTOMLEFT", 14, 12)
  f:SetScript("OnUpdate", function(self, dt)
    self.left = self.left - dt
    if self.left <= 0 then self:Hide() else self:SetAlpha(math.min(1, self.left)) end
  end)
  f:SetScript("OnHide", function(self) self.list = nil end)
  return f
end
local function named(r)
  local cc = r.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.class]
  local who = cc and ("|cff%02x%02x%02x%s|r"):format(cc.r * 255, cc.g * 255, cc.b * 255, r.who) or r.who
  return r.mine and ("on %s, the one you're playing"):format(who) or ("on %s"):format(who)
end
-- rows as CD.Rows gives them; in combat it waits for the end of the fight. New ones join a pop-up that's still up.
function CD.Pop(rows)
  if GL.settings.cdPopup == false then return end
  -- (not in a fight, and not while you're away from the keyboard: it would be gone before you saw it)
  if busy() then
    waiting = waiting or {}
    for _, r in ipairs(rows) do waiting[#waiting + 1] = r end
    return
  end
  if not pop then pop = build(); CD.pop = pop end
  local list = pop:IsShown() and pop.list or {}
  for _, r in ipairs(rows) do table.insert(list, 1, r) end
  pop:Show(); pop.list, pop.left = list, CD.STAY; pop:SetAlpha(1)
  if GL.Wish then GL.Wish.Dress(pop, true, "CRAFT READY!") end -- (the gold banner and pulsing frame)
  local n = math.min(#list, CD.MAX)
  pop.title:SetText(#list == 1 and "A craft is ready" or ("%d crafts are ready"):format(#list))
  for i, w in ipairs(pop.rows) do
    local r = list[i]
    w:SetShown(r ~= nil)
    if r then
      w.item = r.item
      if r.item then GL.Load(r.item) end
      w.icon:SetTexture(r.item and GL.ItemIcon(r.item) or "Interface\\Icons\\INV_Misc_PocketWatch_01")
      local made = r.item and r.id > 0 and GL.ItemInfo(r.item)
      w.name:SetText((made or r.name) .. (r.also > 0 and "  |cffb39e7d(or another transmute)|r" or ""))
      w.who:SetText(named(r))
    end
  end
  pop.more:ClearAllPoints(); pop.more:SetPoint("TOPLEFT", 146, -36 - n * ROW - 6)
  pop.more:SetText(#list > n and ("and %d more"):format(#list - n) or "")
  pop:SetHeight(36 + n * ROW + 42)
  -- on the master channel: heard with the game's sound effects turned down
  if PlaySound and GL.settings.cdSound ~= false then pcall(PlaySound, SOUNDKIT and (SOUNDKIT.ALARM_CLOCK_WARNING_3 or SOUNDKIT.READY_CHECK) or 8960, "Master") end
end
local function flush()
  if not waiting or busy() then return end
  local rows = waiting; waiting = nil
  CD.Pop(rows)
end
GL.Register("PLAYER_FLAGS_CHANGED")
GL:On("PLAYER_REGEN_ENABLED", flush)
GL:On("PLAYER_FLAGS_CHANGED", function(unit) if unit == "player" then flush() end end)
function CD.Test()
  local c = GL.db.chars and GL.db.chars[GL.CharKey()]
  CD.Pop({ { key = GL.CharKey(), who = c and c.name or UnitName("player"), class = select(2, UnitClass("player")), id = 17187, name = "Transmute: Arcanite", item = 12360, also = 0, mine = true, left = 0 } })
end

function CD.Left(s)
  if s <= 0 then return "|cff73e68cready|r" end
  if s >= 86400 then return ("%dd %dh"):format(math.floor(s / 86400), math.floor(s % 86400 / 3600)) end
  if s >= 3600 then return ("%dh %dm"):format(math.floor(s / 3600), math.floor(s % 3600 / 60)) end
  return ("%dm"):format(math.ceil(s / 60))
end
