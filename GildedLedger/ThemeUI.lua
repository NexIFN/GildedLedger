-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The theme picker: a card for every theme, drawn in that theme's own artwork.
local _, GL = ...
local UI, Art = GL.UI, GL.Art
local kit = UI.kit
local C, box, text, button, check = kit.C, kit.box, kit.text, kit.button, kit.check

local CARD_W, CARD_H, GAP, COLS = 120, 128, 8, 8
local CLASS_W = 110 -- the class view: nine classes across, three specs down
local PANEL_W = 9 * CLASS_W + 8 * GAP + 48
local function viewOf(theme) return theme.season and "holidays" or theme.class and "classes" or "looks" end

local function choose(id)
  local s = GL.settings
  s.theme = id
  local mine = Art.ClassTheme()
  if s.classTheme and not (mine and mine.id == id) then s.classTheme = false end
  local season = Art.Season()
  -- picking something else in a holiday season means you want that, not the holiday
  if s.seasonal ~= false and season and season.id ~= id then
    s.seasonal = false
    GL:Print("Holiday themes switched off so your pick stays. Tick the box in Themes to turn them back on.")
  end
  Art.Apply()
end

local function card(parent, theme)
  local b = CreateFrame("Button", nil, parent)
  local cw = theme.class and CLASS_W or CARD_W
  b:SetSize(cw, CARD_H)
  local bg
  if theme.scene then
    -- a spec theme shows the middle of its painting
    bg = Art.image(b, "scene", "BACKGROUND", 0, theme); bg:SetSize(cw - 8, 84)
    local half = ((cw - 8) / 84) * 0.84 / 4 -- same shape as the card: 0.84 of the height, 2:1 picture
    bg:SetTexCoord(0.5 - half, 0.5 + half, 0.08, 0.92)
  else
    bg = Art.tiled(b, "leather", cw - 8, 84, 256, "BACKGROUND", 0, theme)
  end
  bg:SetPoint("TOPLEFT", 4, -4)
  local inner = CreateFrame("Frame", nil, b); inner:SetPoint("TOPLEFT", 4, -4); inner:SetSize(cw - 8, 84)
  Art.nine(inner, "frame", 0.375, 20, "ARTWORK", 0, 0, theme)
  local em = Art.image(inner, "emblem", "OVERLAY", 0, theme)
  if theme.scene then em:SetSize(28, 28); em:SetPoint("BOTTOMRIGHT", -6, 6)
  else
    em:SetSize(36, 36); em:SetPoint("CENTER", 0, 6)
    local btn = CreateFrame("Frame", nil, inner); btn:SetSize(64, 14); btn:SetPoint("BOTTOM", 0, 12)
    Art.nine(btn, "button_on", 0.3, 7, "OVERLAY", 0, 0, theme)
  end
  b.name = text(b, 12, C.text, "CENTER"); b.name:SetPoint("TOP", 0, -92); b.name:SetWidth(cw); b.name:SetText(theme.name)
  b.note = text(b, 10, C.muted, "CENTER"); b.note:SetPoint("TOP", 0, -108); b.note:SetWidth(cw)
  b.note:SetText(theme.class and Art.CLASS_NAMES[theme.class] or theme.note)
  b.mark = Art.nine(b, "glow", 0.3, 16, "BACKGROUND", -1, 6)
  b.mark:Blend("ADD")
  b.hover = Art.nine(b, "glow", 0.3, 16, "BACKGROUND", -2, 4)
  b.hover:Blend("ADD"); b.hover:Tint(1, 1, 1, 0.45); b.hover:SetShown(false)
  b:SetScript("OnEnter", function()
    b.hover:SetShown(true)
    if theme.class and GameTooltip then
      GameTooltip:SetOwner(b, "ANCHOR_TOP"); GameTooltip:AddLine(Art.CLASS_NAMES[theme.class] .. " - " .. theme.name, 1, 0.82, 0.3)
      GameTooltip:AddLine(theme.note, 1, 1, 1); GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function() b.hover:SetShown(false); if GameTooltip then GameTooltip:Hide() end end)
  b:SetScript("OnClick", function() Art.sound("click"); choose(theme.id) end)
  b.theme = theme
  return b
end

