-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- What's new (2.97.0): once after an update, a window with what changed. The text is in Data\News.lua.
local _, GL = ...
local N = {}
GL.NewsWindow = N
GL.defaults.news = true
local f
function N.Show()
  local n = GL.NEWS
  if not n then return end
  if not f then
    local kit = GL.UI.kit
    f = kit.box(UIParent, 460, 300, "window"); f:SetPoint("CENTER", 0, 60); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:Hide()
    f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.title = kit.text(f, 18, kit.C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.title:SetPoint("TOPLEFT", 18, -16); f.title:SetWidth(400)
    f.sub = kit.text(f, 12, kit.C.muted); f.sub:SetPoint("TOPLEFT", 18, -40); f.sub:SetWidth(420)
    f.body = kit.text(f, 12, kit.C.text); f.body:SetPoint("TOPLEFT", 18, -64); f.body:SetWidth(424); f.body:SetWordWrap(true); f.body:SetSpacing(4)
    f.close = kit.button(f, "Close", 100, 26, function() f:Hide() end); f.close:SetPoint("BOTTOMRIGHT", -16, 14)
    f.open = kit.button(f, "Open Gilded Ledger", 150, 26, function() f:Hide(); GL.UI:Show() end); f.open:SetPoint("BOTTOMLEFT", 16, 14)
    N.frame = f
  end
  f.title:SetText("What's new in Gilded Ledger " .. n.version); f.sub:SetText(n.title or "")
  local t = {}
  for i, l in ipairs(n.lines) do t[i] = "|cffffd36a-|r " .. l end
  f.body:SetText(table.concat(t, "\n"))
  local h = f.body:GetStringHeight()
  f:SetHeight(math.min(620, 64 + (type(h) == "number" and h > 0 and h or #n.lines * 34) + 58))
  f:Show()
end
GL:On("READY", function()
  local n = GL.NEWS
  if not n or GL.db.newsSeen == n.version then return end
  local first = GL.db.newsSeen == nil and next(GL.db.markets or {}) == nil and next(GL.db.chars or {}) == nil -- (just installed: nothing is news)
  GL.db.newsSeen = n.version
  if first or GL.settings.news == false then return end
  local function show()
    if InCombatLockdown and InCombatLockdown() then return C_Timer.After(20, show) end
    N.Show()
  end
  C_Timer.After(6, show)
end)
