-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The quest glow's one window (/gl glow): the switch, the looks (each playing live), and everything else about it.
local _, GL = ...
local NG, FX = GL.NodeGlow, GL.QuestFX
local W = {}
GL.QuestGlowUI = W
local WIDE, TALL, CW, CH = 748, 556, 172, 158

local function refresh()
  local w = W.win
  if not w then return end
  local s = GL.settings
  local C = GL.UI.kit.C
  local on = s.questGlow and true or false
  w.power.label:SetText(on and "On" or "Off"); w.power:SetActive(on)
  local look, color = FX.Known(s.questGlowStyle), s.questGlowColor or "gold"
  for _, card in ipairs(w.cards) do
    local mine = card.key == look
    card.bg.art:Set(mine and "open" or "card")
    card.name:SetTextColor(unpack(mine and C.gold or C.text))
    card.fx:Tint(FX.Color(color))
  end
  for _, b in ipairs(w.colors) do b:SetActive(b.key == color) end
  for _, b in ipairs(w.sizes) do b:SetActive(b.key == (s.questGlowSize or 1)) end
  for _, b in ipairs(w.ranges) do b:SetActive(b.key == (s.glowRange or 30)) end
  for _, c in ipairs(w.checks) do c:Refresh() end
  local ok, missing = NG.Supported()
  w.status:SetText(not ok and ("|cfffab84dYour game has no %s setting, so this can't show in the world.|r"):format(missing)
    or on and NG.fought >= 12 and "|cfffab84dAnother addon keeps changing the game's Interact settings, so this can't always show. Turn that part off there.|r"
    or on and NG.noPlate and "|cfffab84dThe thing in front of you got no nameplate; look at it from closer.|r"
    or on and "|cff73e68cOn.|r Things to pick up or use, corpses with your quest item and quest mobs are marked. (Mobs: enemy nameplates must be on.)"
    or "Off. Turning it on changes the game's \"Interact\" targeting; yours comes back when it's off.")
end
W.Refresh = refresh

