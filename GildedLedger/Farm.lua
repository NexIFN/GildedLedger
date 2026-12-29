-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Farming session (2.96.0): a small window that adds up what you loot and tells how much that makes an hour. Things count at
-- what they'd bring you: the auction price after the cut (never more than their usual price), or the vendor's if that's more.
-- Only what you loot counts, not what you buy, make or are given. The last runs are kept, with where they were.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local F = {}
GL.Farm = F
F.KEEP = 30

-- the run going on: { from, time = seconds counted, at = running since (nil: paused), money, items = { [id] = n }, zones }
function F.Run() return GL.db.farmRun end
function F.Running() local r = F.Run(); return r and r.at ~= nil end
function F.Seconds(r) r = r or F.Run(); return r and r.time + (r.at and math.max(0, time() - r.at) or 0) or 0 end
function F.Each(id)
  local vendor = GL.SellPrice(id) or 0
  local p = GL.Prices.Info(id)
  local ah = p and math.floor(math.min(p.price, p.usual or p.price) * (1 - GL.Cut() / 100)) or 0
  return math.max(vendor, ah), ah > vendor
end
-- everything so far: total, and the items by what they're worth together
function F.Worth(r)
  r = r or F.Run()
  if not r then return 0, {} end
  local total, rows = r.money or 0, {}
  for id, n in pairs(r.items) do
    local each = F.Each(id)
    total = total + each * n
    rows[#rows + 1] = { id = id, n = n, worth = each * n }
  end
  table.sort(rows, function(a, b) if a.worth ~= b.worth then return a.worth > b.worth end return a.id < b.id end)
  return total, rows
end
function F.PerHour(r)
  local s = F.Seconds(r)
  if s < 60 then return nil end
  return math.floor(F.Worth(r) / s * 3600)
end
local function zone() local z = GetRealZoneText and GetRealZoneText(); return z and GL.QoL.Plain(z) or nil end

function F.Start()
  local r = F.Run()
  if not r then r = { from = time(), time = 0, money = 0, items = {}, zones = {} }; GL.db.farmRun = r end
  if not r.at then r.at = time() end
  GL.settings.farmShow = true
  F.Show(true)
end
function F.Pause()
  local r = F.Run()
  if r and r.at then r.time, r.at = F.Seconds(r), nil end
  F.Refresh()
end
function F.Stop()
  local r = F.Run()
  if not r then return end
  F.Pause()
  local worth = F.Worth(r)
  if r.time >= 60 and worth > 0 then
    local best, most = nil, 0
    for z, n in pairs(r.zones) do if n > most then best, most = z, n end end
    GL.db.farmLog = GL.db.farmLog or {}
    table.insert(GL.db.farmLog, 1, { t = time(), s = r.time, worth = worth, zone = best or zone() or "?", who = GL.CharKey() })
    GL.db.farmLog[F.KEEP + 1] = nil
    GL:Print(("Farming run: %s in %s, %s an hour%s."):format(GL.Money(worth, true), F.Clock(r.time), GL.Money(math.floor(worth / r.time * 3600), true), best and (" in " .. best) or ""))
  end
  GL.db.farmRun = nil
  F.Refresh()
end
function F.Clock(s) s = math.floor(s); return s >= 3600 and ("%d:%02d:%02d"):format(s / 3600, s % 3600 / 60, s % 60) or ("%d:%02d"):format(s / 60, s % 60) end

GL:On("LOOTED", function(id, n, _, how)
  if how ~= "loot" or not F.Running() then return end
  local r = F.Run()
  r.items[id] = (r.items[id] or 0) + n
  local z = zone(); if z then r.zones[z] = (r.zones[z] or 0) + 1 end
  GL.Load(id); F.Refresh()
end)
GL:On("LOOTED_MONEY", function(copper) if F.Running() then local r = F.Run(); r.money = r.money + copper; F.Refresh() end end)
-- logged out: the time away doesn't count (saved a little behind at most)
GL:On("PLAYER_LOGOUT", function() local r = GL.db and GL.db.farmRun; if r and r.at then r.time, r.at, r.go = F.Seconds(r), nil, true end end)
GL:On("READY", function()
  local r = F.Run()
  if r and r.at then r.at = nil end -- (the game closed without saying so)
  if r and r.go then r.go = nil; r.at = time() end
  if GL.settings.farmShow and r then C_Timer.After(3, function() F.Show(true) end) end
end)

-- ------------------------------------------------------------------ the window
local w
local function build()
  local kit = GL.UI.kit
  local C = kit.C
  local f = kit.box(UIParent, 216, 190, "window"); f:Hide()
  f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  local at = GL.settings.farmPos
  if at then f:SetPoint(at[1], UIParent, at[2], at[3], at[4]) else f:SetPoint("RIGHT", UIParent, "RIGHT", -40, -60) end
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local a, _, b, x, y = self:GetPoint(); GL.settings.farmPos = { a, b, x, y } end)
  f.title = kit.text(f, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.title:SetPoint("TOPLEFT", 12, -10); f.title:SetText("Farming")
  f.time = kit.text(f, 12, C.muted, "RIGHT"); f.time:SetPoint("TOPRIGHT", -34, -12); f.time:SetWidth(70)
  f.close = kit.button(f, "x", 18, 16, function() F.Show(false) end); f.close:SetPoint("TOPRIGHT", -8, -9)
  f.rate = kit.text(f, 17, C.text); f.rate:SetPoint("TOPLEFT", 12, -32); f.rate:SetWidth(196)
  f.total = kit.text(f, 11, C.muted); f.total:SetPoint("TOPLEFT", 12, -54); f.total:SetWidth(196)
  f.rows = {}
  for i = 1, 4 do
    local r = CreateFrame("Frame", nil, f); r:SetSize(196, 18); r:SetPoint("TOPLEFT", 12, -70 - (i - 1) * 19)
    r.icon = kit.icon(r, 14); r.icon:SetPoint("LEFT", 1, 0)
    GL.UI.ItemHover(r, r, function() return r.item end, "ANCHOR_LEFT")
    r.name = kit.text(r, 11, C.text); r.name:SetPoint("LEFT", 20, 0); r.name:SetWidth(110)
    r.worth = kit.text(r, 11, C.text, "RIGHT"); r.worth:SetPoint("RIGHT", 0, 0); r.worth:SetWidth(64)
    f.rows[i] = r
  end
  f.go = kit.button(f, "Start", 92, 24, function() if F.Running() then F.Pause() else F.Start() end end); f.go:SetPoint("BOTTOMLEFT", 12, 10)
  f.stop = kit.button(f, "Finish", 92, 24, function() F.Stop() end); f.stop:SetPoint("BOTTOMRIGHT", -12, 10)
  f:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine("Farming runs", 1, 0.82, 0)
    local log = GL.db.farmLog or {}
    if #log == 0 then GameTooltip:AddLine("Your finished runs are listed here.", 0.8, 0.75, 0.6) end
    for i = 1, math.min(#log, 10) do
      local e = log[i]
      GameTooltip:AddDoubleLine(("%s  |cff8a7a62%s|r"):format(e.zone, F.Clock(e.s)), GL.Money(math.floor(e.worth / e.s * 3600), true) .. " an hour", 1, 1, 1, 1, 1, 1)
    end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.wait = 0
  f:SetScript("OnUpdate", function(self, dt)
    self.wait = self.wait - dt
    if self.wait > 0 then return end
    self.wait = 1
    self.time:SetText(F.Clock(F.Seconds()))
    self.n = (self.n or 0) + 1
    if self.n % 15 == 0 and F.Running() then F.Refresh() end -- (the hourly rate sinks while nothing drops)
  end)
  return f
end
function F.Refresh()
  if not w or not w:IsShown() then return end
  local r = F.Run()
  local total, rows = F.Worth(r)
  local per = F.PerHour(r)
  w.time:SetText(F.Clock(F.Seconds()))
  w.rate:SetText(per and (GL.Money(per, true) .. " an hour") or r and "|cff8a7a62measuring...|r" or "|cff8a7a62not running|r")
  w.total:SetText(r and ("%s so far%s"):format(GL.Money(total, true), (r.money or 0) > 0 and (", %s of it coins"):format(GL.Money(r.money, true)) or "") or "Press Start and go farm.")
  for i, l in ipairs(w.rows) do
    local x = rows[i]
    l:SetShown(x ~= nil)
    l.item = x and x.id
    if x then l.icon:SetTexture(GL.ItemIcon(x.id)); l.name:SetText(("%s x%d"):format(GL.ItemName(x.id), x.n)); l.worth:SetText(GL.Money(x.worth, true)) end
  end
  w.go.label:SetText(F.Running() and "Pause" or r and "Go on" or "Start")
  w.stop:SetAlpha(r and 1 or 0.4)
end
function F.Show(on)
  if on == nil then on = not (w and w:IsShown()) end
  GL.settings.farmShow = on and true or false
  if not on then if w then w:Hide() end return end
  if not w then w = build(); F.window = w end
  w:Show(); F.Refresh()
end
