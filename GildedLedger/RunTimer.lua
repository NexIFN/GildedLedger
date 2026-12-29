-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Dungeon run (2.97.0): a small window while you're in a dungeon: how long, which bosses are down, what you looted, and your
-- best time there. Also your place on the dungeon map.
local _, GL = ...
local D = {}
GL.DungeonRun = D
GL.defaults.dungeonRun = true
D.BACK = 30 * 60 -- out for longer than this, and it's a new run
D.KEEP = 40
local P = function(v) return GL.QoL.Plain(v) end

function D.Run() return GL.db.dungeonRun end
-- the dungeon you're in: name, map number
function D.Here()
  if not (IsInInstance and GetInstanceInfo) then return nil end
  local inside, kind = IsInInstance() -- (two answers: not behind an "and", which keeps one)
  if not inside or kind ~= "party" then return nil end
  local name, _, _, _, _, _, _, id = GetInstanceInfo()
  return P(name), P(id)
end
-- its bosses as the Dungeons page has them (the wing doesn't show from the inside: all of the place's fights count there)
function D.Bosses(name)
  local ix = GL.World and GL.World.index
  for _, d in pairs(ix and ix.dungeons or {}) do if d.name == name then return #d.bosses end end
end
function D.Seconds(r)
  if not r then return 0 end
  return math.max(0, (r.done or r.left or time()) - r.start - (r.away or 0))
end
function D.Best(name) return GL.db.dungeonBest and GL.db.dungeonBest[name] end
function D.New(name, id)
  D.Finish(true)
  GL.db.dungeonRun = { name = name, id = id, start = time(), bosses = {}, money = 0, items = {}, who = GL.CharKey() }
  D.Show()
