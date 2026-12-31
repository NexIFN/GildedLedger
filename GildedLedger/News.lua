-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- What's new (2.97.0): once after an update, a window with what changed. The text is in Data\News.lua.
local _, GL = ...
local N = {}
GL.NewsWindow = N
GL.defaults.news = true
local W, PAD, HEAD, MAX, GAP = 560, 18, 104, 7, 6
local RW = W - PAD * 2
local f

-- 2.100.1: a banner in your theme's own picture, then a card for each change: icon, name, a sentence. A card with a page opens it.
local function build()
  local UI, Art = GL.UI, GL.Art
  local kit = UI.kit
  local C, text, button = kit.C, kit.text, kit.button
  f = kit.box(UIParent, W, 400, "window"); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:Hide()
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  _G.GildedLedgerNews = f
  if UISpecialFrames then table.insert(UISpecialFrames, "GildedLedgerNews") end -- (Esc closes)

  local MEDIA = "Interface\\AddOns\\GildedLedger\\Media\\"
  local banner = Art.Banner(f, W - 2, HEAD, "BORDER", 3); banner:SetPoint("TOPLEFT", 1, -1)
  local dark = f:CreateTexture(nil, "BORDER", nil, 4); dark:SetTexture(MEDIA .. "fade.png"); dark:SetVertexColor(0, 0, 0, 0.85); dark:SetSize(460, HEAD); dark:SetPoint("TOPLEFT", banner)
  local under = f:CreateTexture(nil, "BORDER", nil, 5); under:SetTexture(MEDIA .. "fadeup.png"); under:SetPoint("BOTTOMLEFT", banner); under:SetSize(W - 2, 30); Art.tint(under, C.bg)
  local rule = kit.tex(f, C.goldDim, "ARTWORK"); rule:SetPoint("TOPLEFT", 1, -HEAD - 1); rule:SetSize(W - 2, 1)

  local top = CreateFrame("Frame", nil, f); top:SetAllPoints(); top:SetFrameLevel(f:GetFrameLevel() + 5)
  local em = Art.image(top, "emblem", "ARTWORK"); em:SetPoint("TOPLEFT", 18, -19); em:SetSize(66, 66)
  f.title = text(top, 26, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.title:SetPoint("TOPLEFT", 98, -26); f.title:SetWidth(380); f.title:SetText("What's New")
  f.sub = text(top, 12, C.text); f.sub:SetPoint("TOPLEFT", 99, -58); f.sub:SetWidth(380)
  local x = button(top, "X", 24, 24, function() f:Hide() end); x:SetPoint("TOPRIGHT", -14, -14)

  f.head = text(f, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.head:SetPoint("TOPLEFT", PAD, -HEAD - 14); f.head:SetWidth(RW)
  f.cards = {}
  for i = 1, MAX do
    local b = CreateFrame("Button", nil, f); b:SetSize(RW, 56)
    local r = kit.box(b, RW, 56, "card"); r:SetAllPoints(); r:EnableMouse(false)
    local over = CreateFrame("Frame", nil, b); over:SetAllPoints(); over:SetFrameLevel(r:GetFrameLevel() + 2)
    b.icon = kit.icon(over, 36); b.icon:SetPoint("TOPLEFT", 10, -10)
    b.name = text(over, 13, C.gold); b.name:SetPoint("TOPLEFT", 58, -9); b.name:SetWidth(RW - 130)
    b.open = text(over, 11, C.gold, "RIGHT"); b.open:SetPoint("TOPRIGHT", -12, -10); b.open:SetWidth(60); b.open:SetText("Open >")
    b.text = text(over, 12, C.text); b.text:SetPoint("TOPLEFT", 58, -27); b.text:SetWidth(RW - 72); b.text:SetWordWrap(true); b.text:SetSpacing(2)
    b.glow = over:CreateTexture(nil, "BACKGROUND"); b.glow:SetPoint("TOPLEFT", 2, -2); b.glow:SetPoint("BOTTOMRIGHT", -2, 2); b.glow:SetColorTexture(1, 0.85, 0.4, 0.07); b.glow:Hide()
    b:SetScript("OnEnter", function(self) self.glow:SetShown(self.page ~= nil) end)
    b:SetScript("OnLeave", function(self) self.glow:Hide() end)
    b:SetScript("OnClick", function(self) if self.page then f:Hide(); UI:Show(self.page) end end)
    f.cards[i] = b
  end
  f.keep = kit.check(f, "Show this after updates", "news"); f.keep:SetPoint("BOTTOMLEFT", PAD, 20)
  f.open = button(f, "Open Gilded Ledger", 150, 28, function() f:Hide(); UI:Show() end); f.open:SetPoint("BOTTOMRIGHT", -PAD, 15)
  f.close = button(f, "Got it", 90, 28, function() f:Hide() end); f.close:SetPoint("RIGHT", f.open, "LEFT", -8, 0)
  N.frame = f
end

function N.Show()
  local n = GL.NEWS
  if not n then return end
  if not f then build() end
  f.sub:SetText("Gilded Ledger " .. n.version); f.head:SetText(n.title or "")
  f:Show() -- (first: text has no height until it is on screen)
  local y = HEAD + 42
  for i, b in ipairs(f.cards) do
    local d = n.lines[i]
    b:SetShown(d ~= nil)
    if d then
      b.page = d[4]
      b.icon:SetTexture("Interface\\Icons\\" .. d[1]); b.name:SetText(d[2]); b.text:SetText(d[3]); b.open:SetShown(d[4] ~= nil); b.glow:Hide()
      local h = b.text:GetStringHeight()
      h = math.max(56, math.ceil(27 + (type(h) == "number" and h > 0 and h or math.ceil(#d[3] / 75) * 14) + 10))
      b:SetHeight(h); b:ClearAllPoints(); b:SetPoint("TOPLEFT", PAD, -y); y = y + h + GAP
    end
  end
  f:SetHeight(y + 54)
  f.keep:Refresh()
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