local function build()
  local main = UI.frame
  local shade = CreateFrame("Frame", nil, main)
  shade:SetPoint("TOPLEFT", 1, -55); shade:SetPoint("BOTTOMRIGHT", -1, 1)
  shade:SetFrameLevel(main:GetFrameLevel() + 40); shade:EnableMouse(true); shade:EnableMouseWheel(true)
  shade:SetScript("OnMouseWheel", function() end)
  local dim = shade:CreateTexture(nil, "BACKGROUND"); dim:SetAllPoints(); dim:SetColorTexture(0, 0, 0, 0.7)
  local p = box(shade, PANEL_W, 3 * CARD_H + 2 * GAP + 196, "window"); p:SetPoint("CENTER")
  local title = text(p, 20, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); title:SetPoint("TOPLEFT", 24, -16); title:SetText("Themes")
  p.season = text(p, 11, C.muted); p.season:SetPoint("TOPLEFT", 24, -42); p.season:SetWidth(600)
  local close = button(p, "Done", 70, 26, function() shade:Hide() end); close:SetPoint("TOPRIGHT", -20, -16)
  p.cards = {}
  for i, theme in ipairs(Art.THEMES) do p.cards[i] = card(p, theme) end
  -- three views: everyday looks, the class and spec themes, the holidays
  p.views = {}
  local x = -20
  for _, v in ipairs({ { "holidays", "Holidays" }, { "classes", "Classes & specs" }, { "looks", "Looks" } }) do
    local w = v[1] == "classes" and 130 or 90
    local vb = button(p, v[2], w, 24, function() p.view = v[1]; UI:RefreshThemes() end)
    vb:SetPoint("TOPRIGHT", x - 80, -18); x = x - w - 6
    p.views[v[1]] = vb
  end
  p.auto = check(p, "Switch to holiday themes automatically in their season", "seasonal", function() Art.Apply() end)
  p.auto:SetWidth(360); p.auto:SetPoint("BOTTOMLEFT", 24, 44)
  p.layout = function()
    local col, row = 0, 0
    for _, c in ipairs(p.cards) do
      local th = c.theme
      local show = viewOf(th) == p.view
      c:SetShown(show)
      if show then
        c:ClearAllPoints()
        if th.class then
          -- one column per class, its specs down it
          local ci = 0
          for k, cl in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do if cl == th.class then ci = k - 1 end end
          c:SetPoint("TOPLEFT", 24 + ci * (CLASS_W + GAP), -66 - (th.tab - 1) * (CARD_H + GAP))
        else
          c:SetPoint("TOPLEFT", 24 + col * (CARD_W + GAP), -66 - row * (CARD_H + GAP))
          col = col + 1
          if col == COLS then col, row = 0, row + 1 end
        end
      end
    end
  end
  -- 2.49.0: your class's theme on every character, so each alt gets its own
  p.class = check(p, "Match my class and spec (from where your talent points are)", "classTheme", function(on)
    if on and Art.Season() and GL.settings.seasonal ~= false then
      GL.settings.seasonal = false
      GL:Print("Holiday themes switched off so your class theme shows.")
    end
    Art.Apply(); UI:RefreshThemes()
  end)
  p.class:SetWidth(360); p.class:SetPoint("BOTTOMLEFT", 24, 68)
  p.fx = check(p, "Theme effects (snow, embers, poison, feathers, leaves)", "effects", function() Art.Apply() end)
  p.fx:SetWidth(360); p.fx:SetPoint("BOTTOMLEFT", 24, 20)
  -- the window's look (2.46.0): the card look or the classic tooled ledger; built once, so it takes a reload
  p.lookLabel = text(p, 11, C.muted, "RIGHT"); p.lookLabel:SetPoint("BOTTOMRIGHT", -24, 72); p.lookLabel:SetWidth(300)
  p.look = UI.Switch(p, 260, "Cards", "Classic ledger", function(side)
    GL.settings.look = side == "right" and "classic" or "cards"
    UI:RefreshThemes()
  end)
  p.look:SetPoint("BOTTOMRIGHT", -24, 40)
  p.reload = button(p, "Reload to switch", 130, 22, function() if ReloadUI then ReloadUI() end end)
  p.reload:SetPoint("BOTTOMRIGHT", -24, 12)
  p.shade = shade
  UI.themePanel = p
  return p
end

function UI:RefreshThemes()
  local p = self.themePanel
  if not p then return end
  local cur = Art.Theme()
  p.view = p.view or viewOf(cur)
  for k, vb in pairs(p.views) do vb:SetActive(k == p.view) end
  p.layout()
  for _, c in ipairs(p.cards) do c.mark:SetShown(c.theme == cur) end
  p.auto:Refresh(); p.fx:Refresh(); p.class:Refresh()
  local want = GL.settings.look == "classic" and "classic" or "cards"
  local built = UI.cards and "cards" or "classic"
  p.look:Set(want == "classic" and "right" or "left")
  p.reload:SetShown(want ~= built)
  p.lookLabel:SetText(want ~= built and "Window look - takes a reload" or "Window look - every theme works in both")
  local season = Art.Season()
  p.season:SetText(season and (GL.settings.seasonal ~= false
      and ("It's %s! The holiday theme is on until %s. Untick the box below to keep your own pick."):format(season.name, season.note:match("%- (.+)$") or "it ends")
      or ("It's %s. Tick the box below to use its theme until it ends."):format(season.name))
    or "Pick a look. Holiday themes switch on by themselves in their season if the box below is ticked.")
end

function UI:ToggleThemes()
  local p = self.themePanel or build()
  if p.shade:IsShown() and p.built then p.shade:Hide() return end
  p.built = true
  if GL.Buy.panel then GL.Buy:Close() end
  if self.settingsPanel then self.settingsPanel.shade:Hide() end
  p.shade:Show()
  self:RefreshThemes()
end

GL:On("THEME_CHANGED", function()
  if not UI.frame then return end
  UI:RefreshThemes()
  if UI.frame:IsShown() then UI:RefreshCurrent() end
end)