end
-- the end: kept in the log, and as the best when it beat as many bosses or more in less time
function D.Finish(quiet)
  local r = D.Run()
  if not r then return end
  GL.db.dungeonRun = nil
  if #r.bosses == 0 then D.Show() return end
  local s, n = math.max(1, r.bosses[#r.bosses][2]), #r.bosses
  local worth = GL.Farm.Worth(r)
  GL.db.dungeonBest = GL.db.dungeonBest or {}
  local b = GL.db.dungeonBest[r.name]
  local best = not b or n > b.n or n == b.n and s < b.s
  if best then GL.db.dungeonBest[r.name] = { s = s, n = n, t = time() } end
  GL.db.dungeonLog = GL.db.dungeonLog or {}
  table.insert(GL.db.dungeonLog, 1, { name = r.name, s = s, n = n, worth = worth, t = time(), who = r.who })
  GL.db.dungeonLog[D.KEEP + 1] = nil
  GL:Print(("%s: %d boss%s in %s, %s looted%s"):format(r.name, n, n == 1 and "" or "es", GL.Farm.Clock(s), GL.Money(worth, true), best and b and ". |cff73e68cYour best so far!|r" or "."))
  D.Show()
end
function D.Look()
  if not GL.db then return end
  local name, id = D.Here()
  local r = D.Run()
  if name then
    if r and (r.name ~= name or r.who ~= GL.CharKey() or r.left and time() - r.left > D.BACK) then D.Finish(true); r = nil end
    if not r then return D.New(name, id) end
    if r.left then r.away = (r.away or 0) + time() - r.left; r.left = nil end
  elseif r and not r.left then
    r.left = time()
    C_Timer.After(D.BACK + 5, function() local x = D.Run(); if x == r and x.left and time() - x.left >= D.BACK then D.Finish() end end)
  end
  D.Show()
end
GL:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(2, D.Look) end)
GL:On("BOSS_KILLED", function(boss)
  local r = D.Run()
  if not (r and D.Here()) then return end
  for _, b in ipairs(r.bosses) do
    -- the same one again: the dungeon was reset without leaving for long
    if b[1] == boss then local n, id = r.name, r.id; D.Finish(); D.New(n, id); r = D.Run() break end
  end
  r.bosses[#r.bosses + 1] = { boss, D.Seconds(r) }
  D.Refresh()
end)
-- (everything looted is priced again for the window: once for a whole pull's loot, and not in the middle of a fight)
local soon
function D.Soon()
  if soon or not (D.window and D.window:IsShown()) then return end
  soon = true
  local function go()
    if InCombatLockdown and InCombatLockdown() then C_Timer.After(2, go) return end
    soon = nil; D.Refresh()
  end
  C_Timer.After(1, go)
end
GL:On("LOOTED", function(id, n, _, how) local r = D.Run(); if r and how == "loot" and not r.left then r.items[id] = (r.items[id] or 0) + n; D.Soon() end end)
GL:On("LOOTED_MONEY", function(c) local r = D.Run(); if r and not r.left then r.money = r.money + c; D.Soon() end end)

-- ------------------------------------------------------------------ the window
local w
D.ROWS = 6
local function build()
  local kit = GL.UI.kit
  local C = kit.C
  local f = kit.box(UIParent, 216, 120, "window"); f:Hide()
  f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  local at = GL.settings.runPos
  if at then f:SetPoint(at[1], UIParent, at[2], at[3], at[4]) else f:SetPoint("RIGHT", UIParent, "RIGHT", -40, 120) end
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local a, _, b, x, y = self:GetPoint(); GL.settings.runPos = { a, b, x, y } end)
  f.title = kit.text(f, 13, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.title:SetPoint("TOPLEFT", 12, -10); f.title:SetWidth(170)
  f.close = kit.button(f, "x", 18, 16, function() D.hidden = D.Run(); f:Hide() end); f.close:SetPoint("TOPRIGHT", -8, -9)
  f.time = kit.text(f, 18, C.text); f.time:SetPoint("TOPLEFT", 12, -28); f.time:SetWidth(90)
  f.best = kit.text(f, 11, C.muted, "RIGHT"); f.best:SetPoint("TOPRIGHT", -12, -33); f.best:SetWidth(110)
  f.loot = kit.text(f, 11, C.muted); f.loot:SetPoint("TOPLEFT", 12, -52); f.loot:SetWidth(192)
  f.rows = {}
  for i = 1, D.ROWS do
    local r = CreateFrame("Frame", nil, f); r:SetSize(192, 16); r:SetPoint("TOPLEFT", 12, -70 - (i - 1) * 16)
    r.name = kit.text(r, 11, C.text); r.name:SetPoint("LEFT"); r.name:SetWidth(142)
    r.at = kit.text(r, 11, C.muted, "RIGHT"); r.at:SetPoint("RIGHT"); r.at:SetWidth(48)
    f.rows[i] = r
  end
  f.wait = 0
  f:SetScript("OnUpdate", function(self, dt)
    self.wait = self.wait - dt
    if self.wait > 0 then return end
    self.wait = 0.5
    local r = D.Run()
    if r then self.time:SetText(GL.Farm.Clock(D.Seconds(r))) end
  end)
  return f
end
function D.Refresh()
  local r = D.Run()
  if not (w and w:IsShown() and r) then return end
  local all, b = D.Bosses(r.name), D.Best(r.name)
  w.title:SetText(r.name); w.time:SetText(GL.Farm.Clock(D.Seconds(r)))
  w.best:SetText(b and ("best %s (%d)"):format(GL.Farm.Clock(b.s), b.n) or "first run")
  w.loot:SetText(("%d%s bosses  -  %s looted"):format(#r.bosses, all and (" of " .. all) or "", GL.Money(GL.Farm.Worth(r), true)))
  local n = #r.bosses
  for i, l in ipairs(w.rows) do
    local x = r.bosses[n - i + 1] -- (the latest on top)
    l:SetShown(x ~= nil)
    if x then l.name:SetText("|cff73e68c+|r " .. x[1]); l.at:SetText(GL.Farm.Clock(x[2])) end
  end
  w:SetHeight(78 + math.min(n, D.ROWS) * 16)
end
function D.Show()
  local r = D.Run()
  local on = r and not r.left and GL.settings.dungeonRun ~= false and D.hidden ~= r
  if not on then if w then w:Hide() end return end
  if not w then w = build(); D.window = w end
  w:Show(); D.Refresh()
end

-- ------------------------------------------------------------------ you, on the dungeon map
-- the canvas is in the game's own yards (DungeonMap.lua): where you stand goes straight onto it when it's the same place
local O = 17066.6667
function D.Spot(mapId)
  if not UnitPosition then return nil end
  local ok, north, west, _, id = pcall(UnitPosition, "player")
  north, west, id = P(ok and north), P(ok and west), P(ok and id)
  if type(north) ~= "number" or type(west) ~= "number" or id ~= mapId then return nil end
  return O - west, O - north
end
function D.PaintMe(canvas, mapId)
  local me = canvas.me
  if not me then
    me = CreateFrame("Frame", nil, canvas); me:SetSize(22, 22); me:SetFrameLevel(canvas:GetFrameLevel() + 8); canvas.me = me
    me.tex = me:CreateTexture(nil, "OVERLAY"); me.tex:SetAllPoints(); me.tex:SetTexture("Interface\\Minimap\\MinimapArrow")
    me.wait = 0
    canvas:HookScript("OnUpdate", function(_, dt)
      me.wait = me.wait - dt
      if me.wait <= 0 then me.wait = 0.2; D.MoveMe(canvas) end
    end)
  end
  canvas.meMap = mapId
  D.MoveMe(canvas)
end
function D.MoveMe(canvas)
  local me = canvas.me
  local u, v = nil, nil
  if canvas.meMap and canvas.toMap then u, v = D.Spot(canvas.meMap) end
  me:SetShown(u ~= nil)
  if not u then return end
  local x, y = canvas.toMap(u, v)
  me:ClearAllPoints(); me:SetPoint("CENTER", canvas, "TOPLEFT", x, -y)
  local f = P(GetPlayerFacing and GetPlayerFacing())
  if type(f) == "number" then me.tex:SetRotation(f) end
end