local function changed() GL.QuestGlow.Changed(); refresh(); if GL.UI.HomeCards then GL.UI.HomeCards.PaintGlow() end end
local function build()
  local kit = GL.UI.kit
  local C, box, text, button = kit.C, kit.box, kit.text, kit.button
  local w = box(UIParent, WIDE, TALL, "window")
  w:SetPoint("CENTER"); w:SetFrameStrata("DIALOG"); w:SetClampedToScreen(true)
  w:EnableMouse(true); w:SetMovable(true); w:RegisterForDrag("LeftButton")
  w:SetScript("OnDragStart", w.StartMoving); w:SetScript("OnDragStop", w.StopMovingOrSizing)
  local title = text(w, 20, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); title:SetPoint("TOPLEFT", 20, -18); title:SetText("Quest glow")
  w.power = button(w, "Off", 78, 28, function() GL.QuestGlow.Toggle(nil, true) end); w.power:SetPoint("TOPLEFT", 140, -14); w.power.label:SetWidth(70)
  local sub = text(w, 12, C.muted); sub:SetPoint("TOPLEFT", 232, -22); sub:SetWidth(380); sub:SetText("Marks what your quests need. Click a look to pick it.")
  local close = button(w, "Done", 78, 28, function() w:Hide() end); close:SetPoint("TOPRIGHT", -18, -14)

  w.cards = {}
  for i, st in ipairs(FX.STYLES) do
    local col, line = (i - 1) % 4, math.floor((i - 1) / 4)
    local card = CreateFrame("Button", nil, w)
    card:SetSize(CW, CH); card:SetPoint("TOPLEFT", 18 + col * (CW + 8), -56 - line * (CH + 8))
    local bg = box(card, CW, CH, "card"); bg:SetAllPoints(); bg:EnableMouse(false); card.bg = bg
    -- (everything on a frame above the card's own background, or the background hides it)
    local top = CreateFrame("Frame", nil, card); top:SetAllPoints(); top:SetFrameLevel(bg:GetFrameLevel() + 2); top:EnableMouse(false)
    local crate = kit.icon(top, 24); crate:SetPoint("BOTTOM", 0, st.key == "lock" and 70 or 42); crate:SetTexture("Interface\\Icons\\INV_Crate_01")
    card.fx = FX.Build(top, st.key, 0.72)
    card.fx:SetPoint("CENTER", crate, st.key == "lock" and "CENTER" or "TOP", 0, st.key == "lock" and 0 or 2)
    card.name = text(top, 13, C.text, "CENTER"); card.name:SetPoint("BOTTOM", 0, 22); card.name:SetWidth(CW - 12); card.name:SetText(st.name)
    card.text = text(top, 10, C.muted, "CENTER"); card.text:SetPoint("BOTTOM", 0, 8); card.text:SetWidth(CW - 8); card.text:SetText(st.text)
    card.key = st.key
    card:SetScript("OnClick", function() GL.settings.questGlowStyle = st.key; changed(); card.fx:Pop() end)
    card:SetScript("OnEnter", function() bg:SetAlpha(0.8) end); card:SetScript("OnLeave", function() bg:SetAlpha(1) end)
    w.cards[i] = card
  end

  local y = -56 - 2 * (CH + 8) - 10
  local function row(name) local l = text(w, 13, C.gold); l:SetPoint("TOPLEFT", 20, y - 6); l:SetText(name) end
  local function pick(list, options, key, wide, x, after)
    for _, o in ipairs(options) do
      local b = button(w, o[2], wide, 26, function() GL.settings[key] = o[1]; (after or changed)() end)
      b:SetPoint("TOPLEFT", x, y); b.key = o[1]; x = x + wide + 6
      list[#list + 1] = b
    end
    return x
  end
  w.colors, w.sizes, w.ranges, w.checks = {}, {}, {}, {}
  row("Color"); pick(w.colors, FX.COLORS, "questGlowColor", 84, 90)
  y = y - 36
  row("Size"); pick(w.sizes, FX.SIZES, "questGlowSize", 84, 90)
  local rl = text(w, 13, C.gold); rl:SetPoint("TOPLEFT", 390, y - 6); rl:SetText("Reach")
  local ranges = {}
  for _, r in ipairs(NG.BEACON_RANGES) do ranges[#ranges + 1] = { r, r .. " yd" } end
  pick(w.ranges, ranges, "glowRange", 62, 450, function() NG.Apply(); refresh() end)
  y = y - 38
  local function check(label, key, x, wide, fn) local c = kit.check(w, label, key, fn); c:SetWidth(wide); c:SetPoint("TOPLEFT", x, y); w.checks[#w.checks + 1] = c end
  check("Quest mobs too", "questGlowMobs", 20, 160, changed)
  check("Name and progress", "questGlowLabel", 190, 170, changed)
  check("Soft sound", "questGlowSound", 380, 120, refresh)
  check("All around me, not only ahead", "glowAround", 510, 226, function() NG.Apply(); refresh() end)
  w.status = text(w, 11, C.muted); w.status:SetPoint("BOTTOMLEFT", 20, 14); w.status:SetWidth(WIDE - 40); w.status:SetWordWrap(true)
  w:SetScript("OnShow", function() for _, c in ipairs(w.cards) do c.fx:Play() end; refresh() end)
  w:SetScript("OnHide", function() for _, c in ipairs(w.cards) do c.fx:Stop() end end)
  if UISpecialFrames then table.insert(UISpecialFrames, "GildedLedgerQuestGlowWindow") end
  _G.GildedLedgerQuestGlowWindow = w
  w:Hide()
  return w
end

function W.Show()
  W.win = W.win or build()
  W.win:Show()
  for _, c in ipairs(W.win.cards) do c.fx:Play() end
  refresh()
end
function W.Toggle() if W.win and W.win:IsShown() then W.win:Hide() else W.Show() end end
GL:On("QUEST_GLOW", refresh)
