-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Small pieces several pages share (headings, bars, ruled lines), and when Home is drawn again. The page itself:
-- HomeCardsUI.lua.
local _, GL = ...
local UI = GL.UI
local kit = UI.kit
local C, box, text = kit.C, kit.box, kit.text
local Art = GL.Art
local PATH = "Interface\\AddOns\\GildedLedger\\Media\\"

-- a small heading in the ledger's hand
local function caps(parent, label, size)
  local fs = text(parent, size or 13, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); fs:SetText(label); fs:SetWidth(260)
  return fs
end
UI.caps = caps

-- a progress bar: a dark track, a metal fill, an optional second fill (rested)
function UI.Bar(parent, w, h)
  local b = box(parent, w, h, "field")
  b.fill = Art.image(b, "barfill", "ARTWORK"); b.fill:SetPoint("LEFT", 2, 0); b.fill:SetHeight(h - 4)
  b.extra = b:CreateTexture(nil, "ARTWORK", nil, -1); b.extra:SetPoint("LEFT", b.fill, "RIGHT"); b.extra:SetHeight(h - 4)
  b.extra:SetColorTexture(0.35, 0.55, 1, 0.55); b.extra:Hide()
  function b:Set(frac, extraFrac)
    frac = math.max(0, math.min(frac or 0, 1))
    self.fill:SetShown(frac > 0); self.fill:SetWidth(math.max(1, (w - 4) * frac))
    local e = math.max(0, math.min(extraFrac or 0, 1 - frac))
    self.extra:SetShown(e > 0); self.extra:SetWidth(math.max(1, (w - 4) * e))
  end
  return b
end

-- a ruled ledger line: label .......... value
function UI.LedgerLine(parent, x, y, w, label)
  local l = text(parent, 12, C.muted); l:SetPoint("TOPLEFT", x, y); l:SetText(label)
  local v = text(parent, 12, C.text, "RIGHT"); v:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + w, y); v:SetWidth(w * 0.55)
  local dots = parent:CreateTexture(nil, "BORDER"); dots:SetTexture(PATH .. "leader.png", "REPEAT", "REPEAT")
  dots:SetPoint("TOPLEFT", x + 4, y - 9); dots:SetSize(w - 8, 4); dots:SetTexCoord(0, (w - 8) / 64, 0, 0.5)
  Art.tint(dots, C.goldDim); dots:SetAlpha(0.6)
  return v, l
end

GL:On("CHARS_CHANGED", function() if UI.frame and UI.frame:IsShown() and UI.current == "home" then UI:RefreshHome() end end)
GL:On("FLIPS_READY", function(partial) if not partial and UI.frame and UI.frame:IsShown() and UI.current == "home" then UI:RefreshHome() end end)
GL:On("MAIL_GOLD", function() if UI.frame and UI.frame:IsShown() and UI.current == "home" then UI:RefreshHome() end end)
